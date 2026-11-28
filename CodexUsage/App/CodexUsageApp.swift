import SwiftUI
import AppKit

@main
struct CodexUsageApp: App {
    @StateObject private var model = UsageViewModel()

    private static let menuIcon: NSImage? = {
        guard let url = Bundle.main.url(forResource: "CodexMenuIcon", withExtension: "svg"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.size = NSSize(width: 15, height: 15)
        image.isTemplate = true
        return image
    }()

    var body: some Scene {
#if DEBUG
        WindowGroup("Codex Usage UI Test") {
            MenuBarContentView(model: model)
        }
#endif
        MenuBarExtra {
            MenuBarContentView(model: model)
                .onAppear { model.start() }
        } label: {
            HStack(spacing: 4) {
                if let icon = Self.menuIcon {
                    Image(nsImage: icon)
                        .accessibilityHidden(true)
                }
                Text(model.menuTitle)
            }
            .accessibilityLabel("Codex, \(model.menuTitle)")
        }
        .menuBarExtraStyle(.window)
    }
}
