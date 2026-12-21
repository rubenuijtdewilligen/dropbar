#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN="$(swift build -c release --show-bin-path)"
APP="dist/DropBar.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/DropBar" "$APP/Contents/MacOS/"
cp -R "$BIN/DropBar_DropBar.bundle" "$APP/Contents/Resources/"
cp Support/Info.plist "$APP/Contents/"
cp Support/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$APP"