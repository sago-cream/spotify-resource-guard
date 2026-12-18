#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
./build.sh
app="$HOME/Applications/Spotify Resource Guard.app"
label="dev.hsichen.spotify-resource-guard"
legacy_label="dev.hsichen.spotify-idle-guard"
# Keep the original signing/bundle identity for existing macOS Automation consent.
bundle_id="$legacy_label"
agent="$HOME/Library/LaunchAgents/$label.plist"
stage=$(mktemp -d "$PWD/build/install.XXXXXX")
staged_app="$stage/Spotify Resource Guard.app"
staged_agent="$stage/$label.plist"
mkdir -p "$staged_app/Contents/MacOS"
cp build/spotify-resource-guard "$staged_app/Contents/MacOS/spotify-resource-guard"
python3 - "$staged_app" "$staged_agent" "$app" "$label" "$bundle_id" <<'PY'
import os,plistlib,sys
staged_app,agent,app,label,bundle_id=sys.argv[1:]
info={'CFBundleIdentifier':bundle_id,'CFBundleName':'Spotify Resource Guard','CFBundleExecutable':'spotify-resource-guard','CFBundlePackageType':'APPL','CFBundleVersion':'2','LSUIElement':True,'NSAppleEventsUsageDescription':'Read Spotify playback state so the resource guard can leave playing music alone.'}
with open(staged_app+'/Contents/Info.plist','wb') as f:plistlib.dump(info,f)
job={'Label':label,'ProgramArguments':[app+'/Contents/MacOS/spotify-resource-guard'],'RunAtLoad':True,'KeepAlive':True,'ProcessType':'Background','LowPriorityIO':True,'Nice':10,'LimitLoadToSessionType':'Aqua','StandardOutPath':os.path.expanduser('~/Library/Logs/Spotify Resource Guard/launchd.log'),'StandardErrorPath':os.path.expanduser('~/Library/Logs/Spotify Resource Guard/launchd-error.log')}
with open(agent,'wb') as f:plistlib.dump(job,f)
PY
codesign --force --sign - --identifier "$bundle_id" "$staged_app"
codesign --verify --strict "$staged_app"
plutil -lint "$staged_agent" "$staged_app/Contents/Info.plist"

# Refuse to overwrite any existing data during the one-time name migration.
for parent in "$HOME/Library/Logs" "$HOME/Library/Application Support"; do
  if [[ -e "$parent/Spotify Idle Guard" && -e "$parent/Spotify Resource Guard" ]]; then
    echo "Both old and new data directories exist under $parent; preserve/merge them before installing." >&2
    exit 1
  fi
done
for job_label in "$legacy_label" "$label"; do
  if launchctl print "gui/$UID/$job_label" >/dev/null 2>&1; then
    launchctl bootout "gui/$UID/$job_label"
  fi
done
for parent in "$HOME/Library/Logs" "$HOME/Library/Application Support"; do
  if [[ -d "$parent/Spotify Idle Guard" ]]; then
    mv "$parent/Spotify Idle Guard" "$parent/Spotify Resource Guard"
  else
    mkdir -p "$parent/Spotify Resource Guard"
  fi
done
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
# Keep the previous generated installation in the staging directory until the new job loads.
for previous in "$HOME/Applications/Spotify Idle Guard.app" "$app" \
    "$HOME/Library/LaunchAgents/$legacy_label.plist" "$agent"; do
  if [[ -e "$previous" ]]; then mv "$previous" "$stage/previous-${previous:t}"; fi
done
mv "$staged_app" "$app"
mv "$staged_agent" "$agent"
launchctl bootstrap "gui/$UID" "$agent"
launchctl print "gui/$UID/$label" >/dev/null
echo "Spotify Resource Guard is registered and will start at login."
echo "Open Spotify and allow access when macOS asks. You can close this window."
echo "Previous installation (if any) retained at $stage for rollback."
