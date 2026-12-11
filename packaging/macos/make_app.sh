#!/usr/bin/env bash
#
# Package the native Apple Silicon build (build-arm64/) as GoldenEye.app.
#
# Usage: packaging/macos/make_app.sh [output-dir]   (default: build-arm64/)
#
# Runs scripts/package-macos.sh to gather the executable and the Homebrew
# dylibs it needs (SDL2 compat + SDL3, GCC's libstdc++/libgcc_s, all rewritten
# to @executable_path / @loader_path), then wraps that in an app bundle.
# Game data (ROM, generated sidecars, saves, ge007.ini) lives outside the
# bundle in ~/Library/Application Support/GoldenEye/data, so reinstalling the
# app never touches saves; the launcher runs the game from that folder.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILD="$ROOT/build-arm64"
OUT="${1:-$BUILD}"
APP="$OUT/GoldenEye.app"
VERSION="$(git -C "$ROOT" describe --tags --abbrev=0 2>/dev/null || echo 0.0.0)"
VERSION="${VERSION#v}"

[ -x "$BUILD/ge007.aarch64" ] || { echo "missing $BUILD/ge007.aarch64; build first" >&2; exit 1; }

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
GE_ALLOW_NO_CONVERTER=1 "$ROOT/scripts/package-macos.sh" "$BUILD" "$STAGE" "$VERSION" >/dev/null
BUNDLE="$(dirname "$(find "$STAGE" -name ge007.aarch64 -type f | head -1)")"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUNDLE/ge007.aarch64" "$BUNDLE"/*.dylib "$APP/Contents/MacOS/"
# Your own icon art (packaging/make_icons.sh -> packaging/local/, git-ignored)
# if you made one; otherwise the original reticle.
ICNS="$ROOT/packaging/local/icons/mac/GoldenEye.icns"
[ -f "$ICNS" ] || ICNS="$ROOT/packaging/macos/GoldenEye.icns"
cp "$ICNS" "$APP/Contents/Resources/GoldenEye.icns"

cat > "$APP/Contents/MacOS/GoldenEye" <<'LAUNCH'
#!/bin/bash
# Run the game from the user's data folder (it resolves data/ from the CWD).
HERE="$(cd "$(dirname "$0")" && pwd)"
HOME_DIR="$HOME/Library/Application Support/GoldenEye"
mkdir -p "$HOME_DIR/data"
if [ ! -f "$HOME_DIR/data/ge007.ntsc-final.z64" ]; then
    osascript -e 'display alert "GoldenEye: ROM not found" message "Put your US GoldenEye 007 ROM (big-endian .z64) at:\n~/Library/Application Support/GoldenEye/data/ge007.ntsc-final.z64" as critical' >/dev/null 2>&1
    open "$HOME_DIR/data"
    exit 1
fi
cd "$HOME_DIR"
exec "$HERE/ge007.aarch64" "$@"
LAUNCH
chmod +x "$APP/Contents/MacOS/GoldenEye"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>GoldenEye</string>
    <key>CFBundleDisplayName</key><string>GoldenEye</string>
    <key>CFBundleIdentifier</key><string>local.goldeneye-pc-port</string>
    <key>CFBundleExecutable</key><string>GoldenEye</string>
    <key>CFBundleIconFile</key><string>GoldenEye</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>${VERSION}</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.action-games</string>
    <key>LSArchitecturePriority</key><array><string>arm64</string></array>
    <key>LSMinimumSystemVersion</key><string>11.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Ad-hoc sign inside-out (install_name_tool invalidated the signatures).
for f in "$APP/Contents/MacOS"/*.dylib "$APP/Contents/MacOS/ge007.aarch64"; do
    codesign --force --sign - "$f"
done
codesign --force --sign - "$APP"
echo "built $APP"
