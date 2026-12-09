import AVKit
import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Entry to the vault: set a PIN the first time, enter it afterwards.
struct VaultDoor: View {
    @EnvironmentObject private var till: Till
    @State private var open = false
    @State private var typed = ""
    @State private var first: String?
    @State private var wrong = false
    @State private var showCounter = false

    private var prompt: String {
        if !Strongbox.hasPIN { return first == nil ? "Choose a 4-digit PIN" : "Enter it once more" }
        return "Enter your PIN"
    }

    var body: some View {
        Group {
            if !till.unlocked {
                locked
            } else if open {
                VaultRoom()
            } else {
                pad
            }
        }
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle("Private vault")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCounter) { Counter() }
        .task {
            if till.unlocked, Strongbox.hasPIN, Strongbox.faceAllowed, await Strongbox.faceCheck() { open = true }
        }
    }

    private var locked: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.square.stack").font(.system(size: 54)).foregroundStyle(Look.pine)
            Text("A private place for photos and videos").font(.system(.title3, design: .rounded).weight(.bold))
            Text("Items you move here are stored only inside Agent Cleaner, behind a PIN or Face ID. The vault is part of Pro.")
                .font(.subheadline).foregroundStyle(Look.mist).multilineTextAlignment(.center)
            Button("See Agent Cleaner Pro") { showCounter = true }.buttonStyle(BigButton())
        }
        .padding(28)
    }

    private var pad: some View {
        VStack(spacing: 22) {
            Spacer()
            Text(prompt).font(.system(.title3, design: .rounded).weight(.bold))
            HStack(spacing: 16) {
                ForEach(0..<4, id: \.self) { slot in
                    Circle().fill(slot < typed.count ? Look.pine : Look.ink.opacity(0.12)).frame(width: 18, height: 18)
                }
            }
            Text(wrong ? "That did not match. Try again." : " ").font(.footnote).foregroundStyle(Look.spark)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(78), spacing: 18), count: 3), spacing: 14) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "<"], id: \.self) { key in
                    if key.isEmpty { Color.clear.frame(height: 78) } else {
                        Button { press(key) } label: {
                            Group {
                                if key == "<" { Image(systemName: "delete.left") } else { Text(key) }
                            }
                            .font(.system(.title, design: .rounded).weight(.semibold))
                            .foregroundStyle(Look.ink)
                            .frame(width: 78, height: 78)
                            .background(Look.card, in: Circle())
                            .overlay(Circle().stroke(Look.ink.opacity(0.08)))
                        }
                    }
                }
            }
            Spacer()
        }
        .padding(24)
    }

    private func press(_ key: String) {
        wrong = false
        if key == "<" { if !typed.isEmpty { typed.removeLast() }; return }
        guard typed.count < 4 else { return }
        typed += key
        guard typed.count == 4 else { return }
        let entry = typed
        typed = ""
        if Strongbox.hasPIN {
            if Strongbox.opens(with: entry) { open = true } else { wrong = true }
        } else if let chosen = first {
            if chosen == entry { Strongbox.setPIN(entry); open = true } else { first = nil; wrong = true }
        } else {
            first = entry
        }
    }
}

struct VaultRoom: View {
    @EnvironmentObject private var scout: Scout
    @State private var files: [URL] = Strongbox.contents()
    @State private var picks: [PhotosPickerItem] = []
    @State private var moving = false
    @State private var movedSoFar = 0
    @State private var movingTotal = 0
    @State private var showing: VaultFile?
    @AppStorage("vault.removeAfter") private var removeAfter = false
    @State private var faceOn = Strongbox.faceAllowed

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PhotosPicker(selection: $picks, maxSelectionCount: 30, matching: .any(of: [.images, .videos]), photoLibrary: .shared()) {
                    Label("Add photos or videos", systemImage: "plus.circle.fill")
                        .font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(moving ? Look.mist : Look.pine, in: Capsule())
                }
                .disabled(moving)
                if moving {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Moving \(min(movedSoFar + 1, movingTotal)) of \(movingTotal) into the vault")
                                .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Look.ink)
                        }
                        ProgressView(value: Double(movedSoFar), total: Double(max(movingTotal, 1))).tint(Look.pine)
                        Text(removeAfter ? "Videos can take a while. Keep the app open. When it finishes, iOS will ask before removing the originals from Photos."
                                         : "Videos can take a while. Keep the app open.")
                            .font(.caption).foregroundStyle(Look.mist)
                    }
                    .slab()
                }
                Toggle("Remove from Photos after adding", isOn: $removeAfter).font(.subheadline)
                if Strongbox.faceAvailable {
                    Toggle("Open with Face ID", isOn: $faceOn).font(.subheadline)
                        .onChange(of: faceOn) { _, on in Strongbox.faceAllowed = on }
                }
                if files.isEmpty {
                    Text("Your vault is empty. Items stay on this iPhone and are not included in backups, so keep a copy of anything you cannot replace.")
                        .font(.footnote).foregroundStyle(Look.mist).padding(.top, 20)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(files, id: \.self) { file in
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { VaultThumb(file: file) }
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .contentShape(Rectangle())
                            .overlay(alignment: .bottomTrailing) {
                                if Strongbox.isClip(file) {
                                    Image(systemName: "play.circle.fill").foregroundStyle(.white).shadow(radius: 2).padding(6)
                                }
                            }
                            .onTapGesture { showing = VaultFile(url: file) }
                    }
                }
            }
            .padding(16)
        }
        .onChange(of: picks) { _, chosen in
            guard !chosen.isEmpty else { return }
            Task { await bringIn(chosen) }
        }
        .fullScreenCover(item: $showing) { item in
            VaultViewer(file: item.url) { files = Strongbox.contents() }
        }
    }

    private func bringIn(_ chosen: [PhotosPickerItem]) async {
        moving = true
        movedSoFar = 0
        movingTotal = chosen.count
        defer { moving = false; picks = [] }
        var stored: [String] = []
        for item in chosen {
            var kept = false
            if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                // Videos are copied file to file so a long clip never has to fit in memory.
                if let clip = try? await item.loadTransferable(type: IncomingClip.self) { kept = Strongbox.adopt(clip.url) }
            } else if let data = try? await item.loadTransferable(type: Data.self) {
                kept = Strongbox.put(data, kind: item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg")
            }
            if kept, let id = item.itemIdentifier { stored.append(id) }
            movedSoFar += 1
            files = Strongbox.contents()
        }
        if removeAfter, !stored.isEmpty, await Gallery.bin(stored) { scout.forget(Set(stored)) }
    }
}

/// A picked video, received as a file on disk.
struct IncomingClip: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let spot = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: spot)
            return IncomingClip(url: spot)
        }
    }
}

struct VaultFile: Identifiable {
    let url: URL
    var id: String { url.path }
}

struct VaultThumb: View {
    let file: URL
    @State private var picture: UIImage?

    var body: some View {
        Color(white: 0.9)
            .overlay { if let picture { Image(uiImage: picture).resizable().scaledToFill() } }
            .clipped()
            .task(id: file) {
                let target = file
                picture = await Task.detached { Strongbox.preview(of: target) }.value
            }
    }
}

struct VaultViewer: View {
    let file: URL
    var changed: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var note: String?
    @State private var player: AVPlayer?

    var body: some View {
        // The buttons get their own row above the picture, so the video player's own controls never sit under them.
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: { chip("xmark") }
                Spacer()
                Button {
                    Task { note = await Strongbox.giveBack(file) ? "Copied back to Photos" : "Could not copy to Photos" }
                } label: { chip("square.and.arrow.down") }
                Button { Strongbox.discard(file); changed(); dismiss() } label: { chip("trash") }
            }
            .padding(.horizontal, 18).padding(.vertical, 10)
            ZStack {
                if Strongbox.isClip(file) {
                    VideoPlayer(player: player)
                        .onAppear {
                            // Play sound even when the ring switch is set to silent, like the Photos app does.
                            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                            try? AVAudioSession.sharedInstance().setActive(true)
                            if player == nil { player = AVPlayer(url: file) }
                        }
                        .onDisappear {
                            player?.pause()
                            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                        }
                } else if let image = UIImage(contentsOfFile: file.path) {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                if let note {
                    Text(note).font(.footnote.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8).background(.black.opacity(0.7), in: Capsule()).padding(.top, 8)
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
    }

    private func chip(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.headline).foregroundStyle(.white)
            .frame(width: 44, height: 44).background(.black.opacity(0.55), in: Circle())
    }
}
