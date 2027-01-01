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
        if !demo.element("toggle-queue").exists { print("STATE: \(demo.element("sheet-state").label)") }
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

    @MainActor func testSayingIDontKnow() {
        continueAfterFailure = false
        let demo = DemoApp(screen: "edit")
        demo.expect("save-edit")
        demo.expect("unknown-band")
        let parts = demo.app.descendants(matching: .any).matching(identifier: "unknown-band").allElementsBoundByIndex
        for part in parts {
            print("STATE: unknown-band is type \(part.elementType.rawValue), label “\(part.label)”, title “\(part.title)”, value \(part.value ?? "none")")
        }
        guard let toggle = parts.first(where: { [.switch, .checkBox, .toggle].contains($0.elementType) }) else {
            return XCTFail("The answer is not something a person can switch on")
        }
        XCTAssertEqual(toggle.label, "I don’t know the band", "VoiceOver has to say what the switch is for")
        // A switch still sliding up with its sheet takes no touch.
        demo.settled(toggle)
        #if os(iOS)
        // The element is the whole row, but only the switch at its end takes a touch.
        toggle.switches.firstMatch.tap()
        #else
        toggle.click()
        #endif
        let field = demo.expect("edit-band")
        let isOff = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == false"), object: field)
        let result = XCTWaiter.wait(for: [isOff], timeout: 10)
        print("STATE: unknown-band after the touch has value \(toggle.value ?? "none")")
        XCTAssertEqual(result, .completed, "There is nothing to type once the answer is that nobody knows")
        demo.press("save-edit")
        XCTAssertTrue(demo.element("save-edit").waitForNonExistence(timeout: 10))
        // On the show's own page, behind the sheet.
        let band = demo.expect("show-band")
        XCTAssertTrue([band.label, band.title, band.value as? String ?? ""].contains("Band unknown"),
                      "The page says label “\(band.label)”, title “\(band.title)”, value \(band.value ?? "none")")
    }

    /// The whole way through the online lookup, against a pretend service that never touches the network.
    @MainActor func testLookingUpShowsOnline() {
        continueAfterFailure = false
        let demo = DemoApp(screen: "needslook", extra: ["-lookup", "answers", "-unlocked", "YES"])
        let question = demo.expect("question").label
        check(demo, ["lookup-start"])
        demo.press("lookup-start")
        check(demo, ["lookup-refuse", "lookup-allow"])
        XCTAssertEqual(demo.element("lookup-refuse").frame.width, demo.element("lookup-allow").frame.width, accuracy: 1, "The two answers must look alike")
        keep("lookup-permission")
        demo.press("lookup-refuse")
        XCTAssertTrue(demo.element("lookup-allow").waitForNonExistence(timeout: 10))
        XCTAssertFalse(demo.element("lookup-ending").exists || demo.element("lookup-stop").exists, "Nothing may be sent after a no")
        demo.press("lookup-start")
        demo.press("lookup-allow")
        demo.expect("lookup-ending")
        XCTAssertNotEqual(demo.expect("question").label, question, "The first show was answered")
        keep("lookup-answers")
    }

    @MainActor func testPuttingBackWhatTheLookupChanged() {
        continueAfterFailure = false
        let demo = DemoApp(screen: "edit", extra: ["-lookup", "changed", "-unlocked", "YES"])
        check(demo, ["put-back-band"])
        keep("lookup-changed")
        demo.press("put-back-band")
        XCTAssertTrue(demo.element("put-back-band").waitForNonExistence(timeout: 10))
        XCTAssertEqual(demo.expect("edit-band").value as? String, "Velvet Tollgate")
        demo.press("save-edit")
        XCTAssertTrue(demo.element("save-edit").waitForNonExistence(timeout: 10))
        let band = demo.expect("show-band")
        XCTAssertTrue([band.label, band.title, band.value as? String ?? ""].contains("Velvet Tollgate"), "The page says “\(band.label)”")
    }

    @MainActor func testStoppingALookup() {
        continueAfterFailure = false
        let demo = DemoApp(screen: "needslook", extra: ["-lookup", "slow", "-unlocked", "YES"])
        demo.press("lookup-start")
        demo.press("lookup-allow")
        check(demo, ["lookup-stop"])
        demo.press("lookup-stop")
        demo.expect("lookup-ending")
        check(demo, ["lookup-start"])
    }

    @MainActor func testTheLookupInSettings() {
        continueAfterFailure = false
        let demo = DemoApp(screen: "settings", extra: ["-lookup", "answers", "-unlocked", "YES"])
        #if os(macOS)
        demo.expect("shelf")
        demo.app.typeKey(",", modifierFlags: .command)
        #endif
        demo.expect("lookup-switch")
        func flip() {
            let parts = demo.app.descendants(matching: .any).matching(identifier: "lookup-switch").allElementsBoundByIndex
            guard let toggle = parts.first(where: { [.switch, .checkBox, .toggle].contains($0.elementType) }) else { return XCTFail("There is no switch") }
            XCTAssertEqual(toggle.label, "Allow the online lookup", "VoiceOver has to say what the switch is for")
            #if os(iOS)
            toggle.switches.firstMatch.tap()
            #else
            toggle.click()
            #endif
        }
        flip()
        demo.press("lookup-allow")
        demo.expect("lookups-left")
        flip()
        XCTAssertTrue(demo.element("lookups-left").waitForNonExistence(timeout: 10), "Turning it off needs no second question")
    }

    /// As committed, with no address, the app has no trace of the lookup. Without the purchase it only says what it would do.
    @MainActor func testTheLookupShowsOnlyWhereItIsOffered() {
        continueAfterFailure = false
        let plain = DemoApp(screen: "needslook", extra: ["-unlocked", "YES"])
        plain.expect("question")
        XCTAssertFalse(plain.element("lookup").exists)
        plain.app.terminate()
        let locked = DemoApp(screen: "needslook", extra: ["-lookup", "answers"])
        locked.press("lookup-unlock")
        locked.expect("buy")
    }

    /// Something to say to VoiceOver, and on glass room for a finger.
    @MainActor private func check(_ demo: DemoApp, _ ids: [String]) {
        for id in ids {
            let control = demo.expect(id), size = control.frame.size
            print("SIZE: \(id) \(size.width) x \(size.height), label “\(control.label)”")
            XCTAssertFalse(control.label.isEmpty && control.title.isEmpty, "\(id) says nothing to VoiceOver")
            #if os(iOS)
            XCTAssertGreaterThanOrEqual(min(size.width, size.height), 43.5, "\(id) is too small to touch: \(size)")
            #endif
        }
    }

    @MainActor private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 0.7)
        #if os(macOS)
        let picture = XCTAttachment(screenshot: XCUIApplication().windows.firstMatch.screenshot())
        picture.name = "mac-\(name)"
        #else
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "iphone-\(name)"
        #endif
        picture.lifetime = .keepAlways
        add(picture)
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

#if os(iOS)
/// Not a check of the app. On a simulator that has only just started, the first launch took 23 to 33 seconds to settle and one
/// touch took 8 seconds to deliver, which the system may take for a long press. This opens the app until two launches in
/// a row settle in under 8 seconds (6.4 is usual on the large ones), at most 8 times, and says how it went. The tests after it get no second tries because of it.
final class CalmTests: XCTestCase {
    @MainActor func testWaitUntilTheSimulatorIsCalm() {
        var quick = 0
        for turn in 1...8 {
            let start = Date()
            let demo = DemoApp()
            let seconds = Date().timeIntervalSince(start)
            demo.app.terminate()
            print("CALM: launch \(turn) settled in \(String(format: "%.1f", seconds)) s")
            quick = seconds < 8 ? quick + 1 : 0
            if quick == 2 { return }
        }
        print("CALM: STILL SLOW after 8 launches")
    }
}
#endif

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
