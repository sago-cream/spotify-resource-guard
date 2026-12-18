#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
app="build/Spotify Resource Guard.app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
dmg="build/SpotifyResourceGuard-$version.dmg"
: "${SIGN_IDENTITY:?Set Developer ID Application identity}"
: "${NOTARY_PROFILE:?Set notarytool keychain profile}"
notarize() {
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait --no-progress --output-format json | tee "$1.json"
  [[ $(plutil -extract status raw "$1.json") == Accepted ]]
}
ditto -c -k --keepParent "$app" build/Guard.zip
notarize build/Guard.zip
xcrun stapler staple "$app"
spctl -a -t exec -vv "$app"
stage=$(mktemp -d "$PWD/build/dmg.XXXXXX")
ditto "$app" "$stage/Spotify Resource Guard.app"
ln -s /Applications "$stage/Applications"
hdiutil create -ov -format UDZO -volname "Spotify Resource Guard" -srcfolder "$stage" "$dmg"
codesign --timestamp --sign "$SIGN_IDENTITY" "$dmg"
notarize "$dmg"
xcrun stapler staple "$dmg"
xcrun stapler validate "$dmg"
shasum -a 256 "$dmg"
