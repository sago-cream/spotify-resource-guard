import Foundation

struct GuardPolicy {
    static let thresholds = [5, 10, 15, 20, 25, 30, 50, 75, 100]
    static let defaultThreshold = 25
    let threshold: Int
    private var cpuSince: Double?
    private var lastTick: Double?
    private var identity: String?

    init(threshold: Int = defaultThreshold) {
        self.threshold = Self.thresholds.contains(threshold) ? threshold : Self.defaultThreshold
    }

    mutating func reset() {
        cpuSince = nil
        lastTick = nil
        identity = nil
    }

    mutating func evaluate(now: Double, identity current: String, background: Bool,
                           playback: String, cpu: Double?) -> String? {
        if identity != current || (lastTick.map { now - $0 > 45 || now < $0 } ?? false) { reset() }
        identity = current
        lastTick = now
        guard background, playback == "paused" || playback == "stopped",
              let cpu, cpu >= Double(threshold) else {
            cpuSince = nil
            return nil
        }
        if let since = cpuSince {
            if now - since >= 90 { return "sustained_cpu" }
        } else { cpuSince = now }
        return nil
    }
}
