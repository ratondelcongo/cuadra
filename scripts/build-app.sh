#!/bin/bash
# Builds Cuadra.app.
#   OUTPUT         folder (default build)
#   VERSION        1.2.3 or 1.2.3-beta.1 (default 0.0.0)
#   BUILD_NUMBER   default 1
#   ARCHS          default: this Mac's. "arm64 x86_64" makes a universal app
#   SIGN_IDENTITY  Developer ID identity. Without it the app is signed for development
#   RELEASE        1 never uses the development signature
set -euo pipefail
cd "$(dirname "$0")/.."

version="${VERSION:-0.0.0}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]]; then
    echo "error: invalid version '$version'" >&2
    exit 1
fi
read -ra archs <<< "${ARCHS:-$(uname -m)}"
app="${OUTPUT:-build}/Cuadra.app"
contents="$app/Contents"

# One folder per architecture: they can build at once, and without waiting for `swift test`.
pids=()
for arch in "${archs[@]}"; do
    swift build -c release --arch "$arch" --scratch-path ".build/app-$arch" --product Cuadra &
    pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done

binaries=()
for arch in "${archs[@]}"; do
    folder=$(swift build -c release --arch "$arch" --scratch-path ".build/app-$arch" --show-bin-path)
    binaries+=("$folder/Cuadra")
done

rm -rf "$app"
mkdir -p "$contents/MacOS" "$contents/Resources"
lipo -create "${binaries[@]}" -output "$contents/MacOS/Cuadra"
cp -R Resources/*.lproj Resources/AppIcon.icns "$contents/Resources/"

languages=""
for folder in Resources/*.lproj; do
    languages+="<string>$(basename "$folder" .lproj)</string>"
done
cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>dev.cuadra.app</string>
    <key>CFBundleName</key><string>Cuadra</string>
    <key>CFBundleExecutable</key><string>Cuadra</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array>$languages</array>
    <key>CFBundleShortVersionString</key><string>${version%%-*}</string>
    <key>CFBundleVersion</key><string>${BUILD_NUMBER:-1}</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
plutil -lint -s "$contents/Info.plist" "$contents"/Resources/*.lproj/*.strings

development=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$app"
elif [[ "${RELEASE:-}" == 1 ]]; then
    codesign --force --sign - "$app"
elif [[ -n "$development" ]]; then
    codesign --force --sign "$development" "$app"
else
    # Without a certificate, macOS ties Accessibility permission to the binary's hash and asks again
    # after every build. This requirement ties it to the identifier instead. Development only: any
    # local app signed with the same identifier would inherit the permission.
    codesign --force --sign - --requirements '=designated => identifier "dev.cuadra.app"' "$app"
fi
codesign --verify --strict "$app"
echo "Built $app ($version, ${archs[*]})"
