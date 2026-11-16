#!/bin/zsh
set -euo pipefail
label="dev.hsichen.spotify-idle-guard"
if launchctl print "gui/$UID/$label" >/dev/null 2>&1; then
  launchctl bootout "gui/$UID/$label"
fi
python3 - <<'PY'
from pathlib import Path
p=Path.home()/'Library/LaunchAgents/dev.hsichen.spotify-idle-guard.plist'
if p.exists():p.unlink()
print('Spotify Idle Guard disabled. App, source and logs are preserved.')
PY
