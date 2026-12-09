import AVFoundation
import CryptoKit
import ImageIO
import LocalAuthentication
import Photos
import UIKit

/// Private storage for photos and videos, kept inside the app behind a PIN.
enum Strongbox {
    private static let account = "vault.pin"
    private static let service = "com.adaptationapps.agentcleaner.vault"

    // MARK: PIN

    static var hasPIN: Bool { stored() != nil }

    static func setPIN(_ pin: String) {
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        let secret = salt + digest(pin, salt)
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: service, kSecAttrAccount as String: account]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = secret
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func opens(with pin: String) -> Bool {
        guard let secret = stored(), secret.count > 16 else { return false }
        let salt = secret.prefix(16)
        return digest(pin, Data(salt)) == secret.dropFirst(16)
    }

    private static func digest(_ pin: String, _ salt: Data) -> Data {
        Data(SHA256.hash(data: salt + Data(pin.utf8)))
    }

    private static func stored() -> Data? {
        let ask: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                  kSecAttrService as String: service, kSecAttrAccount as String: account,
                                  kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: CFTypeRef?
        guard SecItemCopyMatching(ask as CFDictionary, &out) == errSecSuccess else { return nil }
        return out as? Data
    }

    // MARK: Face ID

    static var faceAllowed: Bool {
        get { UserDefaults.standard.bool(forKey: "vault.face") }
        set { UserDefaults.standard.set(newValue, forKey: "vault.face") }
    }

    static var faceAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    }

    static func faceCheck() async -> Bool {
        (try? await LAContext().evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                               localizedReason: "Open your private vault")) ?? false
    }

    // MARK: Files

    static var room: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var folder = base.appendingPathComponent("Vault", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                     attributes: [.protectionKey: FileProtectionType.complete])
            var skip = URLResourceValues()
            skip.isExcludedFromBackup = true
            try? folder.setResourceValues(skip)
        }
        return folder
    }

    /// Items in the order they were added, so nothing already on screen moves when more arrive.
    static func contents() -> [URL] {
        let found = (try? FileManager.default.contentsOfDirectory(at: room, includingPropertiesForKeys: nil)) ?? []
        return found.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// File names start with the time they were added, which is what keeps the order steady.
    private static func freshSpot(_ ext: String) -> URL {
        let stamp = String(format: "%015.0f", Date().timeIntervalSince1970 * 1000)
        return room.appendingPathComponent(stamp + "-" + UUID().uuidString.prefix(8)).appendingPathExtension(ext)
    }

    static func put(_ data: Data, kind ext: String) -> Bool {
        let spot = freshSpot(ext)
        do { try data.write(to: spot, options: [.atomic, .completeFileProtection]); return true } catch { return false }
    }

    /// Moves a file that is already on disk into the vault without loading it into memory.
    static func adopt(_ file: URL) -> Bool {
        let spot = freshSpot(file.pathExtension.isEmpty ? "mov" : file.pathExtension)
        do {
            try FileManager.default.moveItem(at: file, to: spot)
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: spot.path)
            return true
        } catch {
            return false
        }
    }

    static func discard(_ file: URL) { try? FileManager.default.removeItem(at: file) }

    static func isClip(_ file: URL) -> Bool {
        ["mov", "mp4", "m4v"].contains(file.pathExtension.lowercased())
    }

    static func preview(of file: URL, side: CGFloat = 360) -> UIImage? {
        if isClip(file) {
            let maker = AVAssetImageGenerator(asset: AVURLAsset(url: file))
            maker.appliesPreferredTrackTransform = true
            maker.maximumSize = CGSize(width: side, height: side)
            guard let frame = try? maker.copyCGImage(at: .zero, actualTime: nil) else { return nil }
            return UIImage(cgImage: frame)
        }
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        let how: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceThumbnailMaxPixelSize: side]
        guard let small = CGImageSourceCreateThumbnailAtIndex(source, 0, how as CFDictionary) else { return nil }
        return UIImage(cgImage: small)
    }

    /// Copies a vault item back into the photo library.
    static func giveBack(_ file: URL) async -> Bool {
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let make = PHAssetCreationRequest.forAsset()
                make.addResource(with: isClip(file) ? .video : .photo, fileURL: file, options: nil)
            }
            return true
        } catch {
            return false
        }
    }
}
