#if os(macOS)
import AppKit
import ShowKit
import SwiftUI
import Testing
@testable import ShowShelf

/// These run inside the real app, so they prove that it opens a window and that every page can be shown in it.
@MainActor @Suite(.serialized) struct InterfaceWindowTests {
    private func window() async throws -> NSWindow {
        for _ in 0..<100 {
            if let found = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }), ShelfModel.current?.isReady == true { return found }
            try await Task.sleep(for: .milliseconds(100))
        }
        let seen = NSApp.windows.map { "\(type(of: $0)) visible: \($0.isVisible)" }
        return try #require(nil as NSWindow?, "No window opened. Windows: \(seen)")
    }

    @Test func aWindowOpensAtLaunch() async throws {
        #expect(try await window().frame.width >= 760)
    }

    @Test func everyPageOpens() async throws {
        let window = try await window()
        let app = try #require(ShelfModel.current)
        app.demo = DemoShelf()
        defer { app.demo = nil; app.sheet = nil; app.section = .shows }
        let show = try #require(app.shows.first), band = try #require(app.bands.first?.name)
        func settle(_ step: String) async throws {
            print("PAGE: \(step)")
            try await Task.sleep(for: .milliseconds(500))
            window.contentView?.layoutSubtreeIfNeeded()
            #expect(window.isVisible, "The window went away at \(step)")
        }
        try await settle("shelf")
        app.open(show: show.id); try await settle("show from the shelf")
        app.isQueueShown = true; try await settle("queue")
        app.isQueueShown = false; app.path = []; try await settle("back")
        let layout = UserDefaults.standard.string(forKey: "shelfLayout")
        UserDefaults.standard.set("table", forKey: "shelfLayout"); try await settle("shelf as a list")
        UserDefaults.standard.set(layout, forKey: "shelfLayout")
        for section in [ShelfModel.Section.favorites, .band(band), .needsALook, .folders, .phone, .shows] {
            app.section = section
            try await settle("\(section)")
        }
        app.open(show: show.id); try await settle("show again")
        app.open(band: band); try await settle("band from a show")
        for sheet in [ShelfModel.Sheet.edit(show.id), .unlock] {
            app.sheet = sheet; try await settle("\(sheet)")
            app.sheet = nil; try await settle("sheet closed")
        }
    }
}
#endif
