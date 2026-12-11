import AppKit
import Carbon

let spotifyID = "com.spotify.client"
let args = CommandLine.arguments
let fileManager = FileManager.default
let support = fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Spotify Resource Guard")
let logs = fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Spotify Resource Guard")
let statusURL = support.appendingPathComponent("status.json")
let traceURL = logs.appendingPathComponent("samples.ndjson")
let once = args.contains("--once")
let dryRun = args.contains("--dry-run")

func fourCC(_ value: String) -> OSType { value.utf8.reduce(0) { ($0 << 8) | OSType($1) } }

// PID addressing never launches or relaunches Spotify.
func playbackState(pid: pid_t) -> String {
    let property = NSAppleEventDescriptor.record()
    property.setDescriptor(NSAppleEventDescriptor(typeCode: fourCC("prop")), forKeyword: fourCC("want"))
    property.setDescriptor(NSAppleEventDescriptor(enumCode: fourCC("prop")), forKeyword: fourCC("form"))
    property.setDescriptor(NSAppleEventDescriptor(typeCode: fourCC("pPlS")), forKeyword: fourCC("seld"))
    property.setDescriptor(NSAppleEventDescriptor.null(), forKeyword: fourCC("from"))
    guard let object = property.coerce(toDescriptorType: fourCC("obj ")) else { return "unknown" }
    let event = NSAppleEventDescriptor(eventClass: fourCC("core"), eventID: fourCC("getd"),
        targetDescriptor: NSAppleEventDescriptor(processIdentifier: pid), returnID: -1, transactionID: 0)
    event.setParam(object, forKeyword: fourCC("----"))
    do {
        let reply = try event.sendEvent(options: [.waitForReply, .neverInteract], timeout: 2)
        let error = reply.paramDescriptor(forKeyword: fourCC("errn"))?.int32Value ?? 0
        if error != 0 { return error == -1743 ? "permission_denied" : "error_\(error)" }
        switch reply.paramDescriptor(forKeyword: fourCC("----"))?.enumCodeValue {
        case fourCC("kPSP"): return "playing"
        case fourCC("kPSp"): return "paused"
        case fourCC("kPSS"): return "stopped"
        default: return "unknown"
        }
    } catch {
        let detail = error as NSError
        return detail.code == -1743 ? "permission_denied" : "unavailable_\(detail.domain)_\(detail.code)"
    }
}

func writeJSON(_ object: [String: Any], to url: URL) {
    if let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]) {
        try? data.write(to: url, options: .atomic)
    }
}

func record(_ object: [String: Any]) {
    writeJSON(object, to: statusURL)
    guard var data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) else { return }
    data.append(10)
    if let size = (try? fileManager.attributesOfItem(atPath: traceURL.path)[.size]) as? NSNumber,
       size.intValue >= 5 * 1024 * 1024 {
        let previous = logs.appendingPathComponent("samples.previous.ndjson")
        try? fileManager.removeItem(at: previous)
        try? fileManager.moveItem(at: traceURL, to: previous)
    }
    if !fileManager.fileExists(atPath: traceURL.path) { fileManager.createFile(atPath: traceURL.path, contents: nil) }
    if let handle = try? FileHandle(forWritingTo: traceURL) {
        defer { try? handle.close() }
        _ = try? handle.seekToEnd(); try? handle.write(contentsOf: data)
    }
    if once, let string = String(data: data, encoding: .utf8) { print(string, terminator: "") }
}

struct Sample {
    let time: Double
    let processes: [String: UInt64]
}
var previous: Sample?
var policy = GuardPolicy()
var lastAbsent = false

func tick() {
    autoreleasepool {
        let now = ProcessInfo.processInfo.systemUptime
        let timestamp = ISO8601DateFormatter().string(from: Date())
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: spotifyID).first else {
            policy.reset(); previous = nil
            if !lastAbsent || once { record(["time": timestamp, "action": "spotify_not_running", "dry_run": dryRun]) }
            lastAbsent = true
            return
        }
        lastAbsent = false
        var metrics = [GuardMetric](repeating: GuardMetric(), count: 256)
        let count = guard_metrics(app.processIdentifier, &metrics, Int32(metrics.count))
        guard count > 0 else {
            policy.reset(); previous = nil
            record(["time": timestamp, "action": "metrics_unavailable", "pid": app.processIdentifier])
            return
        }
        let current = Array(metrics.prefix(Int(count)))
        let counters = Dictionary(uniqueKeysWithValues: current.map { ("\($0.pid):\($0.birth)", $0.cpu_ns) })
        let elapsed = previous.map { now - $0.time } ?? 0
        var cpu: Double?
        var rendererCPU: Double?
        if let prev = previous, elapsed > 0, elapsed <= 45 {
            var total: UInt64 = 0, render: UInt64 = 0
            for metric in current {
                if let old = prev.processes["\(metric.pid):\(metric.birth)"], metric.cpu_ns >= old {
                    total += metric.cpu_ns - old
                    if metric.renderer != 0 { render += metric.cpu_ns - old }
                }
            }
            cpu = Double(total) / 1e9 / elapsed * 100
            rendererCPU = Double(render) / 1e9 / elapsed * 100
        }
        previous = Sample(time: now, processes: counters)
        let footprint = current.reduce(UInt64(0)) { $0 + $1.footprint }
        let state = playbackState(pid: app.processIdentifier)
        let background = NSWorkspace.shared.frontmostApplication?.processIdentifier != app.processIdentifier && !app.isActive
        let identity = "\(app.processIdentifier):\(current[0].birth)"
        let reason = policy.evaluate(now: now, identity: identity, background: background,
                                     playback: state, cpu: cpu, rendererCPU: rendererCPU)
        var entry: [String: Any] = ["time": timestamp, "pid": app.processIdentifier,
            "playback": state, "background": background, "footprint_bytes": footprint,
            "renderer_footprint_bytes": current.filter { $0.renderer != 0 }.reduce(UInt64(0)) { $0 + $1.footprint },
            "process_count": count, "dry_run": dryRun, "action": "observe"]
        if let cpu { entry["cpu_percent"] = cpu }
        if let rendererCPU { entry["renderer_cpu_percent"] = rendererCPU }
        if let reason {
            entry["reason"] = reason
            if dryRun { entry["action"] = "would_quit" }
            else {
                // Recheck both protections after measuring and before graceful termination.
                let fresh = playbackState(pid: app.processIdentifier)
                if !app.isTerminated, !app.isActive,
                   NSWorkspace.shared.frontmostApplication?.processIdentifier != app.processIdentifier,
                   fresh == "paused" || fresh == "stopped" {
                    entry["action"] = app.terminate() ? "quit_requested" : "quit_request_failed"
                } else { entry["action"] = "quit_cancelled_state_changed" }
            }
            policy.reset()
        }
        record(entry)
    }
}

if args.contains("--metric-child") { Thread.sleep(forTimeInterval: 10); exit(0) }
if args.contains("--self-test") {
    runTests()
    exit(0)
}
if let index = args.firstIndex(of: "--probe-pid"), index + 1 < args.count, let pid = Int32(args[index + 1]) {
    print(playbackState(pid: pid)); exit(0)
}
try fileManager.createDirectory(at: support, withIntermediateDirectories: true)
try fileManager.createDirectory(at: logs, withIntermediateDirectories: true)
_ = NSApplication.shared
NSApp.setActivationPolicy(.prohibited)
if once { tick(); exit(0) }
let timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in tick() }
timer.tolerance = 3
tick()
RunLoop.main.run()
