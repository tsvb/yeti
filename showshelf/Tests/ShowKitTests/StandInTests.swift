import Testing
@testable import ShowKit

/// Words that stand where a name should be: nothing is made of them.
private func show(_ page: String, songs: Int = 5) -> SortedShow? {
    let files = (1...songs).map { n -> InputFile in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 11) * 44100; return InputFile(path: "Tapes/Little Feat 1973-07-19/0\(n).flac", size: Int64(n), audio: a) }
    return Sorter.sort(files + [InputFile(path: "Tapes/Little Feat 1973-07-19/info.txt", size: 9, text: Array(page.utf8))]).shows.first
}
private func list(_ third: String) -> String { "Little Feat\nEbbets Field\nDenver, CO\n1973-07-19\n\n1. Willin'\n2. Two Trains\n3. \(third)\n4. Tripe Face Boogie\n5. Dixie Chicken\n" }

struct StandInTests {
    @Test(arguments: ["Track 03", "XXX", "N/A", "Song Title", "null", "ID - ID", "unnamed", "(blank)", "Unknown", "can't read this", "New Recording 3", "Untitled Track", "Audiotrack 3"])
    func namesNothing(_ word: String) throws {
        let s = try #require(show(list(word)))
        #expect(s.tracks.count == 5 && s.tracks[2].title.value == nil && s.tracks[0].title.value == "Willin'", "\(s.tracks.map(\.title.value))")
    }

    @Test(arguments: ["Fat Man??", "some slow one", "new one", "Willin&#39;", "S\u{FFFD}ng"])
    func aGuessIsAskedAbout(_ word: String) throws {
        let s = try #require(show(list(word)))
        #expect(s.tracks[2].title.certainty <= .unsure && s.tracks[0].title.certainty > .unsure, "\(s.tracks.map(\.title))")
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
}
