import AppKit
import CuadraCore
import Testing

@testable import Cuadra

/// Sends events straight to the canvas, without showing windows or moving the pointer.
@MainActor
@Suite struct EditorTests {
    private let model = EditorModel(config: Config(spacing: Spacing(gap: 0, margin: 0), layouts: []))
    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800), styleMask: .borderless, backing: .buffered,
        defer: true)
    private let canvas: EditorCanvas

    init() {
        window.isReleasedWhenClosed = false
        canvas = EditorCanvas(model: model, frame: NSRect(x: 0, y: 0, width: 1200, height: 800))
        window.contentView = canvas
    }

    private func event(
        _ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat, clicks: Int = 1, flags: NSEvent.ModifierFlags = []
    ) -> NSEvent {
        NSEvent.mouseEvent(
            with: type, location: NSPoint(x: x, y: 800 - y), modifierFlags: flags, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)!
    }

    private func click(_ x: CGFloat, _ y: CGFloat, clicks: Int = 1, flags: NSEvent.ModifierFlags = []) {
        canvas.mouseDown(with: event(.leftMouseDown, x, y, clicks: clicks, flags: flags))
        canvas.mouseUp(with: event(.leftMouseUp, x, y, clicks: clicks, flags: flags))
    }

    private func drag(from a: (CGFloat, CGFloat), to b: (CGFloat, CGFloat)) {
        canvas.mouseDown(with: event(.leftMouseDown, a.0, a.1))
        canvas.mouseDragged(with: event(.leftMouseDragged, (a.0 + b.0) / 2, (a.1 + b.1) / 2))
        canvas.mouseDragged(with: event(.leftMouseDragged, b.0, b.1))
        canvas.mouseUp(with: event(.leftMouseUp, b.0, b.1))
    }

    @Test func clickSplitsAndShiftClickSubdivides() {
        click(500, 300)
        click(900, 200, flags: .shift)
        #expect(model.region == .split(.columns, ratio: 500 / 1200, .zone, .split(.rows, ratio: 0.25, .zone, .zone)))
    }

    @Test func dragMovesDividerAndDoubleClickCenters() {
        click(500, 300)
        drag(from: (500, 300), to: (700, 300))
        #expect(model.region == .split(.columns, ratio: 700 / 1200, .zone, .zone))
        click(700, 300)
        click(700, 300, clicks: 2)
        #expect(model.region == .split(.columns, ratio: 0.5, .zone, .zone))
    }

    @Test func doubleClickMakesThreeColumnsEqual() {
        click(500, 300)
        click(1000, 300)
        click(500, 300)
        click(500, 300, clicks: 2)
        #expect(model.region.zones(in: canvas.bounds).map(\.rect.width) == [400, 400, 400])
        model.undo()
        #expect(model.region.zones(in: canvas.bounds).map(\.rect.width) == [500, 500, 200])
    }

    @Test func undoTreatsDragAsOneStep() {
        click(500, 300)
        drag(from: (500, 300), to: (700, 300))
        click(700, 300)  // a click without a drag doesn't count
        model.undo()
        #expect(model.region == .split(.columns, ratio: 500 / 1200, .zone, .zone))
        model.undo()
        #expect(model.region == .zone)
        #expect(!model.canUndo)
    }

    @Test func rightClickRemovesDivider() {
        click(500, 300)
        canvas.rightMouseDown(with: event(.rightMouseDown, 500, 300))
        #expect(model.region == .zone)
    }

    @Test func eachKeyHasItsOwnLayout() {
        click(500, 300)
        model.modifier = .shift
        #expect(model.region == .zone)
        model.modifier = .command
        #expect(model.region != .zone)
    }

    @Test func escapeCancelsEvenWithFocusOnToolbar() throws {
        var saved = false
        var closed = false
        let editor = EditorWindow(
            config: .standard, screen: try #require(NSScreen.main),
            save: { _ in saved = true }, onClose: { closed = true })
        let toolbar = try #require(editor.window.contentView?.subviews.first)
        editor.window.makeFirstResponder(toolbar)
        let escape = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: editor.window.windowNumber,
                context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53
            ))
        editor.window.sendEvent(escape)
        #expect(closed)
        #expect(!saved)
    }

    @Test func draggingOneLineLeavesTheOtherAndUndoIsExact() {
        click(500, 300)
        click(1000, 300)
        let before = model.region
        drag(from: (500, 300), to: (250, 300))
        #expect(model.region.dividers(in: canvas.bounds).map(\.position) == [250, 1000])
        drag(from: (250, 300), to: (1190, 300))
        #expect(model.region.dividers(in: canvas.bounds).map(\.position) == [920, 1000])
        model.undo()
        model.undo()
        #expect(model.region == before)
    }

    @Test func keyCanBeDisabledAndRestored() {
        click(500, 300)
        let before = model.config
        model.setActive(false)
        #expect(!model.config.hasLayout([.command]))
        model.undo()
        #expect(model.config == before)
        model.setActive(false)
        click(500, 300)  // splitting enables it again
        #expect(model.isActive)
    }

    @Test func undoRestoresSpacing() {
        model.checkpoint()
        model.spacing.gap = 20
        model.spacing.gap = 30
        model.dropUnchangedCheckpoint()
        model.undo()
        #expect(model.spacing.gap == 0)
        #expect(!model.canUndo)
    }

    @Test func storeKeepsLastValidConfigAndBacksUpBrokenFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ConfigStore(url: folder.appending(path: "config.json"))
        #expect(store.config == .standard)
        let custom = Config(spacing: Spacing(gap: 4, margin: 16), layouts: [Layout(trigger: [.control], root: .zone)])
        try store.save(custom)
        #expect(ConfigStore(url: store.url).config == custom)
        try Data("{broken".utf8).write(to: store.url)
        store.reload()
        #expect(store.error != nil)
        #expect(store.config == custom)
        try store.save(custom)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 2)
    }

    /// With CUADRA_SNAPSHOT=path.png, saves an image of the editor for review.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CUADRA_SNAPSHOT"] != nil))
    func snapshot() async throws {
        let screen = try #require(NSScreen.main)
        let editor = EditorWindow(config: .standard, screen: screen, save: { _ in }, onClose: {})
        let view = try #require(editor.window.contentView)
        view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let path = ProcessInfo.processInfo.environment["CUADRA_SNAPSHOT"]!
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: path))
    }
}
