import Testing
@testable import ShowKit

/// A collector's list elsewhere in the collection: one line of it may speak for a show, the rest never.
private func files(_ folder: String, seed: Int = 0) -> [InputFile] {
    (1...5).map { n in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 17 + seed * 7) * 44100; return InputFile(path: "\(folder)/0\(n).flac", size: Int64(n), audio: a) }
}
private func list(_ path: String, _ lines: [String]) -> InputFile { InputFile(path: path, size: 9, text: Array(lines.joined(separator: "\n").utf8)) }
private let rows = ["box 3 - Little Feat - 7/19/73 - Ebbets Field, Denver, CO", "box 4 - Hot Tuna - 11/20/76 - Bottom Line, New York, NY", "box 5 - Los Lobos - 4/27/84 - Birchmere, Alexandria, VA", "box 6 - Wilco - 10/13/96 - Cain's Ballroom, Tulsa, OK", "box 7 - Son Volt - 6/28/97 - Boarding House, San Francisco, CA"]
private func sort(_ all: [InputFile], _ folder: String) -> SortedShow? { Sorter.sort(all).shows.first { $0.folders.contains(folder) } }

struct ListLineTests {
    @Test(arguments: ["Music/tape list.txt", "Music/docs/tapes.txt", "tapes.txt"])
    func aLineThatNamesTheFolder(_ path: String) throws {
        let s = try #require(sort(files("Music/a/box 3") + files("Music/a/red one", seed: 2) + [list(path, rows)], "Music/a/box 3"))
        #expect(s.band.value == "Little Feat" && s.date.value == ShowDate(1973, 7, 19) && s.place.value?.venue == "Ebbets Field")
        #expect(s.band.certainty > .unsure && s.date.certainty > .unsure && s.place.certainty > .unsure)
    }

    @Test func theFirstLineIsNotEverybodys() throws {
        let all = files("Music/red one") + files("Music/blue one", seed: 2) + [list("Music/tape list.txt", rows)]
        for f in ["Music/red one", "Music/blue one"] { let s = try #require(sort(all, f)); #expect(s.band.value == nil && s.date.value == nil && s.place.value?.venue == nil) }
    }

    @Test func anotherBandThatNight() throws {
        let s = try #require(sort(files("Music/Gillian Welch 1973-07-19") + files("Music/Steve Earle 1988-02-20", seed: 2) + [list("Music/tape list.txt", rows)], "Music/Gillian Welch 1973-07-19"))
        #expect(s.band.value == "Gillian Welch" && s.place.value?.venue == nil)
    }

    @Test func whatIsStillWantedIsNotHere() throws {
        let s = try #require(sort(files("Music/1973-07-19") + files("Music/1976-11-20", seed: 2) + [list("Music/list.txt", ["Still looking for:"] + rows)], "Music/1973-07-19"))
        #expect(s.band.value == nil && s.place.value?.venue == nil)
    }

    @Test func aNightAloneIsAskedAbout() throws {
        let s = try #require(sort(files("Music/a/1973-07-19") + files("Music/a/1980-01-20", seed: 2) + [list("Lists/tapes.txt", rows.map { "x" + $0 })], "Music/a/1973-07-19"))
        #expect(s.band.certainty == .unsure)
    }

    /// The owner's rule: the lines about this show, never the list.
    @Test func onlyTheMatchingLinesAreSent() throws {
        for path in ["Music/tape list.txt", "Lists/tapes.txt"] {
            let all = files("Music/box 3") + files("Music/box 4", seed: 2) + [list(path, rows)]
            let s = SortedShow(id: "x", band: .unknown, date: .unknown, place: .unknown, tracks: (1...5).map { SortedTrack(number: $0, title: .unknown, file: "Music/box 3/0\($0).flac") }, order: .sure, folders: ["Music/box 3"])
            let r = try #require(Lookup.request(for: s, in: all))
            #expect(r.notes.map(\.text) == [rows[0]] && r.notes.first?.path == path)
        }
    }
}
