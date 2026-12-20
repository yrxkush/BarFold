#!/bin/zsh
set -eu
cd "$(dirname "$0")"
d="${BUILD_DIR:-build}"
app="$d/BarFold.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cache="${SWIFT_MODULECACHE_PATH:-$d/ModuleCache}"
mkdir -p "$cache"
cache="${cache:A}"
plutil -lint Info.plist
cp Info.plist "$app/Info.plist"
xcrun swiftc -swift-version 5 -module-cache-path "$cache" Tools/Icon.swift -o "$d/IconTool"
"$d/IconTool" "$d/BarFold.iconset" "$app/Resources/BarFold.icns"
xcrun swiftc -swift-version 5 -O -target arm64-apple-macosx27.3 -module-cache-path "$cache" Sources/*.swift -o "$app/MacOS/BarFold"
codesign --force --sign - --timestamp=none "$d/BarFold.app"
codesign --verify --strict --verbose=2 "$d/BarFold.app"
echo "Ready: ${d:A}/BarFold.app"
