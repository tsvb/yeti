import XCTest

/// Short walks through the things people do most, on the invented shelf.
final class PathTests: XCTestCase {
    @MainActor func testOpenAShowAndPlayIt() {
        continueAfterFailure = false
        let demo = DemoApp()
        demo.expect("shelf")
        demo.press("show-1-0")
        demo.press("play-show")
        #if os(macOS)
        demo.expect("transport")
        demo.press("toggle-queue")
        demo.expect("queue")
        demo.press("toggle-queue")
        #else
        demo.touch("mini-player")
        Thread.sleep(forTimeInterval: 2)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "iphone-player-opened-\(Int(demo.app.frame.width))"
        picture.lifetime = .keepAlways
        add(picture)
        if !demo.element("toggle-queue").exists { print("SHEET STATE: \(demo.element("sheet-state").label)") }
        demo.press("toggle-queue")
        demo.expect("queue")
        demo.press("close-player")
        #endif
        demo.expect("show-page")
    }

    #if os(iOS)
    /// Every control of ours in the player, the mini player behind it included. The scrubber is a system slider, and the two
    /// buttons at the top are the system's own toolbar buttons, whose size is not ours to set.
    @MainActor func testPlayerControlsHaveRoomForAFinger() {
        let demo = DemoApp(screen: "nowplaying")
        demo.expect("elapsed")
        func check(_ ids: [String]) {
            for id in ids {
                demo.expect(id)
                for control in demo.app.descendants(matching: .any).matching(identifier: id).allElementsBoundByIndex {
                    let size = control.frame.size
                    print("SIZE: \(id) \(size.width) x \(size.height)")
                    XCTAssertGreaterThanOrEqual(min(size.width, size.height), 43.5, "\(id) is too small to touch: \(size)")
                }
            }
        }
        check(["previous-song", "play-pause", "next-song", "shuffle", "repeat", "AirPlay", "toggle-queue", "player-show", "mini-player"])
        demo.press("toggle-queue")
        demo.expect("queue")
        check(["clear-queue", "toggle-queue"])
    }
    #endif

    @MainActor func testSettleAQuestion() {
        continueAfterFailure = false
        let demo = DemoApp(screen: "needslook")
        let first = demo.expect("question").label
        demo.press("ask-later")
        XCTAssertNotEqual(demo.expect("question").label, first)
        demo.press("right-as-is")
        demo.press("type-it")
        demo.expect("save-edit")
    }

    @MainActor func testTheFourthShowAsksForThePurchase() {
        continueAfterFailure = false
        let demo = DemoApp(screen: "unlock")
        demo.press("buy")
        XCTAssertTrue(demo.element("buy").waitForNonExistence(timeout: 10))
        demo.expect("shelf")
    }

    #if os(macOS)
    @MainActor func testKeyboardAndMenus() {
        continueAfterFailure = false
        // With a song loaded, because then the space key also means play and pause.
        let demo = DemoApp(screen: "nowplaying")
        demo.expect("elapsed")
        demo.app.typeKey("2", modifierFlags: .command)
        demo.expect("question")
        demo.app.typeKey("5", modifierFlags: .command)
        demo.expect("pair")
        demo.app.typeKey("f", modifierFlags: .command)
        let focused = NSPredicate(format: "hasKeyboardFocus == true")
        expectation(for: focused, evaluatedWith: demo.app.searchFields.firstMatch)
        waitForExpectations(timeout: 5)
        demo.app.typeText("slow canal")
        XCTAssertEqual(demo.app.searchFields.firstMatch.value as? String, "slow canal", "The space key must reach the search field")
        demo.app.typeKey(",", modifierFlags: .command)
        demo.expect("restore")
    }
    #endif
}

/// The app as a new listener meets it: no demo, the real library, engine and player, on the bundled samples.
final class SampleTests: XCTestCase {
    @MainActor func testSamplesAreSortedAndPlayFromFirstRun() {
        continueAfterFailure = false
        let demo = DemoApp(isReal: true)
        demo.press("try-samples")
        let wanted = NSPredicate(format: "label CONTAINS 'Gristmill Telegraph' AND label CONTAINS 'Tamarack Grange Hall'")
        let label = demo.app.descendants(matching: .any).matching(wanted).firstMatch
        XCTAssertTrue(label.waitForExistence(timeout: 60), "The sample show was not sorted")
        #if os(macOS)
        label.click()
        #else
        label.tap()
        #endif
        demo.press("play-show")
        #if os(iOS)
        demo.touch("mini-player")
        #endif
        let elapsed = demo.expect("elapsed")
        func clock() -> String { elapsed.label.isEmpty ? elapsed.value as? String ?? "" : elapsed.label }
        let deadline = Date.now.addingTimeInterval(30)
        while clock() < "0:03" || clock().hasPrefix("–"), Date.now < deadline { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssertGreaterThanOrEqual(clock(), "0:03", "The song never moved")
        XCTAssertFalse(clock().hasPrefix("–"))
    }
}
