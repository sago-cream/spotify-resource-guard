import Foundation

struct GuardPolicy {
    var idleSeconds: Double = 300
    var sustainedSeconds: Double = 90
    var cpuThreshold: Double = 2
    var memoryThreshold: UInt64 = 768 * 1024 * 1024
    private var idleSince: Double?
    private var cpuSince: Double?
    private var memorySince: Double?
    private var lastTick: Double?
    private var identity: String?

    mutating func reset() {
        idleSince = nil; cpuSince = nil; memorySince = nil
        lastTick = nil; identity = nil
    }

    mutating func evaluate(now: Double, identity current: String, background: Bool,
                           playback: String, cpu: Double?, footprint: UInt64) -> String? {
        if identity != current || (lastTick.map { now - $0 > 45 || now < $0 } ?? false) { reset() }
        identity = current; lastTick = now
        guard background, playback == "paused" || playback == "stopped" else {
            idleSince = nil; cpuSince = nil; memorySince = nil
            return nil
        }
        if idleSince == nil { idleSince = now }
        if let cpu, cpu >= cpuThreshold {
            if cpuSince == nil { cpuSince = now }
        } else { cpuSince = nil }
        if footprint >= memoryThreshold {
            if memorySince == nil { memorySince = now }
        } else { memorySince = nil }
        guard now - idleSince! >= idleSeconds else { return nil }
        if let since = cpuSince, now - since >= sustainedSeconds { return "sustained_cpu" }
        if let since = memorySince, now - since >= sustainedSeconds { return "sustained_memory" }
        return nil
    }
}
