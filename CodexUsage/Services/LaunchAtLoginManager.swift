import Foundation
import ServiceManagement

enum LaunchAtLoginManager {
    private static let label = "com.dariopirozzo.CodexUsage.login"
    private static var agentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled || FileManager.default.fileExists(atPath: agentURL.path)
    }

    static func enable() throws {
        if SMAppService.mainApp.status != .notFound {
            do {
                try SMAppService.mainApp.register()
                if SMAppService.mainApp.status == .enabled { return }
            } catch { /* Use the LaunchAgent fallback below. */ }
        }
        let directory = agentURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": ["/usr/bin/open", "-a", Bundle.main.bundlePath],
            "RunAtLoad": true,
            "KeepAlive": false
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: agentURL, options: .atomic)
    }

    static func disable() throws {
        if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
        if FileManager.default.fileExists(atPath: agentURL.path) {
            try FileManager.default.removeItem(at: agentURL)
        }
    }
}
