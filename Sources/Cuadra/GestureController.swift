import AppKit
import CuadraCore

/// Connects global events (ADR 0003) to the state machine, the overlay and window moving.
@MainActor
final class GestureController {
    private var session: DragSession
    private let mover: WindowMover
    private let overlay = OverlayPanel()
    private var monitor: Any?
    private var window: WindowRef?
    private var memory = PlacementMemory()
    private var lastTrigger: Set<Modifier>?
    private var lastSample: TimeInterval = 0
    private var watchdog: Timer?
    private var ticksWithoutButton = 0

    init(config: Config, mover: WindowMover) {
        session = DragSession(layouts: config.layouts, spacing: config.spacing)
        self.mover = mover
    }

    func apply(_ config: Config) {
        session = DragSession(layouts: config.layouts, spacing: config.spacing)
        finish()
    }

    /// Call only once permission is granted: without it, modifier changes don't arrive.
    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]
        ) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
    }

    func handle(_ event: NSEvent) {
        guard let pointer = event.cgEvent?.location else { return }
        switch event.type {
        case .leftMouseDown:
            window = WindowFinder.window(at: pointer)
            session.mouseDown(windowFrame: window?.frame)
            lastSample = 0
        case .leftMouseDragged:
            sampleWindow(at: event.timestamp)
            update(pointer, event.modifierFlags)
        case .flagsChanged:
            update(pointer, event.modifierFlags)
        case .leftMouseUp:
            update(pointer, event.modifierFlags)
            release(at: pointer, flags: event.modifierFlags)
        default:
            break
        }
    }

    private func release(at pointer: CGPoint, flags: NSEvent.ModifierFlags) {
        let wasDragging = session.isDragging
        let trigger = session.overlay?.layout.trigger
        let drop = session.mouseUp()
        defer { finish() }
        guard wasDragging, let window else { return }
        if let drop, let trigger {
            place(window, in: drop, trigger: trigger, afterDrag: true)
        } else if let original = memory.original(of: window.id, currentSize: window.frame.size),
            let restored = restoredFrame(original, at: pointer, flags: flags)
        {
            memory.forget(window.id)
            mover.move(window, to: restored, afterDrag: true) { _ in }
        }
    }

    private func place(_ window: WindowRef, in drop: DragSession.Drop, trigger: Set<Modifier>, afterDrag: Bool) {
        lastTrigger = trigger
        let id = window.id
        let original = memory.original(of: id, currentSize: window.frame.size) ?? window.frame.size
        mover.move(window, to: drop, afterDrag: afterDrag) { [weak self] accepted in
            self?.memory.record(id, .init(original: original, target: drop.frame, accepted: accepted, trigger: trigger))
        }
    }

    // MARK: Keyboard

    func moveActiveWindow(_ direction: Direction) {
        guard let app = NSWorkspace.shared.frontmostApplication,
            let window = AccessibilityWindowMover.focusedWindow(of: app.processIdentifier)
        else { return }
        move(window, direction)
    }

    /// Uses the window's last layout; failing that, the last one used; failing that, the first.
    func move(_ window: WindowRef, _ direction: Direction) {
        func layout(_ trigger: Set<Modifier>?) -> Layout? { session.layouts.first { $0.trigger == trigger } }
        guard !session.isDragging,
            let layout = layout(memory.trigger(of: window.id)) ?? layout(lastTrigger) ?? session.layouts.first
        else { return }
        // If the window refused its zone's size its center is misleading, so use the zone's.
        let frame = memory.placement(of: window.id, currentFrame: window.frame)?.target ?? window.frame
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let screens = Screens.all
        guard let screen = screens.first(where: { $0.frame.contains(center) }) ?? screens.first,
            let index = layout.zoneIndex(
                from: center, toward: direction, in: screen.visibleFrame, spacing: session.spacing)
        else { return }
        let target = layout.windowFrames(in: screen.visibleFrame, spacing: session.spacing)[index]
        guard !Geometry.isClose(target, frame) else { return }
        place(
            window, in: .init(frame: target, visibleFrame: screen.visibleFrame), trigger: layout.trigger,
            afterDrag: false)
    }

    /// Where to restore the size of a window dragged out of its zone. `nil` if the gesture may belong
    /// to macOS's own tiling (screen edge or ⌥), to avoid fighting it.
    private func restoredFrame(_ size: CGSize, at pointer: CGPoint, flags: NSEvent.ModifierFlags) -> DragSession.Drop? {
        guard !flags.contains(.option), let window, let current = WindowFinder.frame(of: window.id),
            abs(current.width - window.frame.width) <= 2, abs(current.height - window.frame.height) <= 2,
            let screen = Screens.all.first(where: { $0.visibleFrame.insetBy(dx: 8, dy: 8).contains(pointer) })
        else { return nil }
        let frame = Geometry.restoredFrame(size: size, current: current, pointer: pointer, visible: screen.visibleFrame)
        return DragSession.Drop(frame: frame, visibleFrame: screen.visibleFrame)
    }

    private func sampleWindow(at time: TimeInterval) {
        guard session.needsWindowFrame, let window, time - lastSample > 1.0 / 60 else { return }
        lastSample = time
        if let frame = WindowFinder.frame(of: window.id) { session.windowFrameChanged(to: frame) }
    }

    private func update(_ pointer: CGPoint, _ flags: NSEvent.ModifierFlags) {
        session.update(pointer: pointer, modifiers: Set(flags), screens: Screens.all)
        render()
    }

    private func finish() {
        window = nil
        render()
    }

    private func render() {
        overlay.render(session.overlay, spacing: session.spacing)
        if session.overlay == nil {
            watchdog?.invalidate()
            watchdog = nil
        } else if watchdog == nil {
            ticksWithoutButton = 0
            watchdog = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkButton() }
            }
        }
    }

    /// Hides the zones if `leftMouseUp` was missed. Waits for two readings so it doesn't get ahead
    /// of an event that is merely late.
    private func checkButton() {
        ticksWithoutButton = NSEvent.pressedMouseButtons & 1 == 0 ? ticksWithoutButton + 1 : 0
        guard ticksWithoutButton >= 2 else { return }
        session.cancel()
        finish()
    }
}

extension Set<Modifier> {
    fileprivate init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.command) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.control) { insert(.control) }
    }
}
