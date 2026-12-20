#!/bin/sh
# Builds build/Padbar.app. SIGN_IDENTITY defaults to ad-hoc signing.
set -eu
cd "$(dirname "$0")/.."
# App Intents (Shortcuts, Siri, Vocal Shortcuts) need metadata that only Xcode generates on its own:
# have the compiler write down the constant values, then run Apple's extractor on them below.
# The build has its own directory, so the files found there belong to this build alone.
work="$PWD/build/appintents"
mkdir -p "$work"
echo '["AppIntent","AppShortcutsProvider"]' >"$work/protocols.json"
build() {
  swift build -c release --product Padbar --scratch-path "$work/spm" \
    -Xswiftc -emit-const-values -Xswiftc -Xfrontend -Xswiftc -const-gather-protocols-file \
    -Xswiftc -Xfrontend -Xswiftc "$work/protocols.json" "$@"
}
build
app=build/Padbar.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(build --show-bin-path)/Padbar" "$app/Contents/MacOS/"
cp Support/Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
cp Support/AppIcon.icns "$app/Contents/Resources/"
find "$PWD/Sources/Padbar" -name '*.swift' >"$work/sources.txt"
find "$work/spm" -name '*.swiftconstvalues' \( -path '*/Padbar-p.build/*' -o -path '*/release/Padbar.build/*' \) >"$work/constvalues.txt"
xcrun appintentsmetadataprocessor \
  --output "$app/Contents/Resources" \
  --toolchain-dir "$(dirname "$(dirname "$(dirname "$(xcrun --find swiftc)")")")" \
  --module-name Padbar \
  --sdk-root "$(xcrun --sdk macosx --show-sdk-path)" \
  --xcode-version "$(xcodebuild -version | awk '/Build version/ {print $3}')" \
  --platform-family macOS \
  --deployment-target 13.0 \
  --target-triple "$(uname -m)-apple-macos13.0" \
  --source-file-list "$work/sources.txt" \
  --swift-const-vals-list "$work/constvalues.txt"
# The extractor can exit cleanly and write nothing, which would ship an app without its actions.
test -s "$app/Contents/Resources/Metadata.appintents/extract.actionsdata"
identity="${SIGN_IDENTITY:--}"
# Notarization needs a secure timestamp, which an ad-hoc signature cannot have.
timestamp=--timestamp
[ "$identity" = "-" ] && timestamp=--timestamp=none
codesign --force --options runtime "$timestamp" --entitlements Support/Padbar.entitlements \
  --sign "$identity" "$app"
echo "Built $app"
