# 0003. Detect drags with global NSEvent monitors

Status: Accepted · 2026-12-30

## Context

While another app is active, Cuadra must know when a window is being dragged and which modifiers are down. macOS does not announce "a window is being dragged": it has to be inferred, and told apart from selecting text or moving a file.

## Decision

Use `NSEvent.addGlobalMonitorForEvents` with `leftMouseDown`, `leftMouseDragged`, `leftMouseUp` and `flagsChanged`.

1. On `leftMouseDown`, find the window under the pointer and store its frame. This uses `CGWindowListCopyWindowInfo`, answered by WindowServer rather than the owning app.
2. On `leftMouseDragged`, read the frame again, at a limited rate. If the origin changed and the size did **not** since the previous reading, a window is being dragged.
3. On `flagsChanged`, switch or hide the layout, even if the mouse is still.
4. On `leftMouseUp`, apply the zone and clear the state.

[Rectangle](https://github.com/rxhanson/Rectangle/blob/main/Rectangle/Snapping/SnappingManager.swift) uses the same "origin changes, size doesn't" test.

Zones are drawn in a transparent `NSPanel` on the pointer's screen. It takes neither focus nor mouse events, so it doesn't interrupt the drag.

## Alternatives

- **Active `CGEventTap`:** can modify or block events, but a failure or delay affects the mouse system-wide. It remains the fallback if we ever need to block macOS's ⌥ gesture.
- **Listen-only `CGEventTap`:** adds nothing we need, and macOS has a separate permission for listening to events.
- **`kAXWindowMoved` notifications:** need one observer per app and say nothing about the mouse or keys.

## Consequences

- Accessibility permission is enough: per `NSEvent.h`, it is what global monitors need for keyboard events.
- We only observe; we cannot stop macOS or another app from reacting to the same gesture.
- Global monitors do not receive Cuadra's own events, so the gesture does not work on its own windows.
- Accessibility is not queried during the drag, so a hung app does not slow the gesture down. It is only used on release, off the main thread and with a timeout.
- If a `leftMouseUp` is missed, the zones would stay on screen. While they are visible, Cuadra checks that the button is still down.
