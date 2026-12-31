# 0002. The modifier picks the layout while dragging

Status: Accepted · 2026-12-30

## Context

This is the main feature: drag a window, hold ⌘, ⇧ or ⌥ to see a different layout for each key, and drop the window on a zone so it takes that size. Moom calls this [drop zones](../research/moom.md).

## Decision

Each layout has a trigger: a set of modifiers that must match **exactly**. ⌘, ⇧ and ⌥ have layouts by default; ⌃ and combinations such as ⌘⇧ fit the same model.

| Action | Result |
|---|---|
| Drag without a key | Nothing; a normal drag |
| Press a key that has a layout | Its zones appear on the pointer's screen |
| Move the pointer | The zone under it is highlighted |
| Switch keys | The layout changes at once |
| Add a second key | Anchors the current zone; moving the pointer extends the selection to the zone under it |
| Release the second key | Back to a single zone |
| Release the key | The zones disappear; the drag goes on |
| Release the mouse on a zone | The window fills the zone |
| Release the mouse without choosing a zone | The window stays where it was dropped; if it came from a zone, it gets its original size back |

Details:

- If the key was already down before the drag, the zones appear when the window starts to move.
- Any modifier works as the second key, unless that combination has its own layout, in which case that layout is shown.
- The selection is always a rectangle of whole zones. If it cuts through one, it grows to include it.
- The original size is the one the window had before entering its first zone. It is forgotten if the window is resized by hand or Cuadra quits.
- The size is restored on release, not during the drag, because until then macOS controls the window. It is not restored near the screen edge or with ⌥ held, where native tiling may act.
- When the pointer moves to another screen, the zones follow it.

Initial layouts, editable in the [editor](0005-layouts-as-nested-splits.md):

| Key | Layout |
|---|---|
| ⌘ | Three thirds |
| ⇧ | Wide center (50%) with two sides (25%) |
| ⌥ | Four quarters |

The logic is a state machine in `CuadraCore`:

```
idle ──click──▶ candidate ──window moves──▶ dragging ◀──key──▶ showing(layout, zones)
```

Releasing the mouse always returns to `idle`; from `showing` with an active zone, it also applies the size.

## Alternatives

- **One shortcut per zone:** fast, but each has to be memorized.
- **One key that cycles through layouts:** uses fewer keys, but doesn't go straight to the one you want.
- **Zones always visible while dragging:** in the way when you only want to move the window.

## Consequences

- **⌥ clashes with macOS.** Since macOS 15 there is a ["Hold ⌥ key while dragging windows to tile"](https://support.apple.com/guide/mac-help/mchl118087b0/mac) setting. Cuadra cannot block that gesture (ADR 0003), so it has to be turned off in System Settings > Desktop & Dock. The editor says so when ⌥ is selected.
- Keys can mean something else when pressed *before* the click: ⌘ drags a window without activating it and ⌃ is a right-click. Pressing them after the drag starts avoids most cases.
