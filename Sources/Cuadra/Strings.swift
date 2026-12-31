import CuadraCore
import Foundation

/// Every text the user sees. The English text is the key; translations live in
/// Resources/<language>.lproj, and `StringsTests` checks that none is missing.
enum Strings {
    // MARK: Menu

    static var openAtLogin: String { String(localized: "Open at Login") }
    static var extendHint: String { String(localized: "Add another key to fill several zones") }
    static var editLayouts: String { String(localized: "Edit Layouts…") }
    static var reload: String { String(localized: "Reload Configuration") }
    static var quit: String { String(localized: "Quit Cuadra") }
    static var permissionNeeded: String { String(localized: "Accessibility permission needed…") }
    static var noLayouts: String { String(localized: "No key has a layout") }
    static func dragHint(_ keys: String) -> String { String(localized: "Drag a window and hold \(keys)") }
    static func arrowsHint(_ keys: String) -> String {
        String(localized: "\(keys) and an arrow: move the active window")
    }
    static func arrowsUnavailable(_ keys: String) -> String {
        String(localized: "\(keys) and an arrow: unavailable, rejected by macOS")
    }
    static func configError(_ message: String) -> String { String(localized: "Error in config.json: \(message)") }

    // MARK: Editor

    static var key: String { String(localized: "Key") }
    static var active: String { String(localized: "Active") }
    static var split: String { String(localized: "Split") }
    static var verticalLine: String { String(localized: "Vertical line") }
    static var horizontalLine: String { String(localized: "Horizontal line") }
    static var clear: String { String(localized: "Clear") }
    static var undo: String { String(localized: "Undo") }
    static var cancel: String { String(localized: "Cancel") }
    static var save: String { String(localized: "Save") }
    static var gap: String { String(localized: "Space between zones") }
    static var margin: String { String(localized: "Screen margin") }
    static var editorHelp: String {
        String(
            localized:
                "Click: split · ⇧ click: split the other way · Drag a line: move · Double-click: even out · Right-click: remove"
        )
    }
    static var optionWarning: String {
        String(localized: "macOS also uses ⌥ while dragging. Turn it off in System Settings > Desktop & Dock.")
    }
    static var inactiveKey: String { String(localized: "This key has no layout. Click to start splitting.") }
    static func saveFailed(_ message: String) -> String { String(localized: "Couldn’t save: \(message)") }

    // MARK: Errors

    static func describe(_ error: Config.Invalid) -> String {
        switch error {
        case .version(let number):
            let number = "\(number)"
            return String(localized: "unsupported version \(number)")
        case .spacing: return String(localized: "gap and margin must be between 0 and 200")
        case .emptyTrigger: return String(localized: "a layout has no key")
        case .duplicateTrigger: return String(localized: "two layouts use the same key")
        case .ratio(let value):
            let value = "\(value)"
            return String(localized: "ratio \(value) must be between 0 and 1")
        }
    }
}
