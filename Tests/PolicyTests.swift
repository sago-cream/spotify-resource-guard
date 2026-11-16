import Foundation

func runTests() {
    var checks = 0
    func check(_ condition: Bool, _ label: String) {
        if !condition { fputs("FAIL: \(label)\n", stderr); exit(1) }
        checks += 1
    }
    func feed(_ policy: inout GuardPolicy, from: Int = 0, through: Int = 300,
              state: String = "paused", background: Bool = true,
              cpu: Double? = 3, memory: UInt64 = 0, identity: String = "1:1") -> String? {
        var result: String?
        for time in stride(from: from, through: through, by: 15) {
            result = policy.evaluate(now: Double(time), identity: identity, background: background,
                                     playback: state, cpu: cpu, footprint: memory)
        }
        return result
    }
    var p = GuardPolicy()
    check(feed(&p, through: 285) == nil, "five minute grace")
    check(feed(&p, from: 300, through: 300) == "sustained_cpu", "sustained idle CPU quits")
    p = GuardPolicy()
    check(feed(&p, cpu: 0, memory: 1024 * 1024 * 1024) == "sustained_memory", "idle memory quits")
    for state in ["playing", "unknown", "permission_denied", "unavailable", "error_-600"] {
        p = GuardPolicy()
        check(feed(&p, through: 600, state: state, memory: 2 * 1024 * 1024 * 1024) == nil, "protect \(state)")
    }
    p = GuardPolicy()
    check(feed(&p, through: 600, background: false) == nil, "foreground protected")
    p = GuardPolicy()
    check(feed(&p, through: 600, cpu: 0.5) == nil, "low resources protected")
    p = GuardPolicy()
    _ = feed(&p, through: 285)
    check(feed(&p, from: 300, through: 300, state: "playing") == nil, "playback resets grace")
    check(feed(&p, from: 315, through: 600) == nil, "fresh grace after playback")
    p = GuardPolicy()
    _ = feed(&p, through: 285)
    check(feed(&p, from: 300, through: 300, identity: "2:2") == nil, "restart resets grace")
    p = GuardPolicy()
    _ = feed(&p, through: 285)
    check(feed(&p, from: 400, through: 400) == nil, "sleep or sampling gap resets grace")
    p = GuardPolicy()
    _ = feed(&p, through: 300, cpu: 0)
    check(feed(&p, from: 315, through: 390) == nil, "brief CPU spike protected")
    check(feed(&p, from: 405, through: 405) == "sustained_cpu", "90 seconds of CPU required")
    p = GuardPolicy()
    _ = feed(&p, through: 300, cpu: 0)
    check(feed(&p, from: 315, through: 390, cpu: 0, memory: 1024 * 1024 * 1024) == nil, "brief memory spike protected")
    var metrics = [GuardMetric](repeating: GuardMetric(), count: 256)
    let count = guard_metrics(getpid(), &metrics, 256)
    check(count > 0 && metrics[0].footprint > 0, "live native metrics")
    var children: [Process] = []
    for _ in 0..<4 {
        let child = Process()
        child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
        child.arguments = ["--metric-child"]
        try! child.run()
        children.append(child)
    }
    let familyCount = guard_metrics(getpid(), &metrics, 256)
    let measuredPIDs = Set(metrics.prefix(max(0, Int(familyCount))).map { $0.pid })
    check(children.allSatisfy { measuredPIDs.contains($0.processIdentifier) }, "all child processes included")
    for child in children { child.terminate(); child.waitUntilExit() }
    check(guard_metrics(-1, &metrics, 256) == -1, "invalid process fails safely")
    check(playbackState(pid: 2147483647) != "paused", "missing playback target fails safely")
    print("Passed \(checks) checks")
}
