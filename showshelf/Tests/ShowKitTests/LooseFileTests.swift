import Testing
@testable import ShowKit

/// Files with little but their own names to go by.
struct LooseFileTests {
    private func file(_ path: String, _ seconds: Int) -> InputFile {
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(seconds) * 44100
        return InputFile(path: path, size: Int64(seconds), audio: a)
    }
    private func text(_ path: String, _ s: String) -> InputFile { InputFile(path: path, size: Int64(s.utf8.count), text: Array(s.utf8)) }

    @Test func theRoomBehindEachTitle() throws {
        let a = ["Hey Marie", "Slow Boat", "Tin Roof", "Harvest Song"].enumerated().map { file("Downloads/Wilco - \($1) (Bottom Line 2-20-95).mp3", 200 + $0 * 31) }
        let b = ["Copper Wire", "Slow Boat", "Blue Kitchen"].enumerated().map { file("Downloads/Hot Tuna - \($1) (Birchmere 3-27-91).mp3", 210 + $0 * 41) }
        let shows = Sorter.sort(a + b).shows
        let wilco = try #require(shows.first { $0.band.value == "Wilco" }), tuna = try #require(shows.first { $0.band.value == "Hot Tuna" })
        #expect(wilco.place.value?.venue == "Bottom Line" && tuna.place.value?.venue == "Birchmere")
        #expect(Set(wilco.tracks.compactMap(\.title.value)) == ["Hey Marie", "Slow Boat", "Tin Roof", "Harvest Song"])
    }

    @Test func oneShortFilePerShow() {
        let names = ["Little Feat Ebbets Field 1973-07-19", "Hot Tuna Orpheum Theatre 1992-03-28", "Wilco Bottom Line 1995-02-20"]
        let venues = Sorter.sort(names.enumerated().map { file("Downloads/\($1).mp3", 300 + $0 * 31) }).shows.compactMap { $0.place.value?.venue }
        #expect(Set(venues) == ["Ebbets Field", "Orpheum Theatre", "Bottom Line"])
    }

    private let page = "Wilco\nBottom Line\nNew York, NY\n2/20/95\n\n1. Tin Roof\n2. Hey Marie\n3. Slow Boat\n4. Copper Wire\n5. Harvest Song\n"

    @Test func numberedByTheAlphabet() throws {
        let abc = ["Copper Wire", "Harvest Song", "Hey Marie", "Slow Boat", "Tin Roof"].enumerated().map { file("Wilco 1995-02-20/0\($0 + 1) \($1).mp3", 200 + $0 * 31) }
        let show = try #require(Sorter.sort(abc + [text("Wilco 1995-02-20/set.txt", page)]).shows.first)
        #expect(show.tracks.sorted { $0.number < $1.number }.compactMap(\.title.value) == ["Tin Roof", "Hey Marie", "Slow Boat", "Copper Wire", "Harvest Song"])
    }

    @Test func oneNumberTellsThemApart() {
        func asks(_ names: [String]) -> Bool {
            Sorter.sort(names.enumerated().map { file("Wilco 1995-02-20/\($1).flac", 2600 + $0) }).shows.contains { $0.questions.contains { $0.topic == .order } }
        }
        #expect(!asks(["wb tape side 2", "wb tape side 1"]))
        #expect(asks(["wb tape side 4", "wb tape side 9"]), "some are missing, or it is no count")
    }

    /// Splitting by bytes must give what the library gives.
    @Test func splitAsTheLibraryDoes() {
        for t in ["", " ", "a b", "  a  b ", "caf\u{E9} b", "a \u{301}b c", "a\r\nb", "a \r\n b", "\u{600} a", "日本 a", "👩‍👩‍👧 x y", "e\u{301} b,c , d"] {
            for c: Character in [" ", ",", "\n", "\r\n", "é"] {
                for omit in [true, false] {
                    let want = t.split(maxSplits: .max, omittingEmptySubsequences: omit) { $0 == c }
                    #expect(t.split(separator: c, omittingEmptySubsequences: omit) == want, "\(t.debugDescription)")
                    #expect(("x" + t + "y").dropFirst().dropLast().split(separator: c, omittingEmptySubsequences: omit) == want)
                }
            }
        }
    }
}
