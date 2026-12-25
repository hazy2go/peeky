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
    public let level: Level

    public init(id: String, name: String, percent: Double, resetsAt: Date?, reported: Level = .normal) {
        self.id = id
        self.name = name
        // Values come from another program, so keep them in a sane range.
        let percent = percent.isFinite ? min(max(percent, 0), 999) : 0
        self.percent = percent
        self.resetsAt = resetsAt
        let own: Level = percent >= 90 ? .critical : percent >= 75 ? .warning : .normal
        level = max(own, reported)
    }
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
        let minutes = Int((date.timeIntervalSince(now) / 60).rounded(.up))
        guard minutes > 0 else { return "Reset time passed, sync to update" }
        let (d, h, m) = (minutes / 1440, minutes / 60 % 24, minutes % 60)
        if d > 0 { return "Resets in \(d)d \(h)h" }
        return h > 0 ? "Resets in \(h)h \(m)m" : "Resets in \(m)m"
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
