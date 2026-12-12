import Foundation

func runTests() {
    var checks = 0
    func check(_ condition: Bool, _ label: String) {
        if !condition { fputs("FAIL: \(label)\n", stderr); exit(1) }
        checks += 1
    }
    func feed(_ policy: inout GuardPolicy, from: Int = 0, through: Int = 90,
              state: String = "paused", background: Bool = true,
              cpu: Double? = 30, rendererCPU: Double? = 0, identity: String = "1:1") -> String? {
        var result: String?
        for time in stride(from: from, through: through, by: 15) {
            result = policy.evaluate(now: Double(time), identity: identity, background: background,
                                     playback: state, cpu: cpu, rendererCPU: rendererCPU)
        }
        return result
    }
    var p = GuardPolicy()
    check(feed(&p, through: 75) == nil, "short CPU spike protected")
    check(feed(&p, from: 90, through: 90) == "sustained_cpu", "90 seconds of paused excessive CPU suffices without a separate idle grace")
    p = GuardPolicy()
    check(feed(&p, cpu: 25) == "sustained_cpu", "total CPU threshold inclusive")
    p = GuardPolicy()
    check(feed(&p, cpu: 12, rendererCPU: 10) == "sustained_renderer_cpu", "renderer CPU threshold inclusive")
    p = GuardPolicy()
    check(feed(&p, state: "stopped", cpu: 12, rendererCPU: 10) == "sustained_renderer_cpu", "stopped playback eligible")
    p = GuardPolicy()
    check(feed(&p, through: 86_400, cpu: 0.024, rendererCPU: 0.0034) == nil, "24 hours of paused low CPU never quits")
    p = GuardPolicy()
    check(feed(&p, through: 600, cpu: 3, rendererCPU: 2) == nil, "old CPU threshold no longer causes quits")
    p = GuardPolicy()
    check(feed(&p, through: 600, cpu: 24.99, rendererCPU: 9.99) == nil, "just below both thresholds stays open")
    for state in ["playing", "unknown", "permission_denied", "unavailable", "error_-600"] {
        p = GuardPolicy()
        check(feed(&p, through: 600, state: state, cpu: 50, rendererCPU: 40) == nil, "protect \(state)")
    }
    p = GuardPolicy()
    check(feed(&p, through: 600, background: false, cpu: 50, rendererCPU: 40) == nil, "foreground protected")
    p = GuardPolicy()
    check(feed(&p, through: 600, cpu: 0.5) == nil, "low resources protected")
    p = GuardPolicy()
    _ = feed(&p, through: 75)
    check(feed(&p, from: 90, through: 90, state: "playing") == nil, "playback resets CPU timer")
    check(feed(&p, from: 105, through: 180) == nil, "fresh sustained interval after playback")
    check(feed(&p, from: 195, through: 195) == "sustained_cpu", "quits only after fresh 90 second interval")
    p = GuardPolicy()
    _ = feed(&p, through: 75, cpu: 12, rendererCPU: 10)
    check(feed(&p, from: 90, through: 90, background: false, cpu: 12, rendererCPU: 10) == nil, "foreground resets renderer timer")
    check(feed(&p, from: 105, through: 180, cpu: 12, rendererCPU: 10) == nil, "fresh sustained interval after foreground use")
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
    p = GuardPolicy()
    _ = feed(&p, through: 300, cpu: 0)
    check(feed(&p, from: 315, through: 390, cpu: 12, rendererCPU: 10) == nil, "brief renderer spike protected")
    check(feed(&p, from: 405, through: 405, cpu: 12, rendererCPU: 10) == "sustained_renderer_cpu", "90 seconds of renderer CPU required")
    p = GuardPolicy()
    _ = feed(&p, through: 300, cpu: 0)
    _ = feed(&p, from: 315, through: 375, cpu: 12, rendererCPU: 10)
    check(feed(&p, from: 390, through: 390, cpu: 1, rendererCPU: 0) == nil, "quiet renderer resets sustained timer")
    check(feed(&p, from: 405, through: 480, cpu: 12, rendererCPU: 10) == nil, "renderer must stay busy after quiet sample")
    check(feed(&p, from: 495, through: 495, cpu: 12, rendererCPU: 10) == "sustained_renderer_cpu", "renderer qualifies after fresh sustained interval")
    p = GuardPolicy()
    _ = feed(&p, through: 300, cpu: 0)
    _ = feed(&p, from: 315, through: 390, cpu: 50, rendererCPU: 40)
    check(feed(&p, from: 405, through: 405, cpu: nil, rendererCPU: nil) == nil, "missing samples reset both CPU timers")
    check(feed(&p, from: 420, through: 495, cpu: 50, rendererCPU: 40) == nil, "fresh sustained interval required after missing metrics")
    p = GuardPolicy()
    _ = feed(&p, through: 300, cpu: 0)
    _ = feed(&p, from: 315, through: 390, cpu: 30, rendererCPU: 0)
    check(feed(&p, from: 405, through: 405, cpu: 12, rendererCPU: 10) == nil, "aggregate and renderer timers cannot be combined")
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
