// Draws the app icon: two eyes peeking over a usage bar. Run: swift scripts/icon.swift assets
import AppKit

let folder = CommandLine.arguments.dropFirst().first ?? "assets"

func draw(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform(); t.scale(by: CGFloat(pixels) / 1024); t.concat()
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
    }
    let tile = rect(100, 100, 824, 824, 186)
    NSGradient(starting: NSColor(srgbRed: 0.17, green: 0.20, blue: 0.30, alpha: 1),
               ending: NSColor(srgbRed: 0.08, green: 0.09, blue: 0.15, alpha: 1))!.draw(in: tile, angle: -90)
    // Eyes, with the lower part hidden behind the bar.
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: NSRect(x: 0, y: 452, width: 1024, height: 600)).addClip()
    for x in [300, 540] as [CGFloat] {
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: x, y: 380, width: 184, height: 270)).fill()
        NSColor(srgbRed: 0.08, green: 0.09, blue: 0.15, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: x + 76, y: 462, width: 84, height: 112)).fill()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: x + 118, y: 530, width: 26, height: 30)).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    NSColor(white: 1, alpha: 0.2).setFill()
    rect(212, 348, 600, 104, 52).fill()
    NSColor(srgbRed: 0.25, green: 0.62, blue: 1, alpha: 1).setFill()
    rect(212, 348, 390, 104, 52).fill()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let set = NSTemporaryDirectory() + "Peeky.iconset"
try? FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: URL(fileURLWithPath: "\(set)/icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: URL(fileURLWithPath: "\(set)/icon_\(size)x\(size)@2x.png"))
}
try draw(256).write(to: URL(fileURLWithPath: "\(folder)/icon.png"))
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set, "-o", "\(folder)/Peeky.icns"]
try p.run(); p.waitUntilExit()
exit(p.terminationStatus)
