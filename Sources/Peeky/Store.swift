import Foundation
import ServiceManagement
import PeekyCore

struct Tool: Identifiable {
    let name: String
    var report: Report?
    var id: String { name }
}

@MainActor final class Store: ObservableObject {
    /// 0, the default, means "only when I open Peeky or press Sync now". 15 minutes is the shortest automatic setting on purpose.
    static let choices = [0, 15, 30, 60]
    /// Shortest gap between two syncs, so repeated clicks can't flood the services.
    static let cooldown: TimeInterval = 30
    /// Opening the panel syncs when the numbers are older than this.
    static let fresh: TimeInterval = 5 * 60

    @Published var tools = [Tool(name: "Claude"), Tool(name: "Codex")]
    @Published private(set) var syncing = false
    @Published private(set) var startedAt: Date?
    @Published private(set) var nextSync: Date?
    @Published var minutes: Int { didSet { UserDefaults.standard.set(minutes, forKey: "syncMinutes"); schedule() } }
    @Published private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
    @Published var loginProblem: String?
    var onChange: () -> Void = {}
    private var timer: Timer?
    private var failures = 0

    init() {
        let saved = UserDefaults.standard.object(forKey: "syncMinutes") as? Int
        minutes = saved.flatMap { Self.choices.contains($0) ? $0 : nil } ?? 0
    }

    /// Sets the next automatic sync. When every tool fails the wait doubles, up to 8 times the setting.
    func schedule() {
        timer?.invalidate()
        timer = nil
        nextSync = nil
        guard minutes > 0 else { return }
        let wait = Double(minutes) * 60 * pow(2, Double(min(failures, 3)))
        let t = Timer(timeInterval: wait, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.automaticSync() }
        }
        t.tolerance = 60
        RunLoop.main.add(t, forMode: .common)
        timer = t
        nextSync = t.fireDate
    }

    func canSync(at now: Date = .now) -> Bool {
        !syncing && isOlder(than: Self.cooldown, at: now)
    }

    /// A start time in the future means the clock was set back, which counts as old.
    private func isOlder(than age: TimeInterval, at now: Date = .now) -> Bool {
        guard let startedAt else { return true }
        return !(0..<age).contains(now.timeIntervalSince(startedAt))
    }

    func panelOpened() {
        if isOlder(than: Self.fresh) { sync() }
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
            let installed = fresh.filter(\.isInstalled)
            failures = !installed.isEmpty && installed.allSatisfy { $0.problem != nil } ? failures + 1 : 0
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
