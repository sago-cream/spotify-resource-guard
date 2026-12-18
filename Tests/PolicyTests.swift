import Foundation

func runTests() {
    var checks = 0
    func check(_ condition: Bool, _ label: String) {
        if !condition { fputs("FAIL: \(label)\n", stderr); exit(1) }
        checks += 1
    }
    func feed(_ policy: inout GuardPolicy, from: Int = 0, through: Int = 90,
              state: String = "paused", background: Bool = true,
              cpu: Double? = 30, identity: String = "1:1") -> String? {
        var result: String?
        for time in stride(from: from, through: through, by: 15) {
            result = policy.evaluate(now: Double(time), identity: identity, background: background,
                                     playback: state, cpu: cpu)
        }
        return result
    }
    var p = GuardPolicy()
    check(feed(&p, through: 75) == nil, "short CPU spike protected")
    check(feed(&p, from: 90, through: 90) == "sustained_cpu", "90 seconds of paused excessive CPU suffices without a separate idle grace")
    p = GuardPolicy()
    check(feed(&p, cpu: 25) == "sustained_cpu", "total CPU threshold inclusive")
    p = GuardPolicy()
    check(feed(&p, cpu: 12) == nil, "no hidden lower threshold")
    p = GuardPolicy()
    check(feed(&p, state: "stopped", cpu: 25) == "sustained_cpu", "stopped playback eligible")
    p = GuardPolicy()
    check(feed(&p, through: 86_400, cpu: 0.024) == nil, "24 hours of paused low CPU never quits")
    p = GuardPolicy()
    check(feed(&p, through: 600, cpu: 3) == nil, "old CPU threshold no longer causes quits")
    p = GuardPolicy()
    check(feed(&p, through: 600, cpu: 24.99) == nil, "just below threshold stays open")
    for state in ["playing", "unknown", "permission_denied", "unavailable", "error_-600"] {
        p = GuardPolicy()
        check(feed(&p, through: 600, state: state, cpu: 50) == nil, "protect \(state)")
    }
    p = GuardPolicy()
    check(feed(&p, through: 600, background: false, cpu: 50) == nil, "foreground protected")
    p = GuardPolicy()
    check(feed(&p, through: 600, cpu: 0.5) == nil, "low resources protected")
    p = GuardPolicy()
    _ = feed(&p, through: 75)
    check(feed(&p, from: 90, through: 90, state: "playing") == nil, "playback resets CPU timer")
    check(feed(&p, from: 105, through: 180) == nil, "fresh sustained interval after playback")
    check(feed(&p, from: 195, through: 195) == "sustained_cpu", "quits only after fresh 90 second interval")
    p = GuardPolicy()
    _ = feed(&p, through: 75, cpu: 30)
    check(feed(&p, from: 90, through: 90, background: false, cpu: 30) == nil, "foreground resets CPU timer")
    check(feed(&p, from: 105, through: 180, cpu: 30) == nil, "fresh sustained interval after foreground use")
    p = GuardPolicy()
    _ = feed(&p, through: 75)
    check(feed(&p, from: 90, through: 90, identity: "2:2") == nil, "restart resets CPU timer")
    p = GuardPolicy()
    _ = feed(&p, through: 75)
    check(feed(&p, from: 135, through: 135) == nil, "sleep or sampling gap resets CPU timer")
    p = GuardPolicy()
    _ = feed(&p, through: 300, cpu: 0)
    check(feed(&p, from: 315, through: 390) == nil, "brief CPU spike protected")
    check(feed(&p, from: 405, through: 405) == "sustained_cpu", "90 seconds of CPU required")
    p = GuardPolicy(threshold: 10)
    check(feed(&p, through: 75, cpu: 10) == nil, "custom threshold still requires 90 seconds")
    check(feed(&p, from: 90, through: 90, cpu: 10) == "sustained_cpu", "custom threshold inclusive")
    p = GuardPolicy(threshold: 50)
    check(feed(&p, through: 600, cpu: 49.99) == nil, "higher threshold protects Spotify")
    _ = feed(&p, from: 615, through: 690, cpu: 50)
    check(feed(&p, from: 705, through: 705, cpu: nil) == nil, "missing sample resets timer")
    check(feed(&p, from: 720, through: 795, cpu: 50) == nil, "fresh interval after missing metrics")
    check(feed(&p, from: 810, through: 810, cpu: 50) == "sustained_cpu", "fresh interval qualifies")
    check(GuardPolicy(threshold: 0).threshold == 25, "unset preference uses default")
    check(GuardPolicy(threshold: -1).threshold == 25, "invalid preference uses default")
    var metrics = [GuardMetric](repeating: GuardMetric(), count: 256)
    let count = guard_metrics(getpid(), &metrics, 256)
    check(count > 0 && metrics[0].footprint > 0, "live native metrics")
    // Compare against an independent CPU clock so a tick/ns mix-up fails on Apple silicon.
    func processSeconds() -> Double {
        var usage = rusage()
        precondition(getrusage(RUSAGE_SELF, &usage) == 0)
        return Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec)
            + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1e6
    }
    let initialCPU = metrics[0].cpu_ns
    let start = processSeconds()
    while processSeconds() - start < 0.1 { }
    check(guard_metrics(getpid(), &metrics, 256) > 0, "second native sample")
    let measured = Double(metrics[0].cpu_ns - initialCPU) / 1e9
    check(abs(measured - (processSeconds() - start)) < 0.01, "native CPU counter is in nanoseconds")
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
