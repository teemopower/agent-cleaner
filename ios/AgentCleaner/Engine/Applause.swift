import Foundation

/// Decides when to show Apple's rating prompt: after real space has been freed, never more than
/// once per app version, and never within a few days of the last time. Apple also caps it itself.
@MainActor
final class Applause: ObservableObject {
    static let shared = Applause()
    @Published var due = false

    private let d = UserDefaults.standard
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }

    /// Called after each finished cleanup.
    func cleaned(_ bytes: Int64) {
        guard bytes > 0 else { return }
        let runs = d.integer(forKey: "applause.runs") + 1
        d.set(runs, forKey: "applause.runs")
        guard d.string(forKey: "applause.version") != version else { return }
        let last = d.double(forKey: "applause.last")
        let quiet = last == 0 || Date().timeIntervalSince1970 - last > 4 * 86_400
        let earned = Allowance.lifetimeFreed >= 150_000_000 || runs >= 2
        guard quiet, earned else { return }
        d.set(version, forKey: "applause.version")
        d.set(Date().timeIntervalSince1970, forKey: "applause.last")
        due = true
    }
}
