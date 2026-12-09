import StoreKit
import SwiftUI

@main
struct AgentCleanerApp: App {
    @StateObject private var scout = Scout()
    @StateObject private var till = Till()
    @AppStorage("welcomed") private var welcomed = false

    var body: some Scene {
        WindowGroup {
            Group {
                if Stage.scene == "review" { ReviewOnly() } else if welcomed || Stage.scene != nil { Floor() } else { Welcome { welcomed = true } }
            }
            .environmentObject(scout)
            .environmentObject(till)
            .tint(Look.pine)
            .preferredColorScheme(.light)
        }
    }
}

struct Floor: View {
    @EnvironmentObject private var scout: Scout
    @Environment(\.scenePhase) private var phase
    @Environment(\.requestReview) private var requestReview
    @ObservedObject private var applause = Applause.shared
    @State private var tab = Stage.scene ?? "agent"

    var body: some View {
        TabView(selection: $tab) {
            Briefing().tabItem { Label("Agent", systemImage: "sparkle.magnifyingglass") }.tag("agent")
            Shelves().tabItem { Label("Shelves", systemImage: "square.grid.2x2") }.tag("shelves")
            SwipeDeck().tabItem { Label("Swipe", systemImage: "hand.draw") }.tag("swipe")
            Toolbox().tabItem { Label("Tools", systemImage: "wrench.and.screwdriver") }.tag("tools")
        }
        .task {
            #if DEBUG
            // Test switch for the rating-prompt check: pretend a 200 MB cleanup just finished.
            if ProcessInfo.processInfo.arguments.contains("-fakeCleanup") {
                try? await Task.sleep(for: .seconds(3))
                Allowance.recordFreed(200_000_000)
            }
            #endif
            if scout.stage == .idle { await scout.begin() }
        }
        .onChange(of: phase) { _, now in
            if now == .active { Task { await scout.sweepIfStale() } }
        }
        .onChange(of: applause.due) { _, ask in
            guard ask else { return }
            applause.due = false
            // Let the "Freed …" message land first, then ask.
            Task { try? await Task.sleep(for: .seconds(1.5)); requestReview() }
        }
    }
}

/// Lets a development build open straight to one screen. Always nil in the App Store build.
enum Stage {
    static var scene: String? {
        #if DEBUG
        let words = ProcessInfo.processInfo.arguments
        if let at = words.firstIndex(of: "-scene"), at + 1 < words.count { return words[at + 1] }
        #endif
        return nil
    }
}

struct ReviewOnly: View {
    @EnvironmentObject private var scout: Scout
    var body: some View {
        NavigationStack { ShelfDesk(shelf: .lookalikes) }
            .task { if scout.stage == .idle { await scout.begin() } }
    }
}
