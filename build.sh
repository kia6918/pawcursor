#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=.build/PawCursor.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp LICENSE ARTWORK.md "$app/Contents/Resources/"
rm -rf "$app/Contents/Resources/Dogs"
rm -rf "$app/Contents/Resources/Pets"
cp -R Resources/Pets "$app/Contents/Resources/"
bins=()
for arch in ${ARCHS:-$(uname -m)}; do
  swiftc -swift-version 5 -target "$arch-apple-macosx12.0" Sources/*.swift -o ".build/PawCursor-$arch"
  bins+=(".build/PawCursor-$arch")
done
lipo -create "${bins[@]}" -output "$app/Contents/MacOS/PawCursor"
codesign --force --sign - "$app"
