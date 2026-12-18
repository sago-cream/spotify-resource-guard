# Spotify Resource Guard

A small native macOS agent that gracefully quits Spotify when it remains paused or stopped in the background and consumes sustained CPU resources.

## Quick start on Mac

1. [Download the ZIP](https://codeload.github.com/sago-cream/spotify-resource-guard/zip/refs/heads/main) and unzip it in Downloads.
2. Double-click **Install.command** in the extracted folder. If Apple offers to install Command Line Tools, finish that first and double-click again.
3. Once the guard is registered, open Spotify and click **Allow** when macOS asks for access. The guard starts automatically at login.

If macOS blocks the downloaded script, review it first, then paste this into Terminal with the folder still in Downloads:

```sh
zsh ~/Downloads/spotify-resource-guard-main/Install.command
```

Already have Git and repository access? Run this in Terminal instead:

```sh
git clone https://github.com/sago-cream/spotify-resource-guard.git && cd spotify-resource-guard && ./Install.command
```

To check permissions, open **System Settings → Privacy & Security → Automation** and allow the guard to control Spotify. Without permission it leaves Spotify running.

## When Spotify quits

The guard checks every 15 seconds. It only requests a quit if Spotify is paused or stopped in the background **and** at least one of these CPU conditions is sustained for 90 seconds while in that state:

- Renderer CPU at least **10% of one core** (`sustained_renderer_cpu`).
- Total Spotify CPU at least **25% of one core** (`sustained_cpu`), to catch heavy work in other helpers too.

There is no pause timeout or separate five-minute idle grace. Low CPU usage means Spotify can stay paused indefinitely. Memory footprint is logged for diagnosis only; it never triggers a quit. The former 768 MiB memory rule was closing Spotify even at near-zero CPU, contrary to the original goal of protecting against background rendering heat. GPU activity and temperature are not measured directly. Bringing Spotify forward, playing music, unreadable playback state, app restarts, and sampling gaps over 45 seconds reset the relevant timers. Missing or below-threshold CPU samples reset their respective sustained CPU timers. Playback and foreground status are checked again immediately before requesting a normal quit. The guard does not force-kill Spotify or launch it.

CPU and physical footprint are measured through macOS libproc for Spotify and its child processes within Spotify's app bundle. The guard converts user and system CPU ticks to nanoseconds using the host Mach timebase before computing percentages. A renderer using two full cores reads 200%. Older guard logs treated ticks as nanoseconds and underreported CPU on Macs with a non-unit timebase. Logs include separate renderer CPU and footprint values. CPU between samples only counts surviving processes with matching start identities; short-lived exited helpers may be undercounted. Playback comes from Spotify's installed scripting dictionary, using an Apple event addressed to its PID. macOS may require Automation consent; denied, unknown and timed-out queries prevent quitting.

When Spotify is absent, the guard only checks running applications; it spawns no polling commands. Native metrics avoid running `ps`, Swift, Python or AppleScript interpreters every interval. Two sample logs are retained, capped at approximately 5 MiB each. Logs contain resource measurements and playback state, without track metadata.

## Installation details and testing

Requires macOS and Xcode Command Line Tools:

```sh
./install.sh
```

This compiles and runs checks, installs `~/Applications/Spotify Resource Guard.app`, and registers `~/Library/LaunchAgents/dev.hsichen.spotify-resource-guard.plist` to run at login and restart if it exits. Re-running installation replaces this guard and resets its timers. When upgrading from Spotify Idle Guard, the installer unloads the legacy job, moves its logs and state to the new directories, and retains its bundle/signing identifier for macOS Automation consent. Previous generated app bundles and plists are retained under `build/install.*` for rollback.

```sh
./build.sh
"$HOME/Applications/Spotify Resource Guard.app/Contents/MacOS/spotify-resource-guard" --once --dry-run
```

The dry run observes one sample and cannot quit Spotify. Avoid launching a second continuous guard while the installed agent is running.

## Status and disable

To disable the guard, open Terminal, type `zsh ` (including the space), drag **uninstall.sh** from the extracted folder into Terminal and press Return.

- Current state: `~/Library/Application Support/Spotify Resource Guard/status.json`
- Samples: `~/Library/Logs/Spotify Resource Guard/samples.ndjson`
- Previous samples: `~/Library/Logs/Spotify Resource Guard/samples.previous.ndjson`
- Agent errors: `~/Library/Logs/Spotify Resource Guard/launchd-error.log`

```sh
./uninstall.sh
```

This unloads the agent and removes its login registration. The app, source and logs remain available.

The original resource investigation is in `evidence/report.md` and `evidence/summary.json`. Raw exported traces remain local in `evidence/` and are excluded from Git.
