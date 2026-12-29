#!/bin/bash
# Usage: ./build.sh [install]   (install copies the app to /Applications)
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Fantastic.app
swift build -c release --arch arm64
BIN=$(swift build -c release --arch arm64 --show-bin-path)
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks" "$APP/Contents/Library/LaunchDaemons"
cp "$BIN/Fantastic" "$BIN/FantasticHelper" "$APP/Contents/MacOS/"
cp assets/icon/Fantastic.icns "$APP/Contents/Resources/"
ditto "$BIN/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
FW="$APP/Contents/Frameworks/Sparkle.framework"
rm -rf "$FW/XPCServices" "$FW/Versions/B/XPCServices"  # only sandboxed apps need these
cp Info.plist "$APP/Contents/Info.plist"
cp com.cesar.Fantastic.helper.plist "$APP/Contents/Library/LaunchDaemons/"
ID=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -1 | awk '{print $2}' || true)
[ -n "$ID" ] || { echo "build: the helper only trusts an app signed with Cesar's Developer ID; change the team in Sources/FanCore/Link.swift to use yours" >&2; exit 1; }
# Inside out; Sparkle's docs say not to use --deep.
for part in "$FW/Versions/B/Autoupdate" "$FW/Versions/B/Updater.app" "$FW"; do codesign --force --options runtime --timestamp --sign "$ID" "$part"; done
codesign --force --options runtime --timestamp --identifier com.cesar.Fantastic.helper --sign "$ID" "$APP/Contents/MacOS/FantasticHelper"
codesign --force --options runtime --timestamp --sign "$ID" "$APP"
echo "built $APP"
if [ "${1:-}" = install ]; then
  rm -rf /Applications/Fantastic.app
  cp -R "$APP" /Applications/ && echo "installed /Applications/Fantastic.app"
fi
