import SwiftUI
import Photos

/// Go through recent photos one at a time: left to bin, right to keep.
struct SwipeDeck: View {
    @EnvironmentObject private var scout: Scout
    @EnvironmentObject private var till: Till
    @State private var queue: [Shot] = []
    @State private var pile: [Shot] = []
    @State private var pull: CGSize = .zero
    @State private var showCounter = false
    @State private var receipt: String?

    private var pileWeight: Int64 { pile.reduce(0) { $0 + $1.bytes } }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let receipt { Label(receipt, systemImage: "checkmark.seal.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Look.pine) }
                if let top = queue.first {
                    Thumb(id: top.id)
                        .aspectRatio(0.78, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .overlay(alignment: .top) { verdict }
                        .offset(x: pull.width)
                        .rotationEffect(.degrees(Double(pull.width) / 22))
                        .gesture(
                            DragGesture()
                                .onChanged { pull = $0.translation }
                                .onEnded { drag in
                                    if drag.translation.width < -110 { decide(bin: true) }
                                    else if drag.translation.width > 110 { decide(bin: false) }
                                    else { withAnimation(.spring) { pull = .zero } }
                                }
                        )
                        .padding(.horizontal, 22)
                    HStack(spacing: 40) {
                        round("trash", Look.spark) { decide(bin: true) }
                        round("hand.thumbsup", Look.pine) { decide(bin: false) }
                    }
                    Text("\(queue.count) left in this stack").font(.footnote).foregroundStyle(Look.mist)
                } else {
                    Spacer()
                    Text(scout.stage == .ready ? "Stack finished" : "Waiting for the scan")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                    Button("Deal the next 60") { Task { await deal() } }.buttonStyle(.bordered)
                    Spacer()
                }
                Spacer(minLength: 0)
                Button(pile.isEmpty ? "Swipe left to delete, right to keep" : "Delete \(pile.count) · \(pileWeight.asSize)") {
                    if till.unlocked || pileWeight <= Allowance.left { Task { await empty() } } else { showCounter = true }
                }
                .buttonStyle(BigButton(tint: pile.isEmpty ? Look.mist : Look.spark))
                .disabled(pile.isEmpty)
                .padding(.horizontal, 16).padding(.bottom, 10)
            }
            .background(Look.paper.ignoresSafeArea())
            .navigationTitle("Swipe")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showCounter) { Counter() }
            .task {
                // The library can take a moment to answer right after launch.
                for _ in 0..<4 where queue.isEmpty {
                    await deal()
                    if queue.isEmpty { try? await Task.sleep(nanoseconds: 1_500_000_000) }
                }
            }
        }
    }

    @ViewBuilder private var verdict: some View {
        if pull.width < -40 { stamp("DELETE", Look.spark) } else if pull.width > 40 { stamp("KEEP", Look.pine) }
    }

    private func stamp(_ word: String, _ color: Color) -> some View {
        Text(word).font(.system(.title, design: .rounded).weight(.black)).foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 6).background(color, in: Capsule()).padding(18)
    }

    private func round(_ symbol: String, _ color: Color, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Image(systemName: symbol).font(.title2.weight(.bold)).foregroundStyle(.white)
                .frame(width: 64, height: 64).background(color, in: Circle())
        }
    }

    private func decide(bin: Bool) {
        guard let top = queue.first else { return }
        if bin { pile.append(top) }
        withAnimation(.easeOut(duration: 0.18)) { pull = .zero; queue.removeFirst() }
        UserDefaults.standard.set(top.taken?.timeIntervalSince1970 ?? 0, forKey: "swipe.bookmark")
    }

    /// Loads the next batch, older than the last photo already judged.
    private func deal() async {
        guard Gallery.access == .authorized || Gallery.access == .limited else { return }
        let mark = UserDefaults.standard.double(forKey: "swipe.bookmark")
        let batch = await Task.detached { () -> [Shot] in
            let ask = PHFetchOptions()
            ask.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            if mark > 0 { ask.predicate = NSPredicate(format: "creationDate < %@", Date(timeIntervalSince1970: mark) as NSDate) }
            ask.fetchLimit = 60
            var list: [Shot] = []
            PHAsset.fetchAssets(with: .image, options: ask).enumerateObjects { asset, _, _ in list.append(Gallery.shot(asset)) }
            return list
        }.value
        if batch.isEmpty { UserDefaults.standard.set(0.0, forKey: "swipe.bookmark") }
        queue = batch
    }

    private func empty() async {
        let ids = pile.map(\.id)
        guard await Gallery.bin(ids) else { return }
        if !till.unlocked { Allowance.spend(pileWeight) }
        Allowance.recordFreed(pileWeight)
        receipt = "\(pileWeight.asSize) moved to Recently Deleted."
        scout.forget(Set(ids))
        pile.removeAll()
    }
}
