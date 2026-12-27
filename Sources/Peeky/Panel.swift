import SwiftUI
import PeekyCore

extension Level {
    var color: Color {
        switch self {
        case .normal: .accentColor
        case .warning: .orange
        case .critical: .red
        }
    }
}

struct Panel: View {
    @ObservedObject var store: Store
    var fixedNow: Date?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            let now = fixedNow ?? context.date
            VStack(alignment: .leading, spacing: 12) {
                header(now)
                ForEach(store.tools) { Card(tool: $0, syncing: store.syncing, now: now) }
                if let problem = store.loginProblem {
                    Text(problem).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                }
                footer(now)
            }
            .padding(14)
            .frame(width: 320)
        }
    }

    private func header(_ now: Date) -> some View {
        HStack {
            Text("Peeky").font(.title3.weight(.semibold))
            Spacer()
            Button { store.sync() } label: {
                HStack(spacing: 5) {
                    if store.syncing { ProgressView().controlSize(.mini) } else { Image(systemName: "arrow.clockwise") }
                    Text(store.syncing ? "Syncing" : "Sync now")
                }
            }
            .disabled(!store.canSync(at: now))
            .keyboardShortcut("r")
            .help("Sync now (Command R). Available again 30 seconds after the last sync.")
        }
    }

    private func footer(_ now: Date) -> some View {
        HStack {
            Text(store.nextSync.map { "Next sync \(Format.moment($0, now: now))" } ?? "Syncs only when you open or ask")
                .font(.caption).foregroundStyle(.secondary)
            Spacer()
            Menu {
                Picker("Automatic sync", selection: $store.minutes) {
                    ForEach(Store.choices, id: \.self) { Text($0 == 0 ? "Off" : "Every \($0) minutes").tag($0) }
                }
                Toggle("Start at login", isOn: Binding(get: { store.opensAtLogin }, set: { store.setLogin($0) }))
                Divider()
                Link("Peeky on GitHub", destination: URL(string: "https://github.com/hazy2go/peeky")!)
                Button("Quit Peeky") { NSApp.terminate(nil) }.keyboardShortcut("q")
            } label: { Image(systemName: "gearshape") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel("Settings")
        }
    }
}

struct Card: View {
    let tool: Tool
    let syncing: Bool
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline) {
                Text(tool.name).font(.headline)
                if let plan = tool.report?.plan { Text(plan).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                if let synced = tool.report?.syncedAt {
                    Text("Synced \(Format.moment(synced, now: now))").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let report = tool.report {
                ForEach(report.limits) { Meter(limit: $0, syncedAt: report.syncedAt, now: now) }
                ForEach(report.notes, id: \.self) { note in
                    Label(note, systemImage: note.hasPrefix("Free reset") ? "gift" : "creditcard").font(.caption).lineLimit(2)
                }
                if let problem = report.problem {
                    Label(problem, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(report.isInstalled ? Color.orange : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(syncing ? "Asking \(tool.name)" : "Not synced yet").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct Meter: View {
    let limit: Limit
    let syncedAt: Date?
    let now: Date

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(limit.name).lineLimit(1).truncationMode(.tail)
                Spacer()
                Text("\(Format.percent(limit.percent)) used").monospacedDigit().fontWeight(.medium)
                    .foregroundStyle(limit.level == .normal ? Color.primary : limit.level.color)
            }
            .font(.callout)
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(limit.level.color)
                        .frame(width: limit.percent > 0 ? max(6, box.size.width * min(limit.percent, 100) / 100) : 0)
                }
            }
            .frame(height: 6)
            if let reset = limit.resetsAt {
                HStack {
                    Text(Format.countdown(to: reset, now: now))
                    Spacer()
                    if reset > now { Text(Format.moment(reset, now: now)) }
                }
                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                if reset > now, let pace = syncedAt.flatMap({ limit.pace(measured: $0) }) {
                    Text(Format.pace(pace, now: now))
                        .font(.caption).foregroundStyle(pace.lasts ? Color.secondary : Color.orange).monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .help("Compares what you used with an even spread until the reset. An estimate from your average so far.")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
