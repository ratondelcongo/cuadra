import CoreGraphics
import Foundation

struct WindowRef: Sendable {
    var id: CGWindowID
    var pid: pid_t
    var frame: CGRect
}

/// Asks WindowServer for frames, not the owning app: it answers even if that app is hung.
enum WindowFinder {
    /// Frontmost normal window (level 0) under the pointer.
    static func window(at point: CGPoint) -> WindowRef? {
        list([.optionOnScreenOnly, .excludeDesktopElements], relativeTo: kCGNullWindowID)
            .first { $0.frame.contains(point) }
    }

    static func windows(of pid: pid_t) -> [WindowRef] {
        list([.optionOnScreenOnly, .excludeDesktopElements], relativeTo: kCGNullWindowID).filter { $0.pid == pid }
    }

    static func frame(of id: CGWindowID) -> CGRect? {
        list(.optionIncludingWindow, relativeTo: id).first { $0.id == id }?.frame
    }

    private static func list(_ options: CGWindowListOption, relativeTo id: CGWindowID) -> [WindowRef] {
        let info = CGWindowListCopyWindowInfo(options, id) as? [[String: Any]] ?? []
        return info.compactMap { entry in
            guard entry[kCGWindowLayer as String] as? Int == 0,
                (entry[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                let id = entry[kCGWindowNumber as String] as? CGWindowID,
                let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                let frame = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return WindowRef(id: id, pid: pid, frame: frame)
        }
    }
}
