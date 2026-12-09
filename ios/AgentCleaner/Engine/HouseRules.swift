import Foundation

/// What the agent must never pick on its own.
struct HouseRules: Codable, Equatable {
    var spareStarred = true
    var spareTouchedUp = true
    var spareRecentDays = 7

    func protects(_ shot: Shot, now: Date = Date()) -> Bool {
        if spareStarred && shot.starred { return true }
        if spareTouchedUp && shot.touchedUp { return true }
        if spareRecentDays > 0, let taken = shot.taken,
           now.timeIntervalSince(taken) < Double(spareRecentDays) * 86_400 { return true }
        return false
    }

    private static let slot = "house.rules"

    static func load() -> HouseRules {
        guard let data = UserDefaults.standard.data(forKey: slot),
              let rules = try? JSONDecoder().decode(HouseRules.self, from: data) else { return HouseRules() }
        return rules
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.slot) }
    }
}

/// Free monthly deleting allowance for shelves that are not always free.
struct Allowance {
    static let monthly: Int64 = 1_000_000_000

    private static var stamp: String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM"; return f.string(from: Date())
    }

    static var used: Int64 {
        let d = UserDefaults.standard
        guard d.string(forKey: "allowance.month") == stamp else { return 0 }
        return Int64(d.integer(forKey: "allowance.used"))
    }

    static var left: Int64 { max(0, monthly + bonus - used) }

    static var bonus: Int64 {
        let d = UserDefaults.standard
        guard d.string(forKey: "allowance.month") == stamp else { return 0 }
        return Int64(d.integer(forKey: "allowance.bonus"))
    }

    static func spend(_ bytes: Int64) {
        let d = UserDefaults.standard
        let now = used + bytes, extra = bonus
        d.set(stamp, forKey: "allowance.month")
        d.set(Int(now), forKey: "allowance.used")
        d.set(Int(extra), forKey: "allowance.bonus")
    }

    static func recordFreed(_ bytes: Int64) {
        let d = UserDefaults.standard
        d.set(d.integer(forKey: "lifetime.freed") + Int(bytes), forKey: "lifetime.freed")
        Task { @MainActor in Applause.shared.cleaned(bytes) }
    }

    static var lifetimeFreed: Int64 { Int64(UserDefaults.standard.integer(forKey: "lifetime.freed")) }
}
