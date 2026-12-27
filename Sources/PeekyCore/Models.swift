import Foundation

public enum Level: Int, Comparable, Sendable {
    case normal, warning, critical
    public static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
}

/// One usage meter, such as the 5 hour window or the weekly limit.
public struct Limit: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let percent: Double
    public let resetsAt: Date?
    /// Length of the whole window in seconds, if known.
    public let window: TimeInterval?
    public let level: Level

    public init(id: String, name: String, percent: Double, resetsAt: Date?, window: TimeInterval? = nil, reported: Level = .normal) {
        self.id = id
        self.name = name
        // Values come from another program, so keep them in a sane range.
        let percent = percent.isFinite ? min(max(percent, 0), 999) : 0
        self.percent = percent
        self.resetsAt = resetsAt
        self.window = window.flatMap { (60...6e7).contains($0) ? $0 : nil }
        let own: Level = percent >= 90 ? .critical : percent >= 75 ? .warning : .normal
        level = max(own, reported)
    }

    /// Compares use with an even spread over the window. `measured` is when the percentage was read, not the time now,
    /// because old numbers next to a later clock would look better than they are.
    /// Nil when the window is unknown or has barely started, as a few minutes say nothing about the rest.
    public func pace(measured: Date) -> Pace? {
        guard let window, let resetsAt else { return nil }
        let elapsed = window - resetsAt.timeIntervalSince(measured)
        guard elapsed >= window * 0.03, elapsed < window else { return nil }
        let behind = Int((percent - elapsed / window * 100).rounded())
        if percent >= 100 { return Pace(behind: max(behind, 0), isUsedUp: true, runsOutAt: nil) }
        return Pace(behind: behind, isUsedUp: false, runsOutAt: behind > 0 ? measured + elapsed * (100 - percent) / percent : nil)
    }
}

/// How use compares with an even spread over the window.
public struct Pace: Equatable, Sendable {
    /// Percentage points used beyond the even spread. Below zero, that much is in reserve.
    public let behind: Int
    public let isUsedUp: Bool
    /// When the rest is used up at the average speed so far. Nil if it lasts until the reset or is already gone.
    public let runsOutAt: Date?
    public var lasts: Bool { !isUsedUp && runsOutAt == nil }
}

/// What one tool reported. A failed sync keeps the last good limits and adds `problem`.
public struct Report: Equatable, Sendable {
    public var limits: [Limit]
    public var notes: [String]
    public var plan: String?
    public var problem: String?
    public var syncedAt: Date?
    public var isInstalled = true

    public init(limits: [Limit] = [], notes: [String] = [], plan: String? = nil, problem: String? = nil, syncedAt: Date? = nil) {
        self.limits = limits
        self.notes = notes
        self.plan = plan
        self.problem = problem
        self.syncedAt = syncedAt
    }

    static func notInstalled(_ name: String) -> Report {
        var report = Report(problem: "\(name) is not installed on this Mac")
        report.isInstalled = false
        return report
    }

    /// The fullest limit, used for the menu bar number.
    public var top: Limit? { limits.max { $0.percent < $1.percent } }

    /// True after an hour, or once a shown limit has reset since the sync.
    public func isOld(at now: Date = .now) -> Bool {
        guard let syncedAt else { return false }
        return !(0..<3600).contains(now.timeIntervalSince(syncedAt)) || limits.contains { $0.resetsAt.map { $0 <= now } ?? false }
    }

    public func replacing(_ old: Report?) -> Report {
        guard isInstalled, problem != nil, limits.isEmpty, let old, !old.limits.isEmpty else { return self }
        var kept = old
        kept.problem = problem
        return kept
    }
}

public enum Format {
    public static func moment(_ date: Date, now: Date = .now) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.dateFormat = Calendar.current.isDate(date, inSameDayAs: now) ? "HH:mm" : "EEE d MMM, HH:mm"
        return f.string(from: date)
    }

    public static func countdown(to date: Date, now: Date = .now) -> String {
        duration(from: now, to: date).map { "Resets in \($0)" } ?? "Reset time passed, sync to update"
    }

    public static func pace(_ pace: Pace, now: Date = .now) -> String {
        let quota = pace.behind > 0 ? "\(pace.behind)% behind" : pace.behind < 0 ? "\(-pace.behind)% in reserve" : "On pace"
        if pace.isUsedUp { return pace.behind > 0 ? "\(quota) · Used up" : "Used up" }
        guard let end = pace.runsOutAt else { return "\(quota) · Lasts until reset" }
        return "\(quota) · " + (duration(from: now, to: end).map { "Runs out in \($0)" } ?? "Likely used up by now")
    }

    /// Nil once `end` has passed.
    static func duration(from now: Date, to end: Date) -> String? {
        let minutes = Int((end.timeIntervalSince(now) / 60).rounded(.up))
        guard minutes > 0 else { return nil }
        let (d, h, m) = (minutes / 1440, minutes / 60 % 24, minutes % 60)
        if d > 0 { return "\(d)d \(h)h" }
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }

    public static func percent(_ value: Double) -> String {
        value.isFinite ? "\(Int(min(max(value, 0), 999).rounded()))%" : "?"
    }
}

func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }

/// Unix seconds to a date. Anything outside 2001 to 2100 is not a real reset time.
func unixDate(_ value: Any?) -> Date? {
    number(value).flatMap { (1e9...4.1e9).contains($0) ? Date(timeIntervalSince1970: $0) : nil }
}
