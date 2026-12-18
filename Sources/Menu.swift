import SwiftUI
import ServiceManagement

final class Monitor: ObservableObject {
    static let shared = Monitor()
    @Published var summary = "Checking Spotify…"
    @Published var cpu = ""
    @Published var threshold = policy.threshold
    @Published var login = SMAppService.mainApp.status
    @Published var error: String?
    private var timer: Timer?

    func update(_ sample: [String: Any]) {
        switch sample["action"] as? String {
        case "spotify_not_running": summary = "Spotify isn’t running"
        case "metrics_unavailable": summary = "CPU data unavailable"
        case "quit_requested": summary = "Asked Spotify to quit"
        case "quit_request_failed": summary = "Spotify couldn’t quit"
        default:
            switch sample["playback"] as? String {
            case "playing": summary = "Spotify is playing"
            case "paused": summary = "Spotify is paused"
            case "stopped": summary = "Spotify is stopped"
            case "permission_denied": summary = "Allow Spotify in Automation"
            default: summary = "Playback status unavailable"
            }
        }
        cpu = (sample["cpu_percent"] as? Double).map { String(format: "Spotify CPU   %.1f%%", $0) } ?? ""
    }

    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            error = nil
        } catch { self.error = error.localizedDescription }
        login = SMAppService.mainApp.status
    }

    func start() {
        guard timer == nil else { return }
        if !dryRun {
            do { try retireLegacyAgents() }
            catch {
                let alert = NSAlert(error: error)
                alert.runModal()
                NSApp.terminate(nil)
                return
            }
            if !UserDefaults.standard.bool(forKey: "configuredLogin") {
                if login != .enabled && login != .requiresApproval { setLogin(true) }
                UserDefaults.standard.set(true, forKey: "configuredLogin")
            }
        }
        sample()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in self.sample() }
        timer?.tolerance = 3
    }

    func sample() {
        login = SMAppService.mainApp.status
        tick()
    }

    func setThreshold(_ value: Int) {
        guard threshold != value else { return }
        policy = GuardPolicy(threshold: value)
        previous = nil
        threshold = policy.threshold
        UserDefaults.standard.set(threshold, forKey: "cpuThreshold")
    }
}

// Stop the old KeepAlive job before the menu app takes its first sample.
private func retireLegacyAgents() throws {
    for name in ["spotify-idle-guard", "spotify-resource-guard"] {
        let label = "dev.hsichen." + name
        let plist = fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist")
        guard fileManager.fileExists(atPath: plist.path) else { continue }
        func launchctl(_ action: String) throws -> Bool {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            process.arguments = [action, "gui/\(getuid())/\(label)"]
            process.standardOutput = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }
        if try launchctl("print") && !launchctl("bootout") {
            throw NSError(domain: label, code: 1, userInfo: [NSLocalizedDescriptionKey:
                "Couldn’t stop the previous guard. Run its uninstall.sh before opening this app."])
        }
        try fileManager.trashItem(at: plist, resultingItemURL: nil)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Monitor.shared.start()
    }
}

struct GuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @ObservedObject private var monitor = Monitor.shared

    var body: some Scene {
        MenuBarExtra("Spotify Resource Guard", systemImage: "shield.lefthalf.filled") {
            Text(monitor.summary)
            if !monitor.cpu.isEmpty { Text(monitor.cpu) }
            Divider()
            Menu("CPU Threshold · \(monitor.threshold)%") {
                Picker("CPU Threshold", selection: Binding(get: { monitor.threshold }, set: monitor.setThreshold)) {
                    ForEach(GuardPolicy.thresholds, id: \.self) { value in
                        Text(value == GuardPolicy.defaultThreshold ? "\(value)% (Default)" : "\(value)%").tag(value)
                    }
                }.pickerStyle(.inline)
            }
            Toggle("Start at Login", isOn: Binding(get: { monitor.login == .enabled }, set: monitor.setLogin))
            if let error = monitor.error { Text(error) }
            if monitor.login == .requiresApproval || monitor.error != nil {
                Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
            }
            Divider()
            Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
        }
    }
}
