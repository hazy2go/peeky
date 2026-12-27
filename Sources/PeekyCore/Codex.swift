import Foundation

/// Asks Codex's own app-server for `account/rateLimits/read`.
/// https://github.com/openai/codex/blob/main/codex-rs/app-server/README.md
public enum Codex {
    public static func read() -> Report {
        guard let tool = CommandLineTool.find("codex") else { return .notInstalled("Codex") }
        let box = Box()
        let hello = #"{"id":1,"method":"initialize","params":{"clientInfo":{"name":"peeky","title":"Peeky","version":"1.0.0"}}}"#
        _ = tool.run(["app-server"], input: [hello], keepInputOpen: true) { line, send in
            guard let object = json(line), let id = number(object["id"]) else { return false }
            if id == 1 {
                send(#"{"method":"initialized"}"#)
                send(#"{"id":2,"method":"account/rateLimits/read"}"#)
                return false
            }
            guard id == 2 else { return false }
            box.report = parse(object)
            return true
        }
        return box.report ?? Report(problem: "No answer from Codex")
    }

    static func parse(_ object: [String: Any], now: Date = .now) -> Report {
        guard let result = object["result"] as? [String: Any] else {
            return Report(problem: "Codex sent no limits. Is it signed in with your plan?")
        }
        let main = result["rateLimits"] as? [String: Any] ?? [:]
        let mainID = main["limitId"] as? String ?? "codex"
        var report = Report(syncedAt: now)
        report.plan = (main["planType"] as? String).map { $0.capitalized }

        var groups = [(mainID, main)]
        let others = result["rateLimitsByLimitId"] as? [String: Any] ?? [:]
        for key in others.keys.sorted() where key != mainID {
            if let group = others[key] as? [String: Any] { groups.append((key, group)) }
        }
        for (id, group) in groups {
            for key in ["primary", "secondary"] {
                guard let window = group[key] as? [String: Any], let percent = number(window["usedPercent"]) else { continue }
                let minutes = number(window["windowDurationMins"])
                let base = windowName(minutes)
                let name = id == mainID ? base : "\(base), \(group["limitName"] as? String ?? id)"
                report.limits.append(Limit(id: "\(id)-\(key)", name: name, percent: percent,
                                           resetsAt: unixDate(window["resetsAt"]), window: minutes.map { $0 * 60 }))
            }
        }

        if let credits = main["credits"] as? [String: Any], credits["hasCredits"] as? Bool == true {
            let unlimited = credits["unlimited"] as? Bool == true
            report.notes.append("Credits: " + (unlimited ? "unlimited" : credits["balance"] as? String ?? "available"))
        }
        let credits = result["rateLimitResetCredits"] as? [String: Any]
        let resets = (credits?["credits"] as? [[String: Any]] ?? []).filter { $0["status"] as? String == "available" }
        if resets.isEmpty, let count = number(credits?["availableCount"]), count > 0 { report.notes.append("Free reset available") }
        for reset in resets {
            let expiry = unixDate(reset["expiresAt"]).map { ", expires " + Format.moment($0, now: now) }
            report.notes.append("Free reset available" + (expiry ?? ""))
        }
        if report.limits.isEmpty { report.problem = "Codex reported no limits" }
        return report
    }

    static func windowName(_ minutes: Double?) -> String {
        guard let minutes, (1...1e6).contains(minutes) else { return "Limit" }
        switch Int(minutes) {
        case 10080: return "Week"
        case 1440: return "Day"
        case let m where m % 1440 == 0: return "\(m / 1440) days"
        case let m where m % 60 == 0: return m == 60 ? "1 hour" : "\(m / 60) hours"
        case let m: return "\(m) minutes"
        }
    }
}
