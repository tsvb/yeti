import SwiftUI

@main
struct ShelfApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app = ShelfModel()

    var body: some Scene {
        Window(AppInfo.name, id: "shelf") {
            ShelfRootView()
                .environment(app)
                .onAppear { delegate.app = app }
                .frame(minWidth: 760, minHeight: 480)
        }
        .defaultSize(width: 1180, height: 760)
        .commands { ShelfCommands(app: app) }

        Settings { MacSettings().environment(app) }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var app: ShelfModel? { didSet { deliver() } }
    private var dropped: [URL] = []

    /// Folders dropped on the Dock icon. They can arrive before the window does.
    func application(_ application: NSApplication, open urls: [URL]) {
        dropped += urls.filter(\.isFileURL)
        deliver()
    }

    /// Closing the window should not stop the music.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func deliver() {
        guard let app, !dropped.isEmpty else { return }
        app.addFolders(dropped)
        dropped = []
    }
}
