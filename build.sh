#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
: "${DJVULIBRE_PREFIX:?Imposta DJVULIBRE_PREFIX sulla cartella di installazione di DjVuLibre compilato staticamente}"
APP="$PWD/build/Lettore DjVu.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/bin" "$APP/Contents/Resources/Licenses" /private/tmp/djvu-swift-cache
cp "$DJVULIBRE_PREFIX/bin/ddjvu" "$DJVULIBRE_PREFIX/bin/djvused" "$APP/Contents/Resources/bin/"
cp LICENSE-DjVuLibre.txt "$APP/Contents/Resources/Licenses/"
ICONSET=$(mktemp -d /private/tmp/lettore-djvu.XXXXXX)/AppIcon.iconset
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" icone/opzione-2.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" icone/opzione-2.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
python3 - "$ICONSET" "$APP/Contents/Resources/AppIcon.icns" <<'PYICON'
import pathlib, struct, sys
folder = pathlib.Path(sys.argv[1])
entries = [('icp4','icon_16x16.png'), ('icp5','icon_32x32.png'), ('icp6','icon_32x32@2x.png'), ('ic07','icon_128x128.png'), ('ic08','icon_256x256.png'), ('ic09','icon_512x512.png'), ('ic10','icon_512x512@2x.png'), ('ic11','icon_16x16@2x.png'), ('ic12','icon_32x32@2x.png'), ('ic13','icon_128x128@2x.png'), ('ic14','icon_256x256@2x.png')]
chunks = []
for kind, filename in entries:
    data = (folder / filename).read_bytes()
    chunks.append(kind.encode('ascii') + struct.pack('>I', len(data) + 8) + data)
payload = b''.join(chunks)
pathlib.Path(sys.argv[2]).write_bytes(b'icns' + struct.pack('>I', len(payload) + 8) + payload)
PYICON
rm -rf "$(dirname "$ICONSET")"
swiftc -O -module-cache-path /private/tmp/djvu-swift-cache -target arm64-apple-macosx15.0 Sources/main.swift -o "$APP/Contents/MacOS/LettoreDjVu"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Lettore DjVu</string>
<key>CFBundleDisplayName</key><string>Lettore DjVu</string>
<key>CFBundleIdentifier</key><string>local.lettoredjvu.app</string>
<key>CFBundleExecutable</key><string>LettoreDjVu</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>3</string>
<key>CFBundleShortVersionString</key><string>1.1.1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundleDocumentTypes</key><array><dict><key>CFBundleTypeName</key><string>Documento DjVu</string><key>CFBundleTypeRole</key><string>Viewer</string><key>CFBundleTypeExtensions</key><array><string>djvu</string><string>djv</string></array><key>LSHandlerRank</key><string>Alternate</string></dict></array>
</dict></plist>
PLIST
codesign --force --deep --sign - "$APP"
echo "App creata: $APP"
