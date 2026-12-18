#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
version=${1:?Provide a release version}
identity=${SIGN_IDENTITY:--}
app="build/Spotify Resource Guard.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/Guard.iconset
swift scripts/icon.swift
iconutil -c icns build/Guard.iconset -o "$app/Contents/Resources/Guard.icns"
cp build/spotify-resource-guard "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.hsichen.SpotifyResourceGuard</string>
<key>CFBundleName</key><string>Spotify Resource Guard</string>
<key>CFBundleExecutable</key><string>spotify-resource-guard</string>
<key>CFBundleIconFile</key><string>Guard</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSAppleEventsUsageDescription</key><string>Check playback so the guard never interrupts your music.</string>
</dict></plist>
PLIST
cat > build/entitlements.plist <<PLIST
<plist version="1.0"><dict>
<key>com.apple.security.automation.apple-events</key><true/>
</dict></plist>
PLIST
codesign --force --options runtime --entitlements build/entitlements.plist --sign "$identity" "$app"
codesign --verify --strict "$app"
