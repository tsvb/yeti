import Foundation
import Testing
@testable import ShowKit
@testable import showsort

private func audio(_ path: String, _ n: Int, artist: String? = nil) -> InputFile {
    var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(195 + n * 13) * 44100; a.audioHash = "h\(n)"; a.tags.artist = artist
    return InputFile(path: path, size: Int64(4000 + n), audio: a)
}
private func folders(_ list: [(String, Int)], _ texts: [String: String] = [:]) -> [InputFile] {
    var n = 0
    let songs = list.flatMap { f, count in (1...count).map { t in n += 1; return audio("\(f)/0\(t).flac", n) } }
    return songs + texts.sorted { $0.key < $1.key }.map { InputFile(path: $0.key, size: 9, text: Array($0.value.utf8)) }
}
private func paths(_ s: SortedShow) -> Set<String> { Set(s.tracks.map(\.file)) }
private func withoutOrigins(_ r: SortResult) -> SortResult { var r = r; for i in r.shows.indices { r.shows[i].origin = nil; r.shows[i].questions.removeAll { $0.topic == .grouping } }; return r }

/// What the listener says about joining and dividing goes before every rule, and every show says what can be undone.
struct ChoiceTests {
    private let discs = folders([("Quarry Lights 1987-10-03/CD1", 3), ("Quarry Lights 1987-10-03/CD2", 4)], ["Quarry Lights 1987-10-03/CD2/notes.txt": "Quarry Lights\nOctober 9, 1987\n"])

    @Test func aShowOfTwoFoldersSaysSo() throws {
        let s = Sorter.sort(discs).shows
        #expect(s.count == 1)
        let o = try #require(s[0].origin)
        #expect(o.kind == .joined && o.parts.map(\.count) == [3, 4])
        #expect(Sorter.sort(folders([("Quarry Lights 1987-10-03", 5)])).shows.map(\.origin) == [nil])
    }

    @Test func itComesApartAndGoesBackTogether() throws {
        let first = Sorter.sort(discs), o = try #require(first.shows.first?.origin)
        let apart = Sorter.sort(discs, keepApart: [o.parts])
        #expect(apart.shows.map { paths($0) } == o.parts.map(Set.init))
        #expect(apart.shows.allSatisfy { $0.origin == ShowOrigin(.divided, parts: o.parts) })
        // A note beside one disc's files is about that disc alone.
        #expect(apart.shows[0].textFile == nil && apart.shows[1].textFile != nil)
        #expect(withoutOrigins(Sorter.sort(discs, keepTogether: [o.parts])) == withoutOrigins(first))
    }

    @Test func aFolderOfTwoNightsBecomesOneShowAndTwoAgain() throws {
        let files = (1...3).map { audio("gate tapes/Quarry Lights 1987-10-03 t0\($0).flac", $0) } + (1...4).map { audio("gate tapes/Quarry Lights 1987-10-04 t0\($0).flac", $0 + 10) }
        let first = Sorter.sort(files), o = try #require(first.shows.first?.origin)
        #expect(first.shows.count == 2 && o.kind == .divided && first.shows[1].origin == o)
        let one = Sorter.sort(files, keepTogether: [o.parts]).shows
        #expect(one.count == 1 && one[0].tracks.map(\.file) == files.map(\.path) && one[0].origin?.kind == .joined)
        #expect(withoutOrigins(Sorter.sort(files, keepApart: [o.parts])) == withoutOrigins(first))
    }

    @Test func theQuestionIsSettledEitherWay() throws {
        // Nothing says whether these are two parts of one evening.
        let files = folders([("Box/hilltop A", 3), ("Box/hilltop B", 4)])
        func asks(_ r: SortResult) -> Bool { r.shows.contains { $0.questions.contains { $0.topic == .grouping } } }
        let first = Sorter.sort(files), o = try #require(first.shows.first?.origin)
        #expect(asks(first) && o.kind == .divided && o.parts.count == 2)
        let together = Sorter.sort(files, keepTogether: [o.parts]), apart = Sorter.sort(files, keepApart: [o.parts])
        #expect(together.shows.count == 1 && !asks(together))
        #expect(apart.shows.count == 2 && !asks(apart))
    }

    @Test func aFolderThatMayBeTwoShowsOffersItsParts() throws {
        let files = (1...3).map { audio("Mill Fair 1987-10-03/0\($0) Song \($0).flac", $0, artist: "Quarry Lights") } + (4...6).map { audio("Mill Fair 1987-10-03/0\($0) Song \($0).flac", $0, artist: "Tin Owls") }
        let s = try #require(Sorter.sort(files).shows.first)
        #expect(s.questions.contains { $0.topic == .grouping } && s.origin?.kind == .joined && s.origin?.parts.map(\.count) == [3, 3])
        let two = Sorter.sort(files, keepApart: [s.origin!.parts]).shows
        #expect(two.map(\.band.value) == ["Quarry Lights", "Tin Owls"])
    }

    @Test func newFilesGoWithTheirNeighbors() throws {
        let parts = try #require(Sorter.sort(discs).shows.first?.origin).parts
        let more = discs + [audio("Quarry Lights 1987-10-03/CD2/05.flac", 50), audio("Quarry Lights 1987-10-03/CD3/01.flac", 51), audio("Quarry Lights 1987-10-03/CD3/02.flac", 52)]
        #expect(Sorter.sort(more, keepApart: [parts]).shows.map(\.tracks.count) == [3, 7])
        #expect(Sorter.sort(more, keepTogether: [parts]).shows.map(\.tracks.count) == [10])
        // One part is gone: there is nothing left to keep apart.
        let less = discs.filter { !$0.path.contains("CD1") }
        #expect(Sorter.sort(less, keepApart: [parts]) == Sorter.sort(less))
    }

    @Test func partsAreNoCopiesOfAWholeThatLiesBesideThem() throws {
        let files = discs + discs.filter { $0.audio != nil }.enumerated().map { n, f in var g = f; g.path = "car/all of it/0\(n + 1).flac"; return g }
        let parts = try #require(Sorter.sort(files).shows.first { $0.origin?.kind == .joined }?.origin).parts
        let r = Sorter.sort(files, keepApart: [parts])
        for p in parts { #expect(r.shows.contains { paths($0) == Set(p) }) }
    }

    @Test func otherShowsAreLeftAsTheyAre() throws {
        let other = folders([("Tin Owls 1990-02-11 Mill Hall, Hobart", 5), ("Tin Owls 1990-02-12 Mill Hall, Hobart", 5)]).map { f in var g = f; g.audio?.audioHash = "x" + f.path; return g }
        let parts = try #require(Sorter.sort(discs).shows.first?.origin).parts
        func others(_ r: SortResult) -> [SortedShow] { withoutOrigins(r).shows.filter { $0.folders[0].hasPrefix("Tin") } }
        #expect(others(Sorter.sort(discs + other, keepApart: [parts])) == others(Sorter.sort(discs + other)))
    }

    /// Every show of the practice folders that was joined or divided, undone and put back
    @Test func everyUndoCanBeUndone() throws {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Corpus")
        var tried = 0
        for url in try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) where ["sorter-", "layouts-", "messy-"].contains(where: url.lastPathComponent.hasPrefix) {
            for c in try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: url)).cases {
                let files = c.files.map(\.input), first = Sorter.sort(files)
                for o in Set(first.shows.compactMap(\.origin)) {
                    tried += 1
                    let other = o.kind == .joined ? Sorter.sort(files, keepApart: [o.parts]) : Sorter.sort(files, keepTogether: [o.parts])
                    let holders = o.parts.map { part in other.shows.indices.filter { !paths(other.shows[$0]).isDisjoint(with: part) } }
                    #expect(holders.allSatisfy { $0.count == 1 } && Set(holders.joined()).count == (o.kind == .joined ? o.parts.count : 1), "\(c.name)")
                    let back = o.kind == .joined ? Sorter.sort(files, keepTogether: [o.parts]) : Sorter.sort(files, keepApart: [o.parts])
                    #expect(withoutOrigins(back) == withoutOrigins(first), "\(c.name)")
                }
            }
        }
        #expect(tried >= 100, "Too few to prove anything: \(tried)")
        print("undone and put back:", tried)
    }
}
