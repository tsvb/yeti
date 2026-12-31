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
