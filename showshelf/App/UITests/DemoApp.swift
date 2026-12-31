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

    #if os(iOS)
    /// One touch on the glass where the element is, as a finger does it. `tap()` may quietly try twice, and on iPad a second
    /// touch outside a sheet closes it.
    func touch(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = expect(id, file: file, line: line)
        var frame = target.frame
        for _ in 0..<20 where frame.isInfinite || frame.isEmpty || frame != target.frame {
            Thread.sleep(forTimeInterval: 0.25)
            frame = target.frame
        }
        print("TOUCH: \(id) at \(frame)")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
    }
    #endif

    func press(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = expect(id, file: file, line: line)
        // Something still sliding into place has no point to tap.
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: target)
        _ = XCTWaiter.wait(for: [ready], timeout: 10)
        #if os(macOS)
        target.click()
        #else
        target.tap()
        #endif
    }
}
