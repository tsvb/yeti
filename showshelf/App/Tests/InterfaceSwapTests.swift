#if os(macOS)
import AppKit
import ShowKit
import SwiftUI
import Testing
@testable import ShowShelf

/// The library can change under whatever is open: a folder is removed, a drive goes away, a scan finishes. Each of these swaps
/// the whole shelf many times with something different open. A crash stops the run at the test that caused it, so they are apart.
@MainActor @Suite(.serialized) struct InterfaceSwapTests {
    private var app: ShelfModel { .main }

    /// Runs `open` on a full shelf, takes the shelf away, and brings it back.
    private func swap(_ name: String, to other: DemoShelf? = nil, times: Int = 30, open: (ShelfModel, ShelfShow) -> Void) async throws {
        while !app.isReady { try await Task.sleep(for: .milliseconds(50)) }
        let window = try #require(NSApp.windows.first { $0.isVisible && $0.canBecomeMain })
        let full = DemoShelf()
        let show = try #require(full.shows.first)
        print("PAGE: swapping, \(name)")
        for turn in 0..<times {
            app.demo = full
            open(app, show)
            // Now and then long enough for animations to end, otherwise in the middle of them.
            try await Task.sleep(for: .milliseconds(turn % 5 == 0 ? 400 : 40))
            app.demo = other
            try await Task.sleep(for: .milliseconds(turn % 7 == 0 ? 400 : 20))
        }
        app.demo = nil
        close()
        try await Task.sleep(for: .milliseconds(500))
        #expect(window.isVisible)
    }

    private func close() {
        app.sheet = nil
        app.path = []
        app.section = .shows
        app.isQueueShown = false
        app.isSearching = false
    }

    private var smaller: DemoShelf {
        let shelf = DemoShelf()
        shelf.shows = Array(shelf.shows.suffix(3))
        return shelf
    }

    @Test func swapUnderTheShelf() async throws { try await swap("shelf") { _, _ in } }
    @Test func swapUnderAShow() async throws { try await swap("show") { app, show in app.open(show: show.id) } }
    @Test func swapUnderABand() async throws { try await swap("band") { app, _ in app.section = app.bands.first.map { .band($0.name) } } }
    @Test func swapUnderTheQueue() async throws { try await swap("queue") { app, _ in app.isQueueShown = true } }
    @Test func swapUnderSearch() async throws { try await swap("search") { app, _ in app.wantsSearch = true } }
    @Test func swapUnderASheet() async throws { try await swap("sheet") { app, show in app.sheet = .edit(show.id) } }
    @Test func swapToASmallerShelfUnderAShow() async throws {
        try await swap("a smaller shelf under a show", to: smaller) { app, show in app.open(show: show.id) }
    }
    @Test func swapToASmallerShelfUnderSearch() async throws {
        try await swap("a smaller shelf under search", to: smaller) { app, _ in app.wantsSearch = true }
    }
    @Test func changePageWithAShowOpen() async throws {
        try await swap("changing page with a show open", to: smaller) { app, show in
            app.section = .shows
            app.open(show: show.id)
            app.section = .needsALook
            app.open(show: show.id)
            app.section = .shows
        }
    }
    @Test func swapUnderAShowAndTheQueue() async throws {
        try await swap("show and queue", times: 12) { app, show in app.open(show: show.id); app.isQueueShown = true }
    }
    @Test func swapUnderAShowAndASheet() async throws {
        try await swap("show and sheet", times: 12) { app, show in app.open(show: show.id); app.sheet = .edit(show.id) }
    }
    @Test func swapUnderTheQueueAndASheet() async throws {
        try await swap("queue and sheet", times: 12) { app, show in app.isQueueShown = true; app.sheet = .edit(show.id) }
    }
    @Test func swapUnderSearchAndAShow() async throws {
        try await swap("search and show", times: 12) { app, show in app.wantsSearch = true; app.open(show: show.id) }
    }
    @Test func swapUnderSearchAndASheet() async throws {
        try await swap("search and sheet", times: 12) { app, show in app.wantsSearch = true; app.sheet = .edit(show.id) }
    }
    @Test func swapUnderEverything() async throws {
        try await swap("everything") { app, show in
            app.section = .shows
            app.wantsSearch = true
            app.open(show: show.id)
            app.isQueueShown = true
            app.sheet = .edit(show.id)
        }
    }
    /// What `everyPageOpens` did as it ended.
    @Test func closeEverythingWithTheShelf() async throws {
        while !app.isReady { try await Task.sleep(for: .milliseconds(50)) }
        print("PAGE: closing everything with the shelf")
        for turn in 0..<20 {
            app.demo = DemoShelf()
            let show = try #require(app.shows.first), band = try #require(app.bands.first?.name)
            app.open(show: show.id)
            try await Task.sleep(for: .milliseconds(150))
            app.open(band: band)
            app.sheet = turn.isMultiple(of: 2) ? .unlock : nil
            try await Task.sleep(for: .milliseconds(150))
            app.demo = nil; app.sheet = nil; app.section = .shows
            try await Task.sleep(for: .milliseconds(150))
        }
    }
}
#endif
