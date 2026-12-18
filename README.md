# Spotify Resource Guard

A Mac menu bar app that quits Spotify when it’s paused or stopped in the background and keeps using too much CPU. It leaves playback alone and has no idle timeout.

## Install

**[Download the signed and notarized Mac app](https://github.com/sago-cream/spotify-resource-guard/releases/latest/download/SpotifyResourceGuard.dmg)** · macOS 13 or later · Apple silicon and Intel

Open the disk image, drag **Spotify Resource Guard** into **Applications**, then open the app from there. No compiler required.

Or use Homebrew:

```sh
brew install --cask sago-cream/tap/spotify-resource-guard
open "/Applications/Spotify Resource Guard.app"
```

Open Spotify and click **Allow** when macOS asks for permission. Click the shield in the menu bar to check playback and CPU usage, pause monitoring, or change **Start at Login**. Login is enabled on first launch. If macOS asks for approval, open **System Settings → General → Login Items**.

If playback is unavailable, use **Automation Settings** in the shield menu and allow Spotify Resource Guard to control Spotify. Without access the guard leaves Spotify running.

Upgrading from the previous script installer? The first launch stops the old login agent and moves its registration to Trash. You can remove the old app in your home folder’s Applications directory. The new signed app may need fresh Automation permission.

## When Spotify quits

The guard checks every 15 seconds. It only requests a quit if Spotify is paused or stopped in the background **and** at least one of these CPU conditions is sustained for 90 seconds while in that state:

- Renderer CPU at least **10% of one core** (`sustained_renderer_cpu`).
- Total Spotify CPU at least **25% of one core** (`sustained_cpu`), to catch heavy work in other helpers too.

There is no pause timeout or separate five-minute idle grace. Low CPU usage means Spotify can stay paused indefinitely. Memory footprint is logged for diagnosis only; it never triggers a quit. The former 768 MiB memory rule was closing Spotify even at near-zero CPU, contrary to the original goal of protecting against background rendering heat. GPU activity and temperature are not measured directly. Bringing Spotify forward, playing music, unreadable playback state, app restarts, and sampling gaps over 45 seconds reset the relevant timers. Missing or below-threshold CPU samples reset their respective sustained CPU timers. Playback and foreground status are checked again immediately before requesting a normal quit. The guard does not force-kill Spotify or launch it.

CPU and physical footprint are measured through macOS libproc for Spotify and its child processes within Spotify's app bundle. The guard converts user and system CPU ticks to nanoseconds using the host Mach timebase before computing percentages. A renderer using two full cores reads 200%. Older guard logs treated ticks as nanoseconds and underreported CPU on Macs with a non-unit timebase. Logs include separate renderer CPU and footprint values. CPU between samples only counts surviving processes with matching start identities; short-lived exited helpers may be undercounted. Playback comes from Spotify's installed scripting dictionary, using an Apple event addressed to its PID. macOS may require Automation consent; denied, unknown and timed-out queries prevent quitting.

When Spotify is absent, the guard only checks running applications; it spawns no polling commands. Native metrics avoid running `ps`, Swift, Python or AppleScript interpreters every interval. Two sample logs are retained, capped at approximately 5 MiB each. Logs contain resource measurements and playback state, without track metadata.

## Update or remove

Quit the guard from its menu before upgrading. Use `brew upgrade --cask spotify-resource-guard` or replace the app from the latest disk image, then reopen it.

To remove it, turn off **Start at Login** and quit the app. Run `brew uninstall --cask spotify-resource-guard` or move the manually installed app to Trash. Logs remain in `~/Library/Logs/Spotify Resource Guard` and the latest sample in `~/Library/Application Support/Spotify Resource Guard/status.json`.

## Build and test

With Xcode installed, run the universal build and policy checks, then package a local ad hoc build:

```sh
./build.sh
./scripts/package.sh 1.0.0
```

For a release, export `SIGN_IDENTITY` (Developer ID Application) and `NOTARY_PROFILE` (a notarytool Keychain profile) before packaging. Run `./scripts/notarize.sh` to notarize and staple both the app and disk image. Publish the versioned DMG and a copy named `SpotifyResourceGuard.dmg` for the stable download link. Update the Homebrew cask with the versioned URL and final SHA-256.

The original resource investigation is in `evidence/report.md` and `evidence/summary.json`.
