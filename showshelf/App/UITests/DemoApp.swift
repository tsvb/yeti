import XCTest

@MainActor
struct DemoApp {
    let app = XCUIApplication()

    /// Every argument needs a value. A bare `-demo` takes `-screen` as its value, which leaves `show` standing alone; AppKit
    /// then tries to open `show` as a document, and an app asked to open a document does not open its usual window.
    init(screen: String = "shelf", appearance: String = "light", extra: [String] = [], isReal: Bool = false) {
        app.launchArguments = (isReal ? [] : ["-demo", "YES"]) + ["-screen", screen, "-appearance", appearance, "-ApplePersistenceIgnoreState", "YES",
                               "-shelfSort", "band", "-shelfNewestFirst", "NO", "-shelfLayout", "cards"] + extra
        app.launch()
    }

    func element(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }

    @discardableResult
    func expect(_ id: String, _ message: String = "", timeout: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let found = element(id)
        let isThere = found.waitForExistence(timeout: timeout)
        if !isThere {
            let states: [XCUIApplication.State: String] = [.notRunning: "not running (it crashed or quit)", .runningForeground: "in front", .runningBackground: "in the background"]
            print("NOT FOUND: \(id). The app is \(states[app.state] ?? "in an unknown state").")
            if app.state != .notRunning { print(app.debugDescription) }
        }
        XCTAssertTrue(isThere, "\(id) never appeared. \(message)", file: file, line: line)
        return found
    }

    func press(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = expect(id, file: file, line: line)
        // Something still sliding into place has no point to tap. XCUITest would then tap twice, and on iPad the second tap
        // lands outside the sheet the first one opened, which closes it.
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: target)
        _ = XCTWaiter.wait(for: [ready], timeout: 10)
        #if os(macOS)
        target.click()
        #else
        target.tap()
        #endif
    }
}
