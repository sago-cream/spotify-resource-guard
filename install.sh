#!/bin/zsh
set -eu
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if command -v brew >/dev/null; then
  brew install --cask sago-cream/tap/spotify-resource-guard
  open "/Applications/Spotify Resource Guard.app"
else
  echo "Download the disk image, then drag Spotify Resource Guard into Applications and open it."
  open "https://github.com/sago-cream/spotify-resource-guard/releases/latest/download/SpotifyResourceGuard.dmg"
fi
