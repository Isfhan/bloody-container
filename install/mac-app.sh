#!/bin/sh
# Makes "Bloody Container.app" here out of the built program: sh install/mac-app.sh PROGRAM VERSION
set -eu
src="$(cd "$(dirname "$0")/.." && pwd)"
app="Bloody Container.app"
rm -rf "$app" icon.iconset
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" icon.iconset
cp "$1" "$app/Contents/MacOS/bloody-container"
for n in 16 32 128 256 512; do
    sips -z $n $n "$src/desktop/icon.png" --out "icon.iconset/icon_${n}x$n.png" >/dev/null
    sips -z $((n * 2)) $((n * 2)) "$src/desktop/icon.png" --out "icon.iconset/icon_${n}x$n@2x.png" >/dev/null
done
iconutil -c icns icon.iconset -o "$app/Contents/Resources/icon.icns"
rm -r icon.iconset
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Bloody Container</string>
<key>CFBundleIdentifier</key><string>io.github.isfhan.bloody-container</string>
<key>CFBundleExecutable</key><string>bloody-container</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$2</string>
<key>CFBundleVersion</key><string>$2</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
plutil -lint "$app/Contents/Info.plist"
# "-" signs it for this machine's checks only. Apple's own signing needs a paid account.
codesign --force --sign - "$app"
codesign --verify --strict "$app"
