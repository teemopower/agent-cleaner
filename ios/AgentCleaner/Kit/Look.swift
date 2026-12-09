import SwiftUI

/// Workshop palette: warm paper, pine and a tangerine spark.
enum Look {
    static let paper = Color(red: 0.965, green: 0.949, blue: 0.914)
    static let card = Color(red: 1.0, green: 0.992, blue: 0.972)
    static let ink = Color(red: 0.102, green: 0.133, blue: 0.122)
    static let pine = Color(red: 0.086, green: 0.447, blue: 0.333)
    static let spark = Color(red: 0.957, green: 0.518, blue: 0.180)
    static let mist = Color(red: 0.102, green: 0.133, blue: 0.122).opacity(0.55)
}

struct Slab: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Look.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Look.ink.opacity(0.08)))
    }
}

extension View {
    func slab() -> some View { modifier(Slab()) }
}

struct BigButton: ButtonStyle {
    var tint: Color = Look.pine
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(tint.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
    }
}

/// The little helper drawn from plain shapes.
struct AgentFace: View {
    var size: CGFloat = 64
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill(Look.pine)
            HStack(spacing: size * 0.16) {
                Circle().fill(.white).frame(width: size * 0.17)
                Circle().fill(.white).frame(width: size * 0.17)
            }
            .offset(y: -size * 0.06)
            Capsule().fill(Look.spark).frame(width: size * 0.34, height: size * 0.08).offset(y: size * 0.2)
        }
        .frame(width: size, height: size)
    }
}

struct Thumb: View {
    let id: String
    @State private var picture: UIImage?

    var body: some View {
        Color(white: 0.9)
            .overlay {
                if let picture { Image(uiImage: picture).resizable().scaledToFill() }
            }
            .clipped()
            .task(id: id) { picture = await Gallery.picture(id, side: 320) }
    }
}

/// A slim strip that says the agent is still working, with how far along it is.
struct WorkingStrip: View {
    @EnvironmentObject private var scout: Scout
    var body: some View {
        if scout.busy {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(scout.refreshing ? "Checking for new photos" : "Scanning your library")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Look.ink)
                Spacer()
                Text("\(Int(scout.progress * 100))%").font(.footnote.monospacedDigit()).foregroundStyle(Look.mist)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Look.spark.opacity(0.16), in: Capsule())
        }
    }
}


/// Toolbar button that scans the library again.
struct ScanAgainButton: View {
    @EnvironmentObject private var scout: Scout
    var body: some View {
        Button { Task { await scout.sweep() } } label: { Image(systemName: "arrow.clockwise") }
            .disabled(scout.busy)
            .accessibilityLabel("Scan again")
    }
}
