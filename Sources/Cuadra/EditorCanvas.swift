import AppKit
import CuadraCore

/// Full-size canvas: click splits a zone, drag moves a line, double-click evens out the parts.
final class EditorCanvas: NSView {
    private struct Preview: Equatable {
        var path: Region.Path
        var axis: Axis
        var ratio: CGFloat
        var region: CGRect
    }

    private let model: EditorModel
    private let grabDistance: CGFloat = 7
    private var hovered: Region.Divider?
    private var preview: Preview?
    private var dragging: Region.Path?
    /// Region when the drag began. Always computing from it avoids accumulating rounding errors.
    private var dragOrigin = Region.zone
    var onSave: () -> Void = {}
    var onCancel: () -> Void = {}

    init(model: EditorModel, frame: NSRect) {
        self.model = model
        super.init(frame: frame)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        )
        observeModel()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var area: CGRect { model.spacing.grid(in: bounds) }
    private var dividers: [Region.Divider] { model.region.dividers(in: area) }

    /// Redraws when the toolbar changes the key or axis, or undoes.
    private func observeModel() {
        withObservationTracking {
            _ = (model.config, model.modifier, model.axis)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.needsDisplay = true
                self?.observeModel()
            }
        }
    }

    // MARK: Mouse

    private func point(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

    private func divider(at p: CGPoint) -> Region.Divider? {
        func distance(_ d: Region.Divider) -> CGFloat { abs((d.axis == .columns ? p.x : p.y) - d.position) }
        return
            dividers
            .filter { $0.region.insetBy(dx: -1, dy: -1).contains(p) && distance($0) <= grabDistance }
            .min { distance($0) < distance($1) }
    }

    /// Other lines on the same axis, plus the common fractions of the whole screen.
    private func guides(_ axis: Axis, except path: Region.Path?) -> [CGFloat] {
        let start = axis == .columns ? area.minX : area.minY
        let length = axis == .columns ? area.width : area.height
        return dividers.filter { $0.axis == axis && $0.path != path }.map(\.position)
            + DividerSnap.fractions.map { start + length * $0 }
    }

    private func hover(_ p: CGPoint, flags: NSEvent.ModifierFlags) {
        hovered = divider(at: p)
        preview = nil
        if hovered == nil, let zone = model.region.zones(in: area).first(where: { $0.rect.contains(p) }) {
            let axis = flags.contains(.shift) ? model.axis.other : model.axis
            preview = DividerSnap.ratio(
                at: axis == .columns ? p.x : p.y, axis: axis, region: zone.rect,
                guides: guides(axis, except: nil)
            )
            .map { Preview(path: zone.path, axis: axis, ratio: $0, region: zone.rect) }
        }
        switch hovered?.axis {
        case .columns: NSCursor.resizeLeftRight.set()
        case .rows: NSCursor.resizeUpDown.set()
        case nil: NSCursor.crosshair.set()
        }
        needsDisplay = true
    }

    override func mouseMoved(with event: NSEvent) { hover(point(event), flags: event.modifierFlags) }

    override func mouseExited(with event: NSEvent) {
        guard dragging == nil else { return }
        hovered = nil
        preview = nil
        NSCursor.arrow.set()
        needsDisplay = true
    }

    override func flagsChanged(with event: NSEvent) {
        guard dragging == nil, let window else { return }
        hover(convert(window.mouseLocationOutsideOfEventStream, from: nil), flags: event.modifierFlags)
    }

    override func mouseDown(with event: NSEvent) {
        let p = point(event)
        hover(p, flags: event.modifierFlags)
        if let hovered {
            if event.clickCount == 2 {
                model.change(model.region.distributing(hovered.path))
                hover(p, flags: event.modifierFlags)
            } else {
                model.checkpoint()
                dragging = hovered.path
                dragOrigin = model.region
            }
        } else if event.clickCount == 1, let preview {
            model.change(model.region.splitting(preview.path, preview.axis, ratio: preview.ratio))
            // Dragging on without releasing adjusts the new line, within the same undo step.
            dragging = preview.path
            dragOrigin = model.region
            self.preview = nil
        }
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let path = dragging, let line = dividers.first(where: { $0.path == path }),
            let limits = dragOrigin.limits(ofDivider: path, in: area)
        else { return }
        let p = point(event)
        if let ratio = DividerSnap.ratio(
            at: line.axis == .columns ? p.x : p.y, axis: line.axis, region: line.region,
            guides: guides(line.axis, except: path), limits: limits)
        {
            model.set(dragOrigin.movingDivider(path, to: ratio, in: area))
        }
        hovered = dividers.first { $0.path == path }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard dragging != nil else { return }
        dragging = nil
        model.dropUnchangedCheckpoint()
        hover(point(event), flags: event.modifierFlags)
    }

    override func rightMouseDown(with event: NSEvent) {
        hover(point(event), flags: event.modifierFlags)
        removeHovered()
    }

    private func removeHovered() {
        guard dragging == nil, let hovered else { return }
        model.change(model.region.removingDivider(hovered.path))
        self.hovered = nil
        needsDisplay = true
    }

    // MARK: Keyboard

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "z", dragging == nil
        else { return super.performKeyEquivalent(with: event) }
        hovered = nil
        preview = nil
        model.undo()
        return true
    }

    /// Called by the window before it dispatches the key, so it works even with focus on the toolbar.
    func handleKey(_ code: UInt16) -> Bool {
        switch code {
        case 53: onCancel()
        case 36, 76: onSave()
        case 51, 117: removeHovered()
        default: return false
        }
        return true
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.55).setFill()
        bounds.fill()
        if !model.isActive { drawInactive() }
        for zone in model.region.zones(in: area) where model.isActive {
            draw(zone: model.spacing.windowFrame(in: zone.rect))
        }
        if let hovered { line(hovered.axis, hovered.position, in: hovered.region, dashed: false) }
        if let preview {
            let r = preview.region
            let position =
                preview.axis == .columns ? r.minX + r.width * preview.ratio : r.minY + r.height * preview.ratio
            line(preview.axis, position, in: r, dashed: true)
        }
    }

    private func drawInactive() {
        let text = Strings.inactiveKey as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 20, weight: .medium), .foregroundColor: NSColor.white,
        ]
        let size = text.size(withAttributes: attributes)
        text.draw(
            at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2), withAttributes: attributes)
    }

    private func draw(zone: CGRect) {
        let path = NSBezierPath(roundedRect: zone.insetBy(dx: 1, dy: 1), xRadius: 12, yRadius: 12)
        path.lineWidth = 2
        NSColor.controlAccentColor.withAlphaComponent(0.25).setFill()
        path.fill()
        NSColor.controlAccentColor.setStroke()
        path.stroke()
        let label = "\(Int(zone.width)) × \(Int(zone.height))" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white,
        ]
        let size = label.size(withAttributes: attributes)
        guard size.width < zone.width, size.height < zone.height else { return }
        label.draw(
            at: CGPoint(x: zone.midX - size.width / 2, y: zone.midY - size.height / 2), withAttributes: attributes)
    }

    private func line(_ axis: Axis, _ position: CGFloat, in region: CGRect, dashed: Bool) {
        let path = NSBezierPath()
        if axis == .columns {
            path.move(to: CGPoint(x: position, y: region.minY))
            path.line(to: CGPoint(x: position, y: region.maxY))
        } else {
            path.move(to: CGPoint(x: region.minX, y: position))
            path.line(to: CGPoint(x: region.maxX, y: position))
        }
        path.lineWidth = dashed ? 2 : 5
        if dashed { path.setLineDash([8, 6], count: 2, phase: 0) }
        NSColor.white.setStroke()
        path.stroke()
    }
}
