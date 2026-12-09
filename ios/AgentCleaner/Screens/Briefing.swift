import SwiftUI

/// The agent's home: real storage numbers and a plan you can approve.
struct Briefing: View {
    @EnvironmentObject private var scout: Scout
    @EnvironmentObject private var till: Till
    @State private var showCounter = false
    @State private var showSettings = false
    @State private var lastFreed: Int64?

    private var steps: [Shelf] {
        Shelf.allCases.filter { scout.count(on: $0) > 0 }
            .sorted { stepWeight($0) > stepWeight($1) }
    }

    private func stepWeight(_ shelf: Shelf) -> Int64 {
        shelf.comesInSets ? scout.markedWeight(on: shelf) : scout.weight(of: shelf)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    switch scout.stage {
                    case .idle, .sweeping:
                        sweeping
                    case .needsAccess:
                        needsAccess
                    case .ready:
                        WorkingStrip()
                        diskCard
                        planCard
                        ForEach(steps) { shelf in
                            NavigationLink { ShelfDesk(shelf: shelf) } label: { StepRow(shelf: shelf, weight: stepWeight(shelf)) }
                                .buttonStyle(.plain)
                        }
                        if steps.isEmpty { allClear }
                    }
                }
                .padding(18)
            }
            .background(Look.paper.ignoresSafeArea())
            .navigationTitle("Agent Cleaner")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { ScanAgainButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                }
            }
            .refreshable { await scout.sweep() }
            .sheet(isPresented: $showCounter) { Counter() }
            .sheet(isPresented: $showSettings) { Preferences() }
        }
    }

    private var sweeping: some View {
        VStack(spacing: 18) {
            AgentFace(size: 72)
            Text("Looking through your library").font(.system(.title3, design: .rounded).weight(.bold))
            if case .sweeping(let fraction) = scout.stage {
                ProgressView(value: fraction).tint(Look.pine)
                Text("\(Int(fraction * 100))%").font(.footnote.monospacedDigit()).foregroundStyle(Look.mist)
            }
            Text("Everything is checked on this iPhone. Nothing is uploaded.")
                .font(.footnote).foregroundStyle(Look.mist).multilineTextAlignment(.center)
        }
        .slab()
        .padding(.top, 60)
    }

    private var needsAccess: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Photo access is off").font(.system(.title3, design: .rounded).weight(.bold))
            Text("The agent needs to see your photos and videos to find duplicates and large files. You can turn this on in Settings.")
                .font(.subheadline).foregroundStyle(Look.mist)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .buttonStyle(BigButton())
        }
        .slab()
    }

    private var diskCard: some View {
        let total = Disk.total, free = Disk.free
        let usedShare = total > 0 ? Double(total - free) / Double(total) : 0
        return VStack(alignment: .leading, spacing: 10) {
            Text("This iPhone").font(.footnote.weight(.semibold)).foregroundStyle(Look.mist)
            Text("\(free.asSize) free of \(total.asSize)")
                .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Look.ink)
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(Look.ink.opacity(0.08))
                    Capsule().fill(Look.pine).frame(width: box.size.width * usedShare)
                }
            }
            .frame(height: 10)
            Text("\(scout.libraryCount) photos and videos checked. These are the same numbers Settings shows.")
                .font(.caption).foregroundStyle(Look.mist)
        }
        .slab()
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                AgentFace(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("My plan").font(.footnote.weight(.semibold)).foregroundStyle(Look.mist)
                    Text(scout.reclaimable > 0 ? "Free \(scout.reclaimable.asSize) safely" : "Nothing risky to remove")
                        .font(.system(.title2, design: .rounded).weight(.heavy)).foregroundStyle(Look.ink)
                }
            }
            Text("I only pre-pick spare copies. Favorites, edited shots and anything from the last \(scout.rules.spareRecentDays) days stay untouched.")
                .font(.subheadline).foregroundStyle(Look.mist)
            if let lastFreed {
                Label("Done. \(lastFreed.asSize) moved to Recently Deleted.", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Look.pine)
            }
            if scout.reclaimable > 0 {
                Button(till.unlocked ? "Approve and run the plan" : "Run the whole plan with Pro") {
                    if till.unlocked {
                        Task { if let freed = await scout.runPlan(), freed > 0 { lastFreed = freed } }
                    } else {
                        showCounter = true
                    }
                }
                .buttonStyle(BigButton(tint: Look.spark))
                if !till.unlocked {
                    Text("Or open any step below and clear it yourself for free.")
                        .font(.footnote).foregroundStyle(Look.mist)
                }
            }
        }
        .slab()
    }

    private var allClear: some View {
        VStack(spacing: 10) {
            Image(systemName: "leaf.fill").font(.largeTitle).foregroundStyle(Look.pine)
            Text("Your library is tidy").font(.system(.headline, design: .rounded))
            Text("Pull down to scan again any time.").font(.footnote).foregroundStyle(Look.mist)
        }
        .frame(maxWidth: .infinity)
        .slab()
    }
}

struct StepRow: View {
    @EnvironmentObject private var scout: Scout
    let shelf: Shelf
    let weight: Int64

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: shelf.symbol)
                .font(.title3).foregroundStyle(Look.pine)
                .frame(width: 46, height: 46)
                .background(Look.pine.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(shelf.title).font(.system(.headline, design: .rounded)).foregroundStyle(Look.ink)
                Text("\(scout.count(on: shelf)) items · \(shelf.agentReason)")
                    .font(.caption).foregroundStyle(Look.mist).lineLimit(2)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 2) {
                Text(weight.asSize).font(.subheadline.weight(.bold)).foregroundStyle(Look.ink)
                Text(shelf.comesInSets ? "spare" : "to review").font(.caption2).foregroundStyle(Look.mist)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Look.mist)
        }
        .slab()
    }
}
