import Foundation
import Testing
@testable import ShowKit
@testable import showsort

private let folder = "Box 3/mk91-11-02"
private let info = "Marlow Kites\r\nFennimore Hall, Dunmore\r\n2 Nov 1991\r\n\r\n1. Copper Wire\r\n2. Slow Ferry\r\n3. Tin Roof Waltz\r\nMaster 15/11/91, copy 03-04-92\r\n"

private func song(_ path: String, title: String? = nil, _ set: (inout RawTags) -> Void = { _ in }) -> InputFile {
    var a = AudioInfo()
    a.frames = 300 * 44_100 + 30_000; a.sampleRate = 44_100; a.audioHash = "hash-of-the-audio"
    a.tags.title = title; a.tags.artist = "Marlow Kites"; set(&a.tags)
    return InputFile(path: path, size: 987_654_321, audio: a)
}
private func note(_ path: String, _ text: String) -> InputFile { InputFile(path: path, size: 10, text: Array(text.utf8)) }
private func files() -> [InputFile] { (1...3).map { song("\(folder)/t0\($0).flac", title: "Track \($0)") } + [note("\(folder)/info.txt", info)] }

private func show(band: Finding<String> = .unknown, date: Finding<ShowDate> = .unknown, place: Finding<Place> = .unknown,
                  titles: [Finding<String>] = [.unknown, .unknown, .unknown], order: Certainty = .sure, questions: [Question] = []) -> SortedShow {
    SortedShow(id: "abc", band: band, date: date, place: place,
               tracks: titles.enumerated().map { SortedTrack(number: $0 + 1, title: $1, file: "\(folder)/t0\($0 + 1).flac") },
               order: order, folders: [folder], textFile: "\(folder)/info.txt", questions: questions)
}
private func merged(_ r: LookupReply, _ s: SortedShow, sourceLocation: SourceLocation = #_sourceLocation) throws -> SortedShow {
    let request = try #require(Lookup.request(for: s, in: files()), sourceLocation: sourceLocation)
    let once = Lookup.merge(r, into: s, request: request)
    #expect(Lookup.merge(r, into: once, request: request) == once, "merging twice", sourceLocation: sourceLocation)
    return once
}
private func json(_ r: LookupRequest) throws -> String { String(decoding: try JSONEncoder().encode(r), as: UTF8.self).replacingOccurrences(of: "\\/", with: "/") }

struct LookupRequestTests {
    @Test func aSortedShowIsNotSent() {
        let sure = Finding("X", .sure)
        let s = show(band: sure, date: Finding(ShowDate(1991, 11, 2), .likely), place: Finding(Place(venue: "Hall"), .sure), titles: [sure, sure, sure])
        #expect(s.isSorted && Lookup.request(for: s, in: files()) == nil)
    }

    @Test func sendsNamesLengthsTagsAndNotes() throws {
        let s = show(order: .unsure, questions: [Question(.duplicate, "?")])
        let r = try #require(Lookup.request(for: s, in: files() + [song("Box 3/mk91-11-01/t01.flac"), song("Box 4/other/t01.flac")]))
        #expect(r.folders == [folder] && r.nearby == ["Box 3/mk91-11-01"])
        #expect(r.files.map(\.n) == [1, 2, 3] && r.files[0].path == "\(folder)/t01.flac" && r.files[0].seconds == 301)
        #expect(r.sharedTags == ["artist": "Marlow Kites"] && r.files[1].tags == ["title": "Track 2"])
        #expect(r.notes.map(\.path) == ["\(folder)/info.txt"] && r.notes[0].text.contains("Dunmore\n2 Nov 1991") && !r.notes[0].cut)
        #expect(r.asking == [.band, .date, .venue, .songs, .order, .duplicate])
    }

    @Test func aCorrectedValueIsNotInIt() throws {
        let s = show(band: Finding("My Own Correction", .sure), place: Finding(Place(venue: "Secret Barn"), .sure), titles: [Finding("Typed By Me", .sure), .unknown, .unknown],
                     questions: [Question(.date, "Asked Text", choices: ["A Choice"])])
        let text = try json(#require(Lookup.request(for: s, in: files())))
        for word in ["My Own Correction", "Secret Barn", "Typed By Me", "Asked Text", "A Choice"] { #expect(!text.contains(word)) }
    }

    @Test func nothingOfTheComputerIsInIt() throws {
        var all = files()
        all[0].audio!.tags.comment = "from C:\\Users\\Janine\\Music\\mk\\t01.wav"
        all[0].audio!.tags.other = ["ENCODER": "Secret Encoder", "ITUNESACCOUNT": "janine@example.com", "SOURCE": "FM"]
        all[0].audio!.tags.album = "Janine's iPhone"
        all[0].audio!.tags.cueSheet = "FILE secret.wav"
        all += [note("\(folder)/rip.log", "Used drive: PLEXTOR"), note("\(folder)/list.m3u", "/Volumes/Janine/Shows/t01.flac\n\"file:///home/janine/t02.flac\"\nhttp://example.com/home/page 10/12")]
        let r = try #require(Lookup.request(for: show(), in: all)), text = try json(r)
        for word in ["Janine", "janine", "Volumes", "C:", "Secret", "secret", "PLEXTOR", "hash-of", "987654321", "iPhone"] { #expect(!text.contains(word), "\(word)") }
        #expect(r.files[0].tags?["comment"] == "from t01.wav" && r.files[0].tags?["source"] == "FM")
        #expect(r.notes.last?.text == "t01.flac\n\"t02.flac\"\nhttp://example.com/home/page 10/12")
    }

    @Test func anAbsolutePathIsNeverSent() {
        for bad in ["/Users/ann/Music", "~/Music", "a/../../b"] {
            var s = show()
            for i in s.tracks.indices { s.tracks[i].file = "\(bad)/t0\(i).flac" }
            #expect(Lookup.request(for: s, in: s.tracks.map { song($0.file) }) == nil)
        }
        let r = Lookup.request(for: show(), in: files() + [note("/Users/ann/x.txt", "x")])
        #expect(r?.notes.count == 1)
    }

    @Test func notesAreCutOnALineEndAndTheWholeFits() throws {
        let line = "Copper Wire é\n", long = String(repeating: line, count: 4000)
        let r = try #require(Lookup.request(for: show(), in: files() + (1...4).map { note("\(folder)/n\($0).txt", long) }))
        #expect(r.notes[1].cut && r.notes[1].text.hasSuffix("Wire é") && r.notes.allSatisfy { $0.text.utf8.count <= 24 << 10 })
        #expect(r.notes.reduce(0) { $0 + $1.text.utf8.count } <= 60 << 10)
        let endless = try #require(Lookup.request(for: show(), in: files() + [note("\(folder)/n.txt", String(repeating: "é", count: 20_000) + "a")]))
        #expect(endless.notes[1].cut && endless.notes[1].text.allSatisfy { $0 == "é" })
        // Quotes double in JSON.
        let wide = String(repeating: "\"\t\"/", count: 6000)
        var many = show(), all: [InputFile] = (1...4).map { note("\(folder)/n\($0).txt", wide) }
        many.tracks = (1...400).map { SortedTrack(number: $0, title: .unknown, file: "\(folder)/\($0).flac") }
        all += many.tracks.map { song($0.file, title: wide) }
        let big = try #require(Lookup.request(for: many, in: all)), bytes = try JSONEncoder().encode(big).count
        #expect(bytes <= Lookup.size(big) && Lookup.size(big) <= 200_000 && big.files.count == 400)
        many.tracks.append(SortedTrack(number: 401, title: .unknown, file: "\(folder)/401.flac"))
        #expect(Lookup.request(for: many, in: all + [song("\(folder)/401.flac")]) == nil)
    }

    @Test func atMostTwelveNeighborsAndTheNearest() throws {
        let r = try #require(Lookup.request(for: show(), in: files() + (1...30).map { song("Box 3/mk91-10-\($0 < 10 ? "0" : "")\($0)/t.flac") }))
        #expect(r.nearby.count == 12 && r.nearby.last == "Box 3/mk91-10-30")
    }

    @Test func theOneNeighborThatNamesTheBandIsSent() throws {
        func nearby(_ mine: String, _ others: [String]) throws -> [String] {
            let all = ([mine] + (1...30).filter { $0 != 17 }.map { "Tape \($0 + 10)" } + others).flatMap { f in (1...3).map { song("Box/\(f)/t0\($0).flac") { $0.artist = nil } } }
            var s = show(); for i in s.tracks.indices { s.tracks[i].file = "Box/\(mine)/t0\(i + 1).flac" }
            s.folders = ["Box/\(mine)"]; s.textFile = nil
            return try #require(Lookup.request(for: s, in: all)).nearby
        }
        #expect(try nearby("Tape 27", ["Wilco, all of these"]).contains("Box/Wilco, all of these"))
        #expect(try nearby("Tape 27", ["Wilco, all of these"]).count == 12)
        #expect(try !nearby("Tape 27", ["Wilco tapes", "Phish tapes"]).contains { $0.contains("Wilco") }, "one of two bands")
        #expect(try !nearby("Spring tour, Ohio", ["Wilco, all of these"]).contains { $0.contains("Wilco") }, "no bare number")
    }

    @Test func aFlyerOneFolderUpComesAfterOurOwnNotes() throws {
        let flyer = note("Box 3/a flyer.txt", "tonight"), rootNote = note("todo.txt", "call the bank")
        func sent(_ more: [InputFile]) throws -> [String] { try #require(Lookup.request(for: show(), in: files() + more)).notes.map(\.text) }
        #expect(try sent([flyer, rootNote]).dropFirst() == ["tonight"])
        #expect(try sent([flyer, song("Box 3/loose.mp3")]).count == 1, "it is the loose songs' note")
        #expect(try sent((1...4).map { note("Box 3/\($0).txt", "x") }).count == 1, "a folder of notes")
        #expect(try sent([note("Box 3/all.md5", "x"), note("Box 3/mk91-11-01/info.txt", "x")]).count == 1)
    }

    /// "CRATE.LOG" is somebody's list, "rip.log" some program's.
    @Test func aLogThatAPersonWroteIsSent() throws {
        func sent(_ text: String) throws -> Int { try #require(Lookup.request(for: show(), in: files() + [note("\(folder)/CRATE.LOG", text)])).notes.count }
        #expect(try sent("CRATE LOG\nMK91 MARLOW KITES, FENNIMORE HALL") == 2)
        for l in ["Exact Audio Copy V0.99\nTrack 1", "XLD extraction logfile from 2006", "Used drive: PLEXTOR", "LAME 3.97 -V0"] { #expect(try sent(l) == 1) }
    }

    @Test func theNoteBesideTheCopyOrTheOtherSideGoesAlong() throws {
        var s = show()
        s.duplicates = [DuplicateCopy(folder: "Old/kites", files: ["Old/kites/1.mp3"], match: .identicalAudio, reason: "")]
        let copy = [song("Old/kites/1.mp3"), note("Old/kites/list.txt", "the songs"), note("Old/kites/sums.md5", "abc"), note("Old/other.txt", "another")]
        #expect(try #require(Lookup.request(for: s, in: files() + copy)).notes.map(\.path) == ["\(folder)/info.txt", "Old/kites/list.txt"])
        // Another show in that folder: whose note it is, nobody knows.
        #expect(try #require(Lookup.request(for: s, in: files() + copy + [song("Old/kites/other.mp3")])).notes.count == 1)

        func beside(_ mine: String, _ other: String, _ more: [String] = []) throws -> Int {
            var s = show(); s.textFile = nil; s.folders = [mine]
            for i in s.tracks.indices { s.tracks[i].file = "\(mine)/0\(i).flac" }
            return try #require(Lookup.request(for: s, in: s.tracks.map { song($0.file) } + ([other] + more).flatMap { [song("\($0)/1.flac"), note("\($0)/x.txt", "about \($0)")] })).notes.count
        }
        #expect(try beside("Kites, Dunmore - lato B (ok)", "Kites, Dunmore - lato A (good)") == 1)
        #expect(try beside("Red/Marlow Kites CD2", "Blue/Marlow Kites CD1") == 1)
        #expect(try beside("Kites 91/disco 2", "Kites 91/disco 1") == 1)
        for (a, b) in [("Box/Shelf 5", "Box/Shelf 4"), ("Kites 91-11-02", "Kites 91-11-01"), ("Kites 1991 11 2", "Kites 1991 11 1"), ("Kites night 2", "Kites night 1")] { #expect(try beside(a, b) == 0, "\(a)") }
    }

    /// In a pile of shows, another show's page isn't this one's.
    @Test func aNeighborsNoteInTheSameFolderIsLeftOut() throws {
        var s = show()
        for i in s.tracks.indices { s.tracks[i].file = "Pile/kites\(i).mp3" }
        s.textFile = "Pile/kites.txt"
        let all = s.tracks.map { song($0.file) } + [song("Pile/other.mp3"), note("Pile/kites.txt", "ours"), note("Pile/other.txt", "theirs")]
        #expect(Lookup.request(for: s, in: all)?.notes.map(\.text) == ["ours"])
        // Nobody's by name: it may be about all of them. A playlist is about the files it names.
        #expect(Lookup.request(for: s, in: all + [note("Pile/read me.txt", "everyone"), note("Pile/party.m3u", "x.mp3")])?.notes.map(\.text) == ["ours", "everyone"])
    }

    private func tape(_ n: String, _ page: String, _ path: String = "INDEX.txt", in box: String = "") throws -> String? {
        let all = ["T014", "T022", "T031", "T040"].flatMap { t in (1...2).map { song("\(box)\(t)/side\($0).mp3") { $0.artist = nil } } } + [note(box + path, page)]
        var s = show(titles: [.unknown, .unknown])
        for i in s.tracks.indices { s.tracks[i].file = "\(box)\(n)/side\(i + 1).mp3" }
        s.folders = ["\(box)\(n)"]; s.textFile = nil
        return try #require(Lookup.request(for: s, in: all)).notes.first?.text
    }
    private let index = ["Typed up in May", "T014  Harbor Choir, Easton Hall, 3/5/91\n   A:\n   Glass Harbor / Low Tide\n\n   B:\n   Pier Nine", "T022  Marlow Kites, no day\n   1. Copper Wire\n   2. Slow Ferry",
                         "T031  Paper Lanterns\n   Tin Roof Waltz", "T040  Ned Farrow\n   Karl", "Still looking for:\n   Marlow Kites in Dunmore"]
    /// The whole part about this tape with its songs, and no other tape's.
    @Test func thePartOfAListAboutThisShowIsSentWhole() throws {
        let page = index.joined(separator: "\n\n")
        #expect(try tape("T022", page) == index[0] + "\n\n\n" + index[2] + "\n")
        #expect(try tape("T014", page) == index[0] + "\n\n" + index[1] + "\n")
        #expect(try tape("T040", page) == index[0] + "\n\n\n" + index[4] + "\n", "what is looked for isn't there")
        // No blank lines
        #expect(try tape("T031", index.joined(separator: "\n")) == index[0] + "\n\n" + index[3])
    }
    @Test func aListWithoutALineForThisShowGoesWholeWhenItLiesBesideIt() throws {
        let page = (1...5).map { "Side \($0), 199\($0)-03-0\($0), Marlow Kites" }.joined(separator: "\n")
        #expect(try tape("T022", page, in: "Box/") == page && tape("T022", page, "wanted.txt", in: "Box/") == nil && tape("T022", page, "papers/list.txt", in: "Box/") == nil)
    }
}

struct LookupMergeTests {
    typealias R = LookupReply
    private let ask = Question(.band, "Which band is this?", choices: ["Old Guess"])

    @Test func aCheckedStatementFillsAnOpenFactAsLikely() throws {
        let s = try merged(R(band: .init("Marlow Kites", .stated, quote: "marlow  KITES"), date: .init("1991-11-02", .stated, quote: "2 Nov 1991"),
                             place: .init(venue: "Fennimore Hall", city: "Dunmore", .stated, quote: "Fennimore Hall, Dunmore")),
                           show(questions: [ask, Question(.date, "When?"), Question(.venue, "Where?"), Question(.songs, "What?")]))
        #expect(s.band == Finding("Marlow Kites", .likely, evidence: ["online lookup"]))
        #expect(s.date.value == ShowDate(1991, 11, 2) && s.date.certainty == .likely && s.date.evidence == ["online lookup"])
        #expect(s.place.value?.city == "Dunmore" && s.place.certainty == .likely)
        #expect(s.questions.map(\.topic) == [.songs], "an unanswered question stays")
    }

    @Test func aGuessOnlySuggests() throws {
        let s = try merged(R(band: .init("Marlow Kites", .guess, quote: ""), date: .init("1991-11-02", nil, quote: nil), place: .init(venue: "Fennimore Hall", city: "Dunmore", .guess, quote: "")),
                           show(questions: [ask]))
        #expect(s.band.value == nil && s.date.value == nil && s.place.value == nil)
        #expect(s.questions.first?.text == ask.text && s.questions.first?.choices == ["Marlow Kites", "Old Guess"])
        #expect(s.questions.map(\.choices.first) == ["Marlow Kites", "1991-11-02", "Fennimore Hall, Dunmore"])
    }

    @Test(arguments: ["Marlowe Kites", "", " . ", "Fennimore Hall Marlow Kites", String(repeating: "Marlow Kites", count: 500)])
    func aQuoteFromNowhereMakesAGuess(quote: String) throws {
        let s = try merged(R(band: .init("Marlow Kites", .stated, quote: quote)), show())
        #expect(s.band.value == nil && s.questions.first?.choices == ["Marlow Kites"])
    }

    @Test func aQuoteCanComeFromAnyNameTagOrNote() throws {
        for q in ["mk91-11-02", "Track 2", "t03.flac", "Dunmore\n2 Nov", "info.txt"] { #expect(try merged(R(band: .init("X Band", .stated, quote: q)), show()).band.certainty == .likely, "\(q)") }
    }

    /// Not sent, out of a longer date, and another day in figures, whichever way it is read.
    @Test(arguments: [("1991-11-03", "3 Nov 1991"), ("1991-05-11", "5/11/91"), ("1991-11-03", "91-11-02"), ("1991-11-03", "911102"), ("1991-11-03", "1991.11.02"), ("1991-12-??", "91-11-02")])
    func aDateItsQuoteDoesNotSupportIsAGuess(date: String, quote: String) throws {
        let s = try lead(R(date: .init(date, .stated, quote: quote)), show(), [note("\(folder)/x.txt", "911102\n1991.11.02\n15/11/91")])
        #expect(s.date.value == nil && s.questions.first?.choices == [date])
    }

    @Test(arguments: [("1991-11-02", "mk91-11-02"), ("1991-11-02", "2 nov 1991"), ("1991-11-15", "15/11/91"), ("1992-03-04", "03-04-92"), ("1992-04-03", "03-04-92"), ("1991-11-02", "911102"), ("1991-11-06", "5, 6, 7 November 1991"), ("1991-11-06", "Nov 6, third night"), ("2019-09-14", "令和元年九月十四日"), ("1987-07-25", "25. srpnja"), ("1991-11-02", "00-00-00")])
    func aDateItsQuoteSupportsIsUsed(date: String, quote: String) throws { #expect(try lead(R(date: .init(date, .stated, quote: quote)), show(), [note("\(folder)/x.txt", "911102\n5, 6, 7 November 1991\nNov 6, third night\n令和元年九月十四日\n25. srpnja\n00-00-00")]).date.value?.text == date) }

    @Test(arguments: ["1991-02-30", "1991-13-01", "91-11-02", "1991-??-02", "+991-11-02", "2 Nov 1991", "9999-11-02", "1991-11-02-03"])
    func aDayThereIsNotIsIgnored(date: String) throws { #expect(try merged(R(date: .init(date, .stated, quote: "2 Nov 1991")), show()) == show()) }

    @Test func aMonthIsNoAnswerToWhichDay() throws {
        let s = try merged(R(date: .init("1991-11-??", .stated, quote: "Nov 1991")), show(questions: [Question(.date, "When?")]))
        #expect(s.date.value == ShowDate(1991, 11) && s.date.certainty == .unsure && s.questions.count == 1)
        // Ours may be the day of the broadcast, however sure we were.
        let ours = try lead(R(date: .init("1991-11-??", .stated, quote: "Nov 1991")), show(date: Finding(ShowDate(1991, 11, 28), .sure, evidence: ["text file"])))
        #expect(ours.date.value == ShowDate(1991, 11) && ours.questions.map(\.topic) == [.date] && ours.questions[0].choices == ["1991-11-28"])
    }



    // MARK: Rule C, the app's

    private func lead(_ r: R, _ s: SortedShow, _ more: [InputFile] = []) throws -> SortedShow {
        let q = try #require(Lookup.anyRequest(for: s, in: files() + more)), once = Lookup.merge(r, into: s, request: q)
        #expect(Lookup.merge(r, into: once, request: q) == once, "merging twice")
        return once
    }

    @Test func aCheckedStatementWins() throws {
        let old = show(band: Finding("The Paper Lanterns", .sure, evidence: ["tags"]), date: Finding(ShowDate(1990, 1, 1), .likely, evidence: ["folder name"]),
                       place: Finding(Place(venue: "Harbor Tent", city: "Easton"), .likely, evidence: ["tags"]), questions: [ask])
        let s = try lead(R(band: .init("Marlow Kites", .stated, quote: "Marlow Kites"), date: .init("1991-11-02", .stated, quote: "2 Nov 1991"),
                           place: .init(venue: "Fennimore Hall", city: "Dunmore", .stated, quote: "Fennimore Hall, Dunmore")), old)
        #expect(s.band == Finding("Marlow Kites", .likely, evidence: ["online lookup"]) && s.date.value == ShowDate(1991, 11, 2) && s.place.value == Place(venue: "Fennimore Hall", city: "Dunmore"))
        #expect(s.questions.isEmpty)
        #expect(Lookup.alternatives(before: old, after: s).map(\.choices) == [["Marlow Kites", "The Paper Lanterns"], ["1991-11-02", "1990-01-01"], ["Fennimore Hall, Dunmore", "Harbor Tent, Easton"]])
        #expect(Lookup.alternatives(before: s, after: s).isEmpty)
    }

    @Test func onlyAReplacedFactHasAnAlternative() throws {
        func offered(_ before: SortedShow, _ after: SortedShow) -> [[String]] { Lookup.alternatives(before: before, after: after).map(\.choices) }
        // Completed, not replaced; and a town is no answer to the venue.
        let full = show(date: Finding(ShowDate(1991, 11, 2), .likely), place: Finding(Place(venue: "Fennimore Hall", city: "Dunmore"), .likely))
        #expect(offered(show(date: Finding(ShowDate(1991, 11), .unsure), place: Finding(Place(city: "Easton"), .unsure)), full) == [])
        #expect(offered(show(date: Finding(ShowDate(1990, 11), .unsure)), full) == [["1991-11-02", "1990-11-??"]])
        // Its question already shows both.
        #expect(offered(show(band: Finding("The Paper Lanterns", .likely)), show(band: Finding("Marlow Kites", .unsure), questions: [ask])) == [])
        func songs(_ t: [String?]) -> SortedShow { show(titles: t.map { Finding($0, $0 == nil ? .unsure : .likely) }) }
        #expect(offered(songs(["A Song", nil, "C Song"]), songs(["B Song", "D Song", "C Song"])) == [])
        #expect(offered(songs(["A Song", "D Song", "C Song"]), songs(["B Song", "D Song", "C Song"])) == [["B Song / D Song / C Song", "A Song / D Song / C Song"]])
    }

    @Test func anAgreementMakesSureAndTheReadersSpellingWins() throws {
        let s = try lead(R(band: .init("Marlow Kites", .stated, quote: "Marlow Kites"), place: .init(venue: "Fennimore Hall", .stated, quote: "Fennimore Hall")),
                         show(band: Finding("The Marlow Kites", .likely, evidence: ["tags"]), place: Finding(Place(venue: "Fennimore", city: "Dunmore"), .sure, evidence: ["tags"])))
        #expect(s.band == Finding("Marlow Kites", .sure, evidence: ["tags", "online lookup"]) && s.place.value == Place(venue: "Fennimore Hall", city: "Dunmore") && s.place.certainty == .sure)
        // A town that we only supposed is asked about.
        let town = try lead(R(place: .init(venue: "Fennimore Hall", .stated, quote: "Fennimore Hall")), show(place: Finding(Place(venue: "Fennimore Hall", city: "Easton"), .likely)))
        #expect(town.place.certainty == .unsure && town.questions.map(\.choices) == [["Fennimore Hall", "Fennimore Hall, Easton"]])
    }






    /// A guess that only looks like our open candidate settles neither.
    @Test func aGuessNearOursStaysAQuestion() throws {
        func go(_ name: String) throws -> SortedShow { try lead(R(band: .init(name, .guess, quote: nil)), show(band: Finding("Marlow Kites Trio", .unsure, evidence: ["folder name"]), questions: [Question(.band, "Is this band “Marlow Kites Trio”?", choices: ["Marlow Kites Trio"])])) }
        let s = try go("Marlow Kites"), q = s.questions.first { $0.topic == .band }
        #expect(s.band.certainty == .unsure && Set(q?.choices ?? []) == ["Marlow Kites Trio", "Marlow Kites"], "\(s.band) \(s.questions)")
        #expect(try go("The Marlow Kites Trio").band.certainty == .unsure, "one guess beside another")
    }


    /// Withdrawing is another matter: a likely fact the reader finds nothing for is asked about, with ours as the answer.
    @Test func whatIsWithdrawnIsAskedAbout() throws {
        let s = try lead(R(), show(band: Finding("Marlow Kites", .likely, evidence: ["tags"]), place: Finding(Place(venue: "Fennimore Hall", city: "Dunmore"), .likely, evidence: ["tags"])))
        #expect(s.band.value == "Marlow Kites" && s.place.value?.venue == "Fennimore Hall" && Set(s.questions.map(\.topic)).isSuperset(of: [.band, .venue]))
    }


    @Test func aQuotedBandLeadsOverOurNote() throws {
        func go(_ name: String, quote: String) throws -> SortedShow { try lead(R(band: .init(name, .stated, quote: quote)), show(band: Finding("Marlow Kites", .sure, evidence: ["text file"]))) }
        #expect(try go("Paper Lanterns", quote: "mk91-11-02").band == Finding("Paper Lanterns", .likely, evidence: ["online lookup"]))
        #expect(try go("Paper Lanterns", quote: "nowhere").questions.first?.choices == ["Paper Lanterns", "Marlow Kites"])
    }

    @Test func aGuessNeedsTheSortersAgreement() throws {
        func band(_ c: Certainty, _ name: String?) throws -> SortedShow { try lead(R(band: .init("Marlow Kites", .guess, quote: "")), show(band: Finding(name, c, evidence: ["tags"]), questions: [ask])) }
        // One guess beside another is still a guess.
        #expect(try band(.unsure, "Marlow Kites").band.certainty == .unsure && band(.unsure, "Marlow Kites").questions.first?.choices.first == "Marlow Kites")
        for c in [Certainty.likely, .sure] { #expect(try band(c, "Marlow Kites").band == Finding("Marlow Kites", c, evidence: ["tags"])) }
        let same = try lead(R(date: .init("1991-11-02", .guess, quote: ""), songs: (1...3).map { .init(file: $0, "Song \($0)", .guess, quote: "") }),
                            show(date: Finding(ShowDate(1991, 11, 2), .unsure), titles: (1...3).map { Finding("Song \($0)", .unsure) }))
        #expect(same.date.certainty == .unsure && same.tracks.allSatisfy { $0.title.certainty == .unsure } && same.questions.map(\.topic) == [.date, .songs])
        #expect(try band(.unsure, nil).band.value == nil && band(.unsure, nil).questions.first?.choices.first == "Marlow Kites")
        for c in [Certainty.likely, .sure] { let s = try band(c, "Paper Lanterns"); #expect(s.band == Finding("Paper Lanterns", .unsure, evidence: ["tags"]) && s.questions.count == 1) }
        let nowhere = try lead(R(date: .init("1991-11-03", .stated, quote: "3 Nov 1991")), show(date: Finding(ShowDate(1991, 11, 2), .sure)))
        #expect(nowhere.date.value == ShowDate(1991, 11, 2) && nowhere.questions.map(\.topic) == [.date])
    }

    @Test func whatTheReaderCantFindStandsOnlyWhenSure() throws {
        func go(_ c: Certainty, _ titles: [String?] = ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"]) throws -> SortedShow {
            try lead(R(), show(band: Finding("Marlow Kites", c, evidence: ["folder name"]), titles: titles.map { Finding($0, c, evidence: ["text file"]) }))
        }
        #expect(try go(.sure).questions.isEmpty && go(.sure).band.certainty == .sure)
        #expect(try go(.likely).questions.map(\.topic) == [.band, .songs] && go(.likely).tracks[0].title == Finding("Copper Wire", .unsure, evidence: ["text file"]))
        // Sure, but in no text, tag or name as a name of its own.
        #expect(try lead(R(), show(band: Finding("X Band", .sure, evidence: ["folder name"]))).questions.map(\.choices) == [["X Band"]])
    }

    @Test func songsFollowTheReader() throws {
        let s = try lead(songs(quote: "Copper Wire"), show(titles: [Finding("Coppr Wire", .likely, evidence: ["tags"]), Finding("Drums", .likely, evidence: ["tags"]), .unknown], questions: [Question(.songs, "?")]))
        #expect(s.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"] && s.tracks.map(\.title.certainty) == [.likely, .likely, .likely] && s.questions.isEmpty)
    }

    @Test func aDateCanBeReadInPieces() throws {
        func go(_ date: String, _ quote: String, _ text: String) throws -> ShowDate? { try lead(R(date: .init(date, .stated, quote: quote)), show(), [note("\(folder)/x.txt", text)]).date.value }
        #expect(try go("2004-07-16", "Friday, July 16", "Summer 2004\nFriday, July 16: Marlow Kites") == ShowDate(2004, 7, 16))
        #expect(try go("1996-06-22", "june 96. the 22nd", "june 96. the 22nd") == ShowDate(1996, 6, 22))
        let town = try lead(R(place: .init(city: "Dunmore", .stated, quote: "Dunmore")), show(place: Finding(Place(venue: "Copper Wire, Slow Ferry"), .unsure), questions: [Question(.venue, "?")]))
        #expect(town.place == Finding(Place(city: "Dunmore"), .unsure, evidence: ["online lookup"]) && town.questions.map(\.choices) == [["Copper Wire, Slow Ferry"]])
    }



    @Test func anOpenOrderIsTakenAndASettledOneStays() throws {
        #expect(try lead(R(order: [2, 1, 3]), show()).order == .sure && lead(R(order: [2, 1, 3]), show()).questions.isEmpty)
        #expect(try lead(R(order: [1, 2, 3]), show(order: .unsure, questions: [Question(.order, "?")])).order == .likely)
        let s = try lead(R(order: [2, 1, 3]), show(titles: ["A", "B", "C"].map { Finding($0 + " Song", .sure) }, order: .unsure, questions: [Question(.order, "?")]))
        #expect(s.order == .likely && s.tracks.map(\.file) == [2, 1, 3].map { "\(folder)/t0\($0).flac" } && s.tracks.map(\.number) == [1, 2, 3] && !s.questions.contains { $0.topic == .order })
        #expect(try lead(R(contains: .severalShows), show()).questions.map(\.topic) == [.grouping] && lead(R(contains: .notAShow), show()) == show())
    }


    @Test func aTownAloneDoesNotAnswerTheVenue() throws {
        let s = try merged(R(place: .init(city: "Dunmore", .stated, quote: "Dunmore")), show(questions: [Question(.venue, "Where?")]))
        #expect(s.place.value?.city == "Dunmore" && s.place.certainty == .unsure && s.questions.count == 1)
    }

    // MARK: Songs

    private func songs(_ files: [Int] = [1, 2, 3], _ titles: [String?] = ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"], quote: String? = nil) -> R {
        R(songs: zip(files, titles).map { .init(file: $0, $1, .stated, quote: quote ?? $1) })
    }

    /// We counted four songs in the second file and the reader two: its count stands, however sure we were.
    @Test func theReadersCountOfTheSongsInAFileStands() throws {
        func go(_ starts: [Double?], _ titles: [String]? = nil) throws -> SortedShow {
            var s = show()
            let second = s.tracks[1]
            s.tracks.replaceSubrange(1...1, with: starts.enumerated().map { i, at in
                var t = second
                t.startSeconds = at; t.seconds = at == nil ? nil : 60
                if let titles { t.title = Finding(titles[i], .sure, evidence: ["text file"]) }
                return t
            })
            for i in s.tracks.indices { s.tracks[i].number = i + 1 }
            return try lead(songs([1, 2, 3], ["Copper Wire", "Slow Ferry > Karl", "Tin Roof Waltz"], quote: "Slow Ferry"), s)
        }
        let s = try go([nil, nil, nil, nil])
        #expect(s.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Karl", "Tin Roof Waltz"] && s.tracks.map(\.number) == [1, 2, 3, 4] && s.questions.isEmpty)
        // The talk before, between and after goes with the songs, and they still begin where they did.
        let timed = try go([0, 60, 120, 180], ["Intro", "Slow Ferry", "Karl", "Applause"])
        #expect(timed.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Karl", "Tin Roof Waltz"] && timed.tracks.map(\.startSeconds) == [nil, 0, 120, nil] && timed.tracks[1...2].map(\.seconds) == [120, 120])
        // Songs we never heard of: nobody knows where they begin.
        let other = try go([0, 60, 120, 180], ["Intro", "Drums", "Space", "Applause"])
        #expect(other.tracks.count == 4 && other.tracks.allSatisfy { $0.startSeconds == nil } && other.tracks[1].seconds == 240)
    }

    @Test func songsAreUsedWhenEveryFileIsNamedOnce() throws {
        let s = try merged(songs([3, 1, 2], ["Tin Roof Waltz", "Copper Wire", "Slow Ferry"]), show(questions: [Question(.songs, "?")]))
        #expect(s.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"] && s.questions.isEmpty)
        #expect(s.tracks.allSatisfy { $0.title.certainty == .likely && $0.title.evidence == ["online lookup"] })
    }

    @Test func otherwiseNoneAre() throws {
        for r in [songs([1, 2]), songs([1, 2, 2]), songs([0, 1, 2]), songs([1, 2, 4]), songs([1, 2, .max]),
                  R(songs: [.init(file: 1, "Copper Wire", .stated, quote: "Copper Wire")]), R(songs: [])] {
            #expect(try merged(r, show()) == show())
        }
    }

    @Test func oneSongWithoutANameLeavesTheOthers() throws {
        let sorters = show(titles: [Finding("Copper Wire", .likely, evidence: ["text file"]), .unknown, Finding("Waltz", .unsure)], questions: [Question(.songs, "?")])
        for title in [nil, "Track 2"] {
            let s = try merged(songs([1, 2, 3], ["Copper Wire", title, "Tin Roof Waltz"]), sorters)
            #expect(s.tracks.map(\.title.value) == ["Copper Wire", nil, "Tin Roof Waltz"] && s.tracks.map(\.title.certainty) == [.sure, .unsure, .likely])
            #expect(s.questions.map(\.text) == ["What is the song in “t02.flac” called?"])
        }
    }

    /// One disc lines up with its list, the other doesn't.
    @Test func aPartOfTheSongsIsUsed() throws {
        let s = try lead(songs([1, 2, 3], ["Copper Wire", nil, nil]), show(questions: [Question(.songs, "?")]))
        #expect(s.tracks.map(\.title.value) == ["Copper Wire", nil, nil] && s.tracks.map(\.title.certainty) == [.likely, .unsure, .unsure] && s.questions.map(\.topic) == [.songs])
        #expect(try lead(songs([1, 2, 3], ["Copper Wire", nil, nil]), show(titles: [.unknown, Finding("Slow Ferry", .sure), Finding("Waltz", .likely)])).tracks.map(\.title.value) == ["Copper Wire", nil, nil])
    }

    @Test func aTitleTheReaderLeavesEmptyIsWithdrawn() throws {
        func go(_ c: Certainty) throws -> SortedShow {
            try lead(songs([1, 2, 3], ["Copper Wire", nil, "Tin Roof Waltz"]), show(titles: [.unknown, Finding("Slow Ferry", c, evidence: ["text file"]), .unknown]))
        }
        for c in [Certainty.likely, .sure] {
            let s = try go(c)
            #expect(s.tracks.map(\.title.value) == ["Copper Wire", nil, "Tin Roof Waltz"] && s.questions.map(\.topic) == [.songs])
        }
        // Also when none has one, and when what it has is only the writer's shrug.
        #expect(try lead(songs([1, 2, 3], [nil, nil, nil]), show(titles: ["A Song", "B Song", "C Song"].map { Finding($0, .sure) })).tracks.allSatisfy { $0.title.value == nil })
        let shrug = try lead(songs([1, 2, 3], ["Copper Wire", "não sei o nome", "I Don't Know"], quote: "Copper Wire"), show())
        #expect(shrug.tracks.map(\.title.value) == ["Copper Wire", nil, "I Don't Know"])
        let kind = try lead(songs([1, 2, 3], ["Copper Wire", "Reels", "Jigs"], quote: "reels, names not known"), show())
        #expect(kind.tracks.allSatisfy { $0.title.value == nil }, "what the quote says counts too")
    }

    @Test func theSameRoomInAnotherTownFollowsTheReader() throws {
        func go(_ city: String, _ basis: R.Basis = .known, more: [InputFile] = []) throws -> SortedShow {
            try lead(place("Wexton", basis), show(place: Finding(Place(venue: "Fennimore Hall", city: city), .likely, evidence: ["text file"])), more)
        }
        let s = try go("Easton")
        #expect(s.place.value == Place(venue: "Fennimore Hall", city: "Wexton") && s.place.certainty == .likely && s.questions.isEmpty)
        // Also when ours stands in the text: the reader saw that too.
        #expect(try go("Dunmore").place.value?.city == "Wexton" && go("Dunmore").questions.isEmpty)
        #expect(try go("Dunmore", .stated, more: [note("\(folder)/x.txt", "Wexton")]).place.value?.city == "Wexton")
    }

    @Test func aQuotedDisagreementLeadsOverOurNote() throws {
        func go(quote: String) throws -> SortedShow {
            try lead(R(band: .init("Paper Lanterns", .stated, quote: quote), place: .init(venue: "Harbor Tent", city: "Easton", .stated, quote: quote)),
                     show(band: Finding("Marlow Kites", .likely, evidence: ["text file"]), place: Finding(Place(venue: "Fennimore Hall", city: "Dunmore"), .likely, evidence: ["text file"])))
        }
        let s = try go(quote: "mk91-11-02")
        #expect(s.band == Finding("Paper Lanterns", .likely, evidence: ["online lookup"]) && s.place.value?.venue == "Harbor Tent" && s.questions.isEmpty)
        #expect(try go(quote: "not in the text").questions.count == 2)
    }


    @Test(arguments: ["Unidentified", "Unknown", "Unknown (new song?)", "unidentified song #2", "Unknown Instrumental", "[unknown]", "Unnamed jam"])
    func aWordForNoTitleIsNone(said: String) throws {
        let mine = [Finding(said, Certainty.sure, evidence: ["text file"]), .unknown, .unknown]
        for reply in [said, nil] {
            let s = try lead(songs([1, 2, 3], [reply, "Slow Ferry", "Tin Roof Waltz"]), show(titles: mine))
            #expect(s.tracks.map(\.title.value) == [nil, "Slow Ferry", "Tin Roof Waltz"] && s.questions.map(\.topic) == [.songs], "\(reply ?? "nil")")
        }
    }





    // MARK: Guesses

    private let guess = R(band: .init("Marlow Kites", .guess, quote: ""), date: .init("1991-11-02", .guess, quote: ""), place: .init(venue: "Fennimore Hall", city: "Dunmore", .guess, quote: ""))

    @Test func aGuessSuggestsAndNeverSettles() throws {
        let s = try lead(guess, show(questions: [Question(.band, "Who?"), Question(.date, "When?", choices: ["1991-11-15"]), where_]))
        #expect(s.band.value == nil && s.date.value == nil && s.place.value == nil && s.questions.map(\.topic) == [.band, .date, .venue])
        #expect(s.questions.map(\.choices).prefix(2) == [["Marlow Kites"], ["1991-11-02", "1991-11-15"]] && s.questions.last?.choices.first == "Fennimore Hall, Dunmore")
        // Nothing was asked yet.
        #expect(try lead(guess, show()).questions.map(\.choices) == [["Marlow Kites"], ["1991-11-02"], ["Fennimore Hall, Dunmore"]])
        // Only part of it is open.
        let part = try lead(guess, show(date: Finding(ShowDate(1991, 11), .unsure), place: Finding(Place(venue: "Fennimore Hall"), .unsure)))
        #expect(part.date.certainty == .unsure && part.place.certainty == .unsure && part.questions.map(\.choices) == [["Marlow Kites"], ["1991-11-02", "1991-11-??"], ["Fennimore Hall, Dunmore", "Fennimore Hall"]])
    }

    /// Both answers can be tapped.
    @Test func aGuessAgainstALikelyFactAsks() throws {
        let s = try lead(guess, show(band: Finding("Paper Lanterns", .likely, evidence: ["tags"]), date: Finding(ShowDate(1991, 11, 3), .likely, evidence: ["tags"]),
                                     place: Finding(Place(venue: "Harbor Tent", city: "Easton"), .likely, evidence: ["tags"])))
        #expect([s.band.certainty, s.date.certainty, s.place.certainty] == [.unsure, .unsure, .unsure])
        #expect(s.questions.map(\.choices) == [["Marlow Kites", "Paper Lanterns"], ["1991-11-02", "1991-11-03"], ["Fennimore Hall, Dunmore", "Harbor Tent, Easton"]])
    }


    // MARK: Venue and town

    private let hall = Finding(Place(venue: "Fennimore Hall"), .unsure, evidence: ["text file"])
    private func place(_ city: String?, _ basis: R.Basis, region: String? = nil, quote: String = "Fennimore Hall", venue: String? = "Fennimore Hall") -> R {
        R(place: .init(venue: venue, city: city, region: region, basis, quote: quote))
    }
    private let where_ = Question(.venue, "Which town?")

    @Test func aTownKnownFromTheRoomIsLikely() throws {
        let s = try lead(place("Wexton", .known, region: "Ohio"), show(place: hall, questions: [where_]))
        #expect(s.place.value == Place(venue: "Fennimore Hall", city: "Wexton", region: "Ohio") && s.place.certainty == .likely && s.questions.isEmpty)
        // Called stated, but no text has it: the same
        #expect(try lead(place("Wexton", .stated), show(place: Finding(hall.value, .likely))).place.certainty == .likely)
        // The room itself must stand in the text.
        #expect(try lead(place("Wexton", .known, quote: "nowhere"), show(place: hall, questions: [where_])).questions.count == 1)
    }


    @Test func aRoomWithoutItsTownKeepsItsQuestion() throws {
        let s = try lead(place(nil, .stated), show(place: hall, questions: [where_]))
        #expect(s.place.value?.venue == "Fennimore Hall" && s.place.certainty == .unsure && s.questions.map(\.topic) == [.venue])
        // The sorter's own town, which it only supposed
        let supposed = Finding(Place(venue: "Fennimore Hall", city: "Easton"), .unsure, evidence: ["folder name"])
        let t = try lead(place(nil, .stated), show(place: supposed, questions: [where_]))
        #expect(t.questions.first?.choices.last == "Fennimore Hall, Easton" && t.place.certainty == .unsure && t.questions.count == 1)
        #expect(try lead(place(nil, .stated), show(place: Finding(hall.value, .likely))).questions.isEmpty, "the sorter had no question")
    }


    @Test func aStatedDateSettlesTheTwoReadings() throws {
        let plain = [note("Box 5/hc/x.txt", "Harbor Choir 11/9/89")] + (1...3).map { song("Box 5/hc/t0\($0).flac") }
        var s = show(date: Finding(ShowDate(1989, 11, 9), .unsure), questions: [Question(.date, "?")])
        s.folders = ["Box 5/hc"]; s.textFile = "Box 5/hc/x.txt"
        for i in s.tracks.indices { s.tracks[i].file = "Box 5/hc/t0\(i + 1).flac" }
        let q = try #require(Lookup.anyRequest(for: s, in: plain))
        func go(_ d: String, _ b: R.Basis = .stated) -> SortedShow { Lookup.merge(R(date: .init(d, b, quote: "11/9/89")), into: s, request: q) }
        #expect(go("1989-09-11").date == Finding(ShowDate(1989, 9, 11), .likely, evidence: ["online lookup"]) && go("1989-11-09").questions.isEmpty)
        #expect(go("1989-09-12").questions.count == 1 && go("1989-09-11", .guess).questions.count == 1)
    }

    @Test func guessedSongsAreSuggested() throws {
        let s = try merged(songs(quote: "not there"), show(questions: [Question(.songs, "?")]))
        #expect(s.tracks.allSatisfy { $0.title.value == nil } && s.questions[0].choices == ["Copper Wire / Slow Ferry / Tin Roof Waltz"])
    }


    @Test func severalSongsInOneFile() throws {
        #expect(try merged(songs([1, 2, 3], ["Copper Wire>Slow Ferry", "Copper Wire > Slow Ferry", "Tin Roof Waltz"], quote: "Copper Wire"), show()).tracks[1].title.value == "Copper Wire > Slow Ferry")
        // The sorter may have split the file already.
        var s = show()
        s.tracks = [1, 1, 2, 3].enumerated().map { SortedTrack(number: $0 + 1, title: .unknown, file: "\(folder)/t0\($1).flac") }
        let r = try merged(songs([1, 2, 3], ["Copper Wire > Slow Ferry", "Tin Roof Waltz", "Drums"], quote: "Copper Wire"), s)
        #expect(r.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz", "Drums"])
        #expect(try merged(songs([1, 2, 3], ["Copper Wire", "Tin Roof Waltz", "Drums"], quote: "Copper Wire"), s).tracks.map(\.title.value) == ["Copper Wire", "Tin Roof Waltz", "Drums"])
    }





    // MARK: The whole reply


    @Test func hostileTextIsNotShown() throws {
        for bad in ["", "  \n", "\u{202E}\u{200B}", "...", String(repeating: "a", count: 121), String(repeating: "x", count: 5_000_000)] {
            #expect(try merged(R(band: .init(bad, .stated, quote: "Marlow Kites")), show()) == show())
        }
        #expect(try merged(R(band: .init("Marlow\u{0}\u{202E}\nKites\u{7}", .stated, quote: "Marlow Kites")), show()).band.value == "Marlow Kites")
    }

    @Test func aReplyToOtherFilesIsIgnored() throws {
        let request = try #require(Lookup.request(for: show(), in: files()))
        var other = show(); other.tracks.removeLast()
        #expect(Lookup.merge(R(band: .init("Marlow Kites", .stated, quote: "Marlow Kites")), into: other, request: request) == other)
        var next = R(band: .init("Marlow Kites", .stated, quote: "Marlow Kites")); next.version = 2
        #expect(Lookup.merge(next, into: show(), request: request) == show())
    }

    @Test func readsTheContractsReply() throws {
        let text = #"{"version":1,"band":{"value":"Marlow Kites","basis":"certain","quote":"x"},"date":null,"place":{"venue":null,"city":"Dunmore","region":null,"country":null,"basis":"stated","quote":"Dunmore"},"songs":null,"order":null,"contains":"oneShow","allowance":{"left":480}}"#
        let r = try JSONDecoder().decode(R.self, from: Data(text.utf8))
        #expect(R.Basis(rawValue: "known") == .known && r.band?.basis == .guess && r.place?.city == "Dunmore" && r.allowance?.left == 480)
    }
}

struct LookupCommandTests {
    @Test func asksThenMerges() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lookup-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        func run(_ args: String...) -> (Int32, String) { var out = ""; let code = CLI.run(args) { out += $0 + "\n" }; return (code, out) }
        let audio = #""audio":{"codec":"flac","frames":13230000,"sampleRate":44100,"tags":{"other":{},"hasPicture":false}}"#
        let names = ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"]
        let list = (1...3).map { #"{"path":"zq91-11-02/t0\#($0) \#(names[$0 - 1]).flac","size":\#($0),\#(audio)}"# }.joined(separator: ",")
        let corpus = dir.appendingPathComponent("tiny.json").path, box = dir.appendingPathComponent("box").path
        try Data(#"{"cases":[{"name":"SECRET NAME","files":[\#(list)],"answer":{"shows":[{"folders":["zq91-11-02"],"band":"Marlow Kites","date":"1991-11-02","venue":null,"city":null,"songs":["Copper Wire","Slow Ferry","Tin Roof Waltz"]}]}}]}"#.utf8).write(to: URL(fileURLWithPath: corpus))

        let (code, text) = run("lookup-ask", corpus, "--out", box)
        #expect(code == 0 && text.contains("Requests written: 1") && !text.contains("SECRET"), "\(text)")
        let name = try #require(try FileManager.default.contentsOfDirectory(atPath: box).first)
        #expect(name.hasPrefix("tiny-001-") && name.hasSuffix(".json"))
        let none = run("lookup-merge", corpus, "--replies", dir.path)
        #expect(none.0 == 0 && none.1.contains("No reply: 1.") && none.1.contains("BEFORE") && none.1.contains("AFTER") && !none.1.contains("SECRET"), "\(none.1)")

        let reply = LookupReply(band: .init("Wrong Band", .stated, quote: "zq91-11-02"))
        try JSONEncoder().encode(reply).write(to: URL(fileURLWithPath: box).appendingPathComponent(name))
        let after = run("lookup-merge", corpus, "--replies", box, "--detail")
        #expect(after.0 == 0 && after.1.contains("Replies merged: 1.") && after.1.contains("wanted Marlow Kites, got Wrong Band"), "\(after.1)")
        #expect(after.1.split(separator: "\n").contains { $0.split(separator: " ") == ["band:", "stated", "0", "1", "0"] }, "what the reply alone had right and wrong")
        #expect(after.1.contains("SIDE BY SIDE") && after.1.contains("Was right, now wrong"))

        // The same songs with a page: a show that needs no help.
        let page = "Marlow Kites\\nFennimore Hall, Dunmore, OH\\n1991-11-02\\n\\n1. Copper Wire\\n2. Slow Ferry\\n3. Tin Roof Waltz"
        let sorted = dir.appendingPathComponent("sorted.json").path, all = dir.appendingPathComponent("all").path
        try Data(#"{"cases":[{"name":"SECRET NAME","files":[\#(list),{"path":"zq91-11-02/info.txt","size":9,"textString":"\#(page)"}],"answer":{"shows":[{"folders":["zq91-11-02"],"band":"Marlow Kites","date":"1991-11-02","venue":"Fennimore Hall","city":"Dunmore","songs":["Copper Wire","Slow Ferry","Tin Roof Waltz"]}]}}]}"#.utf8).write(to: URL(fileURLWithPath: sorted))
        #expect(run("lookup-ask", sorted, "--out", dir.appendingPathComponent("unsure").path).1.contains("Requests written: 0"))
        #expect(run("lookup-ask", sorted, "--out", all, "--every").1.contains("Requests written: 1"))
        let file = try #require(try FileManager.default.contentsOfDirectory(atPath: all).first), sent = URL(fileURLWithPath: all).appendingPathComponent(file)
        #expect(try JSONDecoder().decode(LookupRequest.self, from: Data(contentsOf: sent)).asking == [])
        try JSONEncoder().encode(LookupReply(date: .init("1990-01-01", .guess, quote: ""))).write(to: sent)
        #expect(run("lookup-merge", sorted, "--replies", all).1.contains("Unsure shows: 0. Replies merged: 0. No reply: 0."), "A reply for a show that isn't sent is ignored")
        let both = run("lookup-merge", sorted, "--replies", all, "--every")
        #expect(both.1.contains("Was right, now asked") && both.1.contains("THE READER ALONE") && both.1.contains("FACTS THE APP HAD WRONG") && !both.1.contains("SECRET"), "\(both.1)")

        try Data("no".utf8).write(to: URL(fileURLWithPath: box).appendingPathComponent(name))
        #expect(run("lookup-merge", corpus, "--replies", box).1.contains("couldn't be used: 1."))
        #expect(run("lookup-ask", corpus).0 == 2)
    }
}

/// Two folders, or two halves of one, that the answers show to be one show.
struct LookupGatherTests {
    private func part(_ folder: String, _ songs: [String], date: ShowDate = ShowDate(1991, 11, 2), hall: String? = "Fennimore Hall", late: String? = nil, lengths: Double = 200) -> SortedShow {
        SortedShow(id: folder + songs.joined(), band: Finding("Marlow Kites", .likely), date: Finding(date, .likely), showOfDay: late, place: hall.map { Finding(Place(venue: $0), .likely) } ?? .unknown,
                   tracks: songs.enumerated().map { SortedTrack(number: $0 + 1, title: $1.isEmpty ? .unknown : Finding($1, .likely), file: "\(folder)0\($0 + 1).flac", seconds: lengths + Double($0) * 31.5) }, order: .sure, folders: [Grouping.dirName(folder + "x").0])
    }
    private let first = ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"], second = ["Blue Kitchen", "Long Road"]
    private func gather(_ shows: SortedShow..., divided: Set<String> = []) -> [Lookup.Gathered] { Lookup.gather(shows, answered: Set(shows.prefix(1).map(\.id)), divided: divided) }

    @Test(arguments: [["Kites - lato A (good)/", "Kites - lato B (good, cut)/"], ["Kites 91/side A/R03A_", "Kites 91/side B/R03B_"], ["Kites 91/lato A - ", "Kites 91/lato B - "], ["Red/Marlow Kites CD1/", "Blue/Marlow Kites CD2/"], ["K/disco 1/", "K/disco 2/"]])
    func sidesAndDiscsAreOneShow(_ f: [String]) throws {
        let a = part(f[0], first), b = part(f[1], second)
        for pair in [[a, b], [b, a]] {
            let all = Lookup.gather(pair, answered: [a.id]), one = try #require(all.first?.show)
            #expect(all.count == 1 && all[0].from == [a.id, b.id] && one.tracks.map(\.title.value) == (first + second).map { $0 } && one.tracks.map(\.number) == [1, 2, 3, 4, 5] && one.isSorted)
            #expect(one.id == Lookup.gather([a, b], answered: [b.id])[0].show.id)
        }
        #expect(Lookup.gather([a, b], answered: []).count == 2, "the sorter's own business")
        #expect(gather(a, b, divided: [a.id]).count == 2, "the reply said they are two")
        #expect(gather(a, part(f[1], second, date: ShowDate(1991, 11, 3))).count == 2)
        #expect(gather(part(f[0], first, late: "early"), part(f[1], second, late: "late")).count == 2)
        #expect(gather(part(f[0], first, late: "early"), b).count == 2)
        #expect(gather(a, part(f[1], first, lengths: 300)).count == 2, "the same songs: another tape")
        var open = b; open.tracks[0].title = .unknown
        #expect(gather(a, open).count == 2, "it still waits for its own answer")
    }

    /// "CD_0231" and "CD_0232": only the labels inside tell.
    @Test func labelsThatCountOn() throws {
        func page(_ folder: String, _ text: String) -> InputFile { note("\(folder)/label.txt", text) }
        func run(_ a: String, _ b: String, second dir: String = "Box/CD_0232", date: Finding<ShowDate> = .unknown) throws -> (sent: Int, shows: [Lookup.Gathered]) {
            let one = part("Box/CD_0231/", first)
            var two = part("\(dir)/", second)
            two.date = date
            two.questions = [Question(.date, "When?")]
            let files = (one.tracks + two.tracks).map { song($0.file) } + [page("Box/CD_0231", a), page(dir, b), song("Box/CD_0240/1.flac"), page("Box/CD_0240", "CD 2 OF 2")]
            let request = try #require(Lookup.request(for: two, in: files))
            return (request.notes.count, Lookup.gather([one, two], answered: [two.id], requests: [request]))
        }
        let a = "KITES 2 NOV 91\nDISC 1 OF 2 (2 = 0232)\nCopper Wire, Slow Ferry", b = "KITES DISC 2 OF 2\nBlue Kitchen"
        let good = try run(a, b)
        #expect(good.sent == 2 && good.shows.count == 1 && good.shows[0].show.tracks.count == 5 && good.shows[0].show.isSorted && good.shows[0].show.date.value == ShowDate(1991, 11, 2))
        #expect(try run(a, "KITES CD 2").shows.count == 1 && run("DISC 1/2", "DISC 2/2").shows.count == 1)
        #expect(try run(a, b, date: Finding(ShowDate(1991, 11, 3), .unsure)).shows.count == 2, "its own guess says another day")
        #expect(try run(a, b, date: Finding(ShowDate(1991, 11, 3), .likely)).shows.count == 2)
        #expect(try run("CD 1", "CD 2").shows.count == 2, "nobody says how many")
        #expect(try run(a, "DISC 1 OF 2").shows.count == 2 && run("DISC 1 OF 3", b).shows.count == 2 && run("DISC 1 OF 2\nDISC 2 OF 2", b).shows.count == 2)
        let far = try run(a, b, second: "Box/CD_0250")
        #expect(far.sent == 1 && far.shows.count == 2, "another disc lies between")
    }

    @Test func fileNumbersThatRunOn() {
        var a = part("Kites/", first), b = part("Kites/", second)
        for i in b.tracks.indices { b.tracks[i].file = "Kites/0\(i + 4).flac" }
        #expect(gather(a, b).count == 1)
        b.tracks[1].file = "Kites/09.flac"
        a = part("Kites/", first)
        let two = gather(a, b)
        #expect(two.count == 2 && two.allSatisfy { $0.show.questions.map(\.topic) == [.grouping] })
    }

    @Test func whatMayBeTwoIsAsked() {
        let apart = gather(part("Box/Marlow Kites/", first), part("Box/Kites again/", second))
        #expect(apart.count == 2 && apart.allSatisfy { $0.show.questions.map(\.topic) == [.grouping] })
        #expect(gather(part("Box/Kites night 1/", first), part("Box/Kites night 2/", second)).count == 2)
        // Its two sides can't have been played in two rooms.
        let rooms = gather(part("Kites - side A/", first), part("Kites - side B/", second, hall: "Dunmore Arms"))
        #expect(rooms.count == 2 && rooms.allSatisfy { Set($0.show.questions.map(\.topic)) == [.venue, .grouping] && $0.show.place.certainty == .unsure })
        // No names, and nothing but a number on the box
        let blank = ["", "", ""]
        #expect(gather(part("Box/Tape 4/", blank), part("Box/Tape 5/", blank, lengths: 300)).allSatisfy { $0.show.questions.isEmpty && $0.from.count == 1 })
        #expect(gather(part("Box 3/Marlow Kites/", first), part("Box 4/Marlow Kites/", second)).allSatisfy { $0.show.questions.isEmpty })
    }

    @Test func aCopyIsFoundOnceTheAnswerNamesTheNight() throws {
        let a = part("K/03/", first), b = part("K/03 mp3/", first)
        let one = gather(a, b), kept = try #require(one.first)
        #expect(one.count == 1 && kept.from == [a.id, b.id] && kept.show.id == a.id && kept.show.duplicates.map(\.folder) == ["K/03 mp3"])
        #expect(gather(a, b, divided: [a.id, b.id]).count == 1, "also among the parts of one folder")
        #expect(gather(a, part("K/03 mp3/", first, lengths: 204)).count == 2)
    }
}
