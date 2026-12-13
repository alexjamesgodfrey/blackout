#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="build/Dell Shade.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
swiftc -O DellShade.swift -o "$app/Contents/MacOS/DellShade"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
