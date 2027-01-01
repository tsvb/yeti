import Testing
@testable import ShowKit

/// Two acts in one folder: nobody is told that all of it is one band's.
struct SeveralActsTests {
    private func sort(_ names: [(String, String?)], _ page: String?) -> SortedShow? {
        let files = names.enumerated().map { n, f in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(210 + n * 17) * 44100; a.tags.artist = f.1; return InputFile(path: "Lantern Fair 1991-04-11/\(f.0).flac", size: Int64(n + 1), audio: a) }
        return Sorter.sort(files + (page.map { [InputFile(path: "Lantern Fair 1991-04-11/notes.txt", size: 9, text: Array($0.utf8))] } ?? [])).shows.first
    }
    private func asks(_ s: SortedShow?) -> Bool { s.map { $0.questions.contains { $0.topic == .grouping } && $0.band.certainty <= .unsure } ?? false }

    @Test func eachActHasNumbersOfItsOwn() {
        #expect(asks(sort([("QUARRY 1 Long Road", nil), ("QUARRY 2 Weather", nil), ("QUARRY 3 Harbor", nil), ("TIN OWLS 1 Sleeper", nil), ("TIN OWLS 2 Kite", nil)], nil)))
        #expect(asks(sort([("Town Hall", nil), ("Town Hall 2", nil), ("Town Hall 3", nil), ("Mill Chapel", nil), ("Mill Chapel 2", nil)], nil)))
        #expect(asks(sort([("01 Quarry - Long Road", nil), ("02 Quarry - Weather", nil), ("03 Tin Owls - Sleeper", nil), ("04 Tin Owls - Kite", nil)], nil)))
    }

    @Test func theTagsOrTheSidesNameThem() {
        #expect(asks(sort([("a1 Long Road", "Quarry"), ("a2 Weather", "Quarry"), ("b1 Sleeper", "Tin Owls"), ("b2 Kite", "Tin Owls")], nil)))
        #expect(asks(sort([("side A", nil), ("side B", nil)], "Lantern Fair, April 11 1991\n\nSeite A: QUARRY\nLong Road, Weather, Harbor\n\nSeite B: TIN OWLS (on before them)\nSleeper, Kite, Ladder\n")))
    }

    @Test func oneActIsLeftAlone() {
        #expect(!asks(sort([("CD1 01 Long Road", nil), ("CD1 02 Weather", nil), ("CD2 01 Sleeper", nil), ("CD2 02 Kite", nil)], nil)))
        #expect(!asks(sort([("a1 Long Road", "Quarry"), ("a2 Weather", "Quarry"), ("b1 Sleeper", "Quarry feat. Ann Lee"), ("b2 Kite", "Quarry feat. Ann Lee")], nil)))
        #expect(!asks(sort([("a1", nil), ("a2", nil), ("b1", nil)], "Quarry, April 11 1991\n\nSide A: Long Road, Weather, Harbor\nSide B: Sleeper, Kite\n")))
    }

    @Test(arguments: [("Side B - TIN OWLS (on before them)", "b", "TIN OWLS"), ("a = Quarry, opened", "a", "Quarry"), ("Archivos T: LOS FAROLES", "t", "LOS FAROLES")])
    func aLabelNamesTheAct(_ l: String, _ label: String, _ name: String) {
        let r = Draft.labelledAct(l)
        #expect(r?.label == label && r?.name == name)
    }

    @Test(arguments: ["Side A: 45 min", "Side B: blank", "Side A: Long Road, Weather, Harbor", "Side A: Set One", "a lot of noise", "Tape 2 master"])
    func aLabelNamesNoAct(_ l: String) { #expect(Draft.labelledAct(l) == nil) }
}
