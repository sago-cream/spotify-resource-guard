import Foundation

struct GuardPolicy {
    var sustainedSeconds: Double = 90
    // Percent of one CPU core, not percent of the whole machine.
    var cpuThreshold: Double = 25
    var rendererCPUThreshold: Double = 10
    private var cpuSince: Double?
    private var rendererCPUSince: Double?
    private var lastTick: Double?
    private var identity: String?

    mutating func reset() {
        cpuSince = nil; rendererCPUSince = nil
        lastTick = nil; identity = nil
    }

    mutating func evaluate(now: Double, identity current: String, background: Bool,
                           playback: String, cpu: Double?, rendererCPU: Double?) -> String? {
        if identity != current || (lastTick.map { now - $0 > 45 || now < $0 } ?? false) { reset() }
        identity = current; lastTick = now
        guard background, playback == "paused" || playback == "stopped" else {
            cpuSince = nil; rendererCPUSince = nil
            return nil
        }
        if let cpu, cpu >= cpuThreshold {
            if cpuSince == nil { cpuSince = now }
        } else { cpuSince = nil }
        if let rendererCPU, rendererCPU >= rendererCPUThreshold {
            if rendererCPUSince == nil { rendererCPUSince = now }
        } else { rendererCPUSince = nil }
        if let since = rendererCPUSince, now - since >= sustainedSeconds { return "sustained_renderer_cpu" }
        if let since = cpuSince, now - since >= sustainedSeconds { return "sustained_cpu" }
        return nil
    }
}
