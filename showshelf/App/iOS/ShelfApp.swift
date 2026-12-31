import SwiftUI

@main
struct ShelfApp: App {
    @State private var app = ShelfModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup { ShelfRootView().environment(app) }
            .onChange(of: phase) { _, phase in
                switch phase {
                case .background: app.player.didEnterBackground()
                case .active: app.player.willEnterForeground()
                default: break
                }
            }
    }
}
