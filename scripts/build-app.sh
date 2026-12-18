#!/bin/sh
# Builds build/Padbar.app. SIGN_IDENTITY defaults to ad-hoc signing.
set -eu
cd "$(dirname "$0")/.."
swift build -c release --product Padbar
app=build/Padbar.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Padbar" "$app/Contents/MacOS/"
cp Support/Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
cp Support/AppIcon.icns "$app/Contents/Resources/"
codesign --force --options runtime --entitlements Support/Padbar.entitlements \
  --sign "${SIGN_IDENTITY:--}" "$app"
echo "Built $app"
