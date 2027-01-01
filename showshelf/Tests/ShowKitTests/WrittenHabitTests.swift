import Testing
@testable import ShowKit

/// Ways people write things down that say what a name is, or that it is none.
private func sorted(_ folder: String, _ names: [String], page: String? = nil, titles: [String?] = [], seconds: Int = 200) -> SortedShow? {
    let files = names.enumerated().map { n, name -> InputFile in
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(seconds + n * 31) * 44100
        if titles.indices.contains(n) { a.tags.title = titles[n] }
        return InputFile(path: "Tapes/\(folder)/\(name)", size: Int64(n + 1), audio: a)
    }
    return Sorter.sort(files + (page.map { [InputFile(path: "Tapes/\(folder)/info.txt", size: 9, text: Array($0.utf8))] } ?? [])).shows.first
}
private func numbered(_ n: Int) -> [String] { (1...n).map { "0\($0).flac" } }
private func titles(_ s: SortedShow?) -> [String?] { s?.tracks.map(\.title.value) ?? [] }

struct WrittenHabitTests {
    @Test func aRemarkInBracketsIsNoSong() {
        let page = "Little Feat\nEbbets Field, Denver, CO\n1973-07-19\n\n1. Willin'\n2. Two Trains\n3. [label torn off]\n4. Dixie Chicken\n"
        #expect(titles(sorted("Little Feat 1973-07-19", numbered(4), page: page)) == ["Willin'", "Two Trains", nil, "Dixie Chicken"])
        #expect(!TitleCleaner.isRemark("[Two Trains]") && !TitleCleaner.isRemark("[crowd noise]") && !TitleCleaner.isRemark("[drums]"))
    }

    @Test(arguments: [("Slow Boat (Live", "Slow Boat"), ("Slow Boat [live", "Slow Boat"), ("Slow Boat (Part", "Slow Boat (Part"), ("=Slow Boat", "Slow Boat"), ("Slow Boat (Reprise)", "Slow Boat (Reprise)")])
    func aCutEndIsNoPartOfAName(_ raw: String, _ title: String) { #expect(TitleCleaner.clean(raw).title == title) }

    /// The songs in short first, then again with the files' codes.
    @Test func theListWithTheFilesNamesIsTheFullOne() {
        let page = "Little Feat - 7/19/73 - Ebbets Field, Denver, CO\n\nset 1: Trains > TFB, Willin\n\nd1t01=Two Trains\nd1t02=Tripe Face Boogie\nd1t03=Willin'\n"
        #expect(titles(sorted("lf1973-07-19", (1...3).map { "lf1973-07-19d1t0\($0).flac" }, page: page)) == ["Two Trains", "Tripe Face Boogie", "Willin'"])
    }

    @Test(arguments: ["Ignore the song names, they're from another CD.", "Track names are wrong.", "please ignore all of the titles"])
    func namesTheNoteTakesBackAreNotUsed(_ word: String) throws {
        let s = try #require(sorted("Little Feat 1973-07-19", numbered(3), page: "Little Feat, Ebbets Field, Denver, CO, 1973-07-19. \(word)", titles: ["Alpha Road", "Beta Street", "Gamma Lane"]))
        #expect(titles(s) == [nil, nil, nil])
    }
    @Test func namesTheNoteStandsByAreUsed() {
        for word in ["The song names are not wrong, I checked.", "Ignore the hiss. Great titles!", "The names of the guests are unknown."] { #expect(!Asides.distrustsTitles(word), "\(word)") }
    }

    @Test(arguments: [("Live at Ebbets Field", nil), ("Ebbets Field Party", nil), ("Dixie Chicken", "Dixie Chicken")] as [(String, String?)])
    func theNameOfANightIsNoSong(_ tag: String, _ title: String?) {
        #expect(titles(sorted("sets", ["Little Feat - \(tag) (Ebbets Field, Denver) 1973-07-19.mp3"], titles: [tag], seconds: 3000)) == [title])
    }

    @Test func aYearAndAMonthInFrontOfATown() throws {
        let s = try #require(sorted("Little Feat/73-07 Denver Ebbets Field", ["01 Willin'.flac", "02 Two Trains.flac", "03 Juliette.flac"]))
        #expect(s.date.value == ShowDate(1973, 7) && s.date.certainty == .unsure)
        #expect(NameParser.parse("73-15 Denver").date == nil && NameParser.parse("12-07 Denver").date?.readings.isEmpty != false)
    }

    @Test func lettersForTheEarlyAndTheLateShow() {
        let names = ["E1.flac", "E2.flac", "E3.flac", "L1.flac", "L2.flac", "L3.flac"]
        func days(_ page: String) -> Set<String?> {
            let files = names.enumerated().map { n, name -> InputFile in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 31) * 44100; return InputFile(path: "Tapes/Little Feat/\(name)", size: Int64(n + 1), audio: a) }
            return Set(Sorter.sort(files + [InputFile(path: "Tapes/Little Feat/info.txt", size: 9, text: Array(page.utf8))]).shows.map(\.showOfDay))
        }
        #expect(days("Little Feat - Ebbets Field, Denver, CO - 1973-07-19\nE = 8 pm show\nL = 11 pm show\n") == ["early", "late"])
        #expect(days("Little Feat - Ebbets Field, Denver, CO - 1973-07-19\n") == [nil])
    }

    /// Scanned paper: what can be mended is, and what can't is asked about.
    @Test func lettersAScannerMixedUp() throws {
        func page(_ song: String) -> String { "L1ttle Feat\nEbbets F1eld   Denver CO   7-l9-73\n\nA\nW1llin'\n0ld Folks Boogie\nB\n\(song)\nD1xie Chicken\n[illegible] ... call Rich\n" }
        let mended = try #require(sorted("0017", numbered(4), page: page("Afr1ca")))
        #expect(titles(mended) == ["Willin'", "Old Folks Boogie", "Africa", "Dixie Chicken"] && !mended.questions.contains { $0.topic == .songs })
        let odd = try #require(sorted("0017", numbered(4), page: page("Roll Urn Easy")))
        #expect(!odd.questions.contains { $0.topic == .songs })
        let open = try #require(sorted("0017", numbered(4), page: page("Tirne Loves a Hero")))
        #expect(open.tracks[2].title.certainty == .unsure && open.questions.contains { $0.topic == .songs })
    }

    @Test func songsAreNoPlace() {
        #expect(PlaceParser.parse("Two Trains, L.A. Freeway, Texas, 1947, Rita Ballou, Dixie Chicken").place == Place())
        #expect(PlaceParser.parse("Liberty Hall, Houston, Texas, Saturday, KPFT Radio").place.venue == "Liberty Hall")
    }

    @Test(arguments: [("NDR Fabrik, Hamburg", "Fabrik"), ("WDR Zeche, Bochum", "Zeche"), ("WDR Studio B, Köln", "WDR Studio B"), ("ORF Funkhaus, Wien", "ORF Funkhaus"), ("NDR Jazzfest, Hamburg", "NDR Jazzfest"), ("Arlene Schnitzer Concert Hall - Portland, OR", "Arlene Schnitzer Concert Hall")])
    func theStationIsNotTheRoom(_ line: String, _ room: String) { #expect(PlaceParser.parse(line).place.venue == room) }

    @Test func oneBandsTwoNames() {
        #expect(NameParser.parse("Zappa Plays Zappa").bands == ["Zappa Plays Zappa"] && NameParser.parse("Dweezil Zappa").bands == ["Dweezil Zappa"])
    }
}
