import XCTest

// JamMap.swift and JamMapStore.swift are compiled into this host-free bundle
// (see project.yml), so their types are same-module here.

private func map(_ song: String = "Yeti", set: String? = "1", position: Int? = 1, order: Int? = 1,
                 duration: Double = 1600, start: Double = 372, low: Double = 364) -> JamMap {
    JamMap(song: song, set: set, position: position, order: order, durationSec: duration,
           jamStartSec: start, low: low, confidence: 0.81)
}

private func slot(_ playSets: [Int] = [1], play: Int = 0) -> ShowSlot {
    ShowSlot(date: "2026-04-22", playSets: playSets, play: play)
}

final class JamMapDecodingTests: XCTestCase {

    private func decode(_ json: String, date: String = "2026-04-22") -> [JamMap] {
        JamMap.maps(from: Data(json.utf8), date: date)
    }

    /// The example in goose-index's docs/ear/CONTRACT.md.
    private let contractMap = """
    { "song": "Yeti", "set": "1", "position": 1, "order": 1, "durationSec": 1600,
      "jamStartSec": 372, "low": 364, "high": 381, "confidence": 0.81, "peakSec": 1104,
      "returnSec": 1490, "versionsCompared": 41, "engine": "ear-0.1.0",
      "recordingUrl": "https://archive.org/details/x" }
    """

    func testDecodesTheContractExample() {
        XCTAssertEqual(decode(#"{"date":"2026-04-22","maps":[\#(contractMap)]}"#), [map()])
    }

    func testEmptyMalformedOrAnotherDateIsNoMaps() {
        XCTAssertEqual(decode(#"{"date":"2026-04-22","maps":[]}"#), [])
        XCTAssertEqual(decode("<html>Not found</html>"), [])
        XCTAssertEqual(decode(""), [])
        XCTAssertEqual(decode(#"{"date":"2026-04-23","maps":[\#(contractMap)]}"#), [])
    }

    func testOneBadEntryDoesNotTakeTheOthersWithIt() {
        let maps = decode(#"{"date":"2026-04-22","maps":[{"song":"Tumble"},7,\#(contractMap)]}"#)
        XCTAssertEqual(maps.map(\.song), ["Yeti"])
    }

    func testMissingSetPositionAndOrderStillDecode() {
        let maps = decode(#"""
        {"date":"2026-04-22","maps":[{"song":"Yeti","set":null,"durationSec":1600,
         "jamStartSec":372,"low":364,"confidence":0.81}]}
        """#)
        XCTAssertEqual(maps, [map(set: nil, position: nil, order: nil)])
    }

    func testMapsBelowTheConfidenceFloorOrOutOfOrderAreDropped() {
        func entry(start: Int, low: Int, confidence: Double) -> String {
            #"{"song":"Yeti","durationSec":1600,"jamStartSec":\#(start),"low":\#(low),"confidence":\#(confidence)}"#
        }
        func count(_ entry: String) -> Int { decode(#"{"date":"2026-04-22","maps":[\#(entry)]}"#).count }
        XCTAssertEqual(count(entry(start: 372, low: 364, confidence: 0.5)), 1)
        XCTAssertEqual(count(entry(start: 372, low: 364, confidence: 0.49)), 0)
        XCTAssertEqual(count(entry(start: 372, low: 380, confidence: 0.9)), 0)
        XCTAssertEqual(count(entry(start: 372, low: -1, confidence: 0.9)), 0)
        XCTAssertEqual(count(entry(start: 1700, low: 364, confidence: 0.9)), 0)
    }
}

final class ShowSlotTests: XCTestCase {

    private func track(_ title: String, set: Int) -> TrackEntry {
        TrackEntry(id: UUID().uuidString, title: title, durationText: nil, setNum: set, trackNum: 0)
    }

    func testRepeatsOfATitleKnowEachOther() {
        let slots = ShowSlot.slots(date: "2026-11-18", tracks: [
            track("Hungersite", set: 1), track("Big Modern!", set: 2),
            track("Arrow", set: 2), track("Big Modern", set: 4),
        ])
        XCTAssertEqual(slots[0], ShowSlot(date: "2026-11-18", playSets: [1], play: 0))
        XCTAssertEqual(slots[1], ShowSlot(date: "2026-11-18", playSets: [2, 4], play: 0))
        XCTAssertEqual(slots[3], ShowSlot(date: "2026-11-18", playSets: [2, 4], play: 1))
        XCTAssertEqual(slots[3]?.setNum, 4)
    }

    func testAStudioReleaseHasNoSlots() {
        XCTAssertEqual(ShowSlot.slots(date: nil, tracks: [track("Yeti", set: 0)]), [nil])
    }

    /// Queues and downloads saved before slots existed must still load.
    func testDownloadsWithoutASlotStillDecode() throws {
        let old = #"{"trackId":"t1","fileName":"a.yeti","bytes":1}"#
        XCTAssertNil(try JSONDecoder().decode(DownloadedTrack.self, from: Data(old.utf8)).slot)
    }
}

final class JamMatchTests: XCTestCase {

    // MARK: titles

    func testTitleMatchesThroughDeepLinkNormalizing() {
        let maps = [map("Tumble", position: 6), map("Somebody\u{2019}s Watching Me", position: 9)]
        XCTAssertEqual(JamMatch.map(title: "somebodys watching me >", slot: slot(), in: maps)?.position, 9)
        XCTAssertNil(JamMatch.map(title: "Arcadia", slot: slot(), in: maps))
        XCTAssertNil(JamMatch.map(title: "", slot: slot(), in: maps))
    }

    func testAnEqualTitleBeatsOneThatContainsIt() {
        let maps = [map("Hot Tea Reprise", position: 9), map("Hot Tea", position: 2)]
        XCTAssertEqual(JamMatch.map(title: "Hot Tea", slot: slot(), in: maps)?.position, 2)
    }

    func testAContainingTitleMatchesOnlyWithNothingToChooseBetween() {
        XCTAssertNotNil(JamMatch.map(title: "Hot Tea (with horns)", slot: slot(), in: [map("Hot Tea")]))
        XCTAssertNil(JamMatch.map(title: "Hot Tea > Arcadia", slot: slot(),
                                  in: [map("Hot Tea"), map("Arcadia", position: 2)]))
        XCTAssertNil(JamMatch.map(title: "Hot Tea (with horns)", slot: slot([1, 1]), in: [map("Hot Tea")]))
        // Whole words, and not the short ones.
        XCTAssertNil(JamMatch.map(title: "Arrowhead", slot: slot(), in: [map("Arrow")]))
        XCTAssertNil(JamMatch.map(title: "Jam", slot: slot(), in: [map("Yeti Jam")]))
    }

    // MARK: repeats

    func testOnePlayAndOneMapNeedsNoSet() {
        XCTAssertNotNil(JamMatch.map(title: "Yeti", slot: slot([2]), in: [map(set: "1")]))
    }

    func testEveryPlayMappedPairsInRunningOrder() {
        // Listed out of order, both in set 1, as a song sandwich is.
        let maps = [map("Arrow", position: 7), map("Arrow", position: 5)]
        XCTAssertEqual(JamMatch.map(title: "Arrow", slot: slot([1, 1], play: 0), in: maps)?.position, 5)
        XCTAssertEqual(JamMatch.map(title: "Arrow", slot: slot([1, 1], play: 1), in: maps)?.position, 7)
    }

    func testRepeatsWithoutPositionsFallBackToTheSet() {
        let maps = [map("Arrow", set: "2", position: nil), map("Arrow", set: "e", position: nil)]
        XCTAssertEqual(JamMatch.map(title: "Arrow", slot: slot([2, 4], play: 1), in: maps)?.set, "e")
        XCTAssertNil(JamMatch.map(title: "Arrow", slot: slot([2, 2], play: 1), in: maps))
    }

    /// The other play's start was withheld, so it isn't in the answer.
    func testTwoPlaysAndOneMapIsSettledByTheSetOrNotAtAll() {
        XCTAssertNil(JamMatch.map(title: "Arrow", slot: slot([1, 1], play: 0), in: [map("Arrow")]))
        XCTAssertNil(JamMatch.map(title: "Arrow", slot: slot([1, 1], play: 1), in: [map("Arrow")]))
        let encore = [map("Arrow", set: "e", position: 15)]
        XCTAssertNotNil(JamMatch.map(title: "Arrow", slot: slot([2, 4], play: 1), in: encore))
        XCTAssertNil(JamMatch.map(title: "Arrow", slot: slot([2, 4], play: 0), in: encore))
    }

    func testOnePlayAndTwoMapsNeedsTheSet() {
        let maps = [map(set: "1"), map(set: "2", position: 8)]
        XCTAssertEqual(JamMatch.map(title: "Yeti", slot: slot([2]), in: maps)?.position, 8)
        XCTAssertNil(JamMatch.map(title: "Yeti", slot: slot([3]), in: maps))
        XCTAssertNil(JamMatch.map(title: "Yeti", slot: slot([0]), in: maps))
    }

    /// nugs doesn't say which of a date's two shows a recording is.
    func testATwoShowDateNeedsTheSet() {
        let sameSet = [map(order: 1), map(order: 2)]
        XCTAssertNil(JamMatch.map(title: "Yeti", slot: slot([1]), in: sameSet))
        XCTAssertNil(JamMatch.map(title: "Yeti", slot: slot([1, 1]), in: sameSet))
        let differentSets = [map(set: "1", order: 1), map(set: "2", order: 2)]
        XCTAssertEqual(JamMatch.map(title: "Yeti", slot: slot([2]), in: differentSets)?.order, 2)
        XCTAssertNil(JamMatch.map(title: "Yeti", slot: slot([1]), in: [map(set: "2", order: 2)]))
    }

    func testSetNamesMapToNugsNumbers() {
        XCTAssertEqual(["1", "2", "3", "e", "E", "e2"].map(JamMatch.nugsSet), [1, 2, 3, 4, 4, 5])
        // A fourth set would collide with nugs's encore number.
        XCTAssertNil(JamMatch.nugsSet("4"))
        XCTAssertNil(JamMatch.nugsSet(nil))
    }

    // MARK: gate and landing

    private func landing(artist: String? = "Goose", title: String? = "Yeti",
                         slot s: ShowSlot? = slot(), duration: Double = 1600,
                         maps: [JamMap] = [map()]) -> Double? {
        JamMatch.landing(artist: artist, title: title, slot: s, duration: duration, maps: maps)
    }

    func testLandsAtTheEarlyEndOfTheRange() {
        XCTAssertEqual(landing(), 364)
    }

    func testLengthsMustAgreeWithinTwelveSeconds() {
        XCTAssertEqual(landing(duration: 1612), 364)
        XCTAssertEqual(landing(duration: 1588), 364)
        XCTAssertNil(landing(duration: 1612.1))
        XCTAssertNil(landing(duration: 1587.9))
    }

    func testAnUnknownLengthIsNoButton() {
        XCTAssertNil(landing(duration: 0))
        XCTAssertNil(landing(duration: 0, maps: [map(duration: 10, start: 5, low: 4)]))
    }

    func testALandingPastTheStreamsEndIsNoButton() {
        XCTAssertNil(landing(duration: 590, maps: [map(duration: 600, start: 599, low: 595)]))
    }

    func testOnlyGoose() {
        XCTAssertEqual(landing(artist: " goose "), 364)
        XCTAssertNil(landing(artist: "Goose the Organization"))
        XCTAssertNil(landing(artist: "Billy Strings"))
        XCTAssertNil(landing(artist: nil))
    }

    func testMissingMapsSlotOrTitleIsNoButton() {
        XCTAssertNil(landing(maps: []))
        XCTAssertNil(landing(slot: nil))
        XCTAssertNil(landing(title: nil))
    }
}

final class JamMapRequestTests: XCTestCase {

    func testAsksForTheDateAndSaysOnlyTheAppsName() throws {
        let request = try XCTUnwrap(JamMapRequest.make(date: "2026-04-22", version: "1.6"))
        XCTAssertEqual(request.url?.absoluteString, "https://www.gooseindex.com/api/jam-maps/2026-04-22")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(request.allHTTPHeaderFields, [
            "Accept": "application/json",
            "Accept-Language": "en",
            "User-Agent": "Yeti/1.6 (unofficial; +https://github.com/tsvb/yeti)",
        ])
    }

    func testAnythingButADateIsNotAsked() {
        for date in ["", "2026-4-22", "04/22/2026", "2026-04-22/x", "2026-04-22?u=1", "2026-04-22\n"] {
            XCTAssertNil(JamMapRequest.make(date: date, version: "1.6"), date)
        }
    }
}

final class JamMapStoreTests: XCTestCase {

    private actor Asked {
        private(set) var dates: [String] = []
        func add(_ date: String) { dates.append(date) }
    }

    @MainActor
    private func makeStore(_ asked: Asked, answering maps: [JamMap]) -> JamMapStore {
        JamMapStore { date in
            await asked.add(date)
            return maps
        }
    }

    @MainActor
    func testOneRequestPerShow() async {
        let asked = Asked()
        let store = makeStore(asked, answering: [map()])
        async let first: Void = store.load(artist: "Goose", slot: slot())
        async let second: Void = store.load(artist: "Goose", slot: slot([2]))
        _ = await (first, second)
        await store.load(artist: "Goose", slot: slot([4]))
        let dates = await asked.dates
        XCTAssertEqual(dates, ["2026-04-22"])
        XCTAssertEqual(store.maps(date: "2026-04-22"), [map()])
        XCTAssertEqual(store.maps(date: "2026-04-23"), [])
    }

    @MainActor
    func testAnEmptyAnswerIsNotAskedForAgain() async {
        let asked = Asked()
        let store = makeStore(asked, answering: [])
        await store.load(artist: "Goose", slot: slot())
        await store.load(artist: "Goose", slot: slot())
        let count = await asked.dates.count
        XCTAssertEqual(count, 1)
        XCTAssertEqual(store.maps(date: "2026-04-22"), [])
    }

    @MainActor
    func testNoRequestForOtherArtistsOrTracksWithoutAShow() async {
        let asked = Asked()
        let store = makeStore(asked, answering: [map()])
        await store.load(artist: "Billy Strings", slot: slot())
        await store.load(artist: nil, slot: slot())
        await store.load(artist: "Goose", slot: nil)
        let count = await asked.dates.count
        XCTAssertEqual(count, 0)
    }
}
