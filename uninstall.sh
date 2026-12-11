#!/bin/zsh
set -euo pipefail
for label in dev.hsichen.spotify-idle-guard dev.hsichen.spotify-resource-guard; do
  if launchctl print "gui/$UID/$label" >/dev/null 2>&1; then
    launchctl bootout "gui/$UID/$label"
  fi
done
python3 - <<'PY'
from pathlib import Path
for label in ('dev.hsichen.spotify-idle-guard', 'dev.hsichen.spotify-resource-guard'):
    (Path.home()/'Library/LaunchAgents'/f'{label}.plist').unlink(missing_ok=True)
print('Spotify Resource Guard disabled. App, source and logs are preserved.')
PY
