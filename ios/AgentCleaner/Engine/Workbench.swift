import AVFoundation
import Contacts
import Photos

/// Jobs that change media instead of deleting it.
enum Workbench {
    /// Saves a plain still copy of a Live Photo. The original is binned separately.
    static func still(from id: String) async -> Bool {
        guard let asset = Gallery.assets([id]).first else { return false }
        let ask = PHImageRequestOptions()
        ask.isNetworkAccessAllowed = true
        ask.deliveryMode = .highQualityFormat
        ask.version = .current
        let data: Data? = await withCheckedContinuation { done in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: ask) { data, _, _, _ in
                done.resume(returning: data)
            }
        }
        guard let data else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let make = PHAssetCreationRequest.forAsset()
                make.addResource(with: .photo, data: data, options: nil)
                make.creationDate = asset.creationDate
                make.location = asset.location
                make.isFavorite = asset.isFavorite
            }
            return true
        } catch {
            return false
        }
    }

    /// Re-encodes a video as HEVC, at most 1080p and about half the size. Returns bytes saved, 0 if not worth it, nil on failure.
    static func shrink(_ shot: Shot) async -> Int64? {
        guard let asset = Gallery.assets([shot.id]).first else { return nil }
        let ask = PHVideoRequestOptions()
        ask.isNetworkAccessAllowed = true
        ask.deliveryMode = .highQualityFormat
        let source: AVAsset? = await withCheckedContinuation { done in
            PHImageManager.default().requestAVAsset(forVideo: asset, options: ask) { item, _, _ in
                done.resume(returning: item)
            }
        }
        guard let source,
              let job = AVAssetExportSession(asset: source, presetName: AVAssetExportPresetHEVC1920x1080) else { return nil }
        let out = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        job.outputURL = out
        job.outputFileType = .mp4
        job.shouldOptimizeForNetworkUse = true
        // Most iPhone videos are already HEVC, so a plain re-save gains nothing. Aim for half the size.
        job.fileLengthLimit = max(5_000_000, shot.bytes / 2)
        await job.export()
        guard job.status == .completed else { try? FileManager.default.removeItem(at: out); return nil }
        let size = ((try? FileManager.default.attributesOfItem(atPath: out.path)[.size]) as? NSNumber)?.int64Value ?? 0
        guard size > 0, Double(size) < Double(shot.bytes) * 0.85 else {
            try? FileManager.default.removeItem(at: out)
            return 0
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let make = PHAssetCreationRequest.forAsset()
                let how = PHAssetResourceCreationOptions()
                how.shouldMoveFile = true
                make.addResource(with: .video, fileURL: out, options: how)
                make.creationDate = asset.creationDate
                make.location = asset.location
                make.isFavorite = asset.isFavorite
            }
            return shot.bytes - size
        } catch {
            try? FileManager.default.removeItem(at: out)
            return nil
        }
    }

    static var shrinksLeft: Int {
        let d = UserDefaults.standard
        let f = DateFormatter(); f.dateFormat = "yyyy-MM"
        guard d.string(forKey: "shrink.month") == f.string(from: Date()) else { return 3 }
        return max(0, 3 - d.integer(forKey: "shrink.used"))
    }

    static func countShrink() {
        let d = UserDefaults.standard
        let f = DateFormatter(); f.dateFormat = "yyyy-MM"
        let month = f.string(from: Date())
        let used = d.string(forKey: "shrink.month") == month ? d.integer(forKey: "shrink.used") : 0
        d.set(month, forKey: "shrink.month")
        d.set(used + 1, forKey: "shrink.used")
    }
}

/// Finds and merges repeated contact cards.
enum Rolodex {
    struct Match: Identifiable {
        let id = UUID()
        let label: String
        let cards: [CNContact]
    }

    private static let wanted: [CNKeyDescriptor] = [
        CNContactGivenNameKey as CNKeyDescriptor, CNContactFamilyNameKey as CNKeyDescriptor,
        CNContactOrganizationNameKey as CNKeyDescriptor, CNContactPhoneNumbersKey as CNKeyDescriptor,
        CNContactEmailAddressesKey as CNKeyDescriptor,
    ]

    static func allowed() async -> Bool {
        (try? await CNContactStore().requestAccess(for: .contacts)) ?? false
    }

    static func matches() -> [Match] {
        var bins: [String: [CNContact]] = [:]
        let ask = CNContactFetchRequest(keysToFetch: wanted)
        try? CNContactStore().enumerateContacts(with: ask) { card, _ in
            let name = "\(card.givenName) \(card.familyName)".trimmingCharacters(in: .whitespaces).lowercased()
            let phone = card.phoneNumbers.first.map { $0.value.stringValue.filter(\.isNumber) } ?? ""
            let key = !name.isEmpty ? "n:" + name : (!phone.isEmpty ? "p:" + String(phone.suffix(10)) : "")
            if !key.isEmpty { bins[key, default: []].append(card) }
        }
        return bins.values.filter { $0.count > 1 }.map { cards in
            let first = cards[0]
            let name = "\(first.givenName) \(first.familyName)".trimmingCharacters(in: .whitespaces)
            let label = !name.isEmpty ? name : (first.phoneNumbers.first?.value.stringValue ?? first.organizationName)
            return Match(label: label, cards: cards)
        }
        .sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }

    /// Folds every phone and email into the first card and removes the rest.
    static func merge(_ match: Match) -> Bool {
        guard let main = match.cards.first?.mutableCopy() as? CNMutableContact else { return false }
        let save = CNSaveRequest()
        var phones = Set(main.phoneNumbers.map { $0.value.stringValue.filter(\.isNumber) })
        var mails = Set(main.emailAddresses.map { ($0.value as String).lowercased() })
        for card in match.cards.dropFirst() {
            for p in card.phoneNumbers where phones.insert(p.value.stringValue.filter(\.isNumber)).inserted {
                main.phoneNumbers.append(CNLabeledValue(label: p.label, value: p.value))
            }
            for m in card.emailAddresses where mails.insert((m.value as String).lowercased()).inserted {
                main.emailAddresses.append(CNLabeledValue(label: m.label, value: m.value))
            }
            if main.organizationName.isEmpty { main.organizationName = card.organizationName }
            if let gone = card.mutableCopy() as? CNMutableContact { save.delete(gone) }
        }
        save.update(main)
        do { try CNContactStore().execute(save); return true } catch { return false }
    }
}
