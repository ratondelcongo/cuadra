import AppKit

extension NSImage {
    /// The app icon's three zones, with one filled. A template, so macOS tints it for the menu bar.
    @MainActor static let menuBar: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            func zone(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> NSBezierPath {
                NSBezierPath(
                    roundedRect: NSRect(x: x, y: y, width: width, height: height), xRadius: 1.75, yRadius: 1.75)
            }
            NSColor.black.set()
            for outline in [zone(2, 2.5, 7.5, 13), zone(11.5, 10, 4.5, 5.5)] {
                outline.lineWidth = 1.25
                outline.stroke()
            }
            zone(10.875, 1.875, 5.75, 6.25).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Cuadra"
        return image
    }()
}
