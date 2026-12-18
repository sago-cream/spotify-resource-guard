#!/bin/zsh
set -eu
if command -v brew >/dev/null && brew list --cask spotify-resource-guard >/dev/null 2>&1; then
  brew uninstall --cask spotify-resource-guard
elif [[ -d "/Applications/Spotify Resource Guard.app" ]]; then
  echo "Turn off Start at Login, quit Spotify Resource Guard, then move it from Applications to Trash."
fi
for label in dev.hsichen.spotify-idle-guard dev.hsichen.spotify-resource-guard; do
  if launchctl print "gui/$UID/$label" >/dev/null 2>&1; then
    launchctl bootout "gui/$UID/$label"
  fi
  rm -f "$HOME/Library/LaunchAgents/$label.plist"
done
