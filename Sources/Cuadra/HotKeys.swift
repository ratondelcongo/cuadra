import AppKit
import Carbon.HIToolbox
import CuadraCore

/// Global arrow shortcuts (ADR 0006). Carbon is the only public API that reserves them, so the
/// active app doesn't receive the key as well.
@MainActor
final class HotKeys {
    var onPress: (Direction) -> Void = { _ in }
    private var registered: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private static let keys: [(Direction, Int)] = [
        (.left, kVK_LeftArrow), (.right, kVK_RightArrow), (.up, kVK_UpArrow), (.down, kVK_DownArrow),
    ]

    /// Replaces the previous shortcuts. An empty set disables them.
    /// Returns `false` if the system rejected any of them.
    @discardableResult
    func register(_ modifiers: Set<Modifier>) -> Bool {
        for key in registered { UnregisterEventHotKey(key) }
        registered = []
        guard !modifiers.isEmpty else { return true }
        installHandler()
        let flags: [Modifier: Int] = [.command: cmdKey, .shift: shiftKey, .option: optionKey, .control: controlKey]
        let mask = UInt32(modifiers.reduce(0) { $0 | flags[$1]! })
        for (index, key) in Self.keys.enumerated() {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: 0x4355_4144, id: UInt32(index))  // "CUAD"
            if RegisterEventHotKey(UInt32(key.1), mask, id, GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
                registered.append(ref)
            }
        }
        return registered.count == Self.keys.count
    }

    private func installHandler() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // The app keeps this object alive until it quits, so the pointer stays valid.
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                var id = EventHotKeyID()
                GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
                guard let context, id.id < 4 else { return OSStatus(eventNotHandledErr) }
                let index = Int(id.id)
                let address = UInt(bitPattern: context)
                MainActor.assumeIsolated {
                    Unmanaged<HotKeys>.fromOpaque(UnsafeRawPointer(bitPattern: address)!).takeUnretainedValue()
                        .onPress(HotKeys.keys[index].0)
                }
                return noErr
            }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
}
