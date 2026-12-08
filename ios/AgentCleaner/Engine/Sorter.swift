import Foundation

/// A photo or clip reduced to a 64-bit picture fingerprint.
struct Imprint {
    let shot: Shot
    let code: UInt64
    let width: Int
    let height: Int
}

/// Pure grouping logic, kept free of Photos so it can be unit tested.
enum Sorter {
    static func gap(_ a: UInt64, _ b: UInt64) -> Int { (a ^ b).nonzeroBitCount }

    /// The one to keep: favorites first, then edited, then most pixels, then biggest file, then oldest.
    static func keeper(of shots: [Shot]) -> String? {
        shots.max { a, b in rank(a) < rank(b) }?.id
    }

    private static func rank(_ s: Shot) -> (Int, Int, Int, Int64, Double) {
        (s.starred ? 1 : 0, s.touchedUp ? 1 : 0, s.pixels, s.bytes, -(s.taken?.timeIntervalSince1970 ?? 0))
    }

    /// Identical picture, identical size on disk and identical dimensions.
    static func twins(_ prints: [Imprint]) -> [Cluster] {
        struct Key: Hashable { let code: UInt64; let w: Int; let h: Int; let bytes: Int64 }
        var bins: [Key: [Shot]] = [:]
        for p in prints {
            bins[Key(code: p.code, w: p.width, h: p.height, bytes: p.shot.bytes), default: []].append(p.shot)
        }
        return bins.values
            .filter { $0.count > 1 }
            .map { Cluster(shots: $0.sorted { ($0.taken ?? .distantPast) < ($1.taken ?? .distantPast) }, keeper: keeper(of: $0)) }
            .sorted { $0.bytes > $1.bytes }
    }

    /// Runs of near-identical frames taken close together in time.
    static func lookalikes(_ prints: [Imprint], skipping taken: Set<String>, window: TimeInterval = 120, tolerance: Int = 10, cap: Int = 20) -> [Cluster] {
        let line = prints
            .filter { !taken.contains($0.shot.id) }
            .sorted { ($0.shot.taken ?? .distantPast) < ($1.shot.taken ?? .distantPast) }
        var out: [Cluster] = []
        var run: [Imprint] = []
        func close() {
            if run.count > 1 {
                let shots = run.map(\.shot)
                out.append(Cluster(shots: shots, keeper: keeper(of: shots)))
            }
            run.removeAll(keepingCapacity: true)
        }
        for p in line {
            guard let last = run.last else { run.append(p); continue }
            let apart = abs((p.shot.taken ?? .distantPast).timeIntervalSince(last.shot.taken ?? .distantPast))
            if apart <= window, gap(p.code, last.code) <= tolerance, run.count < cap {
                run.append(p)
            } else {
                close()
                run.append(p)
            }
        }
        close()
        return out.sorted { $0.bytes > $1.bytes }
    }

    /// Clips with the same length and frame size whose opening frames match.
    static func clipTwins(_ prints: [Imprint], tolerance: Int = 8) -> [Cluster] {
        struct Key: Hashable { let halfSeconds: Int; let w: Int; let h: Int }
        var bins: [Key: [Imprint]] = [:]
        for p in prints {
            bins[Key(halfSeconds: Int((p.shot.seconds * 2).rounded()), w: p.width, h: p.height), default: []].append(p)
        }
        var out: [Cluster] = []
        for var pool in bins.values where pool.count > 1 {
            while let lead = pool.popLast() {
                var set = [lead]
                pool.removeAll { other in
                    if gap(other.code, lead.code) <= tolerance { set.append(other); return true }
                    return false
                }
                if set.count > 1 {
                    let shots = set.map(\.shot)
                    out.append(Cluster(shots: shots, keeper: keeper(of: shots)))
                }
            }
        }
        return out.sorted { $0.bytes > $1.bytes }
    }
}
