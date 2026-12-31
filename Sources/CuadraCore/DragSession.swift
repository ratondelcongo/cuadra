import CoreGraphics

/// State machine for the gesture (ADR 0002). Knows nothing about real events or windows.
public struct DragSession: Sendable {
    public struct Overlay: Equatable, Sendable {
        public var layout: Layout
        public var screen: Screen
        public var zoneIndex: Int?
        /// Zone anchored with a second key. The selection runs from it to the one under the pointer.
        public var anchor: Int?
        /// Zones the window will fill; empty if the pointer isn't over any.
        public var selection: [Int] = []

        /// Frame of the whole selection.
        public func selectedFrame(spacing: Spacing) -> CGRect? {
            guard !selection.isEmpty else { return nil }
            let frames = layout.windowFrames(in: screen.visibleFrame, spacing: spacing)
            return selection.dropFirst().reduce(frames[selection[0]]) { $0.union(frames[$1]) }
        }
    }

    public struct Drop: Equatable, Sendable {
        public var frame: CGRect
        public var visibleFrame: CGRect

        public init(frame: CGRect, visibleFrame: CGRect) {
            self.frame = frame
            self.visibleFrame = visibleFrame
        }
    }

    enum State: Equatable {
        case idle
        case candidate(lastFrame: CGRect)
        case dragging
        case showing(Overlay)
    }

    public let layouts: [Layout]
    public let spacing: Spacing
    private(set) var state = State.idle

    public init(layouts: [Layout], spacing: Spacing) {
        self.layouts = layouts
        self.spacing = spacing
    }

    public var overlay: Overlay? {
        if case .showing(let overlay) = state { overlay } else { nil }
    }

    /// There is a window under the click, but it isn't known yet whether it is being dragged.
    public var needsWindowFrame: Bool {
        if case .candidate = state { true } else { false }
    }

    public var isDragging: Bool {
        switch state {
        case .dragging, .showing: true
        case .idle, .candidate: false
        }
    }

    public mutating func mouseDown(windowFrame: CGRect?) {
        state = windowFrame.map { .candidate(lastFrame: $0) } ?? .idle
    }

    /// It's a drag if the origin changes and the size doesn't. Compares with the previous sample
    /// because macOS may restore a window's size when it starts moving.
    public mutating func windowFrameChanged(to frame: CGRect) {
        guard case .candidate(let last) = state else { return }
        let moved = frame.origin != last.origin && frame.size == last.size
        state = moved ? .dragging : .candidate(lastFrame: frame)
    }

    public mutating func update(pointer: CGPoint, modifiers: Set<Modifier>, screens: [Screen]) {
        switch state {
        case .idle, .candidate:
            return
        case .dragging, .showing:
            guard let screen = screens.first(where: { $0.frame.contains(pointer) }) else {
                state = .dragging
                return
            }
            let previous = overlay
            let layout: Layout
            let extending: Bool
            if let exact = layouts.first(where: { $0.trigger == modifiers }) {
                (layout, extending) = (exact, false)
            } else if let previous, modifiers.isStrictSuperset(of: previous.layout.trigger) {
                // An extra key with no layout of its own extends the visible layout's selection.
                (layout, extending) = (previous.layout, true)
            } else {
                state = .dragging
                return
            }
            let area = screen.visibleFrame
            let index = layout.zoneIndex(at: pointer, in: area, spacing: spacing)
            var anchor: Int?
            if extending {
                anchor = (previous?.screen == screen ? previous?.anchor ?? previous?.zoneIndex : nil) ?? index
            }
            let selection = index.map { layout.zones(from: anchor ?? $0, to: $0, in: area, spacing: spacing) } ?? []
            state = .showing(
                Overlay(layout: layout, screen: screen, zoneIndex: index, anchor: anchor, selection: selection))
        }
    }

    /// Ends the gesture and returns where to place the window, if it was dropped on a zone.
    public mutating func mouseUp() -> Drop? {
        defer { state = .idle }
        guard let overlay, let frame = overlay.selectedFrame(spacing: spacing) else { return nil }
        return Drop(frame: frame, visibleFrame: overlay.screen.visibleFrame)
    }

    public mutating func cancel() { state = .idle }
}
