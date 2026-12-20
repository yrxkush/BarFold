#!/bin/zsh
set -eu
cd "$(dirname "$0")"
mkdir -p "${BUILD_DIR:-build}"
d="${BUILD_DIR:-build}"
cache="${SWIFT_MODULECACHE_PATH:-$d/ModuleCache}"
mkdir -p "$cache"
cache="${cache:A}"
xcrun swiftc -swift-version 5 -module-cache-path "$cache" Sources/Visibility.swift Sources/Store.swift Tests/Checks.swift Tests/Preferences.swift -o "$d/checks"
"$d/checks"
