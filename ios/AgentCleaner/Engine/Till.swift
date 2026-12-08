import StoreKit

/// One lifetime unlock. No subscriptions anywhere in this app.
@MainActor
final class Till: ObservableObject {
    static let unlockID = "com.adaptationapps.agentcleaner.pro"

    @Published var unlocked = false
    @Published var offer: Product?
    @Published var busy = false
    @Published var note: String?

    private var watcher: Task<Void, Never>?

    init() {
        watcher = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let sale) = update {
                    await sale.finish()
                    await self?.refresh()
                }
            }
        }
        Task { await load() }
    }

    deinit { watcher?.cancel() }

    func load() async {
        offer = try? await Product.products(for: [Self.unlockID]).first
        await refresh()
    }

    func refresh() async {
        var owns = false
        for await entry in Transaction.currentEntitlements {
            if case .verified(let sale) = entry, sale.productID == Self.unlockID, sale.revocationDate == nil { owns = true }
        }
        unlocked = owns
    }

    func buy() async {
        guard let offer else { note = "The store is not reachable right now. Please try again."; return }
        busy = true
        defer { busy = false }
        do {
            switch try await offer.purchase() {
            case .success(let check):
                if case .verified(let sale) = check { await sale.finish(); await refresh() }
            case .pending:
                note = "Your purchase is waiting for approval."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            note = "The purchase did not go through. You were not charged."
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        note = unlocked ? "Pro is restored." : "No earlier purchase was found for this Apple Account."
    }
}
