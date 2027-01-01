import Testing
@testable import ShowKit

/// One show cut over folders, and folders that only look like it.
private func shows(_ folders: [(String, Int)], from: [Int] = [], _ texts: [String: String] = [:], same: Bool = false) -> [SortedShow] {
    var files: [InputFile] = [], n = 0
    for (i, (f, count)) in folders.enumerated() { for t in 1...count {
        n += 1
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + (same ? t : n) * 11) * 44100
        let number = t + (i < from.count ? from[i] : 0)
        files.append(InputFile(path: "\(f)/\(number < 10 ? "0" : "")\(number).flac", size: Int64(1000 + n), audio: a))
    } }
    return Sorter.sort(files + texts.map { InputFile(path: $0.key, size: 9, text: Array($0.value.utf8)) }).shows
}
private let page = "Little Feat\nEbbets Field\nDenver, CO\n1973-07-19\n\n1. Willin'\n2. Two Trains\n3. Dixie Chicken\n4. Tripe Face Boogie\n5. Fat Man in the Bathtub\n6. On Your Way Down\n"

struct DiscFolderTests {
    @Test func aCountBehindTheNightIsADisc() {
        for (a, b) in [("A", "B"), ("I", "II"), ("1", "2"), ("(1)", "(2)"), ("pt1", "pt2"), ("side A", "side B")] {
            let s = shows([("Tapes/Little Feat 1973-07-19 \(a)", 3), ("Tapes/Little Feat 1973-07-19 \(b)", 3)])
            #expect(s.count == 1 && s[0].tracks.count == 6, "\(a), \(b): \(s.count)")
        }
    }

    @Test func soIsOneInFrontOrInside() {
        #expect(shows([("Tapes/CD1 Little Feat 1973-07-19", 3), ("Tapes/CD2 Little Feat 1973-07-19", 3)]).count == 1)
        #expect(shows([("Tapes/Little Feat Denver/A", 3), ("Tapes/Little Feat Denver/B", 3)]).count == 1)
        #expect(shows([("Tapes/Little Feat Denver/I", 3), ("Tapes/Little Feat Denver/II", 3)]).count == 1)
    }

    @Test func onePageFillsBoth() {
        let s = shows([("Tapes/feat denver A", 3), ("Tapes/feat denver B", 3)], ["Tapes/feat denver A/info.txt": page])
        #expect(s.count == 1 && s[0].tracks.compactMap(\.title.value).last == "On Your Way Down")
    }

    @Test func numbersThatRunOn() {
        #expect(shows([("Tapes/feat denver A", 3), ("Tapes/feat denver B", 3)], from: [0, 3]).count == 1)
    }

    @Test func nothingSaysSo() {
        let s = shows([("Tapes/feat denver A", 3), ("Tapes/feat denver B", 3)])
        #expect(s.count == 2 && s.allSatisfy { $0.questions.contains { $0.topic == .grouping } })
    }

    @Test func twoShowsStayTwo() {
        #expect(shows([("Tapes/Little Feat 1973-07-19 Show 1", 3), ("Tapes/Little Feat 1973-07-19 Show 2", 3)]).count == 2)
        #expect(shows([("Tapes/Little Feat Night 1", 3), ("Tapes/Little Feat Night 2", 3)]).count == 2)
        #expect(shows([("Tapes/Little Feat 1973-07-1", 3), ("Tapes/Little Feat 1973-07-2", 3)]).count == 2)
        #expect(shows([("Tapes/feat denver A", 3), ("Tapes/feat denver B", 3)], ["Tapes/feat denver A/info.txt": page, "Tapes/feat denver B/info.txt": "Little Feat\nEbbets Field\nDenver, CO\n1973-07-20\n"]).count == 2)
    }

    @Test func copiesAreNotDiscs() {
        #expect(!shows([("Tapes/Little Feat 1973-07-19 A", 4), ("Tapes/Little Feat 1973-07-19 B", 4)], same: true).contains { $0.tracks.count == 8 })
    }

    @Test func theGuestsSongsComeHome() {
        func file(_ artist: String, _ n: Int, _ more: Int = 0) -> InputFile { var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 11 + more) * 44100; a.tags.artist = artist; a.tags.album = "7/19/73 Denver"; return InputFile(path: "Music/\(artist)/7_19_73 Denver/0\(n) Song \(["Bertha", "Deal", "Loser", "Sugaree", "Birdsong"][n - 1]).m4a", size: Int64(n), audio: a) }
        let one = Sorter.sort([1, 2, 4].map { file("Little Feat", $0) } + [3, 5].map { file("Little Feat & Bonnie Raitt", $0) }).shows
        #expect(one.count == 1 && one[0].tracks.count == 5 && one[0].band.value == "Little Feat")
        // Two bands of one festival, each counting for itself
        #expect(Sorter.sort([1, 2, 3].map { file("Little Feat", $0) } + [1, 2, 3].map { file("Little Feat & Bonnie Raitt", $0, 95) }).shows.count == 2)
    }
}

/// Sides and discs whose names don't go together by themselves
struct SidesTests {
    private func file(_ path: String, _ n: Int) -> InputFile { var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(210 + n * 17) * 44100; return InputFile(path: path, size: Int64(n), audio: a) }
    private func page(_ path: String, _ s: String) -> InputFile { InputFile(path: path, size: 9, text: Array(s.utf8)) }

    @Test(arguments: ["Side", "lato", "Seite"])
    func aSideInFrontOfTheNumber(_ word: String) throws {
        let names = ["A - 1", "A - 2", "A - 3", "B - 1", "B - 2", "B - 3"]
        let r = Sorter.sort(names.enumerated().map { file("Tin Owls 1985-06-15/\(word) \($1).mp3", $0 + 1) } + [page("Tin Owls 1985-06-15/list.txt", "Tin Owls\n1985-06-15\n\n\(word) A\n1. Long Road\n2. Weather\n3. Harbor\n\n\(word) B\n1. Sleeper\n2. Kite\n3. Ladder\n")])
        #expect(r.shows.count == 1 && r.shows[0].tracks.map(\.title.value) == ["Long Road", "Weather", "Harbor", "Sleeper", "Kite", "Ladder"] && r.shows[0].order > .unsure)
    }

    @Test func twoSidesOfOneReelAmongManyReels() {
        func reel(_ n: String, _ day: Int, _ sides: [String]) -> [InputFile] {
            sides.flatMap { s in (1...3).map { file("Reels/Reel \(n)\(s)/x_0\($0).wav", day * 20 + $0 + s.utf8.count * 7 + (s.hasSuffix("B") ? 5 : 0)) } } + [page("Reels/Reel \(n)/label.txt", "Tin Owls\nTown Hall, Madison, WI\nJuly \(day) 1962\n")]
        }
        let r = Sorter.sort(reel("03", 22, ["/side A", "/side B"]) + reel("07", 24, [""]) + reel("11", 27, [""]))
        #expect(r.shows.count == 3 && r.shows.contains { $0.folders.count == 2 && $0.tracks.count == 6 }, "\(r.shows.map(\.folders))")
    }

    @Test func thePagesCountTheDiscs() {
        func disc(_ n: Int, _ s: String) -> [InputFile] { (1...4).map { file("CD_041\(n)/0\($0) Track.flac", n * 10 + $0) } + [page("CD_041\(n)/label.txt", s)] }
        let r = Sorter.sort(disc(1, "TIN OWLS\nTOWN HALL MADISON 3-15-85\nDISC 1 OF 2\nLong Road, Weather, Harbor, Kite\n") + disc(2, "TIN OWLS TOWN HALL DISC 2 OF 2\nSleeper, Ladder, Lantern, Snow Day\n") + disc(3, "QUARRY\nTOWN HALL MADISON 7-14-84\nONE DISC\n"))
        #expect(r.shows.count == 2 && r.shows.contains { $0.tracks.count == 8 }, "\(r.shows.map(\.folders))")
        let apart = Sorter.sort(disc(1, "TIN OWLS\nMADISON 3-15-85\nDISC 1 OF 2\n") + disc(2, "QUARRY\nMILWAUKEE 3-18-85\nDISC 2 OF 2\n"))
        #expect(apart.shows.count == 2)
    }

    @Test func aSideWithARemark() {
        #expect(NameParser.part("Tin Owls - Leeds 21-12-85 - lato B (ottima, incompleto)").map { [$0.stem, "\($0.disc ?? 0)"] } == ["Tin Owls - Leeds 21-12-85", "2"])
        #expect(NameParser.part("Tin Owls - Leeds 21-12-85 (audience)") == nil)
    }
}
