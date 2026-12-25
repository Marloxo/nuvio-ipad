#!/usr/bin/env bash
# Build "Refresh Nuvio.app", a double-click shortcut to Nuvio-iPad.command, with its own icon.
# Usage: ./make-app.sh [destination folder]   (default: ~/Desktop). Re-run if you move this folder.
set -euo pipefail
cd "$(dirname "$0")"
APP="${1:-$HOME/Desktop}/Refresh Nuvio.app"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

swift icon.swift "$TMP/icon.png"
mkdir "$TMP/icon.iconset"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon.png" --out "$TMP/icon.iconset/icon_${s}x$s.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) "$TMP/icon.png" --out "$TMP/icon.iconset/icon_${s}x$s@2x.png" >/dev/null
done

# the folder path is passed as data (argv), so quotes or spaces in it cannot break the script
printf '%s\n' "$PWD/Nuvio-iPad.command" > "$TMP/target"
osacompile -o "$TMP/app.app" \
  -e 'do shell script "open -a Terminal " & quoted form of (paragraph 1 of (read (path to resource "target") as «class utf8»))'
cp "$TMP/target" "$TMP/app.app/Contents/Resources/target"
iconutil -c icns "$TMP/icon.iconset" -o "$TMP/app.app/Contents/Resources/applet.icns"
# newer macOS prefers the stock icon in Assets.car over applet.icns, so drop it
rm -f "$TMP/app.app/Contents/Resources/Assets.car"
/usr/libexec/PlistBuddy -c 'Delete :CFBundleIconName' "$TMP/app.app/Contents/Info.plist" 2>/dev/null || true
codesign -f -s - "$TMP/app.app" 2>/dev/null

rm -rf "$APP"
mv "$TMP/app.app" "$APP"
echo "Built $APP"
