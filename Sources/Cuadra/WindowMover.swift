import ApplicationServices
import CuadraCore
import Foundation
import os

let log = Logger(subsystem: "dev.cuadra.app", category: "gesture")

protocol WindowMover: Sendable {
    /// `completion` receives the frame the window accepted. Not called if it couldn't be moved.
    /// `afterDrag` waits for macOS to finish releasing the window.
    func move(
        _ window: WindowRef, to drop: DragSession.Drop, afterDrag: Bool,
        completion: @escaping @MainActor @Sendable (CGRect) -> Void)
}

/// Moves other apps' windows through Accessibility (ADR 0004), off the main thread.
final class AccessibilityWindowMover: WindowMover {
    private let queue = DispatchQueue(label: "dev.cuadra.window-mover", qos: .userInteractive)
    /// Time for WindowServer to finish its own drag.
    private let settleDelay = 0.05

    func move(
        _ window: WindowRef, to drop: DragSession.Drop, afterDrag: Bool,
        completion: @escaping @MainActor @Sendable (CGRect) -> Void
    ) {
        queue.asyncAfter(deadline: .now() + (afterDrag ? settleDelay : 0)) {
            guard let accepted = Self.apply(window, drop) else { return }
            DispatchQueue.main.async { completion(accepted) }
        }
    }

    /// An app's focused window.
    static func focusedWindow(of pid: pid_t) -> WindowRef? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        guard let focused = value(app, kAXFocusedWindowAttribute), CFGetTypeID(focused) == AXUIElementGetTypeID(),
            let target = frame(of: focused as! AXUIElement)
        else { return nil }
        return WindowFinder.windows(of: pid).first { Geometry.isClose($0.frame, target) }
    }

    private static func apply(_ ref: WindowRef, _ drop: DragSession.Drop) -> CGRect? {
        let app = AXUIElementCreateApplication(ref.pid)
        AXUIElementSetMessagingTimeout(app, 1)
        guard let current = WindowFinder.frame(of: ref.id), let window = find(in: app, frame: current) else {
            log.error("Window \(ref.id) not found through Accessibility")
            return nil
        }
        AXUIElementSetMessagingTimeout(window, 1)
        guard value(window, "AXFullScreen") as? Bool != true, isSettable(window, kAXSizeAttribute) else {
            log.info("Window \(ref.id) cannot be resized")
            return nil
        }

        // With this attribute on, some apps animate the change and miss the requested size.
        let enhanced = "AXEnhancedUserInterface" as CFString
        let wasEnhanced = value(app, enhanced as String) as? Bool == true
        if wasEnhanced { AXUIElementSetAttributeValue(app, enhanced, kCFBooleanFalse) }
        defer { if wasEnhanced { AXUIElementSetAttributeValue(app, enhanced, kCFBooleanTrue) } }

        for attempt in 1...2 {
            // The first resize may be clipped if the window is still on another screen.
            set(window, size: drop.frame.size)
            set(window, origin: drop.frame.origin)
            set(window, size: drop.frame.size)
            if let result = frame(of: window), Geometry.isClose(result, drop.frame) {
                log.info("Window \(ref.id) placed on attempt \(attempt)")
                return result
            }
            usleep(50_000)
        }
        // Some apps take a while to report their final size.
        guard let result = frame(of: window) else { return nil }
        guard !Geometry.isClose(result, drop.frame) else { return result }
        set(window, origin: Geometry.fallbackOrigin(size: result.size, zone: drop.frame, visible: drop.visibleFrame))
        log.info(
            "Window \(ref.id): requested \(drop.frame.debugDescription, privacy: .public), accepted \(result.debugDescription, privacy: .public)"
        )
        return frame(of: window)
    }

    /// No public API maps a CGWindowID to an AXUIElement, so match them by frame.
    private static func find(in app: AXUIElement, frame target: CGRect) -> AXUIElement? {
        let windows = value(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        return windows.first { frame(of: $0).map { Geometry.isClose($0, target) } ?? false }
    }

    private static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success ? result : nil
    }

    private static func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success
            && settable.boolValue
    }

    private static func frame(of window: AXUIElement) -> CGRect? {
        guard let position = value(window, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
            let size = value(window, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var frame = CGRect.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin)
        AXValueGetValue(size as! AXValue, .cgSize, &frame.size)
        return frame
    }

    private static func set(_ window: AXUIElement, size: CGSize) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
    }

    private static func set(_ window: AXUIElement, origin: CGPoint) {
        var origin = origin
        guard let value = AXValueCreate(.cgPoint, &origin) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
    }
}
