import Testing
@testable import ShowKit

/// Second copies that names alone don't give away, told by the lengths of their songs.
private let lengths = [312.4, 245.1, 498.7, 187.3, 623.9, 274.6]
private func folder(_ name: String, _ seconds: [Double], ext: String = "flac") -> [InputFile] {
    seconds.enumerated().map { i, s in
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(s * 44100); a.codec = ext == "flac" ? .flac : .mp3
        return InputFile(path: "\(name)/0\(i + 1).\(ext)", size: Int64(s * 1000) + Int64(name.utf8.count), audio: a)
    }
}
private let first = folder("Shows/Little Feat 1973-07-19", lengths)

struct CopyTests {
    @Test(arguments: ["Incoming/New Folder", "Incoming/Little Feat live", "Incoming/cd rip 7"])
    func aCopyWithoutADate(_ name: String) {
        let s = Sorter.sort(first + folder(name, lengths.map { $0 + 0.05 })).shows
        #expect(s.count == 1 && s[0].duplicates.count == 1 && s[0].date.value?.text == "1973-07-19")
    }

    @Test func aCopyUnderAnotherDayIsAskedAbout() {
        let s = Sorter.sort(first + folder("Incoming/Little Feat 1974-02-01", lengths)).shows
        #expect(s.count == 1 && s[0].date.certainty == .unsure && s[0].questions.contains { $0.topic == .date && $0.choices.count == 2 })
    }

    @Test func filesInAnotherOrder() {
        #expect(Sorter.sort(first + folder("Incoming/New Folder", lengths.reversed())).shows.count == 1)
    }

    @Test func almostTheSameLengthsAreAQuestion() {
        for other in [lengths.map { $0 + 0.9 }, [lengths[0], lengths[1] + lengths[2]] + lengths[3...]] {
            let s = Sorter.sort(first + folder("Incoming/Little Feat 1973-07-19", other)).shows
            #expect(s.count == 2 && s.count { $0.questions.contains { $0.topic == .duplicate } } == 1, "\(s.map(\.questions))")
        }
    }

    @Test func anotherTapersNightIsNot() {
        let s = Sorter.sort(first + folder("Incoming/Little Feat 1973-07-19", zip(lengths, [2.0, -3, 1, 4, -2, 6]).map { $0 + $1 })).shows
        #expect(s.count == 2 && !s.contains { $0.questions.contains { $0.topic == .duplicate } } && s[0].otherSources.count == 1)
    }

    @Test func filesCutToOneLengthProveNothing() {
        let cut = [Double](repeating: 300, count: 8)
        #expect(Sorter.sort(folder("Shows/Little Feat 1973-07-19", cut) + folder("Shows/Hot Tuna 1971-07-03", cut)).shows.count == 2)
    }

    @Test func aReaderCantHear() throws {
        let files = first + folder("Incoming/Little Feat 1973-07-19", lengths.map { $0 + 0.9 })
        var s = try #require(Sorter.sort(files).shows.first)
        s.band.certainty = .sure; s.date.certainty = .sure; s.place.certainty = .sure; s.order = .sure
        for i in s.tracks.indices { s.tracks[i].title.certainty = .sure }
        s.questions = [Question(.duplicate, "Is this a second copy?")]
        #expect(!s.isSorted && Lookup.request(for: s, in: files) == nil)
        s.questions.append(Question(.band, "Who?"))
        #expect(Lookup.request(for: s, in: files) != nil)
    }
}
