# Architecture decisions

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-native-app-outside-the-app-store.md) | Native Swift app, outside the Mac App Store | Accepted |
| [0002](0002-modifier-picks-the-layout.md) | The modifier picks the layout while dragging | Accepted |
| [0003](0003-detect-drags-with-global-monitors.md) | Detect drags with global NSEvent monitors | Accepted |
| [0004](0004-move-windows-through-accessibility.md) | Move windows through the Accessibility API | Accepted |
| [0005](0005-layouts-as-nested-splits.md) | Layouts as nested splits, drawn on screen | Accepted |
| [0006](0006-arrow-keys-between-zones.md) | Arrow keys to move a window between zones | Accepted |
| [0007](0007-releases-with-github-actions.md) | Validate and release with GitHub Actions | Proposed |

ADR 0002 defines the product; the others exist to make it possible. Background: [how Moom works](../research/moom.md).

An ADR becomes *Accepted* once approved. If the decision changes later, a new ADR replaces it.
