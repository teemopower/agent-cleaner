import EventKit
import ImageIO
import Photos
import UniformTypeIdentifiers
import UserNotifications

/// Re-saves older JPEG photos in the smaller HEIC format.
enum Lightener {
    /// The largest JPEG photos in the library.
    static func candidates(limit: Int = 300) -> [Shot] {
        var list: [Shot] = []
        PHAsset.fetchAssets(with: .image, options: nil).enumerateObjects { asset, _, _ in
            guard !asset.mediaSubtypes.contains(.photoScreenshot), !asset.mediaSubtypes.contains(.photoLive),
                  let main = PHAssetResource.assetResources(for: asset).first,
                  main.uniformTypeIdentifier == UTType.jpeg.identifier else { return }
            let shot = Gallery.shot(asset)
            if shot.bytes > 1_200_000 { list.append(shot) }
        }
        return Array(list.sorted { $0.bytes > $1.bytes }.prefix(limit))
    }

    /// Saves a HEIC copy. Returns bytes saved, 0 when the copy is not smaller, nil on failure.
    static func lighten(_ shot: Shot) async -> Int64? {
        guard let asset = Gallery.assets([shot.id]).first else { return nil }
        let ask = PHImageRequestOptions()
        ask.isNetworkAccessAllowed = true
        ask.deliveryMode = .highQualityFormat
        ask.version = .current
        let original: Data? = await withCheckedContinuation { done in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: ask) { data, _, _, _ in
                done.resume(returning: data)
            }
        }
        guard let original, let source = CGImageSourceCreateWithData(original as CFData, nil) else { return nil }
        let packed = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(packed, UTType.heic.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImageFromSource(writer, source, 0, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        guard CGImageDestinationFinalize(writer) else { return nil }
        let copy = packed as Data
        guard Double(copy.count) < Double(original.count) * 0.85 else { return 0 }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let make = PHAssetCreationRequest.forAsset()
                make.addResource(with: .photo, data: copy, options: nil)
                make.creationDate = asset.creationDate
                make.location = asset.location
                make.isFavorite = asset.isFavorite
            }
            return Int64(original.count - copy.count)
        } catch {
            return nil
        }
    }
}

/// Finds old calendar events you can clear out.
enum Datebook {
    static let store = EKEventStore()

    static func allowed() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }

    /// One-off events that ended before the cutoff, on calendars that can be edited.
    static func stale(olderThanYears years: Int) -> [EKEvent] {
        let editable = store.calendars(for: .event).filter(\.allowsContentModifications)
        guard !editable.isEmpty else { return [] }
        let now = Date()
        let cutoff = Calendar.current.date(byAdding: .year, value: -years, to: now) ?? now
        var found: [EKEvent] = []
        var windowEnd = cutoff
        for _ in 0..<4 {
            let windowStart = Calendar.current.date(byAdding: .year, value: -4, to: windowEnd) ?? windowEnd
            let ask = store.predicateForEvents(withStart: windowStart, end: windowEnd, calendars: editable)
            found += store.events(matching: ask).filter { !$0.hasRecurrenceRules && $0.endDate < cutoff }
            windowEnd = windowStart
        }
        return found.sorted { $0.startDate > $1.startDate }
    }

    static func remove(_ events: [EKEvent]) -> Int {
        var gone = 0
        for event in events {
            if (try? store.remove(event, span: .thisEvent, commit: false)) != nil { gone += 1 }
        }
        try? store.commit()
        return gone
    }
}

/// A monthly nudge to run a tidy-up.
enum Nudge {
    private static let tag = "monthly.tidy"

    static func turnOn() async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let note = UNMutableNotificationContent()
        note.title = "Time for a quick tidy"
        note.body = "Your agent can check for new duplicates and large files."
        var when = DateComponents()
        when.day = 1
        when.hour = 10
        let request = UNNotificationRequest(identifier: tag, content: note,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true))
        return (try? await center.add(request)) != nil
    }

    static func turnOff() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [tag])
    }
}
