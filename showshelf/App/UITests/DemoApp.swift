import XCTest

@MainActor
struct DemoApp {
    let app = XCUIApplication()

    init(screen: String = "shelf", appearance: String = "light", extra: [String] = [], isReal: Bool = false) {
        app.launchArguments = (isReal ? [] : ["-demo"]) + ["-screen", screen, "-appearance", appearance, "-ApplePersistenceIgnoreState", "YES",
                               "-shelfSort", "band", "-shelfNewestFirst", "NO", "-shelfLayout", "cards"] + extra
        app.launch()
    }

    func element(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }

    @discardableResult
    func expect(_ id: String, _ message: String = "", timeout: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let found = element(id)
        XCTAssertTrue(found.waitForExistence(timeout: timeout), "\(id) never appeared. \(message)", file: file, line: line)
        return found
    }

    func press(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = expect(id, file: file, line: line)
        #if os(macOS)
        target.click()
        #else
        target.tap()
        #endif
    }
}
