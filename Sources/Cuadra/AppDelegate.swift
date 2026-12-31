import AppKit
import CuadraCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = ConfigStore()
    private lazy var controller = GestureController(config: store.config, mover: AccessibilityWindowMover())
    private let hotKeys = HotKeys()
    private let arrowsItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var statusItem: NSStatusItem?
    private var editor: EditorWindow?
    private let permissionItem = NSMenuItem(title: "", action: #selector(openSettings), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: Strings.openAtLogin, action: #selector(toggleLogin), keyEquivalent: "")
    private let errorItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.split.2x1", accessibilityDescription: "Cuadra")
        let menu = NSMenu()
        menu.delegate = self
        loginItem.target = self
        permissionItem.target = self
        menu.addItem(permissionItem)
        menu.addItem(withTitle: Strings.extendHint, action: nil, keyEquivalent: "")
        menu.addItem(arrowsItem)
        menu.addItem(errorItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: Strings.editLayouts, action: #selector(editLayouts), keyEquivalent: "").target = self
        menu.addItem(withTitle: Strings.reload, action: #selector(reload), keyEquivalent: "").target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: Strings.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item
        configChanged()

        if AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) {
            ready()
        } else {
            permissionItem.title = Strings.permissionNeeded
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    if AXIsProcessTrusted() { self?.ready() }
                }
            }
        }
    }

    private func ready() {
        permissionTimer?.invalidate()
        permissionTimer = nil
        permissionItem.action = nil
        controller.start()
        hotKeys.onPress = { [weak self] direction in
            // With the editor open this would move the window behind it.
            guard let self, self.editor == nil else { return }
            self.controller.moveActiveWindow(direction)
        }
        updateHint()
        registerArrows()
    }

    /// Once permission is granted, the first menu line is a reminder of the gesture.
    private func updateHint() {
        guard permissionItem.action == nil else { return }
        let keys = store.config.layouts.map { Self.symbols($0.trigger) }
        permissionItem.title =
            keys.isEmpty
            ? Strings.noLayouts : Strings.dragHint(keys.joined(separator: " / "))
    }

    private static func symbols(_ modifiers: Set<Modifier>) -> String {
        let all: [(Modifier, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return all.filter { modifiers.contains($0.0) }.map(\.1).joined()
    }

    private func registerArrows() {
        // Without permission nothing could be moved, and the keys would be taken for no reason.
        guard permissionItem.action == nil else { return }
        let modifiers = store.config.arrowModifiers
        let ok = hotKeys.register(modifiers)
        arrowsItem.isHidden = modifiers.isEmpty
        let keys = Self.symbols(modifiers)
        arrowsItem.title = ok ? Strings.arrowsHint(keys) : Strings.arrowsUnavailable(keys)
    }

    // The state can change from System Settings, so read it each time the menu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        switch SMAppService.mainApp.status {
        case .enabled: loginItem.state = .on
        case .requiresApproval: loginItem.state = .mixed
        default: loginItem.state = .off
        }
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }

    private func configChanged() {
        controller.apply(store.config)
        updateHint()
        registerArrows()
        errorItem.isHidden = store.error == nil
        errorItem.title = Strings.configError(store.error ?? "")
    }

    @objc private func reload() {
        store.reload()
        configChanged()
    }

    @objc private func editLayouts() {
        guard editor == nil else {
            editor?.show()
            return
        }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        editor = EditorWindow(
            config: store.config, screen: screen,
            save: { [weak self] config in
                try self?.store.save(config)
                self?.configChanged()
            }, onClose: { [weak self] in self?.editor = nil })
        editor?.show()
    }

    @objc private func openSettings() {
        let url = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        NSWorkspace.shared.open(URL(string: url)!)
    }
}
