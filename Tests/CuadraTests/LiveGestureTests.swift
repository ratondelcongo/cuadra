import AppKit
import ApplicationServices
import CuadraCore
import Testing

@testable import Cuadra

private let livePID = ProcessInfo.processInfo.environment["CUADRA_LIVE_PID"].flatMap { pid_t($0) }

/// Moves a real window of another app without touching the pointer: events go straight to the
/// controller and the drag is simulated through Accessibility. CUADRA_LIVE_PID must be a test
/// app with a single visible window, and the terminal needs Accessibility permission.
@MainActor
@Suite(.enabled(if: livePID != nil))
struct LiveGestureTests {
    private let controller = GestureController(config: .standard, mover: AccessibilityWindowMover())

    private func send(_ type: CGEventType, _ point: CGPoint, _ flags: CGEventFlags = []) throws {
        let event = try #require(
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left))
        event.flags = flags
        event.timestamp = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        controller.handle(try #require(NSEvent(cgEvent: event)))
    }

    private func moveWindow(to origin: CGPoint) throws {
        var windows: CFTypeRef?
        AXUIElementCopyAttributeValue(AXUIElementCreateApplication(livePID!), kAXWindowsAttribute as CFString, &windows)
        let window = try #require((windows as? [AXUIElement])?.first)
        var origin = origin
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &origin)!)
    }

    /// Drags the window 200 pt right and 60 down, and drops it at `end` or wherever it is.
    private func drag(_ id: CGWindowID, end: CGPoint? = nil, flags: CGEventFlags = []) async throws -> CGRect {
        let start = try #require(WindowFinder.frame(of: id))
        let grab = CGPoint(x: start.midX, y: start.minY + 12)
        try #require(WindowFinder.window(at: grab)?.id == id, "Another window is in front")
        try send(.leftMouseDown, grab)
        try moveWindow(to: CGPoint(x: start.minX + 200, y: start.minY + 60))
        try await Task.sleep(for: .milliseconds(100))
        let pointer = end ?? CGPoint(x: grab.x + 200, y: grab.y + 60)
        try send(.leftMouseDragged, pointer, flags)
        try send(.leftMouseUp, pointer, flags)
        try await Task.sleep(for: .milliseconds(500))
        return try #require(WindowFinder.frame(of: id))
    }

    @Test func zoneThenZoneThenOutRestoresOriginalSize() async throws {
        let screen = try #require(Screens.all.first)
        let frames = Config.standard.layouts[0].windowFrames(in: screen.visibleFrame, spacing: Config.standard.spacing)
        let info =
            CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], 0) as? [[String: Any]] ?? []
        let entry = try #require(
            info.first {
                $0[kCGWindowOwnerPID as String] as? pid_t == livePID && $0[kCGWindowLayer as String] as? Int == 0
            })
        let id = try #require(entry[kCGWindowNumber as String] as? CGWindowID)
        let original = try #require(WindowFinder.frame(of: id)).size

        let first = try await drag(id, end: CGPoint(x: frames[0].midX, y: frames[0].midY), flags: .maskCommand)
        #expect(Geometry.isClose(first, frames[0]))
        let second = try await drag(id, end: CGPoint(x: frames[1].midX, y: frames[1].midY), flags: .maskCommand)
        #expect(Geometry.isClose(second, frames[1]))
        let out = try await drag(id)
        #expect(out.size == original)
        // Once out of the zone, moving it again doesn't change it.
        let again = try await drag(id)
        #expect(again.size == original)

        // With arrows: from wherever it is to the first column, and from there to the second.
        for (direction, expected) in [
            (Direction.left, frames[0]), (.left, frames[0]), (.left, frames[0]), (.right, frames[1]),
        ] {
            controller.move(
                WindowRef(id: id, pid: livePID!, frame: try #require(WindowFinder.frame(of: id))), direction)
            try await Task.sleep(for: .milliseconds(300))
            if direction == .right { #expect(Geometry.isClose(try #require(WindowFinder.frame(of: id)), expected)) }
        }
        let released = try await drag(id)
        #expect(released.size == original)
    }
}
