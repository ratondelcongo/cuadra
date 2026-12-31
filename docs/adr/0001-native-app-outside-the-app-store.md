# 0001. Native Swift app, outside the Mac App Store

Status: Accepted · 2026-12-30

## Context

Cuadra has to move other apps' windows and draw on top of them. The former requires the Accessibility API.

The Mac App Store requires App Sandbox. On Apple's forums, some developers report that [moving windows fails inside the sandbox](https://developer.apple.com/forums/thread/854881), although [another answer](https://developer.apple.com/forums/thread/749494) notes that Accessibility permission itself is not forbidden. We found no documented, reliable route.

## Decision

- Swift, with **AppKit** for events, windows and the overlay, and **SwiftUI** for controls.
- Menu bar app, with no Dock icon (`LSUIElement`).
- No App Sandbox. Distribution uses Developer ID signing and notarization.
- macOS 15 or later.
- One Swift package with two modules: `Cuadra`, the app, and `CuadraCore`, the pure logic (layouts, geometry and drag states), which is tested without permissions or real windows. `scripts/build-app.sh` produces the `.app`. Xcode opens `Package.swift` directly, so there is no `.xcodeproj` to maintain.

## Alternatives

- **Hammerspoon:** faster to experiment with, but users must install it and it limits the interface. Rejected because the goal is a standalone app.
- **Electron or Tauri:** everything that matters would still be native code.
- **Mac App Store:** risks the main feature in exchange for distribution.

## Consequences

- Users must grant Accessibility by hand. The app has to say so and detect when it is granted.
- macOS ties the permission to the signature. A plain ad hoc signature ties it to the binary's hash, so it is lost on every build. Without a certificate, `build-app.sh` ties local builds to the `dev.cuadra.app` identifier instead. That is less secure, because another local app could use the same identifier, so it is never used for releases.
- Updates are our responsibility.
- We take ideas from Moom, not its name, icons or copy.
