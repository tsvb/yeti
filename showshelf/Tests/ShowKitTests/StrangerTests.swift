import Testing
@testable import ShowKit

/// A page about another show lies in the folder. What only it says may be asked about, never stated.
private func sort(_ files: [(String, Double)], _ texts: [String: String]) -> [SortedShow] {
    Sorter.sort(files.map { n, s in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(s) * 44100; return InputFile(path: n, size: 1000 + Int64(s), audio: a) }
        + texts.map { InputFile(path: $0.key, size: 100, text: Array($0.value.utf8)) }).shows
}
private func tracks(_ folder: String, _ n: Int, _ prefix: String = "t0", seconds: Double = 200) -> [(String, Double)] { (1...n).map { ("\(folder)/\(prefix)\($0).flac", seconds + Double($0 * 37)) } }
private let page = "Little Feat\nEbbets Field\nDenver, CO\n1973-07-19\n\n1. Willin'\n2. Two Trains\n3. Dixie Chicken\n4. Tripe Face Boogie\n5. Fat Man in the Bathtub\n"

struct StrangerTests {
    private func stated(_ s: SortedShow) -> [String] {
        [s.band.certainty > .unsure ? s.band.value : nil, s.date.certainty > .unsure ? s.date.value?.text : nil, s.place.certainty > .unsure ? s.place.value?.venue : nil].compactMap { $0 }
            + s.tracks.filter { $0.title.certainty > .unsure }.compactMap(\.title.value)
    }

    @Test func aPageThatFitsIsStated() throws {
        let s = try #require(sort(tracks("Box/disc a", 5), ["Box/disc a/info.txt": page]).first)
        #expect(stated(s).count == 8 && s.isSorted)
    }

    @Test func anotherNightInTheFoldersName() throws {
        let s = try #require(sort(tracks("Box/Hot Tuna 1971-07-03", 5), ["Box/Hot Tuna 1971-07-03/info.txt": page]).first)
        #expect(!stated(s).contains { ["Little Feat", "1973-07-19", "Ebbets Field", "Willin'"].contains($0) }, "\(stated(s))")
    }

    @Test func theSongsDoNotFitTheFiles() throws {
        for n in [9, 14] {
            let s = try #require(sort(tracks("Box/disc a", n), ["Box/disc a/info.txt": page]).first)
            #expect(stated(s).isEmpty && !s.isSorted, "\(n) files: \(stated(s))")
        }
        // One file more is an intro nobody listed.
        #expect(stated(try #require(sort(tracks("Box/disc a", 6), ["Box/disc a/info.txt": page]).first)).contains("Little Feat"))
    }

    @Test func theLengthsAreOthers() throws {
        let timed = "Little Feat\nEbbets Field\nDenver, CO\n1973-07-19\n\n1. Willin' 3:57\n2. Two Trains 4:34\n3. Dixie Chicken 5:11\n4. Tripe Face Boogie 5:48\n5. Fat Man in the Bathtub 6:25\n"
        #expect(stated(try #require(sort(tracks("Box/disc a", 5), ["Box/disc a/info.txt": timed]).first)).count == 8)
        #expect(stated(try #require(sort(tracks("Box/disc a", 5, seconds: 700), ["Box/disc a/info.txt": timed]).first)).isEmpty)
    }

    @Test func aPageThatHasTheFoldersDateIsTrustedWhateverItsCount() throws {
        let s = try #require(sort(tracks("Box/1973-07-19", 9), ["Box/1973-07-19/info.txt": page]).first)
        #expect(stated(s).contains("Little Feat") && stated(s).contains("Ebbets Field"))
    }

    @Test func theWritersWordOverTheTags() throws {
        let files = (1...5).map { n -> InputFile in
            var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(n * 200) * 44100; a.tags.artist = "Hum"; a.tags.album = "Lounge Ax, Chicago 8/25/95"
            return InputFile(path: "Box/x/0\(n).mp3", size: Int64(n), audio: a)
        }
        let s = try #require(Sorter.sort(files + [InputFile(path: "Box/x/hum.txt", size: 9, text: Array("Hum\nMetro\nChicago, IL\n8-26-95\ntags say lounge ax the night before. nope\n\n1. Stars\n2. The Pod\n3. Winder\n4. Iron Clad Lou\n5. Hello Kitty\n".utf8))]).shows.first)
        #expect(stated(s).contains("Metro") && stated(s).contains("1995-08-26"))
    }

    @Test func twoShowsInOneFolderWithOnePage() throws {
        let mixed = (1...5).map { ("Box/new/0\($0) Song \(["Bertha", "Deal", "Sugaree", "Loser", "Birdsong"][$0 - 1]).flac", 200.0 + Double($0)) } + tracks("Box/new", 6)
        let shows = sort(mixed, ["Box/new/info.txt": page])
        #expect(shows.allSatisfy { s in !s.isSorted && !stated(s).contains { ["Little Feat", "1973-07-19", "Ebbets Field"].contains($0) } }, "\(shows.map(stated))")
    }
}
