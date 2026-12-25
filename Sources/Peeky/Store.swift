import Foundation
import ServiceManagement
import PeekyCore

struct Tool: Identifiable {
    let name: String
    var report: Report?
    var id: String { name }
}

@MainActor final class Store: ObservableObject {
    /// 0 means "only when I press Sync now". 15 minutes is the shortest automatic setting on purpose.
    static let choices = [0, 15, 30, 60]
    /// Shortest gap between two syncs, so repeated clicks can't flood the services.
    static let cooldown: TimeInterval = 30

    @Published var tools = [Tool(name: "Claude"), Tool(name: "Codex")]
    @Published private(set) var syncing = false
    @Published private(set) var startedAt: Date?
    @Published var minutes: Int { didSet { UserDefaults.standard.set(minutes, forKey: "syncMinutes"); schedule() } }
    @Published private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
    @Published var loginProblem: String?
    var onChange: () -> Void = {}
    private var timer: Timer?
    private var failures = 0

    init() {
        let saved = UserDefaults.standard.object(forKey: "syncMinutes") as? Int
        minutes = saved.flatMap { Self.choices.contains($0) ? $0 : nil } ?? 15
    }

    /// Sets the next automatic sync. After failures the wait doubles, up to 8 times the setting.
    func schedule() {
        timer?.invalidate()
        timer = nil
        guard minutes > 0 else { return }
        let wait = Double(minutes) * 60 * pow(2, Double(min(failures, 3)))
        let t = Timer(timeInterval: wait, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.automaticSync() }
        }
        t.tolerance = 60
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func canSync(at now: Date = .now) -> Bool {
        !syncing && (startedAt.map { now.timeIntervalSince($0) >= Self.cooldown } ?? true)
    }

    private func automaticSync() {
        if canSync() { sync() } else { schedule() }
    }

    func sync() {
        guard canSync() else { return }
        syncing = true
        startedAt = .now
        Task {
            async let claude = Self.background { Claude.read() }
            async let codex = Self.background { Codex.read() }
            let fresh = await [claude, codex]
            for (i, report) in fresh.enumerated() { tools[i].report = report.replacing(tools[i].report) }
            failures = fresh.contains { $0.isInstalled && $0.problem != nil } ? failures + 1 : 0
            syncing = false
            schedule()
            onChange()
        }
    }

    private static func background(_ work: @escaping @Sendable () -> Report) async -> Report {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .utility).async { done.resume(returning: work()) }
        }
    }

    func setLogin(_ on: Bool) {
        loginProblem = nil
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { loginProblem = error.localizedDescription }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
