#!/bin/bash
# Builds dist/Cuadra-$VERSION.dmg and its checksum from a universal app.
# Signs with SIGN_IDENTITY, and notarizes if NOTARY_KEY_PATH, NOTARY_KEY_ID and
# NOTARY_ISSUER_ID are set too. VERSION is required.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${VERSION:?set VERSION, for example 1.2.3}"
# Apart from build/, whose development signature keeps the Accessibility permission.
output=build/release
app="$output/Cuadra.app"
dmg="dist/Cuadra-$VERSION.dmg"

OUTPUT="$output" RELEASE=1 ARCHS="arm64 x86_64" ./scripts/build-app.sh

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
make_dmg() {
    rm -rf "${staging:?}/Cuadra.app" "$dmg"
    cp -R "$app" "$staging/"
    ln -sfn /Applications "$staging/Applications"
    hdiutil create -quiet -volname Cuadra -srcfolder "$staging" -format UDZO "$dmg"
    if [[ -n "${SIGN_IDENTITY:-}" ]]; then codesign --timestamp --sign "$SIGN_IDENTITY" "$dmg"; fi
}
notarize() {
    xcrun notarytool submit "$1" --wait --timeout 30m \
        --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID"
}

mkdir -p dist
if [[ -n "${NOTARY_KEY_PATH:-}" ]]; then
    : "${SIGN_IDENTITY:?notarizing needs SIGN_IDENTITY}"
    # The app carries its own ticket, so it opens offline once copied out of the DMG.
    ditto -c -k --keepParent "$app" "$staging/app.zip"
    notarize "$staging/app.zip"
    rm "$staging/app.zip"
    xcrun stapler staple "$app"
    make_dmg
    notarize "$dmg"
    xcrun stapler staple "$dmg"
    spctl --assess --type execute --verbose "$app"
else
    make_dmg
fi
hdiutil verify -quiet "$dmg"
(cd dist && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")
echo "Packaged $dmg"
