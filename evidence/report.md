# Spotify resource investigation

Requested window: **2026-11-16 15:59–16:09 Asia/Taipei**. Spotify PID 49447 exited at **16:08:08**, before the live inspection.

macOS stores these coalition counters at approximately ten-minute intervals. The nearest measured interval is **15:57:33–16:07:33**, which overlaps the requested window. These are Spotify's app-group counters, including its helpers, rather than a renderer-only profile.

- CPU: **17.612 CPU seconds in 600 seconds**, or **2.94% of one core** on average.
- GPU: **0 additional GPU seconds**; both samples read 107176484972 ns.
- Anonymous memory: **1.112 GB → 1.092 GB**, across **8 processes**.
- Compressed-memory counter: **524.9 MB → 594.3 MB**. This is reported separately; do not add it to the anonymous-memory number.
- macOS reports normal system memory pressure throughout the requested window.

CPU and retained memory use are confirmed. These records do **not** identify the renderer's CPU share or prove that it was drawing frames. No GPU counter increase was recorded. The user's report supplies the background/not-playing context; the archived media logs do not independently establish playback state throughout the interval. RunningBoard records include an inactive App Nap assertion with PreventLowPriorirtyCPU, PreventBackgroundSockets and PreventTimerThrottleTier0 attributes; those are not a stack trace or proof of rendering.

Sources on disk: `/var/db/systemstats` and macOS unified logging. Exported locally in this directory: `systemstats-context.txt`, `systemstats-last10m.txt`, `systemstats-dashboard.txt`, `spotify-unified-last10m.ndjson`, and machine-readable `summary.json`.

Reproduce the counter extraction:

```sh
systemstats --dump -s '2026-11-16 15:45:00' -e '2026-11-16 16:09:00'
```

Match `CoalitionMemory` records with `cid = 323138` to `CoalitionUsage` records bearing `com.spotify.client`. Subtract cumulative CPU/GPU counters before converting nanoseconds to seconds. The dashboard's requested-window CPU estimate is 2.5%; the direct 2.94% figure above uses the actual enclosing counter timestamps rather than interpolating the requested boundaries.

## Installed guard validation

A separate controlled relaunch was used to validate the installed LaunchAgent. Its own playback query reported **paused**, and the app remained in the background. Sampling began at **16:20:33**, covering six live app processes with approximately **905–916 MB physical footprint**, including **262–268 MB in the renderer**. CPU after relaunch was low. These live numbers use physical footprint and should not be compared directly with the historical anonymous-memory field.

At **16:25:36**, the installed guard logged `quit_requested` with reason `sustained_memory`, after the full five-minute idle grace. At **16:25:51**, it logged `spotify_not_running`. Process inspection then confirmed that Spotify and all its helpers had exited. The guard remained active, at 0% sampled CPU and approximately 28 MB resident memory. The local machine-readable transcript is `live-validation.json`.

The build passed **21 checks**, including active-playback and foreground protection, unreadable playback fail-safe behavior, idle and sustained-resource timers, restart and sleep-gap resets, actual process-tree metrics, and missing-process handling. The installed app signature, LaunchAgent plist, shell syntax and running service state were also verified.
