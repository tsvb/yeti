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

    private func tagged(_ names: [String], in folder: String = "", artist: String? = nil, album: String? = nil) -> SortResult {
        Sorter.sort(names.enumerated().map { n, name in
            var f = file(folder + name + ".mp3", 200 + n * 31)
            f.audio!.tags.artist = artist; f.audio!.tags.album = album
            if artist != nil { f.audio!.tags.title = name.split(separator: " ").dropFirst().joined(separator: " ") }
            return f
        })
    }
    private let numbered = ["01 Hey Marie", "02 Slow Boat", "03 Tin Roof", "04 Harvest Song"]

    @Test(arguments: ["Wilco - 01 - Hey Marie|Wilco - 02 - Slow Boat|Wilco - 03 - Tin Roof", "01 Wilco - Hey Marie|02 Wilco - Slow Boat|03 Wilco - Tin Roof", "01 - Hey Marie - Wilco|02 - Slow Boat - Wilco|03 - Tin Roof - Wilco", "Wilco - 01 - Hey Marie|Wilco - 02 - Slow Boat"])
    func oneBandsNumberedSongsAreAShow(_ names: String) throws {
        let r = tagged(names.split(separator: "|").map(String.init)), s = try #require(r.shows.first)
        #expect(r.loose.isEmpty && s.band.value == "Wilco" && s.date.value == nil && s.questions.contains { $0.topic == .date } && s.tracks.first?.title.value == "Hey Marie")
    }

    @Test func aRecordStaysOut() {
        for folder in ["", "Wilco/Being There/"] { #expect(tagged(numbered, in: folder, artist: "Wilco", album: "Being There").shows.isEmpty) }
        #expect(tagged(numbered, in: "Wilco/Wilco/", artist: "Wilco", album: "Wilco").shows.isEmpty)
        // No title, but the name of a tape
        for album in ["Tape 3", "Disc 1", "Wilco misc live stuff"] { #expect(tagged(numbered, artist: "Wilco", album: album).shows.count == 1, "\(album)") }
        #expect(tagged(["Hey Marie", "Slow Boat"]).shows.isEmpty)
    }

    @Test func twoBandsInOneHeap() throws {
        let a = ["Hey Marie", "Slow Boat", "Tin Roof"].enumerated().map { file("Downloads/Wilco - 0\($0 + 1) - \($1).mp3", 200 + $0 * 31) }
        let b = ["Copper Wire", "Blue Kitchen", "Long Road"].enumerated().map { file("Downloads/Hot Tuna - 0\($0 + 1) - \($1).mp3", 210 + $0 * 41) }
        #expect(Set(Sorter.sort(a + b).shows.map(\.band.value)) == ["Wilco", "Hot Tuna"])
        let r = Sorter.sort(a + [file("Downloads/voice memo.mp3", 20), file("Downloads/ringtone.mp3", 9)])
        #expect(r.shows.map(\.band.value) == ["Wilco"] && r.loose.count == 2)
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

    @Test(arguments: ["Wilco bootleg/long jam", "Trent's birthday/tape", "Kites at the barn/one|Kites at the barn/two", "old drive/Unknown band/song"])
    func aWholeFolderThatIsNoShowIsOneThatAsks(_ names: String) throws {
        let r = tagged(names.split(separator: "|").map(String.init)), s = try #require(r.shows.first)
        #expect(r.shows.count == 1 && r.loose.isEmpty && s.date.certainty == .unsure && s.questions.contains { $0.topic == .date })
    }
    @Test(arguments: ["Downloads/song", "Music/one|Music/two", "one|two", "Voice Memos/meeting", "Podcasts/Kite Talk/Episode 3", "Audiobooks/Kites/chapter 1|Audiobooks/Kites/chapter 2"])
    func whatIsPlainlyNoShowStaysLoose(_ names: String) {
        #expect(tagged(names.split(separator: "|").map(String.init)).shows.isEmpty)
    }
    /// A tape's two sides under a bare number, and tags of a record in a folder filed under a day, in a language whose months we don't know.
    @Test func soundThatMayBeAShowAsks() throws {
        let tape = Sorter.sort([file("TAPE_38/KITES_SIDA_A.mp3", 1108), file("TAPE_38/KITES_SIDA_B.mp3", 1014), file("TAPE_09/ferry_a.mp3", 1322), file("TAPE_09/ferry_b.mp3", 1201)])
        let one = try #require(tape.shows.first)
        #expect(tape.shows.map(\.tracks.count) == [2, 2] && tape.loose.isEmpty && !one.isSorted)
        let dated = tagged(numbered, in: "Kites Mlin 21. veljače 1981/", artist: "Kites", album: "Mlin 81")
        #expect(dated.shows.map(\.isSorted) == [false])
        #expect(tagged(numbered, in: "Kites - 4 Way Street 1971/", artist: "Kites", album: "4 Way Street").shows.isEmpty)
    }
    @Test func filesBesideShowsAreNoFolderOfTheirOwn() {
        #expect(tagged(["Wilco/a", "Wilco/Wilco 1999-07-19/01 Hey Marie", "Wilco/Wilco 1999-07-19/02 Slow Boat", "Wilco/Wilco 1999-07-19/03 Tin Roof"]).loose == ["Wilco/a.mp3"])
    }
    /// The wrong disc came up when it was ripped: the folder names another band than the tags.
    @Test func anotherRecordsTagsInABandsFolder() throws {
        let r = tagged(numbered, in: "Ripped/Wilco Denver/", artist: "Hot Tuna", album: "Burgers"), s = try #require(r.shows.first)
        #expect(r.loose.isEmpty && s.tracks.allSatisfy { $0.title.certainty == .unsure } && s.questions.contains { $0.topic == .songs })
        #expect(tagged(numbered, in: "Ripped/Hot Tuna - Burgers/", artist: "Hot Tuna", album: "Burgers").shows.isEmpty)
        #expect(tagged(numbered, in: "Ripped/Burgers/", artist: "Hot Tuna", album: "Burgers").shows.isEmpty)
    }
}
