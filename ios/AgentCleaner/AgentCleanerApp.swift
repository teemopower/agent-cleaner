import SwiftUI

@main
struct AgentCleanerApp: App {
    @StateObject private var scout = Scout()
    @StateObject private var till = Till()
    @AppStorage("welcomed") private var welcomed = false
    @State private var showGlow = false

    var body: some Scene {
        WindowGroup {
            Group {
                if welcomed { Floor() } else { Welcome { welcomed = true } }
            }
            .environmentObject(scout)
            .environmentObject(till)
            .tint(Look.pine)
            .preferredColorScheme(.light)
            .onOpenURL { link in if link.host == "charge" { showGlow = true } }
            .fullScreenCover(isPresented: $showGlow) { GlowCurtain() }
        }
    }
}

struct Floor: View {
    @EnvironmentObject private var scout: Scout

    var body: some View {
        TabView {
            Briefing().tabItem { Label("Agent", systemImage: "sparkle.magnifyingglass") }
            Shelves().tabItem { Label("Shelves", systemImage: "square.grid.2x2") }
            SwipeDeck().tabItem { Label("Swipe", systemImage: "hand.draw") }
            Toolbox().tabItem { Label("Tools", systemImage: "wrench.and.screwdriver") }
        }
        .task { if scout.stage == .idle { await scout.begin() } }
    }
}
