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
        #else
        demo.press("mini-player")
        demo.press("toggle-queue")
        demo.expect("queue")
        demo.press("close-player")
        #endif
        demo.expect("show-page")
    }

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
        let demo = DemoApp()
        demo.expect("shelf")
        demo.app.typeKey("2", modifierFlags: .command)
        demo.expect("question")
        demo.app.typeKey("5", modifierFlags: .command)
        demo.expect("pair")
        demo.app.typeKey("f", modifierFlags: .command)
        demo.app.typeText("slow canal")
        XCTAssertEqual(demo.app.searchFields.firstMatch.value as? String, "slow canal", "The space key must reach the search field")
        demo.app.typeKey(",", modifierFlags: .command)
        demo.expect("restore")
    }
    #endif
}
