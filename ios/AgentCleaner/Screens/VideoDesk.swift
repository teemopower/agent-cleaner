import SwiftUI

/// Big videos, one card each, with the two choices side by side: make it smaller, or delete it.
struct VideoDesk: View {
    @EnvironmentObject private var scout: Scout
    @EnvironmentObject private var till: Till
    let shelves: [Shelf]
    let title: String

    @State private var busy: String?
    @State private var notes: [String: String] = [:]
    @State private var receipt: String?
    @State private var showCounter = false
    @State private var shrinksLeft = Workbench.shrinksLeft
    @State private var asking: Shot?

    private var clips: [Shot] {
        shelves.flatMap { scout.shots(on: $0) }.sorted { $0.bytes > $1.bytes }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                WorkingStrip()
                VStack(alignment: .leading, spacing: 8) {
                    Label("Make smaller keeps the video and saves space.", systemImage: "arrow.down.right.and.arrow.up.left")
                    Label("Delete removes the video.", systemImage: "trash")
                    Text("The smaller copy takes about half the space. Same length and sound, slightly lower picture quality.")
                        .font(.caption).foregroundStyle(Look.mist)
                }
                .font(.subheadline).foregroundStyle(Look.ink)
                .slab()
                if let receipt {
                    Label(receipt, systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Look.pine)
                }
                if !till.unlocked {
                    Text("Free this month: \(shrinksLeft) to make smaller, \(Allowance.left.asSize) to delete")
                        .font(.caption).foregroundStyle(Look.mist)
                }
                if clips.isEmpty {
                    Text(scout.busy ? "Still looking for big videos" : "No big videos here.")
                        .font(.headline).frame(maxWidth: .infinity).padding(.top, 50)
                }
                ForEach(clips) { clip in card(clip) }
            }
            .padding(16)
        }
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCounter) { Counter() }
        .alert("Make this video smaller?", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } })) {
            Button("Make smaller") { if let clip = asking { asking = nil; makeSmaller(clip) } }
            Button("Cancel", role: .cancel) { asking = nil }
        } message: {
            Text("The copy takes about half the space. It keeps the full length and sound, but the picture is slightly less sharp, and 4K videos become 1080p. Your original stays until you agree to remove it.")
        }
    }

    private func card(_ clip: Shot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Thumb(id: clip.id).frame(width: 92, height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(clip.bytes.asSize).font(.system(.title3, design: .rounded).weight(.heavy)).foregroundStyle(Look.ink)
                    Text(length(clip.seconds)).font(.subheadline).foregroundStyle(Look.mist)
                    if let note = notes[clip.id] { Text(note).font(.caption.weight(.semibold)).foregroundStyle(Look.spark) }
                }
            }
            if busy == clip.id {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Making it smaller. Keep the app open.").font(.subheadline).foregroundStyle(Look.mist)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 12)
            } else {
                HStack(spacing: 10) {
                    Button { asking = clip } label: { Label("Make smaller", systemImage: "arrow.down.right.and.arrow.up.left") }
                        .buttonStyle(BigButton())
                    Button { delete(clip) } label: { Label("Delete", systemImage: "trash") }
                        .buttonStyle(BigButton(tint: Look.spark))
                }
                .disabled(busy != nil)
            }
        }
        .slab()
    }

    private func length(_ seconds: Double) -> String {
        let whole = Int(seconds.rounded())
        return whole >= 60 ? "\(whole / 60) min \(whole % 60) sec" : "\(whole) sec"
    }

    private func makeSmaller(_ clip: Shot) {
        guard till.unlocked || shrinksLeft > 0 else { showCounter = true; return }
        busy = clip.id
        receipt = nil
        Task {
            let saved = await Workbench.shrink(clip)
            busy = nil
            guard let saved else { notes[clip.id] = "This one could not be made smaller."; return }
            guard saved > 0 else { notes[clip.id] = "Already compact. There is nothing to gain."; return }
            if !till.unlocked { Workbench.countShrink(); shrinksLeft = Workbench.shrinksLeft }
            // The smaller copy is saved. iOS now asks before the big original goes.
            if await Gallery.bin([clip.id]) {
                scout.forget([clip.id])
                Allowance.recordFreed(saved)
                receipt = "Done. The smaller video is in your library and you saved \(saved.asSize)."
            } else {
                notes[clip.id] = "Smaller copy saved. You kept the original too."
            }
        }
    }

    private func delete(_ clip: Shot) {
        guard till.unlocked || clip.bytes <= Allowance.left else { showCounter = true; return }
        receipt = nil
        Task {
            guard await Gallery.bin([clip.id]) else { return }
            scout.forget([clip.id])
            if !till.unlocked { Allowance.spend(clip.bytes) }
            Allowance.recordFreed(clip.bytes)
            receipt = "\(clip.bytes.asSize) moved to Recently Deleted."
        }
    }
}
