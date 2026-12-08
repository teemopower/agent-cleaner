import SwiftUI

/// Full-screen animations to show while the phone charges.
enum Glow: String, CaseIterable, Identifiable {
    case tide, orbit, bubbles, pulse, rain, bars

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tide: return "Rising tide"
        case .orbit: return "Orbit"
        case .bubbles: return "Bubbles"
        case .pulse: return "Pulse"
        case .rain: return "Spark rain"
        case .bars: return "Equalizer"
        }
    }

    var freeToUse: Bool { self == .tide || self == .orbit }

    var tint: Color {
        switch self {
        case .tide: return Look.pine
        case .orbit: return Look.spark
        case .bubbles: return Color(red: 0.25, green: 0.7, blue: 0.95)
        case .pulse: return Color(red: 0.95, green: 0.3, blue: 0.45)
        case .rain: return Color(red: 0.98, green: 0.8, blue: 0.25)
        case .bars: return Color(red: 0.6, green: 0.45, blue: 0.95)
        }
    }
}

struct GlowStage: View {
    let glow: Glow
    var level: Double = 0.6
    var showsLevel = true

    var body: some View {
        TimelineView(.animation) { clock in
            let t = clock.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.04, green: 0.06, blue: 0.06)))
                switch glow {
                case .tide: tide(&ctx, size, t)
                case .orbit: orbit(&ctx, size, t)
                case .bubbles: bubbles(&ctx, size, t)
                case .pulse: pulse(&ctx, size, t)
                case .rain: rain(&ctx, size, t)
                case .bars: bars(&ctx, size, t)
                }
            }
        }
        .overlay {
            if showsLevel {
                Text("\(Int((level * 100).rounded()))%")
                    .font(.system(size: 64, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 8)
            }
        }
    }

    private func tide(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        for layer in 0..<3 {
            let lift = size.height * (1 - level) + Double(layer) * 14
            var wave = Path()
            wave.move(to: CGPoint(x: 0, y: size.height))
            var x = 0.0
            while x <= size.width {
                let y = lift + sin(x / 46 + t * (1.2 + Double(layer) * 0.4) + Double(layer)) * 12
                wave.addLine(to: CGPoint(x: x, y: y))
                x += 6
            }
            wave.addLine(to: CGPoint(x: size.width, y: size.height))
            wave.closeSubpath()
            ctx.fill(wave, with: .color(glow.tint.opacity(0.35 + Double(layer) * 0.2)))
        }
    }

    private func orbit(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        let mid = CGPoint(x: size.width / 2, y: size.height / 2)
        for ring in 0..<4 {
            let radius = 70.0 + Double(ring) * 38
            ctx.stroke(Path(ellipseIn: CGRect(x: mid.x - radius, y: mid.y - radius, width: radius * 2, height: radius * 2)),
                       with: .color(glow.tint.opacity(0.18)), lineWidth: 1.5)
            let angle = t * (0.9 - Double(ring) * 0.15) + Double(ring) * 1.7
            let dot = CGPoint(x: mid.x + cos(angle) * radius, y: mid.y + sin(angle) * radius)
            ctx.fill(Path(ellipseIn: CGRect(x: dot.x - 7, y: dot.y - 7, width: 14, height: 14)), with: .color(glow.tint))
        }
    }

    private func bubbles(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        for i in 0..<26 {
            let seed = Double(i) * 12.9898
            let speed = 30 + (sin(seed) * 0.5 + 0.5) * 60
            let x = (sin(seed * 3.1) * 0.5 + 0.5) * size.width + sin(t + seed) * 10
            let travel = (t * speed + seed * 40).truncatingRemainder(dividingBy: size.height + 60)
            let y = size.height + 30 - travel
            let r = 6 + (cos(seed * 1.7) * 0.5 + 0.5) * 16
            ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                       with: .color(glow.tint.opacity(0.75)), lineWidth: 2)
        }
    }

    private func pulse(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        let mid = CGPoint(x: size.width / 2, y: size.height / 2)
        for wave in 0..<5 {
            let phase = (t * 0.45 + Double(wave) / 5).truncatingRemainder(dividingBy: 1)
            let radius = 40 + phase * size.width * 0.7
            ctx.stroke(Path(ellipseIn: CGRect(x: mid.x - radius, y: mid.y - radius, width: radius * 2, height: radius * 2)),
                       with: .color(glow.tint.opacity(1 - phase)), lineWidth: 4)
        }
    }

    private func rain(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        for i in 0..<40 {
            let seed = Double(i) * 7.233
            let x = (sin(seed * 2.3) * 0.5 + 0.5) * size.width
            let speed = 160 + (cos(seed) * 0.5 + 0.5) * 220
            let y = (t * speed + seed * 90).truncatingRemainder(dividingBy: size.height + 40) - 20
            var streak = Path()
            streak.move(to: CGPoint(x: x, y: y))
            streak.addLine(to: CGPoint(x: x - 4, y: y + 22))
            ctx.stroke(streak, with: .color(glow.tint.opacity(0.85)), lineWidth: 2.5)
        }
    }

    private func bars(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        let count = 14
        let slot = size.width / Double(count)
        for i in 0..<count {
            let swing = sin(t * 2.2 + Double(i) * 0.6) * 0.5 + 0.5
            let tall = size.height * (0.12 + swing * 0.5)
            let box = CGRect(x: Double(i) * slot + slot * 0.2, y: size.height - tall, width: slot * 0.6, height: tall)
            ctx.fill(Path(roundedRect: box, cornerRadius: 6), with: .color(glow.tint.opacity(0.45 + swing * 0.5)))
        }
    }
}

enum Battery {
    static var level: Double {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let now = Double(UIDevice.current.batteryLevel)
        return now < 0 ? 0.6 : now
    }
}

/// Shown over everything when the charging link opens the app.
struct GlowCurtain: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("glow.choice") private var choice = Glow.tide.rawValue

    var body: some View {
        GlowStage(glow: Glow(rawValue: choice) ?? .tide, level: Battery.level)
            .ignoresSafeArea()
            .overlay(alignment: .bottom) {
                Text("Tap to close").font(.footnote).foregroundStyle(.white.opacity(0.6)).padding(.bottom, 30)
            }
            .onTapGesture { dismiss() }
            .statusBarHidden()
    }
}

struct GlowBench: View {
    @EnvironmentObject private var till: Till
    @AppStorage("glow.choice") private var choice = Glow.tide.rawValue
    @State private var showCounter = false
    @State private var showGuide = false
    @State private var showCurtain = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pick an animation, then set it to appear whenever you plug in.")
                    .font(.subheadline).foregroundStyle(Look.mist)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Glow.allCases) { glow in
                        Button {
                            if glow.freeToUse || till.unlocked { choice = glow.rawValue } else { showCounter = true }
                        } label: {
                            GlowStage(glow: glow, showsLevel: false)
                                .frame(height: 210)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .overlay(alignment: .bottomLeading) {
                                    Text(glow.title).font(.caption.weight(.bold)).foregroundStyle(.white).padding(10)
                                }
                                .overlay(alignment: .topTrailing) {
                                    if choice == glow.rawValue {
                                        Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.white).padding(8)
                                    } else if !glow.freeToUse && !till.unlocked {
                                        Text("Pro").font(.caption2.weight(.bold)).foregroundStyle(.white)
                                            .padding(.horizontal, 8).padding(.vertical, 4)
                                            .background(Look.spark, in: Capsule()).padding(8)
                                    }
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(choice == glow.rawValue ? Look.spark : .clear, lineWidth: 3)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button("Preview full screen") { showCurtain = true }.buttonStyle(BigButton())
                Button("How to show it when charging") { showGuide = true }
                    .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
            }
            .padding(16)
        }
        .background(Look.paper.ignoresSafeArea())
        .navigationTitle("Charging animation")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCounter) { Counter() }
        .sheet(isPresented: $showGuide) { GlowGuide() }
        .fullScreenCover(isPresented: $showCurtain) { GlowCurtain() }
    }
}

struct GlowGuide: View {
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    private let link = "agentcleaner://charge"
    private let steps = [
        "Open the Shortcuts app and tap Automation.",
        "Tap +, then choose Charger and pick Is Connected.",
        "Choose Run Immediately, then tap Next.",
        "Tap New Blank Automation and add the action Open URLs.",
        "Paste the link below as the URL, then tap Done.",
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("One-time setup in Shortcuts") {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(index + 1)").font(.headline).foregroundStyle(Look.pine).frame(width: 22)
                            Text(step).font(.subheadline)
                        }
                    }
                }
                Section("Link to paste") {
                    HStack {
                        Text(link).font(.system(.body, design: .monospaced))
                        Spacer()
                        Button(copied ? "Copied" : "Copy") { UIPasteboard.general.string = link; copied = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
                Section {
                    Text("iOS decides what appears on the Lock Screen, so the animation opens inside Agent Cleaner when you plug in while the phone is unlocked.")
                        .font(.footnote).foregroundStyle(Look.mist)
                }
            }
            .navigationTitle("Show when charging")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
