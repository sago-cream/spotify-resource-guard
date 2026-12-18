#!/bin/zsh
set -eu
cd "${0:A:h}"
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple's Command Line Tools are required. Finish installing them, then run Install.command again."
  xcode-select --install || echo "If no installer opens, check System Settings → General → Software Update."
  exit 1
fi
echo "Building and testing Spotify Resource Guard…"
exec ./install.sh
