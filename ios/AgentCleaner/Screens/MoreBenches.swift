import EventKit
import SwiftUI

struct LightenBench: View {
    @EnvironmentObject private var till: Till
    @EnvironmentObject private var scout: Scout
    @State private var shots: [Shot] = []
    @State private var loading = true
    @State private var chosen = Set<String>()
    @State private var working = false
    @State private var receipt: String?
    @State private var showCounter = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Older photos are often saved as JPEG. Re-saving them as HEIC keeps the same picture, date and place in a smaller file. The lighter copy is saved first, then iOS asks before the originals go to Recently Deleted.")
                    .font(.subheadline).foregroundStyle(Look.mist)
                if let receipt { Label(receipt, systemImage: "checkmark.seal.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Look.pine) }
                if loading {
                    HStack(spacing: 10) { ProgressView(); Text("Finding JPEG photos") }.font(.subheadline).padding(.top, 30)
                } else if shots.isEmpty {
                    Text("No large JPEG photos found.").font(.headline).padding(.top, 30)
                }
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
        .navigationTitle("Lighter photos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(chosen.isEmpty ? "Choose all" : "Choose none") { chosen = chosen.isEmpty ? Set(shots.map(\.id)) : [] }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                if till.unlocked { Task { await run() } } else { showCounter = true }
            } label: {
                if working { ProgressView().tint(.white) } else { Text(chosen.isEmpty ? "Choose photos" : "Lighten \(chosen.count)") }
            }
            .buttonStyle(BigButton(tint: chosen.isEmpty ? Look.mist : Look.spark))
            .disabled(chosen.isEmpty || working)
            .padding(16)
            .background(.ultraThinMaterial)
        }
        .sheet(isPresented: $showCounter) { Counter() }
        .task {
            shots = await Task.detached { Lightener.candidates() }.value
            loading = false
        }
    }

    private func run() async {
        working = true
        defer { working = false }
        var done: [String] = []
        var saved: Int64 = 0
        for shot in shots where chosen.contains(shot.id) {
            if let gain = await Lightener.lighten(shot), gain > 0 { done.append(shot.id); saved += gain }
        }
        chosen.removeAll()
        guard !done.isEmpty else { receipt = "These photos are already compact."; return }
        if await Gallery.bin(done) {
            scout.forget(Set(done))
            shots.removeAll { done.contains($0.id) }
            Allowance.recordFreed(saved)
            receipt = "\(done.count) photos lightened. \(saved.asSize) saved."
        } else {
            receipt = "Lighter copies were saved. The originals were kept."
        }
    }
}

struct DatebookBench: View {
    @State private var years = 2
    @State private var events: [EKEvent] = []
    @State private var chosen = Set<String>()
    @State private var state = "Looking through your calendars…"
    @State private var allowed = false

    var body: some View {
        List {
            Section {
                Picker("Ended more than", selection: $years) {
                    Text("1 year ago").tag(1)
                    Text("2 years ago").tag(2)
                    Text("5 years ago").tag(5)
                }
                Text("Repeating events are never listed, and nothing is removed until you choose it.")
                    .font(.footnote).foregroundStyle(Look.mist)
            }
            Section(events.isEmpty ? state : "\(events.count) old events") {
                ForEach(events, id: \.eventIdentifier) { event in
                    Button {
                        guard let id = event.eventIdentifier else { return }
                        if chosen.contains(id) { chosen.remove(id) } else { chosen.insert(id) }
                    } label: {
                        HStack {
                            Image(systemName: chosen.contains(event.eventIdentifier ?? "") ? "trash.circle.fill" : "circle")
                                .foregroundStyle(chosen.contains(event.eventIdentifier ?? "") ? Look.spark : Look.mist)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(event.title ?? "Untitled").font(.subheadline.weight(.semibold)).foregroundStyle(Look.ink)
                                Text(event.startDate.formatted(date: .abbreviated, time: .omitted) + " · " + event.calendar.title)
                                    .font(.caption).foregroundStyle(Look.mist)
                            }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle("Old calendar events")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(chosen.isEmpty ? "Choose all" : "Choose none") {
                    chosen = chosen.isEmpty ? Set(events.compactMap(\.eventIdentifier)) : []
                }
                .disabled(events.isEmpty)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button(chosen.isEmpty ? "Choose events to remove" : "Remove \(chosen.count) events") {
                let going = events.filter { chosen.contains($0.eventIdentifier ?? "") }
                let gone = Datebook.remove(going)
                chosen.removeAll()
                load()
                if events.isEmpty { state = "\(gone) events removed." }
            }
            .buttonStyle(BigButton(tint: chosen.isEmpty ? Look.mist : Look.spark))
            .disabled(chosen.isEmpty)
            .padding(16)
            .background(.ultraThinMaterial)
        }
        .onChange(of: years) { _, _ in chosen.removeAll(); load() }
        .task {
            allowed = await Datebook.allowed()
            load()
        }
    }

    private func load() {
        guard allowed else { state = "Calendar access is off. You can turn it on in Settings."; events = []; return }
        events = Datebook.stale(olderThanYears: years)
        if events.isEmpty { state = "No old one-off events found." }
    }
}
