# 0006. Arrow keys to move a window between zones

Status: Accepted · 2026-12-31

## Context

Dragging is slow when the active window only has to move to the next zone. Every user draws their own layouts, so shortcuts cannot depend on a particular number or shape of zones.

## Decision

⌃⌥ and an arrow move the active window to the neighbouring zone in that direction.

- **Starting point:** the zone containing the window's center. It works the same for a loose window and one already placed.
- **No neighbour in that direction:** the window fills the zone it is in.
- **Several neighbours:** the one sharing the longest edge wins; on a tie, the first.
- **Layout:** the last one that window used; if none, the last one used with any window; if none, the first in the configuration.
- Dragging the window out afterwards restores its original size (ADR 0002).

Shortcuts are registered with Carbon's `RegisterEventHotKey`. The modifiers are set with `arrowModifiers` in `config.json`; an empty list disables the shortcuts.

## Alternatives

- **A number per zone:** goes straight there, but you have to remember which number each zone has in each layout.
- **Global `NSEvent` monitor:** doesn't reserve the key, so the active app would receive it too.
- **Active `CGEventTap`:** can reserve it, with the risks described in ADR 0003.

## Consequences

- Cuadra reserves ⌃⌥ with the arrows system-wide: other apps stop receiving them.
- VoiceOver uses ⌃⌥ as its own key. Its users should change `arrowModifiers`.
- Arrows do not cross from one screen to another. That can be added when needed.
