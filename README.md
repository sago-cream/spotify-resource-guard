# Spotify Resource Guard

A Mac menu bar app that quits Spotify when it keeps using CPU while paused or stopped in the background.
It leaves Spotify alone while music is playing or the app is in front.

## Install

[Download for macOS 13 or later](https://github.com/sago-cream/spotify-resource-guard/releases/latest/download/SpotifyResourceGuard.dmg), then drag the app into Applications.

Or install with Homebrew:

```sh
brew install --cask sago-cream/tap/spotify-resource-guard
```

Open Spotify Resource Guard, then Spotify. Click **Allow** when macOS asks to check playback.

## Menu bar

Click the shield to see Spotify’s CPU usage, change **CPU Threshold**, or toggle **Start at Login**.
The default is **25% of one CPU core**. Spotify must stay at or above the threshold for 90 seconds before the guard asks it to quit.
