import Testing
@testable import ShowKit

/// Signs that a name is worth a question, though the table would state it.
private func sorted(_ folder: String, page: String? = nil, album: String? = nil) -> SortedShow? {
    let files = (1...4).map { n -> InputFile in
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 31) * 44100; a.tags.album = album
        return InputFile(path: "Tapes/\(folder)/0\(n).flac", size: Int64(n), audio: a)
    }
    return Sorter.sort(files + (page.map { [InputFile(path: "Tapes/\(folder)/info.txt", size: 9, text: Array($0.utf8))] } ?? [])).shows.first
}
private let songs = "\n1. Long Road\n2. Two Trains\n3. Juliette\n4. Dixie Chicken\n"

struct SecondLookTests {
    @Test(arguments: ["[Artist] ", "Artist | ", "[Artist/Band] "])
    func aLabelAgainstAFolderCodeIsAsked(_ label: String) throws {
        func show(_ who: String) throws -> SortedShow { try #require(sorted("wilco1994-07-19", page: "Transfer notes\n\(label)\(who)\nDate: 1994-07-19\nVenue: Ebbets Field, Denver, CO\n\(songs)")) }
        let s = try show("The Harbor Singers")
        #expect(s.band.value == "The Harbor Singers" && s.band.certainty == .unsure && s.questions.map(\.topic) == [.band])
        #expect(try show("Wilco").isSorted && show("Wilco with Nels Cline").band.value == "Wilco")
    }

    @Test(arguments: ["Artist/Band: ", "Artist(s): ", "Artist: "])
    func aLabelWeReadWins(_ label: String) throws {
        #expect(try #require(sorted("wilco1994-07-19", page: "Transfer notes\n\(label)The Harbor Singers\nDate: 1994-07-19\nVenue: Ebbets Field, Denver, CO\n\(songs)")).band.value == "The Harbor Singers")
    }

    @Test func folderAndAlbumInDifferentTownsAreAsked() throws {
        let s = try #require(sorted("Wilco 1994-07-19 Ebbets Field, Denver, CO", album: "1994-07-19 The Fillmore, San Francisco, CA"))
        #expect(s.place.certainty == .unsure && s.questions.contains { $0.topic == .venue && $0.choices.count == 2 })
        #expect(try #require(sorted("Wilco 1994-07-19 Ebbets Field, Denver, CO", album: "Ebbets Field, Denver 1994-07-19")).place.certainty > .unsure)
    }

    @Test func aTitleOrAnUnknownTownIsNoCertainPlace() throws {
        let s = try #require(sorted("Wilco 1994-07-19 Midnight Parade", album: "Midnight Parade"))
        #expect(s.place.certainty == .unsure)
        #expect(Draft.isTown("Denver") && Draft.isTown("Bochum") && !Draft.isTown("Smalltown"))
    }

    @Test(arguments: [("This was the second show of the evening.", "late"), ("1994-07-19 (2nd show of the night)", "late"), ("This is the early show that night", "early"), ("The second show of the night is missing.", nil),
                      ("Second show of the tour", nil), ("Early show of the night and late show of the night", nil), ("They opened the second show with Juliette", nil)] as [(String, String?)])
    func theNoteSaysWhichShowOfTheNight(_ line: String, _ day: String?) { #expect(Draft.showTold([line]) == day) }

    @Test func aSecondShowIsMarkedLate() throws {
        #expect(try #require(sorted("Wilco 1994-07-19", page: "Wilco\nEbbets Field, Denver, CO\n1994-07-19\nThis was the second show of the evening.\n\(songs)")).showOfDay == "late")
    }
}
