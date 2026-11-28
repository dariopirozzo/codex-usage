#!/bin/zsh
set -e
cd "${0:A:h}"
APP="build/Codex Usage.app"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
swiftc -swift-version 5 -O -framework SwiftUI -framework AppKit -framework ServiceManagement \
  -o "$APP/Contents/MacOS/CodexUsage" ${(f)"$(rg --files CodexUsage -g '*.swift')"}
cp Info.plist "$APP/Contents/Info.plist"
cp CodexUsage/Resources/CodexIcon.png "$APP/Contents/Resources/CodexIcon.png"
cp CodexUsage/Resources/CodexMenuIcon.svg "$APP/Contents/Resources/CodexMenuIcon.svg"
ICONSET="build/CodexIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" CodexUsage/Resources/CodexIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  doubled=$((size * 2))
  sips -z "$doubled" "$doubled" CodexUsage/Resources/CodexIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/CodexIcon.icns"
codesign --force --sign - "$APP"
echo "$APP"
