import AppKit

/// The menu bar text on a solid dark background, so it stays readable on any wallpaper.
/// The colors are fixed because the menu bar can be see-through in both light and dark mode.
func menuBarLabel(_ text: NSAttributedString) -> NSImage {
    let textSize = text.size()
    let size = NSSize(width: ceil(textSize.width) + 14, height: 18)
    let image = NSImage(size: size, flipped: false) { rect in
        NSAppearance(named: .darkAqua)?.performAsCurrentDrawingAppearance {
            NSColor(white: 0.11, alpha: 1).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5).fill()
            text.draw(at: NSPoint(x: (rect.width - textSize.width) / 2, y: (rect.height - textSize.height) / 2))
        }
        return true
    }
    image.isTemplate = false
    return image
}
