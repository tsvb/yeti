import Testing
@testable import ShowKit

/// What a word can't be, whatever it stands beside: a day outside the festival, half a band, "Live" in a room's name, a label for a band.
private let songs = "\n1. Long Road\n2. Two Trains\n3. Juliette\n4. Dixie Chicken\n"
private func sorted(_ shows: [(folder: String, page: String?)], stem: String = "0%") -> [SortedShow] {
    Sorter.sort(shows.enumerated().flatMap { k, s in
        (1...4).map { n -> InputFile in
            var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 31 + k * 7) * 44100; a.audioHash = "\(k)-\(n)"
            return InputFile(path: "Shelf/\(s.folder)/\(splitOn("%", stem).joined(separator: "\(n)")).flac", size: Int64(n), audio: a)
        } + (s.page.map { [InputFile(path: "Shelf/\(s.folder)/info.txt", size: 9, text: Array($0.utf8))] } ?? [])
    }).shows.sorted { $0.folders[0] < $1.folders[0] }
}
private func one(_ folder: String, _ page: String? = nil, stem: String = "0%") throws -> SortedShow { try #require(sorted([(folder, page)], stem: stem).first) }

struct GeneralSignTests {
    @Test func aWeekdayFallsInsideTheFestival() throws {
        #expect(try one("Hill Country Fest (May 27-29 2011)/Saturday - Wilco").date.value == ShowDate(2011, 5, 28))
        let early = try one("Hill Country Fest (May 27-29 2011)/Thursday - Wilco")
        #expect(early.date.certainty == .unsure && early.date.value?.isComplete != true)
        // The dates stand in the notes only.
        for page in ["Hill Country Fest, May 27-29, 2011\nSunday\(songs)", "Wilco\nMay 27 - May 29 2011\(songs)"] { #expect(try one("Hill Country Fest/Sunday - Wilco", page).date.value == ShowDate(2011, 5, 29)) }
        #expect(try one("Hill Country Fest/Monday - Wilco", "Wilco\nHill Country Fest, May 27-29, 2011\(songs)").date.certainty == .unsure)
        // A day of its own needs no festival.
        #expect(try one("Wilco 2011-05-27 Friday", "Wilco\nFriday\nHill Country Fest, May 27-29, 2011\(songs)").date.value == ShowDate(2011, 5, 27))
    }

    @Test func aShortFileNameDoesNotCutTheBand() throws {
        for stem in ["marlow_0%", "marlow1994-07-19t0%", "Marlow 0%"] { let s = try one("Marlow Kites 1994-07-19", stem: stem); #expect(s.band.value == "Marlow Kites" && s.place.value == nil, "\(stem)") }
        // The rest is a room, and a name we know needs no second word.
        #expect(try one("Harbor Uptown Theatre 1994-07-19", stem: "harbor 0%").place.value?.venue == "Uptown Theatre")
        #expect(try one("Wilco Kites 1994-07-19", stem: "wilco_0%").band.value == "Wilco")
    }

    @Test(arguments: [("Live Copper Room", "Copper Room"), ("Live at Copper Room", "Copper Room"), ("LIVE - Copper Room", "Copper Room"), ("Live Oak Theater", "Live Oak Theater"), ("Live Music Hall", "Live Music Hall")])
    func liveIsNoPartOfARoom(_ said: String, _ room: String) throws {
        #expect(try one("tape 3", "Wilco\n1994-07-19\n\(said), Denver, CO\(songs)").place.value?.venue == room)
        #expect(try one("Wilco 1994-07-19 \(said), Denver, CO").place.value?.venue == room)
    }

    @Test(arguments: ["Radio: KBCO", "Mixer: Bob Smith", "Collection: Smith\nReel: 14"])
    func aLabelIsNotTheBand(_ lines: String) throws {
        #expect(try one("tape 12", "\(lines)\n1994-07-19\nEbbets Field, Denver, CO\(songs)").band.value == nil)
        #expect(try one("tape 12", "Harbor Lights\n\(lines)\n1994-07-19\nEbbets Field, Denver, CO\(songs)").band.value == "Harbor Lights")
    }
    @Test func aNameBeforeAColonCanBeTheBand() throws {
        #expect(try one("tape 12", "Harbor Lights: Night Pieces\n1994-07-19\nEbbets Field, Denver, CO\(songs)").band.value == "Harbor Lights")
        #expect(try one("tape 12", "Wilco: night two\n1994-07-19\nEbbets Field, Denver, CO\(songs)").band.value == "Wilco")
    }

    @Test func theNextNightsNotesNameTheTown() throws {
        func go(_ room: String, _ other: String, band: String = "Marlow Kites") -> SortedShow {
            sorted([("Marlow Kites 1994-07-19", "Marlow Kites\n1994-07-19\n\(room)\(songs)"), ("\(band) 1994-07-20", "\(band)\n1994-07-20\n\(other)\(songs)")]).first { $0.date.value?.day == 19 }!
        }
        let s = go("The Copper Room", "The Copper Room, Denver, CO")
        #expect(s.place.value == Place(venue: "The Copper Room", city: "Denver", region: "CO") && s.place.certainty == .likely && s.questions.isEmpty)
        #expect(go("The Copper Room", "The Silver Room, Denver, CO").place.value?.city == nil)
        #expect(go("The Copper Room", "The Copper Room, Denver, CO", band: "Wilco").place.value?.city == nil)
    }

    @Test func aRemarkInBracketsIsNoRoom() throws {
        #expect(try one("Wilco - Denver 1994-07-19 - Side A (crackly)", stem: "0% Song").place.value?.venue == nil)
        #expect(try one("Wilco 1994-07-19 (Copper Room)").place.value?.venue == "Copper Room")
    }

    /// The name gives the day it was sent, the notes the day it was played.
    @Test func aBroadcastIsNotTheNight() throws {
        let name = "Wilco - Sendung vom 05.03.2011"
        let s = try one(name, "Wilco\nSendung vom Samstag, 5. März 2011\nAufnahme vom 12. November 2010, Alte Oper, Frankfurt\(songs)")
        #expect(s.date.value == ShowDate(2010, 11, 12))
        let open = try one(name, "Wilco\nAlte Oper, Frankfurt\nSendung vom 5. März 2011\(songs)")
        #expect(open.date.certainty == .unsure && open.questions.contains { $0.topic == .date })
        #expect(try one("Wilco FM Broadcast 2011-03-05").date.certainty > .unsure, "as often the night itself")
    }

    @Test(arguments: [("H11.6.26 (土)", "1999-06-26"), ("平成11年6月26日", "1999-06-26"), ("昭和62年7月4日", "1987-07-04"), ("令和元年", nil), ("05/06/1999（土）", "1999-06-05"), ("Hall H11.6.26", "2026-06-11")] as [(String, String?)])
    func japaneseDates(_ text: String, _ day: String?) { #expect(DateScanner.scan(text).first(where: \.isComplete)?.dates.first?.text == day) }

    @Test func aFamousNameBehindTheBand() throws {
        let s = try one("KABELBRUG_Wilco", "kabelbrug / Wilco / Utrecht\n1994-07-19\(songs)")
        #expect(s.band.certainty == .unsure && s.questions.contains { $0.topic == .band })
        #expect(try one("Paradiso - Wilco", "Wilco\n1994-07-19\nParadiso, Amsterdam\(songs)").band.certainty > .unsure, "a room that is known")
    }
}
