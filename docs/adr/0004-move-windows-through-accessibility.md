# 0004. Move windows through the Accessibility API

Status: Accepted · 2026-12-30

## Context

Dropping a window has to change its position and size. The window belongs to another app, which may enforce a minimum, adjust the size its own way or be slow to respond.

## Decision

Use `AXUIElement` with its `kAXPosition` and `kAXSize` attributes, behind a `WindowMover` protocol so it can be replaced in tests.

To apply a zone:

1. Wait for the system to finish the drag after `leftMouseUp`.
2. Set size, position, then size again. The repeat covers the case where the first change is clipped because the window is still on another screen.
3. Read the resulting frame. If it doesn't match, retry once.
4. If the app refuses the size, align the window with the zone's top-left corner, keeping it on screen when possible.

Full-screen windows and windows that cannot be resized are ignored.

Accessibility measures from the top-left corner of the primary screen; AppKit, from the bottom-left. The conversion lives in a single place in `CuadraCore`, with tests.

## Alternatives

- **AppleScript / System Events:** slower, and also needs Automation permission.
- **Private WindowServer APIs:** more control, but they can break with any macOS version.

## Consequences

- Some apps will not fill the exact zone. That is a limitation of those apps, not a bug in Cuadra.
- Chrome and Electron apps may [animate the change or need several attempts](https://github.com/Hammerspoon/hammerspoon/issues/3224), which is related to `AXEnhancedUserInterface`. Cuadra turns that attribute off while moving the window and restores it afterwards.
- No public API maps a WindowServer window to its Accessibility element. They are matched by frame, so two windows of the same app with exactly the same frame could be confused.
- The wait in step 1 (50 ms) and the order in step 2 are validated with Safari, Chrome, VS Code, Terminal and Finder (macOS 27, one screen). Several screens are still untested.
