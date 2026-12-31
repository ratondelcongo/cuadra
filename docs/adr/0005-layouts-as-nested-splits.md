# 0005. Layouts as nested splits, drawn on screen

Status: Accepted · 2026-12-31

## Context

A layout must work on screens of different sizes and leave no holes between zones. We also want to **draw** it: see the whole screen, split it, move the dividers and split each part again.

The first proposal was a grid of rows and columns, similar to Moom's. It doesn't suit that gesture: moving one line to an arbitrary point would mean changing the whole grid.

## Decision

A layout is a tree. Each region is either a zone or split in two, into columns or rows, at some ratio; each part can be split again.

The editor opens from the menu bar, at full size on the pointer's screen:

| Action | Result |
|---|---|
| Click a zone | Splits it at the pointer |
| ⇧ click | Splits it the other way |
| Drag a line | Moves only that line, without crossing its neighbours |
| Double-click a line | Evens out all the consecutive parts on the same axis: two become ½, three ⅓, four ¼ |
| Right-click or Delete on a line | Removes the split and merges both sides |
| ⌘Z · Return · Esc | Undo · Save · Cancel |

- Lines snap to ¼, ⅓, ½, ⅔ and ¾ of their region and of the screen, and to other lines on the same axis.
- A key can be disabled: its layout is deleted and dragging with it shows nothing.
- Moving a line cannot leave the zones beside it under 80 pt.

It is stored in `~/Library/Application Support/Cuadra/config.json`:

```json
{
  "version": 1,
  "gap": 8,
  "margin": 8,
  "arrowModifiers": ["control", "option"],
  "layouts": [
    {
      "trigger": ["command"],
      "root": {
        "split": "columns",
        "ratio": 0.6667,
        "first": "zone",
        "second": { "split": "rows", "ratio": 0.5, "first": "zone", "second": "zone" }
      }
    }
  ]
}
```

`gap` is the space in points between windows, and `margin` the space to the screen edges. Both are set in the editor and apply to every key; without `margin`, `gap` is used. If the file is invalid, the last valid configuration is kept and the menu shows the error. Saving from the editor sets the broken file aside instead of deleting it.

## Alternatives

- **Grid of rows and columns:** simpler, but only allows splits aligned to it.
- **Free rectangles:** allow overlapping zones, but leave holes and have to be aligned by hand.
- **Capturing open windows, like Moom:** means arranging windows first just to define zones.

## Consequences

- Zones never overlap or leave holes. In exchange, a center zone cannot sit *on top of* a full-screen one.
- Some arrangements cannot be made from successive cuts, such as four zones spiralling around a central one.
- Two aligned lines are still independent: in four quarters, moving the left horizontal line does not move the right one.
- All screens share layouts. An optional per-screen field can be added later.
