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
/// The rule the app had first. Kept to be measured against.
private func underA(_ r: LookupReply, _ s: SortedShow) throws -> SortedShow {
    let request = try #require(Lookup.anyRequest(for: s, in: files())), once = Lookup.merge(r, into: s, request: request, disagreement: .ask)
    #expect(Lookup.merge(r, into: once, request: request, disagreement: .ask) == once, "merging twice")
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

    /// In a pile of shows, another show's page isn't this one's.
    @Test func aNeighborsNoteInTheSameFolderIsLeftOut() throws {
        var s = show()
        for i in s.tracks.indices { s.tracks[i].file = "Pile/kites\(i).mp3" }
        s.textFile = "Pile/kites.txt"
        let all = s.tracks.map { song($0.file) } + [song("Pile/other.mp3"), note("Pile/kites.txt", "ours"), note("Pile/other.txt", "theirs")]
        #expect(Lookup.request(for: s, in: all)?.notes.map(\.text) == ["ours"])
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

    /// The last is out of a longer date; "03-04-92" can be read two ways.
    @Test(arguments: [("1991-11-03", "2 Nov 1991"), ("1991-11-02", "Marlow Kites"), ("1991-11-02", "Nov 1991"), ("1992-03-04", "03-04-92"), ("1991-05-11", "5/11/91")])
    func aDateItsQuoteDoesNotSupportIsAGuess(date: String, quote: String) throws {
        let s = try merged(R(date: .init(date, .stated, quote: quote)), show())
        #expect(s.date.value == nil && s.questions.first?.choices == [date])
    }

    @Test(arguments: [("1991-11-02", "mk91-11-02"), ("1991-11-02", "2 nov 1991"), ("1991-11-15", "15/11/91")])
    func aDateItsQuoteSupportsIsUsed(date: String, quote: String) throws { #expect(try merged(R(date: .init(date, .stated, quote: quote)), show()).date.value?.text == date) }

    @Test(arguments: ["1991-02-30", "1991-13-01", "91-11-02", "1991-??-02", "+991-11-02", "2 Nov 1991", "9999-11-02", "1991-11-02-03"])
    func aDayThereIsNotIsIgnored(date: String) throws { #expect(try merged(R(date: .init(date, .stated, quote: "2 Nov 1991")), show()) == show()) }

    @Test func aMonthIsNoAnswerToWhichDay() throws {
        let s = try merged(R(date: .init("1991-11-??", .stated, quote: "Nov 1991")), show(questions: [Question(.date, "When?")]))
        #expect(s.date.value == ShowDate(1991, 11) && s.date.certainty == .unsure && s.questions.count == 1)
    }

    /// The value stays, but a fact in question isn't known. `merged` merges twice, so the reply can't win the second time either.
    @Test func underAADisagreementAsksAndKeepsTheValue() throws {
        let old = show(band: Finding("The Paper Lanterns", .sure), date: Finding(ShowDate(1990, 1, 1), .likely), place: Finding(Place(venue: "Harbor Tent", city: "Easton"), .likely))
        for basis in [R.Basis.stated, .guess] {
            let s = try underA(R(band: .init("Marlow Kites", basis, quote: "Marlow Kites"), date: .init("1991-11-02", basis, quote: "2 Nov 1991"),
                                 place: .init(venue: "Fennimore Hall", city: "Dunmore", basis, quote: "Fennimore Hall")), old)
            #expect(s.band == Finding(old.band.value, .unsure) && s.date == Finding(old.date.value, .unsure) && s.place == Finding(old.place.value, .unsure))
            #expect(s.questions.map(\.choices) == [["The Paper Lanterns", "Marlow Kites"], ["1990-01-01", "1991-11-02"], ["Harbor Tent, Easton", "Fennimore Hall, Dunmore"]])
        }
    }

    /// Rule B, which only the measuring command uses.
    @Test func betterEvidenceReplacesALikelyFactOnlyWhenToldTo() throws {
        func go(_ r: R, _ s: SortedShow, _ all: [InputFile] = files(), _ how: Lookup.Disagreement = .replaceWeaker) throws -> SortedShow {
            let q = try #require(Lookup.anyRequest(for: s, in: all)), once = Lookup.merge(r, into: s, request: q, disagreement: how)
            #expect(Lookup.merge(r, into: once, request: q, disagreement: how) == once)
            return once
        }
        func band(_ c: Certainty, _ e: String) -> SortedShow { show(band: Finding("The Paper Lanterns", c, evidence: [e]), questions: [ask]) }
        func says(_ quote: String, _ b: R.Basis = .stated) -> R { R(band: .init("Marlow Kites", b, quote: quote)) }
        let noted = says("Marlow Kites\nFennimore")
        #expect(try go(noted, band(.likely, "tags")).band == Finding("Marlow Kites", .likely, evidence: ["online lookup"]))
        #expect(try go(noted, band(.likely, "tags")).questions.isEmpty)
        #expect(try go(says("mk91-11-02"), band(.likely, "file names")).band.value == "Marlow Kites")
        // The default, a sure fact, equal or better evidence, a guess, a quote from nowhere, evidence we don't know
        #expect(try go(noted, band(.likely, "tags"), files(), .ask).band.value == "The Paper Lanterns")
        for (r, s) in [(noted, band(.sure, "tags")), (noted, band(.likely, "text file")), (says("mk91-11-02"), band(.likely, "folder name")), (says("Track 2"), band(.likely, "tags")),
                       (says("Marlow Kites\nFennimore", .guess), band(.likely, "tags")), (says("Marlowe"), band(.likely, "tags")), (noted, band(.likely, "a new kind"))] {
            let m = try go(r, s)
            #expect(m.band.value == s.band.value && m.band.certainty == .unsure && m.questions.first?.choices == ["The Paper Lanterns", "Marlow Kites", "Old Guess"])
        }
        // A note about another night, or from the folder above, is not about this show.
        var dated = band(.likely, "tags"); dated.date = Finding(ShowDate(1990, 1, 1), .sure)
        #expect(try go(noted, dated).band.value == "The Paper Lanterns")
        let above = files().dropLast() + [note("Box 3/list.txt", "Marlow Kites - Fennimore")]
        #expect(try go(says("Marlow Kites - Fennimore"), band(.likely, "tags"), Array(above)).band.value == "The Paper Lanterns")

        func day(_ e: [String]) -> SortedShow { show(date: Finding(ShowDate(1991, 2, 11), .likely, evidence: e)) }
        let date = R(date: .init("1991-11-02", .stated, quote: "2 Nov 1991"))
        #expect(try go(date, day(["tags"])).date.value == ShowDate(1991, 11, 2))
        #expect(try go(date, day(["text file", "an American venue"])).date.value == ShowDate(1991, 11, 2), "read by custom only")
        #expect(try go(date, day(["text file"])).date.value == ShowDate(1991, 2, 11))
        let place = R(place: .init(venue: "Fennimore Hall", city: "Dunmore", .stated, quote: "Fennimore Hall, Dunmore"))
        #expect(try go(place, show(place: Finding(Place(venue: "Harbor Tent", city: "Easton"), .likely, evidence: ["folder name"]))).place.value == Place(venue: "Fennimore Hall", city: "Dunmore"))

        // One title that can't be replaced keeps the whole list out.
        func titles(_ e: String) -> SortedShow { show(titles: [Finding("Drums", .likely, evidence: ["tags"]), Finding("Copper Wire", .likely, evidence: [e]), .unknown]) }
        let list = R(songs: zip(1..., ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"]).map { .init(file: $0, $1, .stated, quote: $1) })
        #expect(try go(list, titles("file names")).tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"])
        #expect(try go(list, titles("text file")).tracks.map(\.title.value) == ["Drums", "Copper Wire", nil])
    }

    // MARK: Rule C, the app's

    private func lead(_ r: R, _ s: SortedShow, _ more: [InputFile] = []) throws -> SortedShow {
        let q = try #require(Lookup.anyRequest(for: s, in: files() + more)), once = Lookup.merge(r, into: s, request: q, disagreement: .readerLeads)
        #expect(Lookup.merge(r, into: once, request: q, disagreement: .readerLeads) == once, "merging twice")
        #expect(Lookup.merge(r, into: s, request: q) == once, "The app's rule")
        return once
    }

    @Test func underCACheckedStatementWins() throws {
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

    @Test func underCAnAgreementMakesSureAndTheReadersSpellingWins() throws {
        let s = try lead(R(band: .init("Marlow Kites", .stated, quote: "Marlow Kites"), place: .init(venue: "Fennimore Hall", .stated, quote: "Fennimore Hall")),
                         show(band: Finding("The Marlow Kites", .likely, evidence: ["tags"]), place: Finding(Place(venue: "Fennimore", city: "Dunmore"), .likely, evidence: ["tags"])))
        #expect(s.band == Finding("Marlow Kites", .sure, evidence: ["tags", "online lookup"]) && s.place.value == Place(venue: "Fennimore Hall", city: "Dunmore") && s.place.certainty == .sure)
        // An empty town in the reply takes nothing away.
        #expect(try lead(R(place: .init(venue: "Fennimore Hall", .stated, quote: "Fennimore Hall")), show(place: Finding(Place(venue: "Fennimore Hall", city: "Easton"), .likely))).place.value?.city == "Easton")
    }

    // Every place where a reply can replace what we had as sure or likely: band, date, venue, town, state and country, titles.

    /// Old, then a reply that only leaves words of it out. All of it is in the text, so the reply is a checked statement.
    @Test(arguments: [("Jam > Wharf Rat", "Wharf Rat"), ("Jam > Wharf Rat", "Jam"), ("Wharf Rat Reprise", "Wharf Rat"), ("Dark Star Part 2", "Dark Star"), ("Drums > Space", "Drums"), ("Tin Roof Waltz (acoustic)", "Tin Roof Waltz"),
                      ("Intro by the mayor > Slow Ferry", "Slow Ferry"), ("Not Fade Away > Bo Diddley > Not Fade Away", "Not Fade Away"), ("Symphony No. 5", "Symphony"), ("Bertha with Ned Farrow", "Bertha")], [Certainty.likely, .sure])
    func aTitleNeverLosesAWord(_ c: (String, String), _ had: Certainty) throws {
        for quote in [c.0, c.1] {
            let s = try lead(R(songs: [.init(file: 1, c.1, .stated, quote: quote), .init(file: 2, "Slow Boat", .stated, quote: "Slow Boat"), .init(file: 3, "Karl", .stated, quote: "Karl")]),
                             show(titles: [Finding(c.0, had, evidence: ["tags"]), .unknown, .unknown]), [note("\(folder)/b.txt", "\(c.0)\nSlow Boat\nKarl")])
            #expect(s.tracks[0].title.value == c.0 && s.tracks[0].title.certainty >= had && s.tracks[1].title.value == "Slow Boat")
        }
    }
    /// What only looks like less: a better spelling, a remark or a number gone, another song, or the rest on the next file.
    @Test(arguments: [("Copper Wire (cut)", "Copper Wire"), ("07 Copper Wire", "Copper Wire"), ("Coper Wire", "Copper Wire"), ("Copper Wire Marlow Kites", "Copper Wire"), ("Copper", "Copper Wire"), ("Harbor Light", "Copper Wire"), ("Copper Wire Karl", "Copper Wire")])
    func aBetterTitleStillWins(_ old: String, _ new: String) throws {
        let s = try lead(R(songs: [.init(file: 1, new, .stated, quote: new), .init(file: 2, "Slow Boat", .stated, quote: "Slow Boat"), .init(file: 3, "Karl", .stated, quote: "Karl")]),
                         show(band: Finding("Marlow Kites", .sure), titles: [Finding(old, .likely, evidence: ["tags"]), .unknown, .unknown]), [note("\(folder)/b.txt", "Slow Boat\nKarl")])
        #expect(s.tracks[0].title.value == new)
    }

    @Test(arguments: [("Ned Farrow and the Marlow Kites", "Marlow Kites"), ("Ned Farrow & Friends", "Ned Farrow"), ("Marlow Kites Acoustic Trio", "Marlow Kites"), ("Karl Dune Ned Farrow Duo", "Ned Farrow")])
    func aBandNeverLosesAWord(_ old: String, _ new: String) throws {
        let s = try lead(R(band: .init(new, .stated, quote: new)), show(band: Finding(old, .likely, evidence: ["tags"])), [note("\(folder)/b.txt", new)])
        #expect(s.band.value == old && s.band.certainty > .unsure)
    }

    @Test(arguments: [(Place(venue: "Fennimore Hall Backstage", city: "Dunmore", region: "PA"), Place(venue: "Fennimore Hall", city: "Dunmore")),
                      (Place(venue: "Fennimore Hall", city: "Dunmore", region: "PA", country: "United States"), Place(venue: "Fennimore Hall", city: "Dunmore")),
                      (Place(venue: "Fennimore Hall", city: "Dunmore"), Place(venue: "Fennimore Hall")), (Place(venue: "Fennimore Opera Hall", city: "Dunmore"), Place(venue: "Fennimore Hall")),
                      (Place(venue: "Fennimore Hall", city: "Dunmore"), Place(city: "Dunmore"))], [Certainty.likely, .sure])
    func aPlaceNeverLosesAPart(_ c: (Place, Place), _ had: Certainty) throws {
        let s = try lead(R(place: .init(venue: c.1.venue, city: c.1.city, .stated, quote: "Fennimore Hall, Dunmore")), show(place: Finding(c.0, had, evidence: ["tags"])))
        let p = try #require(s.place.value)
        #expect(p == c.0, "\(p)")
    }

    /// Hall or theatre: the kind of room is no part of its name, and a set's label none of a song's.
    @Test(arguments: [("Fennimore Hall", "Fennimore"), ("The Fennimore Theatre", "Fennimore"), ("Fennimore Ballroom", "The Fennimore")]) func aRoomMayLoseItsKind(_ old: String, _ new: String) throws {
        #expect(!Lookup.saysLess(new, than: old, isRoom: true) && Lookup.saysLess("Copper", than: "Copper Hall"), "in a title the word counts")
        let s = try lead(R(place: .init(venue: new, city: "Dunmore", .stated, quote: new)), show(place: Finding(Place(venue: old, city: "Dunmore"), .likely, evidence: ["tags"])), [note("\(folder)/b.txt", "\(new), Dunmore")])
        #expect(s.place.value?.venue == new && s.place.certainty > .unsure)
    }
    @Test(arguments: ["Set 2: ", "Encore: ", "E: ", "2nd Set - ", "Enc - "]) func aLabelIsNoPartOfATitle(_ label: String) throws {
        for (old, new, want) in [("Copper Wire", "Copper Wire", "Copper Wire"), ("Jam > Copper Wire", "Copper Wire", "Jam > Copper Wire")] {
            let s = try lead(R(songs: [.init(file: 1, new, .stated, quote: new), .init(file: 2, "Slow Boat", .stated, quote: "Slow Boat"), .init(file: 3, "Karl", .stated, quote: "Karl")]),
                             show(titles: [Finding(label + old, .likely, evidence: ["tags"]), .unknown, .unknown]), [note("\(folder)/b.txt", "\(new)\nSlow Boat\nKarl")])
            #expect(s.tracks[0].title.value == want && s.tracks[0].title.certainty > .unsure)
        }
    }
    @Test(arguments: ["Encore Baby", "Set Me Free", "Set the Controls: Live", "Karl: Part 2", "E Street - Karl", "Encore:"]) func otherTitlesKeepTheirWords(_ t: String) { #expect(Lookup.withoutLabel(t) == t) }

    /// "Fillmore" is the room, and a town of that name is on the map.
    @Test func aRoomNamedLikeATown() throws {
        func go(_ venue: String, _ ours: Place, _ line: String) throws -> Finding<Place> {
            let place = Finding(ours, .likely, evidence: ["folder name"])
            return try lead(R(place: .init(venue: venue, city: "Denver", region: "CO", .stated, quote: venue)), show(place: place), [note("\(folder)/b.txt", line)]).place
        }
        for venue in ["Fillmore", "The Fillmore", "Fillmore Auditorium"] {
            let p = try go(venue, Place(city: "Fillmore"), "\(venue)\nDenver, CO")
            #expect(p.value?.venue == venue && p.value?.city == "Denver" && p.certainty > .unsure, "\(p)")
        }
        // Another town than the room's own word still counts against it.
        let other = try go("Fillmore", Place(city: "Chicago"), "Fillmore\nChicago")
        #expect(other.value?.city == "Chicago" || other.certainty == .unsure, "\(other)")
        #expect(Lookup.isNamedAfter("The Fillmore", "Fillmore") && !Lookup.isNamedAfter("Fillmore East", "Fillmore") && !Lookup.isNamedAfter("The Hall", "Fillmore"))
        func sent(_ dir: String) -> SentText { SentText(LookupRequest(folders: [dir], nearby: [], sharedTags: nil, files: [], notes: [], asking: [])) }
        #expect(!sent("Wilco 1994-07-20 Boulder").isElsewhere(Place(venue: "Boulder Theater", city: "Denver")) && sent("Wilco 1994-07-20 Chicago").isElsewhere(Place(venue: "Boulder Theater", city: "Denver")))
        #expect(sent("Wilco 1994-07-20 Boulder Theater, Boulder, CO").isElsewhere(Place(venue: "Boulder Theater", city: "Denver")))
    }

    /// A guess that only looks like our open candidate settles neither.
    @Test func aGuessNearOursStaysAQuestion() throws {
        func go(_ name: String) throws -> SortedShow { try lead(R(band: .init(name, .guess, quote: nil)), show(band: Finding("Marlow Kites Trio", .unsure, evidence: ["folder name"]), questions: [Question(.band, "Is this band “Marlow Kites Trio”?", choices: ["Marlow Kites Trio"])])) }
        let s = try go("Marlow Kites"), q = s.questions.first { $0.topic == .band }
        #expect(s.band.certainty == .unsure && Set(q?.choices ?? []) == ["Marlow Kites Trio", "Marlow Kites"], "\(s.band) \(s.questions)")
        #expect(try go("The Marlow Kites Trio").band.certainty == .likely)
    }

    @Test(arguments: [("1991-11-??", "Nov 1991"), ("1991-??-??", "1991"), ("1990-??-??", "1990"), ("1991-10-??", "Oct 1991")], [Certainty.likely, .sure])
    func aDateNeverLosesItsDay(_ c: (String, String), _ had: Certainty) throws {
        let old = ShowDate(1991, 11, 2)
        let s = try lead(R(date: .init(c.0, .stated, quote: c.1)), show(date: Finding(old, had, evidence: ["tags"])), [note("\(folder)/b.txt", c.1)])
        #expect(s.date.value == old, "ours stays, whether it is asked about or not")
    }

    /// Withdrawing is another matter: a likely fact the reader finds nothing for is asked about, with ours as the answer.
    @Test func whatIsWithdrawnIsAskedAbout() throws {
        let s = try lead(R(), show(band: Finding("Marlow Kites", .likely, evidence: ["tags"]), place: Finding(Place(venue: "Fennimore Hall", city: "Dunmore"), .likely, evidence: ["tags"])))
        #expect(s.band.value == "Marlow Kites" && s.place.value?.venue == "Fennimore Hall" && Set(s.questions.map(\.topic)).isSuperset(of: [.band, .venue]))
    }

    /// The page about this show names the song; the reader names another and quotes only a file's name.
    @Test func underCASongInOurOwnNoteAgainstALesserPlaceAsks() throws {
        func go(_ old: Finding<String>, quote: String) throws -> SortedShow {
            try lead(R(songs: (1...3).map { .init(file: $0, $0 == 1 ? "Glass Harbor" : "Song \($0)", .stated, quote: $0 == 1 ? quote : "t0\($0).flac") }), show(titles: [old, .unknown, .unknown]))
        }
        let noted = Finding("Copper Wire", .sure, evidence: ["text file"])
        #expect(try go(noted, quote: "t01.flac").questions.first?.choices == ["Copper Wire", "Glass Harbor"])
        #expect(try go(noted, quote: "2. Slow Ferry").tracks[0].title.value == "Glass Harbor", "the same page")
        #expect(try go(Finding("Copper Wire", .sure, evidence: ["tags"]), quote: "t01.flac").tracks[0].title.value == "Glass Harbor")
        #expect(try go(Finding("Harbor Light", .sure, evidence: ["text file"]), quote: "t01.flac").tracks[0].title.value == "Glass Harbor", "not in the page")
    }

    @Test func underCAQuotedBandLeadsOverOurNote() throws {
        func go(_ name: String, quote: String) throws -> SortedShow { try lead(R(band: .init(name, .stated, quote: quote)), show(band: Finding("Marlow Kites", .sure, evidence: ["text file"]))) }
        #expect(try go("Paper Lanterns", quote: "mk91-11-02").band == Finding("Paper Lanterns", .likely, evidence: ["online lookup"]))
        #expect(try go("Paper Lanterns", quote: "nowhere").questions.first?.choices == ["Marlow Kites", "Paper Lanterns"])
    }

    @Test func underCAGuessNeedsTheSortersAgreement() throws {
        func band(_ c: Certainty, _ name: String?) throws -> SortedShow { try lead(R(band: .init("Marlow Kites", .guess, quote: "")), show(band: Finding(name, c, evidence: ["tags"]), questions: [ask])) }
        // One guess beside another is still a guess.
        #expect(try band(.unsure, "Marlow Kites").band.certainty == .unsure && band(.unsure, "Marlow Kites").questions.first?.choices.first == "Marlow Kites")
        for c in [Certainty.likely, .sure] { #expect(try band(c, "Marlow Kites").band == Finding("Marlow Kites", c, evidence: ["tags"])) }
        let same = try lead(R(date: .init("1991-11-02", .guess, quote: ""), songs: (1...3).map { .init(file: $0, "Song \($0)", .guess, quote: "") }),
                            show(date: Finding(ShowDate(1991, 11, 2), .unsure), titles: (1...3).map { Finding("Song \($0)", .unsure) }))
        #expect(same.date.certainty == .unsure && same.tracks.allSatisfy { $0.title.certainty == .unsure } && same.questions.map(\.topic) == [.date, .songs])
        #expect(try band(.unsure, nil).band.value == nil && band(.unsure, nil).questions.first?.choices.first == "Marlow Kites")
        for c in [Certainty.likely, .sure] { let s = try band(c, "Paper Lanterns"); #expect(s.band == Finding("Paper Lanterns", .unsure, evidence: ["tags"]) && s.questions.count == 1) }
        let nowhere = try lead(R(date: .init("1991-11-03", .stated, quote: "2 Nov 1991")), show(date: Finding(ShowDate(1991, 11, 2), .sure)))
        #expect(nowhere.date.value == ShowDate(1991, 11, 2) && nowhere.questions.map(\.topic) == [.date])
    }

    @Test func underCWhatTheReaderCantFindStandsOnlyWhenSure() throws {
        func go(_ c: Certainty, _ titles: [String?] = ["A Song", "B Song", "C Song"]) throws -> SortedShow {
            try lead(R(), show(band: Finding("X Band", c, evidence: ["folder name"]), titles: titles.map { Finding($0, c, evidence: ["text file"]) }))
        }
        #expect(try go(.sure).questions.isEmpty && go(.sure).band.certainty == .sure)
        #expect(try go(.likely).questions.map(\.topic) == [.band, .songs] && go(.likely).tracks[0].title == Finding("A Song", .unsure, evidence: ["text file"]))
        // The reader never gives half a list, so no list says nothing about half a list.
        #expect(try go(.likely, ["A Song", nil, "C Song"]).tracks[0].title.certainty == .likely)
    }

    @Test func underCSongsFollowTheReader() throws {
        let s = try lead(songs(quote: "Copper Wire"), show(titles: [Finding("Coppr Wire", .likely, evidence: ["tags"]), Finding("Drums", .likely, evidence: ["tags"]), .unknown], questions: [Question(.songs, "?")]))
        #expect(s.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"] && s.tracks.map(\.title.certainty) == [.sure, .likely, .likely] && s.questions.isEmpty)
        // The text's own short name stays, unless its tag had cut it.
        func one(_ old: String, _ new: String) throws -> String? {
            try lead(R(songs: [.init(file: 1, new, .stated, quote: old), .init(file: 2, "Slow Ferry", .stated, quote: "Slow Ferry"), .init(file: 3, "Tin Roof Waltz", .stated, quote: "Tin Roof Waltz")]),
                     show(titles: [Finding(old, .likely, evidence: ["text file"]), .unknown, .unknown]), [note("\(folder)/x.txt", old)]).tracks[0].title.value
        }
        #expect(try one("Wire", "Copper Wire") == "Wire" && one("The Long Walk Home From Dunmor", "The Long Walk Home From Dunmore Pier") == "The Long Walk Home From Dunmore Pier")
    }

    @Test func underCADateCanBeReadInPieces() throws {
        func go(_ date: String, _ quote: String, _ text: String) throws -> ShowDate? { try lead(R(date: .init(date, .stated, quote: quote)), show(), [note("\(folder)/x.txt", text)]).date.value }
        #expect(try go("2004-07-16", "Friday, July 16", "Summer 2004\nFriday, July 16: Marlow Kites") == ShowDate(2004, 7, 16))
        #expect(try go("1996-06-22", "june 96. the 22nd", "june 96. the 22nd") == ShowDate(1996, 6, 22))
        #expect(try go("2003-07-16", "Friday, July 16", "Summer 2004\nFriday, July 16: Marlow Kites") == nil, "a year nobody wrote")
        #expect(try go("2004-07-17", "Friday, July 16", "Summer 2004\nFriday, July 16: Marlow Kites") == nil)
        #expect(try go("1996-06-02", "june 96. the 22nd", "june 96. the 22nd") == nil)
        let town = try lead(R(place: .init(city: "Dunmore", .stated, quote: "Dunmore")), show(place: Finding(Place(venue: "Copper Wire, Slow Ferry"), .unsure), questions: [Question(.venue, "?")]))
        #expect(town.place == Finding(Place(city: "Dunmore"), .unsure, evidence: ["online lookup"]) && town.questions.map(\.choices) == [["Copper Wire, Slow Ferry"]])
    }

    @Test func underCTheRestOfTheTextGivesWhatTheQuoteLacks() throws {
        func go(_ date: String, _ quote: String, _ text: String) throws -> ShowDate? { try lead(R(date: .init(date, .stated, quote: quote)), show(), [note("\(folder)/x.txt", text)]).date.value }
        // September 11, 1989 was a Monday.
        #expect(try go("1989-09-11", "11/9/89", "Marlow Kites\n11/9/89\nMonday night") == ShowDate(1989, 9, 11))
        #expect(try go("1989-11-09", "11/9/89", "Marlow Kites\n11/9/89\nMonday night") == nil)
        #expect(try go("1989-09-11", "11/9/89", "Marlow Kites 11/9/89") == ShowDate(1989, 9, 11), "info.txt has 15/11/91, so the day comes first")
        #expect(try go("1989-09-11", "11/9/89", "11/9/89 Marlow Kites\n8/25/89 Harbor Choir") == nil)
        #expect(try go("1994-06-11", "Saturday", "Pine Fest\nJune 10-12, 1994\nSaturday") == ShowDate(1994, 6, 11))
        #expect(try go("1994-06-12", "Saturday", "Pine Fest\nJune 10-12, 1994\nSaturday") == nil)
    }

    @Test func underCANoteThatMayBeAnotherShowsNeedsTheReader() throws {
        func go(_ reply: LookupReply, _ evidence: [String]) throws -> SortedShow { try lead(reply, show(band: Finding("Marlow Kites", .sure, evidence: evidence))) }
        #expect(try go(R(contains: .severalShows), ["text file"]).band.certainty == .unsure)
        #expect(try go(R(contains: .severalShows), ["text file", "folder name"]).band.certainty == .sure)
        #expect(try go(R(), ["text file"]).band.certainty == .sure, "the only note, in the show's own folder")
    }

    @Test func underCTheOrderAndTheGroupingStayTheSorters() throws {
        #expect(try lead(R(order: [2, 1, 3]), show()).order == .sure && lead(R(order: [2, 1, 3]), show()).questions.isEmpty)
        #expect(try lead(R(order: [1, 2, 3]), show(order: .unsure, questions: [Question(.order, "?")])).order == .likely)
        #expect(try lead(R(order: [2, 1, 3]), show(order: .unsure)).order == .unsure)
        #expect(try lead(R(contains: .severalShows), show()).questions.map(\.topic) == [.grouping] && lead(R(contains: .notAShow), show()) == show())
    }

    @Test func underAAnAgreementNeverRaisesOrLowersAFact() throws {
        let old = show(band: Finding("Marlow Kites", .likely, evidence: ["tags"]), questions: [ask])
        #expect(try underA(R(band: .init("The Marlow Kites", .stated, quote: "Marlow Kites")), old) == show(band: old.band))
        #expect(try underA(R(band: .init("Marlow Kites", .guess, quote: "")), old).questions.count == 1)
    }

    @Test func aTownAloneDoesNotAnswerTheVenue() throws {
        let s = try merged(R(place: .init(city: "Dunmore", .stated, quote: "Dunmore")), show(questions: [Question(.venue, "Where?")]))
        #expect(s.place.value?.city == "Dunmore" && s.place.certainty == .unsure && s.questions.count == 1)
    }

    // MARK: Songs

    private func songs(_ files: [Int] = [1, 2, 3], _ titles: [String?] = ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"], quote: String? = nil) -> R {
        R(songs: zip(files, titles).map { .init(file: $0, $1, .stated, quote: quote ?? $1) })
    }

    @Test func songsAreUsedWhenEveryFileIsNamedOnce() throws {
        let s = try merged(songs([3, 1, 2], ["Tin Roof Waltz", "Copper Wire", "Slow Ferry"]), show(questions: [Question(.songs, "?")]))
        #expect(s.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"] && s.questions.isEmpty)
        #expect(s.tracks.allSatisfy { $0.title.certainty == .likely && $0.title.evidence == ["online lookup"] })
    }

    @Test func otherwiseNoneAre() throws {
        for r in [songs([1, 2]), songs([1, 2, 2]), songs([0, 1, 2]), songs([1, 2, 4]), songs([1, 2, .max]), songs([1, 2, 3], [nil, nil, nil]),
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
        #expect(try lead(songs([1, 2, 3], ["Copper Wire", nil, nil]), show(titles: [.unknown, Finding("Slow Ferry", .sure), Finding("Waltz", .likely)])).tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", nil])
    }

    @Test func aTitleTheReaderLeavesEmptyIsWithdrawnWhenOnlyLikely() throws {
        func go(_ c: Certainty) throws -> SortedShow {
            try lead(songs([1, 2, 3], ["Copper Wire", nil, "Tin Roof Waltz"]), show(titles: [.unknown, Finding("Slow Ferry", c, evidence: ["text file"]), .unknown]))
        }
        #expect(try go(.sure).tracks[1].title.value == "Slow Ferry")
        let s = try go(.likely)
        #expect(s.tracks.map(\.title.value) == ["Copper Wire", nil, "Tin Roof Waltz"] && s.questions.map(\.topic) == [.songs])
    }

    @Test func theSameRoomInAnotherTownFollowsTheReader() throws {
        func go(_ city: String, _ basis: R.Basis = .known, more: [InputFile] = []) throws -> SortedShow {
            try lead(place("Wexton", basis), show(place: Finding(Place(venue: "Fennimore Hall", city: city), .likely, evidence: ["text file"])), more)
        }
        let s = try go("Easton")
        #expect(s.place.value == Place(venue: "Fennimore Hall", city: "Wexton") && s.place.certainty == .likely && s.questions.isEmpty)
        // "Dunmore" is what the page says, and the reply's town is only known.
        #expect(try go("Dunmore").place.certainty == .unsure)
        // Both are written down.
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

    @Test func aTownNobodyKnowsYieldsToOneOnTheMap() throws {
        func go(_ ours: String, _ state: String? = nil, _ theirs: String = "Chicago") throws -> SortedShow {
            try lead(place(theirs, .known, region: "IL"), show(place: Finding(Place(venue: "Fennimore Hall", city: ours, region: state), .likely, evidence: ["folder name"])))
        }
        for ours in ["October", "Grand Street", "Side B"] {
            let s = try go(ours)
            #expect(s.place.value == Place(venue: "Fennimore Hall", city: "Chicago", region: "IL") && s.place.certainty == .likely && s.questions.isEmpty, "\(ours)")
        }
        // Written with its state it is a town, and the page names it.
        #expect(try go("Dunmore", "PA").place.certainty == .unsure)
        // Theirs is on no map either.
        #expect(try go("Side B", nil, "Wexfordshire Falls").place.value?.city != "Side B")
    }

    @Test(arguments: ["Unidentified", "Unknown", "Unknown (new song?)", "unidentified song #2", "Unknown Instrumental", "[unknown]", "Unnamed jam"])
    func aWordForNoTitleIsNone(said: String) throws {
        let mine = [Finding(said, Certainty.sure, evidence: ["text file"]), .unknown, .unknown]
        for reply in [said, nil] {
            let s = try lead(songs([1, 2, 3], [reply, "Slow Ferry", "Tin Roof Waltz"]), show(titles: mine))
            #expect(s.tracks.map(\.title.value) == [nil, "Slow Ferry", "Tin Roof Waltz"] && s.questions.map(\.topic) == [.songs], "\(reply ?? "nil")")
        }
    }

    @Test func aTitleWithAQuestionMarkIsAskedAbout() throws {
        let s = try lead(R(songs: [.init(file: 1, "Copper Wire?", .stated, quote: "1. Copper Wire"), .init(file: 2, "Who Do You Trust?", .stated, quote: "2. Slow Ferry"), .init(file: 3, "Tin Roof Waltz", .stated, quote: "3. Tin Roof Waltz")]), show())
        #expect(s.tracks.map(\.title.certainty) == [.unsure, .likely, .likely] && s.tracks[0].title.value == "Copper Wire?" && s.questions.map(\.topic) == [.songs])
        #expect(Songs.isUnnamed("Unknown Legend") == false && Songs.isUnnamed("Unknown Soldier") == false)
    }

    @Test func aTitleOfOneLetterBothReadStays() throws {
        let s = try lead(songs([1, 2, 3], ["X", "Slow Ferry", "Tin Roof Waltz"]), show(titles: [Finding("X", .likely, evidence: ["text file"]), .unknown, .unknown]))
        #expect(s.tracks[0].title.value == "X" && s.questions.isEmpty)
        #expect(try lead(songs([1, 2, 3], ["X", "Slow Ferry", "Tin Roof Waltz"]), show()).tracks[0].title.value == nil)
    }

    /// One file, and its list went on into the last line of the page.
    @Test func aClosingRemarkIsNoSong() throws {
        func go(_ last: String, _ reply: String = "Copper Wire > Slow Ferry > Tin Roof Waltz") throws -> [String?] {
            var s = show(titles: [])
            s.tracks = ["Copper Wire", "Slow Ferry", "Tin Roof Waltz", last].enumerated().map { SortedTrack(number: $0 + 1, title: Finding($1, .likely, evidence: ["text file"]), file: "\(folder)/t01.flac") }
            return try lead(R(songs: [.init(file: 1, reply, .stated, quote: "1. Copper Wire")]), s).tracks.map(\.title.value)
        }
        #expect(try go("Thanks to the crew for letting us tape") == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz"])
        #expect(try go("Glass Harbor").count == 4, "a song the reader missed")
        #expect(try go("Thanks to the crew for letting us tape", "Copper Wire > Glass Harbor > Tin Roof Waltz").count == 4)
    }

    @Test func aDoubtedYearIsNotADoubtedVenue() throws {
        func go(_ line: String) throws -> Certainty {
            try lead(R(place: .init(venue: "Harbor Tent", city: "Easton", .stated, quote: "Harbor Tent")), show(), [note("\(folder)/x.txt", line)]).place.certainty
        }
        for l in ["Harbor Tent, Easton, 1975?", "Harbor Tent, Easton 1975 (?)", "Harbor Tent, Easton, 1975 (summer?)", "Harbor Tent, Easton 1975??"] { #expect(try go(l) == .likely, "\(l)") }
        for l in ["Harbor Tent??, Easton, 1975", "Harbor Tent?, Easton 1975", "1975, Harbor Tent?", "Harbor Tent, Easton, 1975 (or Casino Hall?)", "maybe Harbor Tent, Easton 1975?"] { #expect(try go(l) == .unsure, "\(l)") }
    }

    // MARK: Guesses

    private let guess = R(band: .init("Marlow Kites", .guess, quote: ""), date: .init("1991-11-02", .guess, quote: ""), place: .init(venue: "Fennimore Hall", city: "Dunmore", .guess, quote: ""))

    @Test func aGuessNamesTheBandAndSuggestsTheRest() throws {
        let s = try lead(guess, show(questions: [Question(.band, "Who?"), Question(.date, "When?", choices: ["1991-11-15"]), where_]))
        #expect(s.band == Finding("Marlow Kites", .likely, evidence: [Lookup.guessLabel]))
        #expect(s.date.value == nil && s.place.value == nil && s.questions.map(\.topic) == [.date, .venue])
        #expect(s.questions.first?.choices == ["1991-11-02", "1991-11-15"] && s.questions.last?.choices.first == "Fennimore Hall, Dunmore")
        // Nothing was asked yet.
        #expect(try lead(guess, show()).questions.map(\.choices) == [["1991-11-02"], ["Fennimore Hall, Dunmore"]])
        // Only part of it is open.
        let part = try lead(guess, show(date: Finding(ShowDate(1991, 11), .unsure), place: Finding(Place(venue: "Fennimore Hall"), .unsure)))
        #expect(part.date.certainty == .unsure && part.place.certainty == .unsure && part.questions.map(\.choices) == [["1991-11-02"], ["Fennimore Hall, Dunmore"]])
    }

    /// Both answers can be tapped.
    @Test func aGuessAgainstALikelyFactAsks() throws {
        let s = try lead(guess, show(band: Finding("Paper Lanterns", .likely, evidence: ["tags"]), date: Finding(ShowDate(1991, 11, 3), .likely, evidence: ["tags"]),
                                     place: Finding(Place(venue: "Harbor Tent", city: "Easton"), .likely, evidence: ["tags"])))
        #expect([s.band.certainty, s.date.certainty, s.place.certainty] == [.unsure, .unsure, .unsure])
        #expect(s.questions.map(\.choices) == [["Paper Lanterns", "Marlow Kites"], ["1991-11-03", "1991-11-02"], ["Harbor Tent, Easton", "Fennimore Hall, Dunmore"]])
    }

    @Test func aBandWithAnotherCandidateIsNotGuessed() throws {
        #expect(try lead(guess, show(questions: [Question(.band, "Which?", choices: ["Paper Lanterns", "Harbor Choir"])])).questions.first?.choices == ["Marlow Kites", "Paper Lanterns", "Harbor Choir"])
        #expect(try lead(guess, show(questions: [Question(.band, "Which?", choices: ["Paper Lanterns", "Marlow Kites"])])).band.certainty == .likely)
        #expect(try lead(guess, show(band: Finding("Harbor Choir", .unsure, evidence: ["tags"]), questions: [ask])).band.certainty == .unsure)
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

    @Test func aKnownTownYieldsToTheFilesAndTheSorter() throws {
        let s = try lead(place("Wexton", .known), show(place: Finding(Place(venue: "Fennimore Hall", city: "Dunmore"), .sure, evidence: ["text file"])))
        #expect(s.place.value?.city == "Dunmore" && s.place.certainty == .unsure && s.questions.first?.choices == ["Fennimore Hall, Dunmore", "Fennimore Hall, Wexton"])
        // The folder names a town of its own.
        let f = "Box 3/Marlow Kites, Boston, MA 1991-11-02"
        let mine = (1...3).map { song("\(f)/t0\($0).flac") } + [note("\(f)/info.txt", "Marlow Kites\nFennimore Hall")]
        var there = show(place: hall, questions: [where_]); there.folders = [f]; there.textFile = "\(f)/info.txt"
        for i in there.tracks.indices { there.tracks[i].file = "\(f)/t0\(i + 1).flac" }
        let q = try #require(Lookup.anyRequest(for: there, in: mine)), after = Lookup.merge(place("Chicago", .known), into: there, request: q)
        #expect(after.place.value?.city != "Chicago" && after.place.certainty == .unsure && after.questions.count == 1)
    }

    @Test func aRoomWithoutItsTownKeepsItsQuestion() throws {
        let s = try lead(place(nil, .stated), show(place: hall, questions: [where_]))
        #expect(s.place.value?.venue == "Fennimore Hall" && s.place.certainty == .unsure && s.questions.map(\.topic) == [.venue])
        // The sorter's own town, which it only supposed
        let supposed = Finding(Place(venue: "Fennimore Hall", city: "Easton"), .unsure, evidence: ["folder name"])
        let t = try lead(place(nil, .stated), show(place: supposed, questions: [where_]))
        #expect(t.place.value?.city == "Easton" && t.place.certainty == .unsure && t.questions.count == 1)
        // The text does name it.
        #expect(try lead(place(nil, .stated), show(place: Finding(Place(venue: "Fennimore Hall", city: "Dunmore"), .unsure), questions: [where_])).questions.isEmpty)
        #expect(try lead(place(nil, .stated), show(place: Finding(hall.value, .likely))).questions.isEmpty, "the sorter had no question")
    }

    @Test func aRoomTheNotesDoubtStaysAQuestion() throws {
        func go(_ line: String) throws -> SortedShow { try lead(place("Easton", .stated, quote: "Harbor Tent", venue: "Harbor Tent"), show(questions: [where_]), [note("\(folder)/x.txt", line)]) }
        #expect(try go("Harbor Tent, Easton").questions.isEmpty)
        for line in ["Harbor Tent, Easton??", "I think it was Harbor Tent in Easton", "Harbor Tent, Easton\nnot sure about the venue"] { #expect(try go(line).questions.count == 1 && go(line).place.certainty == .unsure) }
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

    @Test func underAAListThatDisagreesIsNotUsedAtAll() throws {
        let old = show(titles: [.unknown, Finding("Copper Wire", .likely), .unknown])
        let s = try underA(songs(), old)
        #expect(s.tracks.map(\.title.value) == [nil, "Copper Wire", nil] && s.tracks[1].title.certainty == .unsure && s.questions.map(\.topic) == [.songs] && s.questions[0].choices == ["Copper Wire", "Slow Ferry"])
    }

    @Test func severalSongsInOneFile() throws {
        #expect(try merged(songs([1, 2, 3], ["Copper Wire>Slow Ferry", "Copper Wire > Slow Ferry", "Tin Roof Waltz"], quote: "Copper Wire"), show()).tracks[1].title.value == "Copper Wire > Slow Ferry")
        // The sorter may have split the file already.
        var s = show()
        s.tracks = [1, 1, 2, 3].enumerated().map { SortedTrack(number: $0 + 1, title: .unknown, file: "\(folder)/t0\($1).flac") }
        let r = try merged(songs([1, 2, 3], ["Copper Wire > Slow Ferry", "Tin Roof Waltz", "Drums"], quote: "Copper Wire"), s)
        #expect(r.tracks.map(\.title.value) == ["Copper Wire", "Slow Ferry", "Tin Roof Waltz", "Drums"])
        #expect(try merged(songs([1, 2, 3], ["Copper Wire", "Tin Roof Waltz", "Drums"], quote: "Copper Wire"), s) == s, "the count doesn't fit")
    }

    /// "Tin R0of Waltz" was read one letter off by the sorter; the reader quotes the same line.
    @Test func underAAMisreadLetterIsCorrectedFromTheSameLine() throws {
        func go(_ old: String, _ new: String, quote: String, _ c: Certainty = .likely, basis: R.Basis = .stated, band: String? = nil) throws -> Finding<String> {
            let s = show(band: Finding(band, .sure), titles: [Finding(old, c, evidence: ["text file"]), .unknown, .unknown])
            let q = try #require(Lookup.request(for: s, in: files() + [note("\(folder)/scan.txt", quote)]))
            let reply = R(songs: [.init(file: 1, new, basis, quote: quote), .init(file: 2, "Slow Ferry", .stated, quote: "Slow Ferry"), .init(file: 3, "Tin Roof Waltz", .stated, quote: "Tin Roof Waltz")])
            let once = Lookup.merge(reply, into: s, request: q, disagreement: .ask)
            #expect(Lookup.merge(reply, into: once, request: q, disagreement: .ask) == once)
            return once.tracks[0].title
        }
        #expect(try go("Marrnalade Sky", "Marmalade Sky", quote: "Marrnalade Sky") == Finding("Marmalade Sky", .likely, evidence: ["text file", "online lookup"]))
        #expect(try go("Lantem", "Lantern", quote: "Lantem").value == "Lantem", "two letters are much in a short name")
        #expect(try go("The Long Walk Home From Dunmor", "The Long Walk Home From Dunmore Pier", quote: "The Long Walk Home From Dunmor").value == "The Long Walk Home From Dunmore Pier")
        #expect(try go("Long Walk", "Long Walk Home", quote: "Long Walk").value == "Long Walk")
        #expect(try go("Marrnalade Sky", "Marmalade Sky", quote: "Marrnalade Sky", .sure).value == "Marrnalade Sky")
        #expect(try go("Marrnalade Sky", "Marmalade Sky", quote: "Marrnalade Sky", basis: .guess).value == "Marrnalade Sky")
        #expect(try go("Marrnalade Sky", "Marmalade Sky", quote: "somewhere else entirely").value == "Marrnalade Sky")
        #expect(try go("Porcelain Jam 1", "Porcelain Jam 2", quote: "Porcelain Jam 1").value == "Porcelain Jam 1", "another number is another song")
        #expect(try go("Truckin'", "Trucking", quote: "Truckin'", band: "Grateful Dead").value == "Truckin'", "a known name stays")
    }

    @Test func underATheSameWordsWrittenAnotherWayAreNoDisagreement() throws {
        func go(_ old: String, _ new: String, quote: String) throws -> SortedShow {
            let s = show(band: Finding(old, .likely, evidence: ["text file"])), q = try #require(Lookup.request(for: s, in: files() + [note("\(folder)/x.txt", quote)]))
            return Lookup.merge(R(band: .init(new, .stated, quote: quote)), into: s, request: q, disagreement: .ask)
        }
        for (old, new, quote) in [("マーロウ", "Marlow Kites", "マーロウ 1991"), ("M.K.Q.", "Marlow Kites Quartet", "M.K.Q."), ("LKM", "The Lanterns of the Kites and Moon", "LKM live")] {
            let s = try go(old, new, quote: quote)
            #expect(s.band.value == old && s.band.certainty == .likely && s.questions.isEmpty, "\(old)")
        }
        // Other initials, both names in one line, and a line without the app's words are real disagreements.
        for (old, new, quote) in [("MKX", "Marlow Kites Quartet", "MKX"), ("マーロウ", "Paper Lanterns", "マーロウ, Paper Lanterns"), ("マーロウ", "Paper Lanterns", "somebody"), ("Harbor Tent", "Paper Lanterns", "Harbor Tent")] {
            #expect(try go(old, new, quote: quote).questions.map(\.topic) == [.band], "\(old)")
        }
    }

    @Test func underATagsTheReaderWouldNotUseAreAskedAbout() throws {
        func sorted(_ e: [String], _ c: Certainty = .likely) -> SortedShow { show(band: Finding("X Band", c, evidence: e), titles: ["A Song", "B Song", "C Song"].map { Finding($0, c, evidence: e) }) }
        let s = try underA(R(), sorted(["tags"]))
        #expect(s.questions.map(\.topic) == [.band, .songs] && s.questions.map(\.choices) == [["X Band"], ["A Song / B Song / C Song"]])
        #expect(s.band.value == "X Band" && s.band.certainty == .unsure && s.tracks.allSatisfy { $0.title.value != nil && $0.title.certainty == .unsure })
        for other in [sorted(["tags"], .sure), sorted(["text file"]), sorted(["tags", "folder name"]), sorted([])] { #expect(try underA(R(), other) == other) }
        #expect(try underA(songs([1, 2]), sorted(["tags"], .sure)) == sorted(["tags"], .sure))
    }

    @Test func underATheOrderIsOnlyEverSuggestedOrAsked() throws {
        let open = try underA(R(order: [2, 1, 3]), show(order: .unsure))
        #expect(open.order == .unsure && open.tracks == show().tracks && open.questions[0].choices == ["t02.flac / t01.flac / t03.flac"])
        #expect(try underA(R(order: [1, 2, 3]), show()) == show())
        #expect(try underA(R(order: [2, 1, 3]), show()).questions.map(\.topic) == [.order])
        for bad in [[1, 2], [1, 1, 2], [0, 1, 2], [], [1, 2, 3, 3]] { #expect(try underA(R(order: bad), show(order: .unsure)) == show(order: .unsure)) }
    }

    // MARK: The whole reply

    @Test func underASeveralShowsStaysOpenWithAGroupingQuestion() throws {
        let s = try underA(R(band: .init("Marlow Kites", .stated, quote: "Marlow Kites"), contains: .severalShows), show())
        #expect(s.band.value == nil && s.questions.map(\.topic) == [.grouping] && !s.isSorted)
        #expect(try underA(R(band: .init("Marlow Kites", .stated, quote: "Marlow Kites"), contains: .notAShow), show()) == show())
    }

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
        #expect(none.0 == 0 && none.1.contains("No reply: 1.") && none.1.contains("BEFORE") && none.1.contains("C: reader leads") && !none.1.contains("SECRET"), "\(none.1)")

        let reply = LookupReply(band: .init("Wrong Band", .stated, quote: "zq91-11-02"))
        try JSONEncoder().encode(reply).write(to: URL(fileURLWithPath: box).appendingPathComponent(name))
        let after = run("lookup-merge", corpus, "--replies", box, "--detail")
        #expect(after.0 == 0 && after.1.contains("Replies merged: 1.") && after.1.contains("wanted Marlow Kites, got Wrong Band"), "\(after.1)")
        #expect(after.1.split(separator: "\n").contains { $0.split(separator: " ") == ["band:", "stated", "0", "1", "0"] }, "what the reply alone had right and wrong")
        #expect(!after.1.contains("B: replace") && after.1.contains("SIDE BY SIDE") && after.1.contains("now WRONG: 0"))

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
        #expect(both.1.contains("A: ask") && both.1.contains("B: replace") && both.1.contains("now asked: 1") && both.1.contains("THE READER ALONE") && both.1.contains("FACTS THE APP HAD WRONG") && !both.1.contains("SECRET"), "\(both.1)")

        try Data("no".utf8).write(to: URL(fileURLWithPath: box).appendingPathComponent(name))
        #expect(run("lookup-merge", corpus, "--replies", box).1.contains("couldn't be used: 1."))
        #expect(run("lookup-ask", corpus).0 == 2)
    }
}
