import SwiftUI
import ServiceManagement

final class Monitor: ObservableObject {
    static let shared = Monitor()
    @Published var summary = "Checking Spotify…"
    @Published var cpu = ""
    @Published var paused = false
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
                if login == .notRegistered { setLogin(true) }
                UserDefaults.standard.set(true, forKey: "configuredLogin")
            }
        }
        sample()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in self.sample() }
        timer?.tolerance = 3
    }

    func sample() {
        login = SMAppService.mainApp.status
        if !paused { tick() }
    }

    func togglePause() {
        paused.toggle()
        previous = nil
        policy.reset()
        lastAbsent = false
        if !paused { sample() }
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
        MenuBarExtra("Spotify Resource Guard", systemImage: monitor.paused ? "pause.circle" : "shield.lefthalf.filled") {
            Text(monitor.paused ? "Guard paused" : monitor.summary)
            if !monitor.paused && !monitor.cpu.isEmpty { Text(monitor.cpu) }
            Divider()
            Button(monitor.paused ? "Resume Monitoring" : "Pause Monitoring") { monitor.togglePause() }
            Toggle("Start at Login", isOn: Binding(get: { monitor.login == .enabled }, set: monitor.setLogin))
            if let error = monitor.error { Text(error) }
            if monitor.login == .requiresApproval || monitor.error != nil {
                Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
            }
            Button("Automation Settings…") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
            }
            Button("Show Logs") { NSWorkspace.shared.open(logs) }
            Divider()
            Button("Quit Spotify Resource Guard") { NSApp.terminate(nil) }.keyboardShortcut("q")
        }
    }
}
