import CoreGraphics

/// All of `CuadraCore` uses the Accessibility and CoreGraphics coordinate system: origin at the
/// top-left corner of the primary screen, with `y` pointing down.
public struct Screen: Equatable, Sendable {
    public var frame: CGRect
    /// Excludes the menu bar and the Dock.
    public var visibleFrame: CGRect

    public init(frame: CGRect, visibleFrame: CGRect) {
        self.frame = frame
        self.visibleFrame = visibleFrame
    }
}

public enum Geometry {
    /// Converts between AppKit (bottom-left origin) and Accessibility. It is its own inverse.
    public static func flip(_ rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Origin for a window that refused the zone's size: aligned with the zone, but kept on
    /// screen if it fits.
    public static func fallbackOrigin(size: CGSize, zone: CGRect, visible: CGRect) -> CGPoint {
        CGPoint(
            x: max(visible.minX, min(zone.minX, visible.maxX - size.width)),
            y: max(visible.minY, min(zone.minY, visible.maxY - size.height))
        )
    }

    /// Frame when restoring the original size: the pointer keeps its relative position on the
    /// title bar, so the window doesn't jump away from where it was dropped.
    public static func restoredFrame(size: CGSize, current: CGRect, pointer: CGPoint, visible: CGRect) -> CGRect {
        let fraction = min(max((pointer.x - current.minX) / max(current.width, 1), 0), 1)
        let wanted = CGRect(
            origin: CGPoint(x: (pointer.x - size.width * fraction).rounded(), y: current.minY), size: size)
        return CGRect(origin: fallbackOrigin(size: size, zone: wanted, visible: visible), size: size)
    }

    public static func isClose(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 2) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }
}
