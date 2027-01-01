import Testing
@testable import ShowKit

/// Values that were cut out of their line in the wrong place are asked about.
private func song(_ path: String, _ seconds: Int = 240) -> InputFile {
    var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(seconds) * 44100
    return InputFile(path: path, size: 9, audio: a)
}
private func note(_ path: String, _ text: String) -> InputFile { InputFile(path: path, size: 9, text: Array(text.utf8)) }

struct MalformedTests {
    @Test func aTotalIsNoSong() throws {
        func last(_ line: String, file seconds: Int) throws -> SortedTrack {
            let page = "Wilco\n1996-10-13\nCain's Ballroom, Tulsa, OK\n\n0:00  Copper Wire\n7:10  Slow Ferry\n16:40  Tin Roof Waltz\n27:05  Blue Kitchen\n\(line)\n"
            return try #require(Sorter.sort([song("Wilco 1996-10-13/wilco.flac", seconds), note("Wilco 1996-10-13/wilco.txt", page)]).shows.first?.tracks.last)
        }
        let total = try last("Gesamt 45:17", file: 45 * 60 + 19), real = try last("40:02  Long Road", file: 45 * 60 + 19)
        #expect(total.title.certainty == .unsure && real.title.value == "Long Road" && real.title.certainty > .unsure)
    }

    @Test(arguments: ["10", "7.", "?? a slow one"]) func numbersAndMarksAreNoTitles(_ t: String) { #expect(Draft.isNumberOrMark(t)) }
    @Test(arguments: ["1999", "1949", "409", "25 or 6 to 4", "99 Problems", "4:33", "Who?"]) func theseAre(_ t: String) { #expect(!Draft.isNumberOrMark(t)) }

    @Test(arguments: ["au Cégep Marlow", "Festi Jazz de", "Coliseu do", "near Dunmore Hall", "клуб в"]) func cutOff(_ v: String) { #expect(Draft.isCutOff(v)) }
    @Test(arguments: ["De Oosterpoort", "On Broadway", "Zum Anker", "In the Venue", "The Drive In", "L'Olympia", "Teatro alla Scala", "At", "Chez Paulette", "Under the Bridge"]) func whole(_ v: String) { #expect(!Draft.isCutOff(v)) }

    /// "El Rey Theater/Calexico 10-12-08": the shelves are rooms, so "Wilco" may be one too.
    @Test func onAShelfOfRooms() throws {
        func band(_ other: String) throws -> Finding<String> {
            let all = (1...4).flatMap { [song("\(other)/0\($0) Long Road \($0).flac"), song("Wilco/3-21-09/0\($0) Slow Ferry \($0).flac", 200 + $0)] }
            return try #require(Sorter.sort(all).shows.first { $0.folders == ["Wilco/3-21-09"] }).band
        }
        let rooms = try band("El Rey Theater/Calexico 10-12-08"), bands = try band("Calexico/10-12-08 El Rey Theater")
        #expect(rooms.value == "Wilco" && rooms.certainty == .unsure && bands.certainty > .unsure)
    }

    @Test(arguments: ["Packed", "Najaar", "One Side", "uNK", "In Copper Lantern, back after a year", "Copper Lantern, second time there", "and the Choir in Mill Chapel", "Sleeper Ladder in der Stadthalle", "the Lantern here", "Copper Café na Dlouhé"])
    func whatStandsWhereARoomStands(_ v: String) { #expect(Draft.isNoRoom(v, band: "Sleeper Ladder")) }

    @Test(arguments: ["Copper Lantern", "Fox", "The Inn at Mill Creek", "Summer Hall", "Winterland", "Lantern Hall, Studio B", "Church in the Wildwood", "Spring Street Theatre", "013"])
    func aRoomStaysOne(_ v: String) { #expect(!Draft.isNoRoom(v, band: "Sleeper Ladder")) }
}
