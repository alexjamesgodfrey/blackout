#!/bin/sh
set -eu
cd "$(dirname "$0")"
case "${1:-}" in
    "") targets="$(uname -m)" ;;
    --universal) targets="arm64 x86_64" ;;
    *) echo "Usage: ./build.sh [--universal]" >&2; exit 2 ;;
esac

mkdir -p build
stage=$(mktemp -d build/stage.XXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/Blackout.app"
mkdir -p "$app/Contents/MacOS"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
for arch in $targets; do
    xcrun swiftc -O -parse-as-library -target "$arch-apple-macosx13.0" \
        -module-name Blackout Sources/Blackout/*.swift -o "$stage/Blackout-$arch"
done
xcrun lipo -create "$stage"/Blackout-* -output "$app/Contents/MacOS/Blackout"
slices=$(xcrun lipo -archs "$app/Contents/MacOS/Blackout")
for arch in $targets; do
    case " $slices " in
        *" $arch "*) ;;
        *) echo "Missing architecture: $arch" >&2; exit 1 ;;
    esac
done
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
rm -rf "build/Blackout.app"
mv "$app" build/
echo "Built build/Blackout.app ($targets)"
