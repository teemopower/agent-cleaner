import SwiftUI

/// The one and only purchase screen. One price, paid once.
struct Counter: View {
    @EnvironmentObject private var till: Till
    @Environment(\.dismiss) private var dismiss
    var freeOffer: String? = nil
    var takeFreeOffer: (() -> Void)? = nil

    private let perks = [
        "Run the agent's whole plan in one tap",
        "No monthly limit on what you clear",
        "Unlimited video shrinking and Live Photo conversion",
        "Merge duplicate contacts and lighten old photos",
        "A private vault behind a PIN or Face ID",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.headline).foregroundStyle(Look.ink)
                        .frame(width: 40, height: 40).background(Look.ink.opacity(0.08), in: Circle())
                }
                .accessibilityLabel("Close")
            }
            AgentFace(size: 60)
            Text("Agent Cleaner Pro").font(.system(size: 32, weight: .heavy, design: .rounded)).foregroundStyle(Look.ink)
            Text("\(till.offer?.displayPrice ?? "One price") once. No subscription, ever.")
                .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Look.pine)
            ForEach(perks, id: \.self) { perk in
                Label(perk, systemImage: "checkmark.circle.fill").font(.subheadline).foregroundStyle(Look.ink)
            }
            Spacer()
            if let note = till.note { Text(note).font(.footnote).foregroundStyle(Look.spark) }
            Button {
                Task { await till.buy(); if till.unlocked { dismiss() } }
            } label: {
                if till.busy { ProgressView().tint(.white) } else {
                    Text("Unlock for \(till.offer?.displayPrice ?? "…")")
                }
            }
            .buttonStyle(BigButton())
            .disabled(till.busy)
            if let freeOffer, let takeFreeOffer {
                Button(freeOffer) { dismiss(); takeFreeOffer() }
                    .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
            }
            HStack {
                Button("Restore purchase") { Task { await till.restore(); if till.unlocked { dismiss() } } }
                Spacer()
                Link("Terms", destination: Links.terms)
                Link("Privacy", destination: Links.privacy)
            }
            .font(.footnote)
        }
        .padding(24)
        .background(Look.paper.ignoresSafeArea())
        .task { if till.offer == nil { await till.load() } }
    }
}

enum Links {
    static let terms = URL(string: "https://teemopower.github.io/agent-cleaner/terms.html")!
    static let privacy = URL(string: "https://teemopower.github.io/agent-cleaner/privacy.html")!
    static let help = URL(string: "https://teemopower.github.io/agent-cleaner/")!
}

struct Preferences: View {
    @EnvironmentObject private var scout: Scout
    @EnvironmentObject private var till: Till
    @Environment(\.dismiss) private var dismiss
    @State private var showCounter = false
    @AppStorage("nudge.on") private var nudge = false

    var body: some View {
        NavigationStack {
            Form {
                Section("House rules for the agent") {
                    Toggle("Never pick favorites", isOn: $scout.rules.spareStarred)
                    Toggle("Never pick edited photos", isOn: $scout.rules.spareTouchedUp)
                    Stepper("Leave the last \(scout.rules.spareRecentDays) days alone", value: $scout.rules.spareRecentDays, in: 0...60)
                }
                Section("Reminder") {
                    Toggle("Monthly tidy-up reminder", isOn: $nudge)
                        .onChange(of: nudge) { _, on in
                            if on { Task { if !(await Nudge.turnOn()) { nudge = false } } } else { Nudge.turnOff() }
                        }
                }
                Section("Pro") {
                    if till.unlocked {
                        Label("Pro is unlocked on this Apple Account", systemImage: "checkmark.seal.fill").foregroundStyle(Look.pine)
                    } else {
                        Button("See Agent Cleaner Pro") { showCounter = true }
                        Text("Free this month: \(Allowance.left.asSize) left").foregroundStyle(Look.mist)
                    }
                    Button("Restore purchase") { Task { await till.restore() } }
                    if let note = till.note { Text(note).font(.footnote).foregroundStyle(Look.mist) }
                }
                Section("So far") {
                    LabeledContent("Space you have cleared", value: Allowance.lifetimeFreed.asSize)
                }
                Section("About") {
                    Link("Help and contact", destination: Links.help)
                    Link("Privacy policy", destination: Links.privacy)
                    Link("Terms of use", destination: Links.terms)
                    Text("iOS does not let any app clear other apps' caches or memory, so Agent Cleaner never claims to. It works on your photos, videos and contacts.")
                        .font(.footnote).foregroundStyle(Look.mist)
                }
            }
            .navigationTitle("Preferences")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $showCounter) { Counter() }
        }
    }
}
