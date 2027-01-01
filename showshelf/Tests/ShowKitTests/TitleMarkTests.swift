import Testing
@testable import ShowKit

/// What stands in front of a song's name and is none of it.
struct TitleMarkTests {
    private func sort(_ folder: String, _ names: [String]) -> SortedShow? {
        Sorter.sort(names.enumerated().map { n, f in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(210 + n * 17) * 44100; return InputFile(path: "\(folder)/\(f).flac", size: Int64(n + 1), audio: a) }).shows.first
    }

    @Test func aCassetteDecksCounterGivesTheOrder() throws {
        let s = try #require(sort("Lantern Fair 1981-04-11", ["B000 Tin Roof", "A000 Long Road", "A126 Weather", "B214 Sleeper", "A341 Harbor"]))
        #expect(s.tracks.map(\.title.value) == ["Long Road", "Weather", "Harbor", "Tin Roof", "Sleeper"] && s.order > .unsure, "\(s.tracks.map(\.title.value))")
    }

    @Test(arguments: ["트랙", "Трек ", "トラック"])
    func aTrackIsCalledSoInOtherScripts(_ word: String) throws {
        let s = try #require(sort("Lantern Fair 1981-04-11", ["\(word)1 Long Road", "\(word)2", "\(word)3 Harbor"]))
        #expect(s.tracks.map(\.title.value) == ["Long Road", nil, "Harbor"])
    }

    @Test func theWordForAnEncoreIsNoPartOfTheSong() {
        func read(_ t: [String]) -> [String] { Songs.encores(t).map(\.1) }
        #expect(read(["Long Road", "Weather", "Harbor", "Bis - Long Road"]) == ["Long Road"] && read(["Long Road", "Weather", "EC1 Harbor", "EC2 Sleeper"]) == ["Harbor", "Sleeper"] && read(["Long Road", "Weather", "Harbor", "アンコール Sleeper"]) == ["Sleeper"])
        #expect(read(["Long Road", "Weather", "Harbor", "Encore Une Fois"]).isEmpty && read(["Bis - Long Road", "Weather", "Harbor"]).isEmpty && read(["Long Road", "Weather", "Harbor", "Bis Bald"]).isEmpty)
    }
}
