import Testing
@testable import ShowKit

/// The tables are found by hash, so these also prove that the maker's keys and the engine's are the same.
@Suite struct NameTableTests {
    @Test func bandsAreFoundHoweverTheyAreWritten() {
        #expect(NameTables.band(key: Gazetteer.bandKey("The Rolling Stones")) != nil)
        #expect(NameTables.band(key: Gazetteer.bandKey("ROLLING  STONES")) != nil)
        #expect(NameTables.band(key: Gazetteer.bandKey("Sigur R\u{F3}s")) != nil)
        #expect(NameTables.band(key: Gazetteer.bandKey("The Quizzical Lantern Bureau")) == nil)
        #expect(NameTables.band(key: "") == nil)
    }

    @Test func townsAnswerToTheirNamesInOtherLanguages() throws {
        let cologne = try #require(NameTables.towns(key: foldKey("Cologne")).first)
        #expect(cologne.country == "Germany")
        #expect(NameTables.townIDs(key: foldKey("K\u{F6}ln")).contains(cologne.id))
        #expect(NameTables.towns(key: foldKey("Portland")).contains { $0.region == "ME" })
        #expect(NameTables.towns(key: foldKey("Portland")).first?.region == "OR")
        #expect(NameTables.town(9_999_999).name.isEmpty)
    }

    @Test func songsBelongToTheirBands() {
        #expect(NameTables.title(key: foldKey("Paint It Black"), band: Gazetteer.bandKey("The Rolling Stones")) == .theirs)
        #expect(NameTables.title(key: foldKey("Paint It Black"), band: Gazetteer.bandKey("Sigur R\u{F3}s")) == .someones)
        #expect(NameTables.title(key: foldKey("Seven Crooked Marmalade Ladders"), band: nil) == .unknown)
    }

    /// What isn't a name is hardly ever taken for one.
    @Test func hashesDoNotCollide() {
        let hits = (0..<100_000).count { NameTables.band(key: "zq\($0)xv") != nil || !NameTables.rooms(key: "zq\($0)xv").isEmpty || NameTables.title(key: "zq\($0)xv", band: nil) != .unknown }
        #expect(hits < 4)
    }

    @Test func aRoomIsFoundBesideItsTown() throws {
        let h = try #require(RoomFinder(towns: [], band: nil).hits("the georgia theatre in Athens, Georgia").first)
        #expect(h.backing == .beside && h.town.region == "GA")
        #expect(RoomFinder(towns: [], band: nil).hits("egyptian theatre park city ut").first?.room == "egyptian theatre")
        // One word out of a longer name
        #expect(RoomFinder(towns: [], band: nil).hits("the Church of Oratoire Saint-Joseph, Montreal").allSatisfy { $0.room != "Saint-Joseph" })
    }

    private func sorted(_ folder: String, text: String) -> SortedShow? {
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = 240 * 44100
        return Sorter.sort((1...6).map { InputFile(path: "\(folder)/0\($0).flac", size: 1000 + Int64($0), audio: a) } + [InputFile(path: "\(folder)/info.txt", size: 100, text: Array(text.utf8))]).shows.first
    }

    @Test func aRoomInTheTextBecomesTheVenue() throws {
        let show = try #require(sorted("lantern bureau 2002-03-03", text: "Lantern Bureau\negyptian theatre park city ut\nMarch 3, 2002\n"))
        #expect(show.place.value?.venue?.lowercased() == "egyptian theatre")
        #expect(show.place.value?.region == "UT")
    }

    @Test func aDoubtedRoomIsNotStated() throws {
        let show = try #require(sorted("lantern bureau 1994-10-07", text: "Lantern Bureau\nEugene, OR - WOW Hall??? not sure\nOctober 7, 1994\n"))
        #expect(show.place.value?.venue == nil || show.place.certainty == .unsure)
    }
}
