import SwiftUI
import WidgetKit

struct Reading: TimelineEntry {
    let date: Date
    let free: Int64
    let total: Int64
    let charge: Double?

    var usedShare: Double { total > 0 ? Double(total - free) / Double(total) : 0 }

    static func now() -> Reading {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let total = Int64((try? home.resourceValues(forKeys: [.volumeTotalCapacityKey]))?.volumeTotalCapacity ?? 0)
        let free = (try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? 0
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = Double(UIDevice.current.batteryLevel)
        return Reading(date: Date(), free: free, total: total, charge: level >= 0 ? level : nil)
    }

    static let sample = Reading(date: Date(), free: 75_000_000_000, total: 256_000_000_000, charge: 0.8)
}

struct Meter: TimelineProvider {
    func placeholder(in context: Context) -> Reading { .sample }

    func getSnapshot(in context: Context, completion: @escaping (Reading) -> Void) {
        completion(context.isPreview ? .sample : .now())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Reading>) -> Void) {
        let next = Date().addingTimeInterval(30 * 60)
        completion(Timeline(entries: [.now()], policy: .after(next)))
    }
}

private let pine = Color(red: 0.086, green: 0.447, blue: 0.333)
private let spark = Color(red: 0.957, green: 0.518, blue: 0.180)
private let paper = Color(red: 0.965, green: 0.949, blue: 0.914)
private let ink = Color(red: 0.102, green: 0.133, blue: 0.122)

struct Dial: View {
    let share: Double
    let tint: Color
    let label: String
    let caption: String

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(ink.opacity(0.1), lineWidth: 9)
                Circle().trim(from: 0, to: max(0.02, min(1, share)))
                    .stroke(tint, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(label).font(.system(size: 19, weight: .heavy, design: .rounded)).foregroundStyle(ink)
            }
            Text(caption).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(ink.opacity(0.6))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

struct GaugeFace: View {
    @Environment(\.widgetFamily) private var family
    let reading: Reading

    private var freeText: String { ByteCountFormatter.string(fromByteCount: reading.free, countStyle: .file) + " free" }

    var body: some View {
        HStack(spacing: 14) {
            Dial(share: reading.usedShare, tint: pine, label: "\(Int((reading.usedShare * 100).rounded()))%", caption: freeText)
            if family != .systemSmall, let charge = reading.charge {
                Dial(share: charge, tint: spark, label: "\(Int((charge * 100).rounded()))%", caption: "Battery")
            }
        }
        .padding(4)
        .containerBackground(paper, for: .widget)
    }
}

struct SpaceGauge: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "space.gauge", provider: Meter()) { reading in
            GaugeFace(reading: reading)
        }
        .configurationDisplayName("Storage")
        .description("How full this iPhone is, with battery on the wider size.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct AgentWidgets: WidgetBundle {
    var body: some Widget { SpaceGauge() }
}
