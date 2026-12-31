import AppKit
import CuadraCore

/// Draws the zones on the pointer's screen without taking focus or mouse events.
@MainActor
final class OverlayPanel {
    private let panel: NSPanel
    private let view = ZonesView()
    private var shown: DragSession.Overlay?

    init() {
        panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = view
    }

    func render(_ overlay: DragSession.Overlay?, spacing: Spacing) {
        guard overlay != shown else { return }
        shown = overlay
        guard let overlay else {
            panel.orderOut(nil)
            return
        }
        let area = overlay.screen.visibleFrame
        let frames = overlay.layout.windowFrames(in: area, spacing: spacing)
        view.zones = frames.indices.filter { !overlay.selection.contains($0) }.map {
            frames[$0].offsetBy(dx: -area.minX, dy: -area.minY)
        }
        view.selected = overlay.selectedFrame(spacing: spacing)?.offsetBy(dx: -area.minX, dy: -area.minY)
        view.needsDisplay = true
        panel.setFrame(Geometry.flip(area, primaryScreenHeight: Screens.primaryHeight), display: true)
        panel.orderFrontRegardless()
    }
}

private final class ZonesView: NSView {
    var zones: [CGRect] = []
    /// The selected zones are drawn as one, just as the window will end up.
    var selected: CGRect?

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        for zone in zones { draw(zone, active: false) }
        if let selected { draw(selected, active: true) }
    }

    private func draw(_ zone: CGRect, active: Bool) {
        let path = NSBezierPath(roundedRect: zone.insetBy(dx: 1.5, dy: 1.5), xRadius: 12, yRadius: 12)
        path.lineWidth = active ? 3 : 1.5
        NSColor.controlAccentColor.withAlphaComponent(active ? 0.35 : 0.10).setFill()
        path.fill()
        NSColor.controlAccentColor.withAlphaComponent(active ? 1 : 0.5).setStroke()
        path.stroke()
    }
}

@MainActor
enum Screens {
    /// The first in the list is the primary screen, which defines the coordinate origin.
    static var primaryHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }

    static var all: [Screen] {
        NSScreen.screens.map {
            Screen(
                frame: Geometry.flip($0.frame, primaryScreenHeight: primaryHeight),
                visibleFrame: Geometry.flip($0.visibleFrame, primaryScreenHeight: primaryHeight))
        }
    }
}
