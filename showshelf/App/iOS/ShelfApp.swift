import SwiftUI

@main
struct ShelfApp: App {
    private var app: ShelfModel { .main }
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup { ShelfRootView() }
            .onChange(of: phase) { _, phase in
                switch phase {
                case .background: app.player.didEnterBackground()
                case .active: app.player.willEnterForeground()
                default: break
                }
            }
    }
}
