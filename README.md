# Cuadra

[![CI](https://github.com/ratondelcongo/cuadra/actions/workflows/ci.yml/badge.svg)](https://github.com/ratondelcongo/cuadra/actions/workflows/ci.yml)

A window manager for macOS 15 or later. Drag a window, hold a key and drop it on a zone to give it that size.

- **One layout per key.** ⌘, ⇧, ⌥ and ⌃ can each have their own. Draw them from the menu bar icon, in *Edit Layouts…*.
- **Several zones at once.** Add a second key over the first zone and move the pointer to the last one.
- **Keyboard.** ⌃⌥ and an arrow move the active window to the neighbouring zone.
- **English and Spanish.** Cuadra follows the system language. To change it only for Cuadra, use System Settings > General > Language & Region > Applications.

## Install

Download the DMG from [Releases](https://github.com/ratondelcongo/cuadra/releases) and drag Cuadra to Applications.

Releases marked as pre-release are not notarized by Apple, so macOS blocks them the first time. To allow one, try to open it and then choose *Open Anyway* in System Settings > Privacy & Security.

## Permission

macOS asks for Accessibility the first time, in System Settings > Privacy & Security. If it keeps asking even though it is granted, run `tccutil reset Accessibility dev.cuadra.app` and grant it again.

## Development

Requires Xcode 27.

```sh
swift test                 # tests
./scripts/lint.sh          # formatting, scripts and workflows (needs actionlint and shellcheck)
./scripts/lint.sh --fix    # apply formatting
./scripts/build-app.sh     # build/Cuadra.app
open build/Cuadra.app
```

- **Texts** live in `Sources/Cuadra/Strings.swift`, in English. Add each one to every `Resources/<language>.lproj/Localizable.strings`; the tests fail if one is missing.
- **New language:** add its folder in `Resources` and its code to `StringsTests`. The build picks it up by itself.
- **Icon:** drawn by `scripts/make-icon.swift`. After changing it, run `swift scripts/make-icon.swift`.
- **Decisions:** [docs/adr](docs/adr/README.md).
- **Releases:** [docs/releasing.md](docs/releasing.md).
- **Changes** go through pull requests, with CI passing.

## License

[MIT](LICENSE)
