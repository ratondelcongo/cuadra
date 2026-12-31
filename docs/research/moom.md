# How Moom 4 works

Checked on 2026-12-30, version 4.6.2 ($15, macOS 10.13+). Source: Many Tricks' [website](https://manytricks.com/moom/) and [help](https://manytricks.com/moom/help).

## The feature we want: drop zones

In Moom, the key picks a layout and the layout draws zones to drop the window on ([help](https://manytricks.com/moom/help/snap.html)):

1. Start dragging a window.
2. Hold a modifier (⌃, ⌥, fn, ⌘ or ⇧). Each can have a layout assigned, up to five.
3. That layout's zones appear and the target is highlighted.
4. On releasing the mouse, the window fills the zone.
5. Releasing the key before the mouse cancels. You can also switch keys mid-drag.

Layouts come from saving the open windows, or from drawing rectangles on a grid and [compiling them into a layout](https://manytricks.com/moom/help/customactions.html). The latter is not the main route. **In Cuadra, zones are defined directly**, with no need for open windows.

The help does not say whether the pointer's position picks the zone, or how drop zones behave with several screens.

## The rest of Moom

| Feature | What it does | In Cuadra |
|---|---|---|
| Drop zones | As described above | Done |
| Spacing | Space in points between windows and, optionally, to the edges | Done, global |
| [Keyboard](https://manytricks.com/moom/help/keyboard.html) | Shortcuts and arrow control | Arrows between zones |
| Grid | Draw the area by hand | Later |
| Snap | Eight zones on edges and corners | Later; macOS has something similar |
| [Hover](https://manytricks.com/moom/help/hover.html) | Move or resize with keys, without clicking | Later |
| Saved layouts | Restore windows, also when screens change | Later |
| Chains | Several actions in sequence or in a cycle | Later |
| [Palette](https://manytricks.com/moom/help/palette.html) | Menu over the green button | Later; the most delicate part |
