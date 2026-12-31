// Peeky: Claude and Codex plan limits in the macOS menu bar.
// It only runs the official command line tools. It never reads logins, tokens or cookies
// and never opens a network connection itself.
import AppKit
import SwiftUI
import PeekyCore

signal(SIGPIPE, SIG_IGN)

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = Store()
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let popover = NSPopover()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let copies = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        if copies.count > 1 { NSApp.terminate(nil); return }
        let host = NSHostingController(rootView: Panel(store: store))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        // A transient popover closes on mouse down and the same click then reopens it, so closing is handled here.
        popover.behavior = .applicationDefined
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.popover.close() }
        }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event } // Escape
            MainActor.assumeIsolated { self?.popover.close() }
            return nil
        }
        item.button?.target = self
        item.button?.action = #selector(toggle)
        store.onChange = { [weak self] in self?.updateTitle() }
        updateTitle()
        // Only redraws the title, so old numbers turn grey. It asks no one.
        let redraw = Timer(timeInterval: 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.updateTitle() } }
        redraw.tolerance = 10
        RunLoop.main.add(redraw, forMode: .common)
        if store.minutes > 0 { store.sync() }
    }

    func applicationDidResignActive(_ notification: Notification) { popover.close() }

    @objc func toggle() {
        guard let button = item.button else { return }
        if popover.isShown { popover.close(); return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        store.panelOpened()
    }

    func updateTitle() {
        let title = NSMutableAttributedString()
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        for tool in store.tools where tool.report?.isInstalled ?? false {
            let top = tool.report?.top
            let color: NSColor = switch top?.level ?? .normal {
            case .normal: tool.report?.isOld() ?? false ? .secondaryLabelColor : .labelColor
            case .warning: .systemOrange
            case .critical: .systemRed
            }
            let gap = title.length > 0 ? "  " : ""
            title.append(NSAttributedString(
                string: "\(gap)\(tool.name) \(top.map { Format.percent($0.percent) } ?? "...")",
                attributes: [.foregroundColor: color, .font: font]))
        }
        if title.length == 0 {
            title.append(NSAttributedString(string: "Peeky", attributes: [.foregroundColor: NSColor.labelColor, .font: font]))
        }
        item.button?.image = menuBarLabel(title)
        item.button?.imagePosition = .imageOnly
        item.button?.setAccessibilityTitle(title.string)
        item.button?.toolTip = "Peeky: the fullest limit of each tool"
    }
}

func printReports() {
    for (name, report) in [("Claude", Claude.read()), ("Codex", Codex.read())] {
        print(name)
        for limit in report.limits {
            let reset = limit.resetsAt.map { ", resets \(Format.moment($0))" } ?? ""
            print("  \(limit.name): \(Format.percent(limit.percent)) used\(reset)")
        }
        (report.notes + [report.problem].compactMap { $0 }).forEach { print("  \($0)") }
    }
}

/// Draws the panel with made-up numbers for the README: `peeky --demo-image file.png [dark]`
@MainActor func drawDemo(to path: String, dark: Bool) {
    let now = Date(timeIntervalSince1970: 1_798_200_000)
    func limit(_ name: String, _ percent: Double, _ hours: Double) -> Limit {
        Limit(id: name, name: name, percent: percent, resetsAt: now.addingTimeInterval(hours * 3600))
    }
    let store = Store()
    store.tools[0].report = Report(limits: [limit("5 hours", 42, 1.6), limit("Week", 78, 61), limit("Week, Fable", 12, 61)], syncedAt: now)
    store.tools[1].report = Report(limits: [limit("5 hours", 93, 0.7), limit("Week", 35, 100)],
                                   notes: ["Free reset available, expires " + Format.moment(now.addingTimeInterval(260_000), now: now)],
                                   plan: "Plus", syncedAt: now)
    NSApplication.shared.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    let view = NSHostingView(rootView: Panel(store: store, fixedNow: now).background(Color(nsColor: .windowBackgroundColor)))
    view.frame.size = view.fittingSize
    let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = view
    view.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: .now + 0.5)
    let scale = 2
    let size = view.bounds.size
    guard let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
                                       bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                       colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
    image.size = size
    view.cacheDisplay(in: view.bounds, to: image)
    try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
}

let arguments = CommandLine.arguments
if arguments.contains("--print") {
    printReports()
} else if let flag = arguments.firstIndex(of: "--demo-image"), arguments.count > flag + 1 {
    MainActor.assumeIsolated { drawDemo(to: arguments[flag + 1], dark: arguments.contains("dark")) }
} else {
    MainActor.assumeIsolated {
        let app = NSApplication.shared, delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
