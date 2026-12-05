#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

arch="${1:-$(uname -m)}"
case "$arch" in
    arm64|x86_64) ;;
    *) echo "Usage: $0 [arm64|x86_64]" >&2; exit 2 ;;
esac

version="$(cat VERSION)"
scratch=".build/$arch"
swift build -c release --arch "$arch" --scratch-path "$scratch"
bin_dir="$(swift build -c release --arch "$arch" --scratch-path "$scratch" --show-bin-path)"
output="build"
if [[ $# -gt 0 ]]; then
    output="build/$arch"
fi
app="$output/Pixel Buds Manager.app"
contents="$app/Contents"

rm -rf "$app"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$bin_dir/PixelBudsManager" "$contents/MacOS/"
cp assets/AppIcon.icns LICENSE "$contents/Resources/"

cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>PixelBudsManager</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.pixelbuds.macos.manager</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Pixel Buds Manager</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$version</string>
    <key>CFBundleVersion</key>
    <string>$version</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>Pixel Buds Manager uses Bluetooth to read battery levels and change settings on your paired Pixel Buds.</string>
</dict>
</plist>
PLIST

plutil -lint "$contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
