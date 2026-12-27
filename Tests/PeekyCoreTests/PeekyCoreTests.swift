import XCTest
@testable import PeekyCore

final class PeekyCoreTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_798_200_000)

    func testClaudeReport() throws {
        let line = #"{"type":"assistant","usage_report":{"session":{},"rate_limits":{"limits":[{"kind":"session","percent":9,"resets_at":"2026-12-25T11:40:00+00:00","scope":null,"severity":"normal"},{"kind":"weekly_scoped","percent":20,"resets_at":null,"scope":{"model":{"display_name":"Fable"},"surface":null},"severity":"critical"}],"extra_usage":{"is_enabled":true,"utilization":12}}}}"#
        let report = try XCTUnwrap(Claude.parse(XCTUnwrap(json(line)), now: now))
        XCTAssertEqual(report.limits.map(\.name), ["5 hours", "Week, Fable"])
        XCTAssertEqual(report.limits[0].resetsAt, Date(timeIntervalSince1970: 1_798_198_800))
        XCTAssertEqual(report.limits[1].level, .critical, "Claude's own severity wins over the percentage")
        XCTAssertEqual(report.notes, ["Usage credits on, 12% of limit used"])
        XCTAssertNil(report.problem)
    }

    func testClaudeWithoutLimits() throws {
        XCTAssertNil(Claude.parse(["type": "system"]))
        XCTAssertNotNil(Claude.parse(["type": "assistant"])?.problem)
        XCTAssertNotNil(Claude.parse(["type": "assistant", "usage_report": ["rate_limits": NSNull()]])?.problem)
    }

    func testCodexReport() throws {
        let line = #"{"id":2,"result":{"rateLimits":{"limitId":"codex","primary":{"usedPercent":0,"windowDurationMins":300,"resetsAt":1798212475},"secondary":{"usedPercent":80,"windowDurationMins":10080,"resetsAt":1798335759},"credits":{"hasCredits":false},"planType":"plus"},"rateLimitsByLimitId":{"codex":{"primary":{"usedPercent":0}},"other":{"limitName":"Spark","primary":{"usedPercent":5,"windowDurationMins":1440}}},"rateLimitResetCredits":{"credits":[{"status":"available","expiresAt":1798262027},{"status":"used","expiresAt":1}]}}}"#
        let report = Codex.parse(try XCTUnwrap(json(line)), now: now)
        XCTAssertEqual(report.limits.map(\.name), ["5 hours", "Week", "Day, Spark"])
        XCTAssertEqual(report.top?.percent, 80)
        XCTAssertEqual(report.limits[1].level, .warning)
        XCTAssertEqual(report.plan, "Plus")
        XCTAssertEqual(report.notes.count, 1)
        XCTAssertNotNil(Codex.parse(["id": 2, "error": [:] as [String: Any]]).problem)
    }

    func testFailedSyncKeepsLastNumbers() {
        let old = Report(limits: [Limit(id: "a", name: "Week", percent: 10, resetsAt: nil)], syncedAt: now)
        let merged = Report(problem: "offline").replacing(old)
        XCTAssertEqual(merged.limits, old.limits)
        XCTAssertEqual(merged.syncedAt, now)
        XCTAssertEqual(merged.problem, "offline")
    }

    func testOldNumbers() {
        let limit = Limit(id: "a", name: "Week", percent: 10, resetsAt: now + 600)
        let report = Report(limits: [limit], syncedAt: now)
        XCTAssertFalse(report.isOld(at: now + 300))
        XCTAssertTrue(report.isOld(at: now + 601), "the limit has reset since")
        XCTAssertTrue(Report(syncedAt: now).isOld(at: now + 3601))
        let saved = #"{"type":"assistant","message":{"content":[{"type":"text","text":"Showing last-known usage"}]},"usage_report":{"rate_limits":{"limits":[{"kind":"session","percent":9}]}}}"#
        XCTAssertNotNil(Claude.parse(json(saved) ?? [:])?.problem)
    }

    func testCodexResetCountWithoutDetails() {
        let line = #"{"id":2,"result":{"rateLimits":{"primary":{"usedPercent":1}},"rateLimitResetCredits":{"availableCount":1,"credits":null}}}"#
        XCTAssertEqual(Codex.parse(json(line) ?? [:]).notes, ["Free reset available"])
    }

    func testCountdown() {
        XCTAssertEqual(Format.countdown(to: now + 5400, now: now), "Resets in 1h 30m")
        XCTAssertEqual(Format.countdown(to: now + 90_000, now: now), "Resets in 1d 1h")
        XCTAssertEqual(Format.countdown(to: now - 1, now: now), "Reset time passed, sync to update")
    }

    func testPace() {
        let hour = 3600.0, week = 168 * hour
        func text(_ percent: Double, resetsIn hours: Double, window: TimeInterval? = 168 * 3600, later: Double = 0) -> String? {
            Limit(id: "a", name: "Week", percent: percent, resetsAt: now + hours * hour, window: window)
                .pace(measured: now).map { Format.pace($0, now: now + later * hour) }
        }
        XCTAssertEqual(text(13, resetsIn: 84), "37% in reserve · Lasts until reset")
        XCTAssertEqual(text(0, resetsIn: 84), "50% in reserve · Lasts until reset")
        XCTAssertEqual(text(50, resetsIn: 84), "On pace · Lasts until reset")
        XCTAssertEqual(text(75, resetsIn: 84), "25% behind · Runs out in 1d 4h")
        XCTAssertEqual(text(75, resetsIn: 84, later: 20), "25% behind · Runs out in 8h 0m", "the estimate stays put while the clock runs")
        XCTAssertEqual(text(75, resetsIn: 84, later: 30), "25% behind · Likely used up by now")
        XCTAssertEqual(text(100, resetsIn: 84), "50% behind · Used up")
        XCTAssertEqual(text(100, resetsIn: 0.1), "Used up")
        XCTAssertNil(text(2, resetsIn: 167), "too early to tell")
        XCTAssertNil(text(50, resetsIn: -1), "already reset")
        XCTAssertNil(text(50, resetsIn: 200), "the reset is further away than the window is long")
        XCTAssertNil(text(50, resetsIn: 84, window: nil))
        XCTAssertNil(text(50, resetsIn: 84, window: 1e300))
        XCTAssertNil(Limit(id: "a", name: "a", percent: 5, resetsAt: nil, window: week).pace(measured: now))
    }

    func testWindowLengths() throws {
        func windows(_ text: String) throws -> [TimeInterval?] {
            let line = #"{"type":"assistant","message":{"content":"\#(text)"},"usage_report":{"rate_limits":{"limits":[{"kind":"session","percent":1},{"kind":"weekly_all","percent":1},{"kind":"weekly_scoped","percent":1},{"kind":"new","percent":1}]}}}"#
            return try XCTUnwrap(Claude.parse(XCTUnwrap(json(line)), now: now)).limits.map(\.window)
        }
        XCTAssertEqual(try windows("Usage"), [18_000, 604_800, 604_800, nil])
        XCTAssertEqual(try windows("Showing last-known usage"), [nil, nil, nil, nil], "no pace from numbers of unknown age")
        let codex = #"{"id":2,"result":{"rateLimits":{"primary":{"usedPercent":21,"windowDurationMins":43200},"secondary":{"usedPercent":1}}}}"#
        XCTAssertEqual(Codex.parse(try XCTUnwrap(json(codex)), now: now).limits.map(\.window), [2_592_000, nil])
    }

    func testVersionsAndEnvironment() {
        XCTAssertEqual(CommandLineTool.version(in: "codex-cli 0.179.0"), "0.179.0")
        XCTAssertEqual("0.179.0".compare("0.39.0", options: .numeric), .orderedDescending)
        let env = CommandLineTool.environment(["ANTHROPIC_API_KEY": "x", "CLAUDECODE": "1", "CLAUDE_CONFIG_DIR": "/a", "HOME": "/b"])
        XCTAssertEqual(env["ANTHROPIC_API_KEY"], "x", "login settings are left alone")
        XCTAssertNil(env["CLAUDECODE"])
        XCTAssertEqual(env["CLAUDE_CONFIG_DIR"], "/a")
    }

    func testOddValuesAreSafe() {
        XCTAssertEqual(Limit(id: "a", name: "a", percent: 1e300, resetsAt: nil).percent, 999)
        XCTAssertEqual(Limit(id: "a", name: "a", percent: -5, resetsAt: nil).percent, 0)
        XCTAssertEqual(Limit(id: "a", name: "a", percent: .nan, resetsAt: nil).percent, 0)
        XCTAssertNil(unixDate(1e300))
        XCTAssertEqual(Codex.windowName(1e300), "Limit")
        XCTAssertNil(json("not json"))
        XCTAssertEqual(Format.percent(1e300), "999%")
        XCTAssertEqual(Format.percent(.nan), "?")
        let line = #"{"type":"assistant","usage_report":{"rate_limits":{"limits":[],"extra_usage":{"is_enabled":true,"utilization":1e300}}}}"#
        XCTAssertEqual(Claude.parse(json(line) ?? [:])?.notes, ["Usage credits on, 999% of limit used"])
    }

    func testTimeout() {
        let start = Date()
        XCTAssertFalse(CommandLineTool(path: "/bin/sleep").run(["20"], timeout: 1) { _, _ in true })
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
    }
}
