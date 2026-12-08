import SwiftUI

struct Welcome: View {
    var done: () -> Void

    private let points: [(String, String, String)] = [
        ("list.clipboard", "A plan, not a pile", "Your agent sorts the clutter and tells you why each item is on the list."),
        ("hand.raised", "You approve everything", "Nothing is removed without your OK, and iOS keeps it for 30 days."),
        ("lock.shield", "Stays on this iPhone", "No account, no uploads and no tracking."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            Spacer()
            AgentFace(size: 84)
            Text("Meet your\ncleanup agent")
                .font(.system(size: 38, weight: .heavy, design: .rounded))
                .foregroundStyle(Look.ink)
            ForEach(points, id: \.1) { point in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: point.0).font(.title3).foregroundStyle(Look.spark).frame(width: 30)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(point.1).font(.system(.headline, design: .rounded)).foregroundStyle(Look.ink)
                        Text(point.2).font(.subheadline).foregroundStyle(Look.mist)
                    }
                }
            }
            Spacer()
            Button("Scan my library", action: done).buttonStyle(BigButton())
            Text("Scanning is free. You will be asked for photo access next.")
                .font(.footnote).foregroundStyle(Look.mist).frame(maxWidth: .infinity)
        }
        .padding(26)
        .background(Look.paper.ignoresSafeArea())
    }
}
