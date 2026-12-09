import SwiftUI
import Photos

struct Toolbox: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Shrink without losing the moment") {
                    NavigationLink { LiveBench() } label: { row("livephoto", "Live Photo to still", "Keep the picture, drop the hidden video") }
                    NavigationLink { VideoDesk(shelves: [.heavyClips, .screenRecordings], title: "Shrink videos") } label: { row("arrow.down.right.and.arrow.up.left", "Shrink videos", "Make big videos smaller, or delete them") }
                    NavigationLink { LightenBench() } label: { row("photo.badge.arrow.down", "Lighter photos", "Re-save old JPEG photos as smaller HEIC files") }
                }
                Section("Tidy up") {
                    NavigationLink { ContactBench() } label: { row("person.2.badge.gearshape", "Merge contacts", "Fold repeated cards into one") }
                    NavigationLink { DatebookBench() } label: { row("calendar.badge.minus", "Old calendar events", "Clear out one-off events from years ago") }
                }
                Section("Home Screen") {
                    NavigationLink { WidgetGuide() } label: { row("square.grid.2x2", "Storage widget", "See free space and battery at a glance") }
                }
                Section("Private") {
                    NavigationLink { VaultDoor() } label: { row("lock.square.stack", "Private vault", "Keep chosen photos and videos behind a PIN") }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Look.paper.ignoresSafeArea())
            .navigationTitle("Tools")
        }
    }

    private func row(_ symbol: String, _ title: String, _ line: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Look.pine).frame(width: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(.headline, design: .rounded))
                Text(line).font(.caption).foregroundStyle(Look.mist)
            }
        }
        .padding(.vertical, 4)
    }
}

struct LiveBench: View {
    @EnvironmentObject private var scout: Scout
    @State private var chosen = Set<String>()
    @State private var working = false
    @State private var receipt: String?

    private var shots: [Shot] { scout.shots(on: .livePhotos) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Each Live Photo carries a short video. Converting saves roughly half its size. The still is saved first, then iOS asks before the Live original goes to Recently Deleted.")
                    .font(.subheadline).foregroundStyle(Look.mist)
                if let receipt { Label(receipt, systemImage: "checkmark.seal.fill").foregroundStyle(Look.pine).font(.subheadline.weight(.semibold)) }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(shots) { shot in
                        Tile(shot: shot, isKeeper: false, isPicked: chosen.contains(shot.id)) {
                            if chosen.contains(shot.id) { chosen.remove(shot.id) } else { chosen.insert(shot.id) }
                        }
                    }
                }
            }
            .padding(16).padding(.bottom, 80)
        }
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle("Live Photo to still")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(chosen.isEmpty ? "Choose all" : "Choose none") { chosen = chosen.isEmpty ? Set(shots.map(\.id)) : [] }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                Task { await convert() }
            } label: {
                if working { ProgressView().tint(.white) } else { Text(chosen.isEmpty ? "Choose Live Photos" : "Convert \(chosen.count)") }
            }
            .buttonStyle(BigButton(tint: chosen.isEmpty ? Look.mist : Look.spark))
            .disabled(chosen.isEmpty || working)
            .padding(16)
            .background(.ultraThinMaterial)
        }
    }

    private func convert() async {
        working = true
        defer { working = false }
        var made: [String] = []
        for id in chosen where await Workbench.still(from: id) { made.append(id) }
        guard !made.isEmpty, await Gallery.bin(made) else { return }
        scout.forget(Set(made))
        chosen.removeAll()
        receipt = "\(made.count) converted. Originals are in Recently Deleted."
    }
}

struct ContactBench: View {
    @EnvironmentObject private var till: Till
    @State private var matches: [Rolodex.Match] = []
    @State private var state = "Looking for repeats…"
    @State private var showCounter = false

    var body: some View {
        List {
            if matches.isEmpty { Text(state).foregroundStyle(Look.mist) }
            ForEach(matches) { match in
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(match.label).font(.headline)
                        Text("\(match.cards.count) cards with the same name or number").font(.caption).foregroundStyle(Look.mist)
                    }
                    Spacer()
                    Button("Merge") {
                        guard till.unlocked else { showCounter = true; return }
                        if Rolodex.merge(match) { matches.removeAll { $0.id == match.id } }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle("Merge contacts")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCounter) { Counter() }
        .task {
            guard await Rolodex.allowed() else { state = "Contacts access is off. You can turn it on in Settings."; return }
            let foundMatches = await Task.detached { Rolodex.matches() }.value
            matches = foundMatches
            if foundMatches.isEmpty { state = "No repeated contacts found." }
        }
    }
}

struct WidgetGuide: View {
    private let steps = [
        "Touch and hold an empty spot on your Home Screen.",
        "Tap Edit at the top, then Add Widget.",
        "Search for Agent Cleaner.",
        "Pick the small size for storage, or the wide size for storage and battery.",
    ]

    var body: some View {
        List {
            Section("Add the widget") {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)").font(.headline).foregroundStyle(Look.pine).frame(width: 22)
                        Text(step).font(.subheadline)
                    }
                }
            }
            Section {
                Text("The widget shows the same free-space figure as Settings and refreshes about every half hour.")
                    .font(.footnote).foregroundStyle(Look.mist)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle("Storage widget")
        .navigationBarTitleDisplayMode(.inline)
    }
}
