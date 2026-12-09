import Photos
import UIKit

/// Thin wrapper over the photo library.
enum Gallery {
    static func askAccess() async -> PHAuthorizationStatus {
        await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    static var access: PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    static func bytes(of asset: PHAsset) -> Int64 {
        var total: Int64 = 0
        for part in PHAssetResource.assetResources(for: asset) {
            if let n = part.value(forKey: "fileSize") as? NSNumber { total += n.int64Value }
        }
        return total
    }

    static func fileName(of asset: PHAsset) -> String {
        PHAssetResource.assetResources(for: asset).first?.originalFilename ?? ""
    }

    static func shot(_ asset: PHAsset) -> Shot {
        Shot(id: asset.localIdentifier,
             bytes: bytes(of: asset),
             taken: asset.creationDate,
             starred: asset.isFavorite,
             touchedUp: asset.hasAdjustments,
             pixels: asset.pixelWidth * asset.pixelHeight,
             seconds: asset.duration,
             isClip: asset.mediaType == .video)
    }

    /// Number of photos plus videos, a cheap way to notice that the library changed.
    static func libraryCount() -> Int {
        PHAsset.fetchAssets(with: .image, options: nil).count + PHAsset.fetchAssets(with: .video, options: nil).count
    }

    /// A larger look at one photo, used only to judge sharpness.
    static func closeUp(_ asset: PHAsset) -> CGImage? {
        let ask = PHImageRequestOptions()
        ask.isSynchronous = true
        ask.deliveryMode = .highQualityFormat
        ask.resizeMode = .fast
        ask.isNetworkAccessAllowed = false
        var found: CGImage?
        PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: 512, height: 512),
                                              contentMode: .aspectFill, options: ask) { image, _ in
            found = image?.cgImage
        }
        return found
    }

    /// Small, fast, blocking thumbnail for fingerprinting. Call off the main thread.
    static func speck(_ asset: PHAsset) -> CGImage? {
        // The quick thumbnail is tried first; some items only answer the fuller request.
        for mode in [PHImageRequestOptionsDeliveryMode.fastFormat, .highQualityFormat] {
            let ask = PHImageRequestOptions()
            ask.isSynchronous = true
            ask.deliveryMode = mode
            ask.resizeMode = .fast
            ask.isNetworkAccessAllowed = false
            var found: CGImage?
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: 64, height: 64),
                                                  contentMode: .aspectFill, options: ask) { image, _ in
                found = image?.cgImage
            }
            if let found { return found }
        }
        return nil
    }

    static func assets(_ ids: [String]) -> [PHAsset] {
        var list: [PHAsset] = []
        PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil).enumerateObjects { asset, _, _ in list.append(asset) }
        return list
    }

    static func picture(_ id: String, side: CGFloat) async -> UIImage? {
        guard let asset = assets([id]).first else { return nil }
        let ask = PHImageRequestOptions()
        ask.deliveryMode = .highQualityFormat
        ask.resizeMode = .fast
        ask.isNetworkAccessAllowed = true
        return await withCheckedContinuation { done in
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: side, height: side),
                                                  contentMode: .aspectFill, options: ask) { image, _ in
                done.resume(returning: image)
            }
        }
    }

    /// Sends items to Recently Deleted. iOS shows its own confirmation first.
    static func bin(_ ids: [String]) async -> Bool {
        let targets = assets(ids)
        guard !targets.isEmpty else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(targets as NSArray)
            }
            return true
        } catch {
            return false
        }
    }
}

/// Real numbers for the phone's disk, straight from the system.
enum Disk {
    static var total: Int64 {
        let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeTotalCapacityKey])
        return Int64(v?.volumeTotalCapacity ?? 0)
    }

    static var free: Int64 {
        let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return v?.volumeAvailableCapacityForImportantUsage ?? 0
    }
}
