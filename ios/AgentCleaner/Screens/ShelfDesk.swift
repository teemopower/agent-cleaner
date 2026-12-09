import SwiftUI

/// Review one shelf: see every item, change what is marked, then bin it.
struct ShelfDesk: View {
    @EnvironmentObject private var scout: Scout
    @EnvironmentObject private var till: Till
    let shelf: Shelf
    @State private var showCounter = false
    @State private var working = false
    @State private var receipt: String?

    private var sets: [Cluster] { scout.found[shelf] ?? [] }
    private var picked: Set<String> { scout.marked[shelf] ?? [] }
    private var pickedWeight: Int64 { scout.markedWeight(on: shelf) }
    private var fitsFree: Bool { till.unlocked || shelf.alwaysFree || pickedWeight <= Allowance.left }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 12) {
                    AgentFace(size: 36)
                    Text(shelf.agentReason).font(.subheadline).foregroundStyle(Look.mist)
                }
                if let receipt {
                    Label(receipt, systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Look.pine)
                }
                WorkingStrip()
                if (shelf == .heavyClips || shelf == .screenRecordings) && !sets.isEmpty {
                    NavigationLink { ShrinkBench() } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.down.right.and.arrow.up.left").font(.headline).foregroundStyle(Look.pine)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Shrink instead of deleting").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Look.ink)
                                Text("Keep the video, at 1080p in a smaller file").font(.caption).foregroundStyle(Look.mist)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Look.mist)
                        }
                        .slab()
                    }
                    .buttonStyle(.plain)
                }
                if sets.isEmpty && scout.busy {
                    VStack(spacing: 10) {
                        AgentFace(size: 54)
                        Text("Still looking").font(.system(.headline, design: .rounded))
                        Text("Items will show up here as soon as the scan finishes.")
                            .font(.footnote).foregroundStyle(Look.mist).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(.top, 50)
                } else if sets.isEmpty {
                    Text("Nothing left here.").font(.headline).frame(maxWidth: .infinity).padding(.top, 60)
                } else if shelf.comesInSets {
                    ForEach(sets) { set in SetStrip(shelf: shelf, set: set) }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                        ForEach(sets.flatMap(\.shots)) { shot in
                            Tile(shot: shot, isKeeper: false, isPicked: picked.contains(shot.id)) {
                                scout.toggle(shot.id, on: shelf)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .padding(.bottom, 90)
        }
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle(shelf.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(picked.isEmpty ? "Mark all" : "Clear marks") { scout.setAll(picked.isEmpty, shelf: shelf) }
            }
        }
        .safeAreaInset(edge: .bottom) { bar }
        .sheet(isPresented: $showCounter) {
            Counter(freeOffer: Allowance.left > 0 ? "Bin what fits my free \(Allowance.left.asSize)" : nil) {
                Task { await go(limit: Allowance.left) }
            }
        }
    }

    private var bar: some View {
        VStack(spacing: 6) {
            Button {
                if fitsFree { Task { await go(limit: nil) } } else { showCounter = true }
            } label: {
                if working { ProgressView().tint(.white) } else {
                    Text(picked.isEmpty ? "Tap items to mark them" : "Bin \(picked.count) · \(pickedWeight.asSize)")
                }
            }
            .buttonStyle(BigButton(tint: picked.isEmpty ? Look.mist : Look.spark))
            .disabled(picked.isEmpty || working)
            if !till.unlocked {
                Text(shelf.alwaysFree ? "Always free on this shelf" : "Free this month: \(Allowance.left.asSize) left")
                    .font(.caption2).foregroundStyle(Look.mist)
            }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6)
        .background(.ultraThinMaterial)
    }

    private func go(limit: Int64?) async {
        working = true
        defer { working = false }
        guard let freed = await scout.clear(shelf, only: limit), freed > 0 else { return }
        if !till.unlocked && !shelf.alwaysFree { Allowance.spend(freed) }
        receipt = "\(freed.asSize) moved to Recently Deleted."
    }
}

struct SetStrip: View {
    @EnvironmentObject private var scout: Scout
    let shelf: Shelf
    let set: Cluster

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(set.shots.count) alike · \(set.bytes.asSize)")
                .font(.footnote.weight(.semibold)).foregroundStyle(Look.mist)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(set.shots) { shot in
                        Tile(shot: shot, isKeeper: shot.id == set.keeper,
                             isPicked: (scout.marked[shelf] ?? []).contains(shot.id)) {
                            scout.toggle(shot.id, on: shelf)
                        }
                        .frame(width: 132)
                    }
                }
            }
        }
    }
}

struct Tile: View {
    let shot: Shot
    let isKeeper: Bool
    let isPicked: Bool
    var tap: () -> Void

    var body: some View {
        Thumb(id: shot.id)
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(alignment: .topLeading) {
                if isKeeper { tag("Keep", Look.pine) } else if shot.starred { tag("Favorite", Look.ink) } else if shot.touchedUp { tag("Edited", Look.ink) }
            }
            .overlay(alignment: .bottomLeading) { tag(shot.bytes.asSize, .black.opacity(0.55)) }
            .overlay(alignment: .topTrailing) {
                Image(systemName: isPicked ? "trash.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isPicked ? Look.spark : .white)
                    .shadow(radius: 2)
                    .padding(6)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isPicked ? Look.spark : .clear, lineWidth: 3)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: tap)
    }

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text).font(.caption2.weight(.bold)).foregroundStyle(.white)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(color, in: Capsule()).padding(6)
    }
}

/// Every shelf on one page.
struct Shelves: View {
    @EnvironmentObject private var scout: Scout

    var body: some View {
        NavigationStack {
            ScrollView {
                WorkingStrip().padding(.horizontal, 16).padding(.top, 8)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(Shelf.allCases) { shelf in
                        NavigationLink { ShelfDesk(shelf: shelf) } label: { card(shelf) }.buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Look.paper.ignoresSafeArea())
            .navigationTitle("Shelves")
        }
    }

    private func card(_ shelf: Shelf) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: shelf.symbol).font(.title2).foregroundStyle(Look.pine)
            Text(shelf.title).font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Look.ink)
            Text(scout.busy && scout.count(on: shelf) == 0 ? "Scanning…" : "\(scout.count(on: shelf)) · \(scout.weight(of: shelf).asSize)")
                .font(.caption).foregroundStyle(Look.mist)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .slab()
    }
}
