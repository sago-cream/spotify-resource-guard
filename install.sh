#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
./build.sh
app="$HOME/Applications/Spotify Idle Guard.app"
label="dev.hsichen.spotify-idle-guard"
agent="$HOME/Library/LaunchAgents/$label.plist"
mkdir -p "$app/Contents/MacOS" "$HOME/Library/Logs/Spotify Idle Guard"
if launchctl print "gui/$UID/$label" >/dev/null 2>&1; then
  launchctl bootout "gui/$UID/$label"
fi
cp build/spotify-idle-guard "$app/Contents/MacOS/spotify-idle-guard"
python3 - "$app" "$agent" "$label" <<'PY'
import os,plistlib,sys
app,agent,label=sys.argv[1:]
info={'CFBundleIdentifier':label,'CFBundleName':'Spotify Idle Guard','CFBundleExecutable':'spotify-idle-guard','CFBundlePackageType':'APPL','CFBundleVersion':'1','LSUIElement':True,'NSAppleEventsUsageDescription':'Read Spotify playback state so the idle guard can leave playing music alone.'}
with open(app+'/Contents/Info.plist','wb') as f:plistlib.dump(info,f)
job={'Label':label,'ProgramArguments':[app+'/Contents/MacOS/spotify-idle-guard'],'RunAtLoad':True,'KeepAlive':True,'ProcessType':'Background','LowPriorityIO':True,'Nice':10,'LimitLoadToSessionType':'Aqua','StandardOutPath':os.path.expanduser('~/Library/Logs/Spotify Idle Guard/launchd.log'),'StandardErrorPath':os.path.expanduser('~/Library/Logs/Spotify Idle Guard/launchd-error.log')}
with open(agent,'wb') as f:plistlib.dump(job,f)
PY
codesign --force --sign - --identifier "$label" "$app"
plutil -lint "$agent" "$app/Contents/Info.plist"
launchctl bootstrap "gui/$UID" "$agent"
launchctl print "gui/$UID/$label"
