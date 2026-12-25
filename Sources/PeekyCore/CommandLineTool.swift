import Foundation

/// Finds and runs an official command line tool that the user installed and signed in to themselves.
public struct CommandLineTool: Sendable {
    public let path: String

    static let folders = [
        FileManager.default.homeDirectoryForCurrentUser.path + "/.local/bin",
        "/opt/homebrew/bin", "/usr/local/bin",
    ]

    /// Picks the newest version when a tool is installed more than once.
    public static func find(_ name: String) -> CommandLineTool? {
        let found = folders.map { "\($0)/\(name)" }.filter { FileManager.default.isExecutableFile(atPath: $0) }
        guard found.count > 1 else { return found.first.map(CommandLineTool.init) }
        let versions = found.map { path -> (String, String) in
            var text = ""
            _ = CommandLineTool(path: path).run(["--version"], timeout: 10) { line, _ in text = line; return true }
            return (path, version(in: text))
        }
        return versions.reduce(nil) { best, next -> (String, String)? in
            guard let best else { return next }
            return next.1.compare(best.1, options: .numeric) == .orderedDescending ? next : best
        }.map { CommandLineTool(path: $0.0) }
    }

    static func version(in text: String) -> String {
        text.range(of: #"\d+(\.\d+)+"#, options: .regularExpression).map { String(text[$0]) } ?? "0"
    }

    static func environment(_ base: [String: String]) -> [String: String] {
        // Login and privacy settings stay as the user set them. CLAUDECODE only marks a session started by another session.
        var env = base
        env["CLAUDECODE"] = nil
        env["PATH"] = (folders + ["/usr/bin", "/bin"]).joined(separator: ":")
        return env
    }

    /// Runs the tool and passes each output line to `onLine` until that returns true.
    /// Returns false if the tool ended or timed out first.
    func run(_ arguments: [String], input: [String] = [], keepInputOpen: Bool = false, timeout: TimeInterval = 45,
             onLine: @escaping (String, (String) -> Void) -> Bool) -> Bool {
        let process = Process(), output = Pipe(), stdin = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.environment = Self.environment(ProcessInfo.processInfo.environment)
        // An empty folder, so no project settings are picked up.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("peeky")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        process.currentDirectoryURL = folder
        process.standardOutput = output
        process.standardInput = stdin
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return false }

        let writer = stdin.fileHandleForWriting
        let send: (String) -> Void = { try? writer.write(contentsOf: Data(($0 + "\n").utf8)) }
        input.forEach(send)
        if !keepInputOpen { try? writer.close() }

        let finished = DispatchSemaphore(value: 0)
        let result = Flag()
        DispatchQueue.global(qos: .utility).async {
            var buffer = Data()
            reading: while true {
                let chunk = output.fileHandleForReading.availableData
                if chunk.isEmpty { break }
                buffer.append(chunk)
                if buffer.count > 8_000_000 { break } // no real answer is this long
                while let end = buffer.firstIndex(of: 10) {
                    let line = String(decoding: buffer[buffer.startIndex..<end], as: UTF8.self)
                    buffer = Data(buffer[(end + 1)...])
                    if onLine(line, send) { result.set(); break reading }
                }
            }
            try? output.fileHandleForReading.close()
            finished.signal()
        }
        _ = finished.wait(timeout: .now() + timeout)
        let done = result.isSet
        if keepInputOpen { try? writer.close() }
        if process.isRunning { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5) {
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
        return done
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func set() { lock.lock(); value = true; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
}
