import Testing
@testable import ShowKit

/// Words that stand where a name should be: nothing is made of them.
private func show(_ page: String, songs: Int = 5) -> SortedShow? {
    let files = (1...songs).map { n -> InputFile in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 11) * 44100; return InputFile(path: "Tapes/Little Feat 1973-07-19/0\(n).flac", size: Int64(n), audio: a) }
    return Sorter.sort(files + [InputFile(path: "Tapes/Little Feat 1973-07-19/info.txt", size: 9, text: Array(page.utf8))]).shows.first
}
private func list(_ third: String) -> String { "Little Feat\nEbbets Field\nDenver, CO\n1973-07-19\n\n1. Willin'\n2. Two Trains\n3. \(third)\n4. Tripe Face Boogie\n5. Dixie Chicken\n" }

struct StandInTests {
    @Test(arguments: ["Track 03", "XXX", "N/A", "Song Title", "null", "ID - ID", "unnamed", "(blank)", "Unknown", "can't read this", "New Recording 3", "Untitled Track", "Audiotrack 3", "Song%20Three", "&#26354;"])
    func namesNothing(_ word: String) throws {
        let s = try #require(show(list(word)))
        #expect(s.tracks.count == 5 && s.tracks[2].title.value == nil && s.tracks[0].title.value == "Willin'", "\(s.tracks.map(\.title.value))")
    }

    @Test(arguments: ["Titel unbekannt", "(sans titre)", "new one, no clue", "reel, names not known", "slow one, never got the title", "nevím", "제목 모름 (신곡)", "曲名不明", "без названия", "tuntematon kappale", "strumentale (non so)", "nem ismerem a címét", "no sé", "don't know, tape ran out"])
    func namesNothingInOtherWords(_ word: String) throws {
        let s = try #require(show(list(word)))
        #expect(s.tracks.count == 5 && s.tracks[2].title.value == nil && s.tracks[0].title.value == "Willin'", "\(s.tracks.map(\.title.value))")
    }

    @Test(arguments: ["I Don't Know", "No Sé", "Nevím", "Unknown Legend", "A Horse with No Name", "Know Your Name", "Desconocida", "My Name Is Mud", "Call Me by My Name", "No Name #5"])
    func aSongMaySpeakOfNames(_ word: String) {
        #expect(NamelessTitles.read(word) == nil)
    }

    @Test func aNameSomebodyDoubtsIsAskedAbout() {
        #expect(NamelessTitles.read("blue paper boat, not sure") == .doubted && NamelessTitles.isNone("reels", beside: "reels, names unknown") && !NamelessTitles.isNone("Paper Boat", beside: "title unknown"))
    }

    @Test(arguments: ["Fat Man??", "some slow one", "new one", "Wil&#lin;", "S\u{FFFD}ng"])
    func aGuessIsAskedAbout(_ word: String) throws {
        let s = try #require(show(list(word)))
        #expect(s.tracks[2].title.certainty <= .unsure && s.tracks[0].title.certainty > .unsure, "\(s.tracks.map(\.title))")
    }

    @Test(arguments: [("Can&#39;t Stop", "Can't Stop"), ("<b>Slow &amp; Low</b><br>", "Slow & Low"), ("[b]Slow Boat[/b]", "Slow Boat"), ("Dont Let Go", "Don't Let Go"), ("Don t Let Go", "Don't Let Go"), ("Nobody s Fault", "Nobody's Fault"), ("Im Wald", "Im Wald"), ("Cant dels Ocells", "Cant dels Ocells"), ("I <3 You", "I <3 You"), ("100% Pure", "100% Pure")])
    func markupIsNoPartOfAName(_ word: String, _ name: String) throws {
        let s = try #require(show(list(word)))
        #expect(s.tracks[2].title.value == name && s.tracks[0].title.value == "Willin'")
    }

    @Test(arguments: [("Venue Fox Theatre, Boulder, CO", "Fox Theatre"), ("Место: Олимпийский, Москва", "Олимпийский"), ("Fox Theatre Fox Theatre, Boulder, CO", "Fox Theatre"), ("WDR Rockpalast, Grugahalle, Essen, Germany", "Grugahalle"),
                      ("VPRO Paradiso, Amsterdam", "Paradiso"), ("Triple J, Metro Theatre, Sydney", "Metro Theatre"), ("Rockpalast, WDR Studio L, Köln", "Rockpalast, WDR Studio L"), ("BBC Paris Theatre, London", "BBC Paris Theatre")])
    func onlyTheRoomIsTheVenue(_ line: String, _ room: String) throws {
        let s = try #require(show("Little Feat\n\(line)\n1973-07-19\n\n1. Willin'\n2. Two Trains\n3. Juliette\n4. Tripe Face Boogie\n5. Dixie Chicken\n"))
        #expect(s.place.value?.venue == room)
    }

    /// A room's name alone says little about where it stood.
    @Test(arguments: [("The Roxy", nil, nil), ("L'Olympia, France", "Paris", "France"), ("The Roxy, CA", "West Hollywood", "USA"), ("Lisdoonvarna, Co. Clare", "Lisdoonvarna", "Ireland"), ("St. Johns Church", nil, nil), ("Paris Theatre", nil, nil), ("Dublin Castle", nil, nil), ("Cat's Cradle", "Carrboro", "USA"),
                      ("Jammin Java, Vienna", "Vienna", nil), ("Arena, Vienna", "Vienna", "Austria"), ("Peterborough", "Peterborough", nil), ("Commodore Ballroom, Vancouver", "Vancouver", "Canada")] as [(String, String?, String?)])
    func aTownIsNotGuessedFromACommonName(_ line: String, _ city: String?, _ country: String?) {
        let p = PlaceParser.parse(line).place
        #expect(p.city == city && p.country == country, "\(p)")
    }

    @Test(arguments: [("Wilco 1996", "Wilco 1996", 1996, nil), ("Wilco May 1996", "Wilco May 1996", 1996, 5), ("Wilco - Summer 96", "Summer 96", 1996, nil), ("Wilco 1996", "Tapes", 1996, nil),
                      ("Wilco/1984", "1984", 0, nil), ("Wilco (1995)", "Wilco (1995)", 0, nil), ("Wilco (1995)", "Wilco", 0, nil)] as [(String, String, Int, Int?)])
    func aYearOrAMonthIsEnoughForAShow(_ folder: String, _ album: String, _ year: Int, _ month: Int?) {
        let files = ["Hey Marie", "Slow Boat", "Tin Roof"].enumerated().map { n, t -> InputFile in
            var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 40) * 44100; a.tags.title = t; a.tags.artist = "Wilco"; a.tags.album = album
            return InputFile(path: "Music/\(folder)/0\(n + 1).flac", size: Int64(n + 1), audio: a)
        }
        let s = Sorter.sort(files).shows
        #expect(s.map { $0.date.value?.year } == (year == 0 ? [] : [year]) && s.allSatisfy { $0.date.value?.month == month && $0.band.value == "Wilco" })
    }

    @Test(arguments: ["Who Are You?", "Track 29", "Cover Me Up", "Mystery Train", "Something to Do", "Empty Sky", "Take Me", "Jam", "Unknown Legend", "46 Days", "1999"])
    func realNamesStay(_ word: String) throws {
        let s = try #require(show(list(word)))
        #expect(s.tracks[2].title.value == word && s.tracks[2].title.certainty > .unsure, "\(s.tracks[2].title)")
    }

    /// Who taped it, who has it and where he lives are no room.
    @Test(arguments: ["Rob Hanley\nAthens, GA", "-- Kim, Buffalo", "contact: Rob, 12 Elm St, Chicago, IL", "Mail blanks to Rob Hanley, Portland, OR", "Mastered at home, Ithaca NY", "Austin, TX natives", "JW", "Trader: Kim Doyle, Madison, WI, USA"])
    func aPersonIsNoRoom(_ line: String) throws {
        let s = try #require(show("Little Feat\n1973-07-19\n\(line)\n\n1. Willin'\n2. Two Trains\n3. Fat Man\n4. Tripe Face Boogie\n5. Dixie Chicken\n"))
        #expect(s.place.value?.venue == nil || s.place.certainty <= .unsure, "\(s.place)")
    }

    @Test func aFirstNameIsNoBand() {
        #expect(Trust.oddName("Danny") && Trust.oddName("Danny", isRepeated: false) && !Trust.oddName("Wilco"))
    }

    @Test(arguments: [("early show", "early"), ("the late show", "late"), ("an early show of what they became later on", nil), ("we got there too late show was over", nil), ("setlist is from the early show crowd", nil), ("matinee", "early")] as [(String, String?)])
    func earlyInPassing(_ line: String, _ day: String?) { #expect(NameParser.showOfDay(line) == day) }

    @Test func twoKnownActsAreABill() {
        var all: [InputFile] = []
        for n in 1...5 { var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 17) * 44100; all.append(InputFile(path: "Box/x/0\(n).flac", size: 1, audio: a)) }
        all.append(InputFile(path: "Box/x/info.txt", size: 9, text: Array("Gillian Welch & David Rawlings\nEbbets Field, Denver, CO\nJuly 19, 1973\n".utf8)))
        let s = Sorter.sort(all).shows[0]
        #expect(s.band.value == "Gillian Welch & David Rawlings" && s.band.certainty > .unsure)
    }
}
