#!/bin/sh
# Builds "build/Peeky.app".
#   ./build.sh            for this Mac
#   ./build.sh install    also copies it to /Applications
#   ./build.sh release    for Apple silicon and Intel, plus a zip
set -eu
cd "$(dirname "$0")"
VERSION=1.0.0
APP="build/Peeky.app"
BIN="$APP/Contents/MacOS/peeky"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
if [ "${1:-}" = release ]; then
  for arch in arm64 x86_64; do swift build -c release --product Peeky --triple "$arch-apple-macosx14.0"; done
  lipo -create .build/arm64-apple-macosx/release/Peeky .build/x86_64-apple-macosx/release/Peeky -output "$BIN"
else
  swift build -c release --product Peeky
  cp "$(swift build -c release --show-bin-path)/Peeky" "$BIN"
fi
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>xyz.hasantoprak.peeky</string>
<key>CFBundleName</key><string>Peeky</string>
<key>CFBundleExecutable</key><string>peeky</string>
<key>CFBundleIconFile</key><string>Peeky</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
mkdir -p "$APP/Contents/Resources"
cp assets/Peeky.icns "$APP/Contents/Resources/"
codesign --force --options runtime --sign - "$APP"
codesign --verify --strict "$APP"
if [ "${1:-}" = release ]; then
  ditto -c -k --keepParent "$APP" "build/Peeky-$VERSION.zip"
  (cd build && shasum -a 256 "Peeky-$VERSION.zip" | tee "Peeky-$VERSION.zip.sha256")
fi
if [ "${1:-}" = install ]; then
  # Copy first, then swap, so a failed copy leaves the old app in place.
  NEW="/Applications/.Peeky-new.app"
  rm -rf "$NEW"
  ditto "$APP" "$NEW"
  rm -rf "/Applications/Peeky.app"
  mv "$NEW" "/Applications/Peeky.app"
fi
