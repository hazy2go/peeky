import Foundation

/// Runs Claude Code's documented `/usage` command and reads its structured report.
/// It is a local command: no prompt reaches a model and no tokens are used.
/// https://code.claude.com/docs/en/agent-sdk/typescript#sdkusagereport
public enum Claude {
    static let arguments = [
        "-p", "/usage", "--output-format", "stream-json", "--verbose",
        "--strict-mcp-config", "--no-session-persistence", "--settings", #"{"disableAllHooks":true}"#,
    ]

    public static func read() -> Report {
        guard let tool = CommandLineTool.find("claude") else { return .notInstalled("Claude Code") }
        let box = Box()
        _ = tool.run(arguments) { line, _ in
            guard let object = json(line) else { return false }
            if let report = parse(object) { box.report = report; return true }
            return object["type"] as? String == "result"
        }
        return box.report ?? Report(problem: "No answer from Claude Code. Is it signed in?")
    }

    /// Returns nil for lines that don't carry the `/usage` answer.
    static func parse(_ object: [String: Any], now: Date = .now) -> Report? {
        guard object["type"] as? String == "assistant" else { return nil }
        guard let usage = object["usage_report"] as? [String: Any] else {
            return Report(problem: "Claude Code sent no plan limits. Update it and sign in with your plan.")
        }
        guard let rates = usage["rate_limits"] as? [String: Any], let rows = rates["limits"] as? [[String: Any]] else {
            return Report(problem: "Claude Code can't get your limits right now")
        }
        var report = Report(syncedAt: now)
        let saved = text(in: object).localizedCaseInsensitiveContains("last-known")
        for (index, row) in rows.enumerated() {
            guard let percent = number(row["percent"]) else { continue }
            let kind = row["kind"] as? String ?? "limit"
            let reported: Level = switch row["severity"] as? String {
            case "critical": .critical
            case "warning": .warning
            default: .normal
            }
            report.limits.append(Limit(id: "\(kind)-\(index)", name: name(kind, row["scope"] as? [String: Any]),
                                       percent: percent, resetsAt: date(row["resets_at"]),
                                       window: saved ? nil : window(kind), // no pace without knowing when it was measured
                                       reported: reported))
        }
        if let extra = rates["extra_usage"] as? [String: Any], extra["is_enabled"] as? Bool == true {
            report.notes.append("Usage credits on" + (number(extra["utilization"]).map { ", \(Format.percent($0)) of limit used" } ?? ""))
        }
        if saved {
            report.problem = "Claude Code sent saved numbers, up to an hour old"
        }
        if report.limits.isEmpty { report.problem = "Claude Code reported no limits" }
        return report
    }

    static func text(in object: [String: Any]) -> String {
        let content = (object["message"] as? [String: Any])?["content"]
        if let text = content as? String { return text }
        return (content as? [[String: Any]] ?? []).compactMap { $0["text"] as? String }.joined(separator: "\n")
    }

    static func name(_ kind: String, _ scope: [String: Any]?) -> String {
        let base = switch kind {
        case "session": "5 hours"
        case "weekly_all", "weekly_scoped": "Week"
        default: kind.replacingOccurrences(of: "_", with: " ").capitalized
        }
        let label = ["model", "surface"].compactMap { (scope?[$0] as? [String: Any])?["display_name"] as? String }.first
        return label.map { "\(base), \($0)" } ?? base
    }

    /// Claude Code sends no window length, only the kind.
    static func window(_ kind: String) -> TimeInterval? {
        switch kind {
        case "session": 5 * 3600
        case "weekly_all", "weekly_scoped": 7 * 86400
        default: nil
        }
    }

    static func date(_ value: Any?) -> Date? {
        guard let text = value as? String else { return nil }
        let f = ISO8601DateFormatter()
        if let date = f.date(from: text) { return unixDate(date.timeIntervalSince1970) }
        f.formatOptions.insert(.withFractionalSeconds)
        return unixDate(f.date(from: text)?.timeIntervalSince1970)
    }
}

/// Holds an answer that is written on a reading thread, possibly after a timeout.
final class Box: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Report?
    var report: Report? {
        get { lock.lock(); defer { lock.unlock() }; return value }
        set { lock.lock(); value = newValue; lock.unlock() }
    }
}

func json(_ line: String) -> [String: Any]? {
    (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any]
}
