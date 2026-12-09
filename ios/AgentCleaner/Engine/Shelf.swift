import Foundation

/// A kind of clutter the agent knows how to find.
enum Shelf: String, CaseIterable, Identifiable, Codable {
    case twins, lookalikes, bursts, clipTwins, screenGrabs, fuzzy, heavyClips, screenRecordings, livePhotos

    var id: String { rawValue }

    var title: String {
        switch self {
        case .twins: return "Exact duplicates"
        case .lookalikes: return "Lookalike photos"
        case .bursts: return "Burst shots"
        case .clipTwins: return "Lookalike videos"
        case .screenGrabs: return "Screenshots"
        case .fuzzy: return "Blurry photos"
        case .heavyClips: return "Heavy videos"
        case .screenRecordings: return "Screen recordings"
        case .livePhotos: return "Live Photos"
        }
    }

    var symbol: String {
        switch self {
        case .twins: return "square.on.square"
        case .lookalikes: return "person.2.crop.square.stack"
        case .bursts: return "square.stack.3d.down.right"
        case .clipTwins: return "film.stack"
        case .screenGrabs: return "iphone.gen3"
        case .fuzzy: return "camera.filters"
        case .heavyClips: return "scalemass"
        case .screenRecordings: return "record.circle"
        case .livePhotos: return "livephoto"
        }
    }

    /// Grouped shelves come in sets where one item is kept.
    var comesInSets: Bool {
        switch self {
        case .twins, .lookalikes, .bursts, .clipTwins: return true
        default: return false
        }
    }

    /// Deleting from these never uses the free monthly allowance.
    var alwaysFree: Bool { self == .twins || self == .screenGrabs }

    var agentReason: String {
        switch self {
        case .twins: return "These are byte-for-byte copies. I keep one of each and bin the rest."
        case .lookalikes: return "Shots taken seconds apart. I keep the sharpest, favorite or edited one."
        case .bursts: return "Holding the shutter saves a whole burst. I keep the frame iOS picked as the best."
        case .clipTwins: return "Same clip saved more than once. I keep the best copy."
        case .screenGrabs: return "Screenshots pile up fast. Have a quick look and bin the stale ones."
        case .fuzzy: return "These came out soft or shaky. Check them before they go."
        case .heavyClips: return "Each of these is over 100 MB. Deleting here removes the video. To keep it at a smaller size, shrink it."
        case .screenRecordings: return "Screen recordings are big and rarely needed twice. Deleting here removes them, or shrink the ones you want to keep."
        case .livePhotos: return "Turning a Live Photo into a still keeps the picture and drops the hidden video."
        }
    }
}

struct Shot: Identifiable, Hashable, Codable {
    let id: String
    let bytes: Int64
    let taken: Date?
    let starred: Bool
    let touchedUp: Bool
    let pixels: Int
    let seconds: Double
    let isClip: Bool
}

struct Cluster: Identifiable, Codable {
    var id = UUID()
    var shots: [Shot]
    var keeper: String?

    private enum CodingKeys: String, CodingKey { case shots, keeper }

    var bytes: Int64 { shots.reduce(0) { $0 + $1.bytes } }
}

extension Int64 {
    var asSize: String {
        ByteCountFormatter.string(fromByteCount: self, countStyle: .file)
    }
}
