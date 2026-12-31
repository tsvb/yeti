#if os(iOS)
import UIKit
#endif
import XCTest

/// Opens each main screen in both appearances and keeps a picture of it. CI publishes the pictures.
final class ScreenTests: XCTestCase {
    @MainActor func testPicturesOfEveryMainScreen() {
        continueAfterFailure = true
        var screens = [("shelf", "shelf"), ("show", "show-page"), ("nowplaying", "elapsed"), ("needslook", "question"), ("firstrun", "add-folder"),
                       ("unlock", "buy"), ("edit", "save-edit"), ("pairing", "copy"), ("folders", "folders"), ("scanning", "scan")]
        #if os(macOS)
        let platform = "mac"
        screens[7].1 = "pairing-code"
        #else
        let platform = "iphone"
        screens[7].1 = "typed-code"
        screens += [("bands", "tab"), ("settings", "restore")]
        screens[10].1 = "Low Pines Committee"
        #endif
        for (screen, marker) in screens {
            for appearance in ["light", "dark"] {
                let demo = DemoApp(screen: screen, appearance: appearance)
                if marker.contains(" ") {
                    XCTAssertTrue(demo.app.staticTexts[marker].firstMatch.waitForExistence(timeout: 20), "\(screen) never showed \(marker)")
                } else {
                    demo.expect(marker, "On \(screen).")
                }
                Thread.sleep(forTimeInterval: 0.7)
                keep(demo.app, named: "\(platform)-\(screen)-\(appearance)")
                demo.app.terminate()
            }
        }
    }

    #if os(iOS)
    /// The largest text size is the one most likely to clip or cover something.
    @MainActor func testPicturesAtTheLargestText() {
        continueAfterFailure = true
        for (screen, marker) in [("shelf", "shelf"), ("show", "show-page"), ("nowplaying", "now-playing"), ("needslook", "question"), ("unlock", "unlock-sheet")] {
            let demo = DemoApp(screen: screen, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            demo.expect(marker, "On \(screen).")
            Thread.sleep(forTimeInterval: 0.7)
            keep(demo.app, named: "iphone-\(screen)-largest")
            demo.app.terminate()
        }
    }
    #endif

    /// The App Store's shots, for whichever device this runs on. See store/screenshots.md.
    @MainActor func testPicturesForTheStore() {
        continueAfterFailure = true
        #if os(macOS)
        let shots = [("shelf", "shelf"), ("show", "show-page"), ("needslook", "question"), ("nowplaying", "elapsed"), ("edit", "save-edit")]
        let device = "mac"
        #else
        let shots = [("shelf", "shelf"), ("show", "show-page"), ("needslook", "question"), ("nowplaying", "elapsed"), ("edit", "save-edit")]
        let width = Int(XCUIScreen.main.screenshot().image.size.width * XCUIScreen.main.screenshot().image.scale)
        let device = "\(UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone")-\(width)"
        #endif
        for (number, shot) in shots.enumerated() {
            let demo = DemoApp(screen: shot.0)
            demo.expect(shot.1, "On \(shot.0).")
            Thread.sleep(forTimeInterval: 1)
            keep(demo.app, named: "store-\(device)-\(number + 1)-\(shot.0)")
            demo.app.terminate()
        }
    }

    @MainActor private func keep(_ app: XCUIApplication, named name: String) {
        #if os(macOS)
        let picture = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        #else
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        #endif
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
