import AppKit
import CuadraCore
import SwiftUI

struct EditorToolbar: View {
    @Bindable var model: EditorModel
    var save: () -> Void
    var cancel: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                Picker(Strings.key, selection: $model.modifier) {
                    Text("⌘").tag(Modifier.command)
                    Text("⇧").tag(Modifier.shift)
                    Text("⌥").tag(Modifier.option)
                    Text("⌃").tag(Modifier.control)
                }
                .fixedSize()
                Toggle(Strings.active, isOn: Binding(get: { model.isActive }, set: { model.setActive($0) }))
                    .toggleStyle(.checkbox)
                Picker(Strings.split, selection: $model.axis) {
                    Image(systemName: "rectangle.split.2x1").accessibilityLabel(Strings.verticalLine).tag(
                        CuadraCore.Axis.columns)
                    Image(systemName: "rectangle.split.1x2").accessibilityLabel(Strings.horizontalLine).tag(
                        CuadraCore.Axis.rows)
                }
                .fixedSize()
                Button(Strings.clear) { model.change(.zone) }.disabled(model.region == .zone)
                Button(Strings.undo) { model.undo() }.disabled(!model.canUndo)
                Divider().frame(height: 20)
                Button(Strings.cancel, action: cancel)
                Button(Strings.save, action: save).buttonStyle(.borderedProminent)
            }
            .pickerStyle(.segmented)
            HStack(spacing: 24) {
                spacingSlider(Strings.gap, \.gap)
                spacingSlider(Strings.margin, \.margin)
            }
            Text(Strings.editorHelp)
                .font(.callout).foregroundStyle(.secondary)
            if model.modifier == .option {
                Text(Strings.optionWarning)
                    .font(.callout).foregroundStyle(.orange)
            }
            if let error = model.error { Text(error).font(.callout).foregroundStyle(.red) }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .fixedSize()
    }

    /// Applies to every key. Each drag is one undo step.
    private func spacingSlider(_ title: String, _ value: WritableKeyPath<Spacing, CGFloat>) -> some View {
        HStack {
            Text(title)
            Slider(
                value: Binding(
                    get: { min(model.spacing[keyPath: value], 60) },
                    set: { model.spacing[keyPath: value] = $0.rounded() }
                ), in: 0...60
            ) { editing in
                if editing { model.checkpoint() } else { model.dropUnchangedCheckpoint() }
            }
            .labelsHidden()
            .accessibilityLabel(title)
            .frame(width: 140)
            Text("\(Int(model.spacing[keyPath: value])) pt").monospacedDigit().frame(width: 44, alignment: .trailing)
        }
    }
}

/// Receives the keyboard without Cuadra being the active app: when opened from the menu bar,
/// macOS may not activate it, and Esc would go to another app.
final class EditorPanel: NSPanel {
    var handleKey: (UInt16) -> Bool = { _ in false }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, handleKey(event.keyCode) { return }
        super.sendEvent(event)
    }
}

@MainActor
final class EditorWindow {
    let window: EditorPanel
    private let onClose: () -> Void

    init(config: Config, screen: NSScreen, save: @escaping (Config) throws -> Void, onClose: @escaping () -> Void) {
        self.onClose = onClose
        let area = screen.visibleFrame
        window = EditorPanel(
            contentRect: area, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.hidesOnDeactivate = false
        window.acceptsMouseMovedEvents = true

        let model = EditorModel(config: config)
        let canvas = EditorCanvas(model: model, frame: NSRect(origin: .zero, size: area.size))
        let commit = { [weak self] in
            do {
                try save(model.config)
                self?.close()
            } catch {
                model.error = Strings.saveFailed(error.localizedDescription)
            }
        }
        canvas.onSave = commit
        canvas.onCancel = { [weak self] in self?.close() }
        window.handleKey = { [weak canvas] in canvas?.handleKey($0) ?? false }

        let toolbar = NSHostingView(rootView: EditorToolbar(model: model, save: commit, cancel: canvas.onCancel))
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        canvas.addSubview(toolbar)
        NSLayoutConstraint.activate([
            toolbar.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),
            toolbar.bottomAnchor.constraint(equalTo: canvas.bottomAnchor, constant: -40),
        ])
        window.contentView = canvas
        window.initialFirstResponder = canvas
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(window.contentView)
    }

    private func close() {
        window.orderOut(nil)
        NSCursor.arrow.set()
        onClose()
    }
}
