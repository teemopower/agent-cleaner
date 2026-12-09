import Photos
import SwiftUI

/// Runs the library sweep and holds what it found and what is marked to go.
@MainActor
final class Scout: ObservableObject {
    enum Stage: Equatable { case idle, needsAccess, sweeping(Double), ready }

    @Published var stage: Stage = .idle
    @Published var found: [Shelf: [Cluster]] = [:]
    @Published var marked: [Shelf: Set<String>] = [:]
    @Published var rules = HouseRules.load() { didSet { rules.save(); remark() } }
    @Published var libraryCount = 0

    /// True while a fresh sweep runs behind results from the last visit.
    @Published var refreshing = false
    @Published var progress = 0.0

    /// Still working, so an empty shelf may only be empty for now.
    var busy: Bool {
        if case .sweeping = stage { return true }
        return stage == .idle || refreshing
    }

    func begin() async {
        var status = Gallery.access
        if status == .notDetermined { status = await Gallery.askAccess() }
        guard status == .authorized || status == .limited else { stage = .needsAccess; return }
        if let saved = Ledger.load() {
            found = saved.shelves
            libraryCount = saved.count
            remark()
            stage = .ready
            refreshing = true
        }
        await sweep()
    }

    func sweep() async {
        progress = 0
        if stage == .ready { refreshing = true } else { stage = .sweeping(0) }
        let result = await Task.detached(priority: .userInitiated) { [weak self] in
            Scout.walk { fraction in
                Task { @MainActor in
                    guard let self else { return }
                    self.progress = fraction
                    if case .sweeping = self.stage { self.stage = .sweeping(fraction) }
                }
            }
        }.value
        found = result.shelves
        libraryCount = result.count
        remark()
        stage = .ready
        refreshing = false
        Ledger.save(result)
    }

    /// Re-applies the house rules to decide what is pre-marked.
    func remark() {
        var next: [Shelf: Set<String>] = [:]
        for shelf in Shelf.allCases where shelf.comesInSets {
            var ids = Set<String>()
            for set in found[shelf] ?? [] {
                for shot in set.shots where shot.id != set.keeper && !rules.protects(shot) { ids.insert(shot.id) }
            }
            next[shelf] = ids
        }
        marked = next
    }

    func shots(on shelf: Shelf) -> [Shot] { (found[shelf] ?? []).flatMap(\.shots) }

    func count(on shelf: Shelf) -> Int { shots(on: shelf).count }

    func weight(of shelf: Shelf) -> Int64 { shots(on: shelf).reduce(0) { $0 + $1.bytes } }

    func markedWeight(on shelf: Shelf) -> Int64 {
        let ids = marked[shelf] ?? []
        return shots(on: shelf).filter { ids.contains($0.id) }.reduce(0) { $0 + $1.bytes }
    }

    var reclaimable: Int64 { Shelf.allCases.reduce(0) { $0 + markedWeight(on: $1) } }

    func toggle(_ id: String, on shelf: Shelf) {
        var ids = marked[shelf] ?? []
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
        marked[shelf] = ids
    }

    func setAll(_ on: Bool, shelf: Shelf) {
        if !on { marked[shelf] = []; return }
        if shelf.comesInSets {
            var ids = Set<String>()
            for set in found[shelf] ?? [] { for s in set.shots where s.id != set.keeper { ids.insert(s.id) } }
            marked[shelf] = ids
        } else {
            marked[shelf] = Set(shots(on: shelf).map(\.id))
        }
    }

    /// Bins everything marked on a shelf. Returns bytes freed, or nil if the user cancelled.
    func clear(_ shelf: Shelf, only limit: Int64? = nil) async -> Int64? {
        let ids = marked[shelf] ?? []
        var going = shots(on: shelf).filter { ids.contains($0.id) }
        if let limit {
            var room = limit
            going = going.filter { shot in
                if shot.bytes <= room { room -= shot.bytes; return true }
                return false
            }
        }
        guard !going.isEmpty else { return 0 }
        guard await Gallery.bin(going.map(\.id)) else { return nil }
        forget(Set(going.map(\.id)))
        let freed = going.reduce(0) { $0 + $1.bytes }
        Allowance.recordFreed(freed)
        return freed
    }

    /// Drops removed items from every shelf.
    func forget(_ gone: Set<String>) {
        for shelf in Shelf.allCases {
            let kept = (found[shelf] ?? []).compactMap { set -> Cluster? in
                var copy = set
                copy.shots.removeAll { gone.contains($0.id) }
                if copy.shots.isEmpty { return nil }
                if shelf.comesInSets && copy.shots.count < 2 { return nil }
                return copy
            }
            found[shelf] = kept
            marked[shelf] = (marked[shelf] ?? []).subtracting(gone)
        }
        if !refreshing { Ledger.save(Haul(shelves: found, count: max(0, libraryCount - gone.count))) }
    }

    // MARK: - The walk (background)

    struct Haul { var shelves: [Shelf: [Cluster]]; var count: Int }

    nonisolated static func walk(progress: @escaping (Double) -> Void) -> Haul {
        let order = PHFetchOptions()
        order.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let stills = PHAsset.fetchAssets(with: .image, options: order)
        let clips = PHAsset.fetchAssets(with: .video, options: order)
        let all = max(1, stills.count + clips.count)
        var seen = 0

        var stillPrints: [Imprint] = []
        var grabs: [Shot] = [], soft: [Shot] = [], live: [Shot] = []

        for i in 0..<stills.count {
            autoreleasepool {
                let asset = stills.object(at: i)
                let shot = Gallery.shot(asset)
                let isGrab = asset.mediaSubtypes.contains(.photoScreenshot)
                if isGrab { grabs.append(shot) }
                if asset.mediaSubtypes.contains(.photoLive) { live.append(shot) }
                if let speck = Gallery.speck(asset) {
                    if let code = Pixels.code(for: speck) {
                        stillPrints.append(Imprint(shot: shot, code: code, width: asset.pixelWidth, height: asset.pixelHeight))
                    }
                    if !isGrab, let crisp = Pixels.crispness(of: speck), crisp < 14 { soft.append(shot) }
                }
            }
            seen += 1
            if seen % 40 == 0 { progress(Double(seen) / Double(all)) }
        }

        var clipPrints: [Imprint] = []
        var heavy: [Shot] = [], recordings: [Shot] = []

        for i in 0..<clips.count {
            autoreleasepool {
                let asset = clips.object(at: i)
                let shot = Gallery.shot(asset)
                if Gallery.fileName(of: asset).hasPrefix("RPReplay") {
                    recordings.append(shot)
                } else if shot.bytes > 100_000_000 {
                    heavy.append(shot)
                }
                if let speck = Gallery.speck(asset), let code = Pixels.code(for: speck) {
                    clipPrints.append(Imprint(shot: shot, code: code, width: asset.pixelWidth, height: asset.pixelHeight))
                }
            }
            seen += 1
            if seen % 40 == 0 { progress(Double(seen) / Double(all)) }
        }

        // Bursts: every frame of each burst, with the system's pick kept.
        var burstBins: [String: [Shot]] = [:]
        var burstPick: [String: String] = [:]
        let burstAsk = PHFetchOptions()
        burstAsk.includeAllBurstAssets = true
        burstAsk.predicate = NSPredicate(format: "burstIdentifier != nil")
        PHAsset.fetchAssets(with: .image, options: burstAsk).enumerateObjects { asset, _, _ in
            guard let tag = asset.burstIdentifier else { return }
            burstBins[tag, default: []].append(Gallery.shot(asset))
            if asset.representsBurst { burstPick[tag] = asset.localIdentifier }
        }
        let bursts = burstBins.compactMap { tag, shots -> Cluster? in
            shots.count > 1 ? Cluster(shots: shots, keeper: burstPick[tag] ?? Sorter.keeper(of: shots)) : nil
        }.sorted { $0.bytes > $1.bytes }

        let twins = Sorter.twins(stillPrints)
        let twinIDs = Set(twins.flatMap { $0.shots.map(\.id) })
        let grabIDs = Set(grabs.map(\.id))
        let looks = Sorter.lookalikes(stillPrints, skipping: twinIDs.union(grabIDs))

        func loose(_ shots: [Shot]) -> [Cluster] {
            shots.isEmpty ? [] : [Cluster(shots: shots.sorted { $0.bytes > $1.bytes }, keeper: nil)]
        }

        var shelves: [Shelf: [Cluster]] = [:]
        shelves[.twins] = twins
        shelves[.lookalikes] = looks
        shelves[.bursts] = bursts
        shelves[.clipTwins] = Sorter.clipTwins(clipPrints)
        shelves[.screenGrabs] = loose(grabs)
        shelves[.fuzzy] = loose(soft)
        shelves[.heavyClips] = loose(heavy)
        shelves[.screenRecordings] = loose(recordings)
        shelves[.livePhotos] = loose(live)
        progress(1)
        return Haul(shelves: shelves, count: stills.count + clips.count)
    }
}

extension Scout {
    /// Bins every marked item on the set-based shelves with a single system confirmation.
    func runPlan() async -> Int64? {
        var going: [Shot] = []
        for shelf in Shelf.allCases where shelf.comesInSets {
            let ids = marked[shelf] ?? []
            going += shots(on: shelf).filter { ids.contains($0.id) }
        }
        guard !going.isEmpty else { return 0 }
        guard await Gallery.bin(going.map(\.id)) else { return nil }
        forget(Set(going.map(\.id)))
        let freed = going.reduce(0) { $0 + $1.bytes }
        Allowance.recordFreed(freed)
        return freed
    }
}

/// Remembers the last sweep on disk so shelves are filled the moment the app opens.
enum Ledger {
    private struct Page: Codable { var count: Int; var shelves: [String: [Cluster]] }

    private static var spot: URL {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return folder.appendingPathComponent("last-sweep.json")
    }

    static func save(_ haul: Scout.Haul) {
        var named: [String: [Cluster]] = [:]
        for (shelf, sets) in haul.shelves { named[shelf.rawValue] = sets }
        let page = Page(count: haul.count, shelves: named)
        DispatchQueue.global(qos: .utility).async {
            if let data = try? JSONEncoder().encode(page) { try? data.write(to: spot, options: .atomic) }
        }
    }

    static func load() -> Scout.Haul? {
        guard let data = try? Data(contentsOf: spot),
              let page = try? JSONDecoder().decode(Page.self, from: data) else { return nil }
        var shelves: [Shelf: [Cluster]] = [:]
        for (name, sets) in page.shelves { if let shelf = Shelf(rawValue: name) { shelves[shelf] = sets } }
        return Scout.Haul(shelves: shelves, count: page.count)
    }
}
