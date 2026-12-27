import AppKit
import PeekyCore

/// The menu bar text: each tool's logo and its fullest limit.
struct MenuTitle {
    let text: NSAttributedString
    /// The same for VoiceOver, which can't read a logo.
    let spoken: String

    init(_ tools: [Tool], now: Date = .now) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let text = NSMutableAttributedString()
        var spoken: [String] = []
        for tool in tools where tool.report?.isInstalled ?? false {
            let top = tool.report?.top
            let plain: NSColor = tool.report?.isOld(at: now) ?? false ? .secondaryLabelColor : .labelColor
            let color: NSColor = switch top?.level ?? .normal {
            case .normal: plain
            case .warning: .systemOrange
            case .critical: .systemRed
            }
            let value = top.map { Format.percent($0.percent) } ?? "..."
            if text.length > 0 { text.append(NSAttributedString(string: "  ", attributes: [.font: font])) }
            if let logo = Logo.image(tool.name, color: plain) {
                let attachment = NSTextAttachment()
                attachment.image = logo
                attachment.bounds = NSRect(x: 0, y: (font.capHeight - logo.size.height) / 2, width: logo.size.width, height: logo.size.height)
                text.append(NSAttributedString(attachment: attachment))
            } else {
                text.append(NSAttributedString(string: tool.name, attributes: [.foregroundColor: plain, .font: font]))
            }
            text.append(NSAttributedString(string: " \(value)", attributes: [.foregroundColor: color, .font: font]))
            spoken.append("\(tool.name) \(value)")
        }
        if text.length == 0 { text.append(NSAttributedString(string: "Peeky")) }
        self.text = text
        self.spoken = spoken.isEmpty ? "Peeky" : spoken.joined(separator: ", ")
    }
}

/// The tools' logos in one color, only to say whose number follows. They belong to Anthropic and OpenAI.
/// Drawings from Lobe Icons 1.107.0, see docs/THIRD-PARTY.md.
enum Logo {
    /// Drawn when shown, so `color` follows a light or dark menu bar.
    static func image(_ name: String, color: NSColor, side: CGFloat = 14) -> NSImage? {
        guard let path = paths[name], let shape = NSImage(data: Data("""
            <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill-rule="evenodd" clip-rule="evenodd" d="\(path)"/></svg>
            """.utf8)) else { return nil }
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { box in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            // The layer keeps the fill from coloring what is already behind the logo.
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            shape.draw(in: box)
            color.set()
            box.fill(using: .sourceIn)
            context.endTransparencyLayer()
            return true
        }
        image.cacheMode = .never
        return image
    }

    /// Arc flags are written apart ("0 0 1 3", not "0 013"), because macOS misreads the short form.
    private static let paths = [
        "Claude": "M4.709 15.955l4.72 -2.647l.08 -.23l-.08 -.128H9.2l-.79 -.048l-2.698 -.073l-2.339 -.097l-2.266 -.122l-.571 -.121L0 11.784l.055 -.352l.48 -.321l.686 .06l1.52 .103l2.278 .158l1.652 .097l2.449 .255h.389l.055 -.157l-.134 -.098l-.103 -.097l-2.358 -1.596l-2.552 -1.688l-1.336 -.972l-.724 -.491l-.364 -.462l-.158 -1.008l.656 -.722l.881 .06l.225 .061l.893 .686l1.908 1.476l2.491 1.833l.365 .304l.145 -.103l.019 -.073l-.164 -.274l-1.355 -2.446l-1.446 -2.49l-.644 -1.032l-.17 -.619a2.97 2.97 0 0 1 -.104 -.729L6.283 .134L6.696 0l.996 .134l.42 .364l.62 1.414l1.002 2.229l1.555 3.03l.456 .898l.243 .832l.091 .255h.158V9.01l.128 -1.706l.237 -2.095l.23 -2.695l.08 -.76l.376 -.91l.747 -.492l.584 .28l.48 .685l-.067 .444l-.286 1.851l-.559 2.903l-.364 1.942h.212l.243 -.242l.985 -1.306l1.652 -2.064l.73 -.82l.85 -.904l.547 -.431h1.033l.76 1.129l-.34 1.166l-1.064 1.347l-.881 1.142l-1.264 1.7l-.79 1.36l.073 .11l.188 -.02l2.856 -.606l1.543 -.28l1.841 -.315l.833 .388l.091 .395l-.328 .807l-1.969 .486l-2.309 .462l-3.439 .813l-.042 .03l.049 .061l1.549 .146l.662 .036h1.622l3.02 .225l.79 .522l.474 .638l-.079 .485l-1.215 .62l-1.64 -.389l-3.829 -.91l-1.312 -.329h-.182v.11l1.093 1.068l2.006 1.81l2.509 2.33l.127 .578l-.322 .455l-.34 -.049l-2.205 -1.657l-.851 -.747l-1.926 -1.62h-.128v.17l.444 .649l2.345 3.521l.122 1.08l-.17 .353l-.608 .213l-.668 -.122l-1.374 -1.925l-1.415 -2.167l-1.143 -1.943l-.14 .08l-.674 7.254l-.316 .37l-.729 .28l-.607 -.461l-.322 -.747l.322 -1.476l.389 -1.924l.315 -1.53l.286 -1.9l.17 -.632l-.012 -.042l-.14 .018l-1.434 1.967l-2.18 2.945l-1.726 1.845l-.414 .164l-.717 -.37l.067 -.662l.401 -.589l2.388 -3.036l1.44 -1.882l.93 -1.086l-.006 -.158h-.055L4.132 18.56l-1.13 .146l-.487 -.456l.061 -.746l.231 -.243l1.908 -1.312l-.006 .006z",
        "Codex": "M8.086 .457a6.105 6.105 0 0 1 3.046 -.415c1.333 .153 2.521 .72 3.564 1.7a.117 .117 0 0 0 .107 .029c1.408 -.346 2.762 -.224 4.061 .366l.063 .03l.154 .076c1.357 .703 2.33 1.77 2.918 3.198c.278 .679 .418 1.388 .421 2.126a5.655 5.655 0 0 1 -.18 1.631a.167 .167 0 0 0 .04 .155a5.982 5.982 0 0 1 1.578 2.891c.385 1.901 -.01 3.615 -1.183 5.14l-.182 .22a6.063 6.063 0 0 1 -2.934 1.851a.162 .162 0 0 0 -.108 .102c-.255 .736 -.511 1.364 -.987 1.992c-1.199 1.582 -2.962 2.462 -4.948 2.451c-1.583 -.008 -2.986 -.587 -4.21 -1.736a.145 .145 0 0 0 -.14 -.032c-.518 .167 -1.04 .191 -1.604 .185a5.924 5.924 0 0 1 -2.595 -.622a6.058 6.058 0 0 1 -2.146 -1.781c-.203 -.269 -.404 -.522 -.551 -.821a7.74 7.74 0 0 1 -.495 -1.283a6.11 6.11 0 0 1 -.017 -3.064a.166 .166 0 0 0 .008 -.074a.115 .115 0 0 0 -.037 -.064a5.958 5.958 0 0 1 -1.38 -2.202a5.196 5.196 0 0 1 -.333 -1.589a6.915 6.915 0 0 1 .188 -2.132c.45 -1.484 1.309 -2.648 2.577 -3.493c.282 -.188 .55 -.334 .802 -.438c.286 -.12 .573 -.22 .861 -.304a.129 .129 0 0 0 .087 -.087A6.016 6.016 0 0 1 5.635 2.31C6.315 1.464 7.132 .846 8.086 .457zm-.804 7.85a.848 .848 0 0 0 -1.473 .842l1.694 2.965l-1.688 2.848a.849 .849 0 0 0 1.46 .864l1.94 -3.272a.849 .849 0 0 0 .007 -.854l-1.94 -3.393zm5.446 6.24a.849 .849 0 0 0 0 1.695h4.848a.849 .849 0 0 0 0 -1.696h-4.848z",
    ]
}
