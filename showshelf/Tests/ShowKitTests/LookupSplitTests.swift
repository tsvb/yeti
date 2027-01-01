import Testing
@testable import ShowKit

private func audio(_ paths: [String]) -> [InputFile] {
    paths.enumerated().map { n, p in
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 31) * 44100; a.audioHash = "\(n)"
        return InputFile(path: "Shelf/\(p).flac", size: Int64(n), audio: a)
    }
}

struct LookupSplitTests {
    /// The sorter's one show, told by the reader that it is several. nil: not split.
    private func split(_ paths: [String], page: String? = nil, _ contains: LookupReply.Contains = .severalShows, pagePath: String = "info.txt") throws -> [SortedShow]? {
        let files = audio(paths) + (page.map { [InputFile(path: "Shelf/box 3/\(pagePath)", size: 9, text: Array($0.utf8))] } ?? []), sound = files.filter { $0.audio != nil }
        // As one show, whatever the sorter itself would say.
        let show = SortedShow(id: "x", band: .unknown, date: .unknown, place: .unknown, tracks: sound.enumerated().map { SortedTrack(number: $0 + 1, title: .unknown, file: $1.path) },
                              order: .likely, folders: ["Shelf/box 3"], textFile: page.map { _ in "Shelf/box 3/\(pagePath)" })
        let request = try #require(Lookup.anyRequest(for: show, in: files))
        return Lookup.split(LookupReply(contains: contains), show, request: request, in: files)
    }

    /// "river 8": river01 … river08
    private func paths(_ layout: String) -> [String] {
        splitOn(", ", layout).flatMap { part in
            let i = part.lastIndex(of: " ")!
            return (1...Int(part[part.index(after: i)...])!).map { "box 3/\(part[..<i])0\($0)" }
        }
    }

    @Test(arguments: ["river 8, lake 7", "Wilco  5, Los Lobos  6", "Denver/ 4, Boulder/ 5", "early/ 4, late/ 5", "early_ 4, late_ 5", "show1- 4, show2- 4", "1st show/ 4, 2nd show/ 4",
                      "wilco1994-07-19t 4, wilco1994-07-20t 4", "1994-07-19/d1t 4, 1994-07-20/d1t 2, 1994-07-20/d2t 2", "mk94-07-19d1t 3, mk94-07-19d2t 3, mk94-07-21d1t 3"])
    func twoShowsAreSplit(_ layout: String) throws {
        let p = paths(layout), s = try #require(try split(p))
        #expect(s.count == 2 && s.map(\.tracks.count).reduce(0, +) == p.count && !s.contains { $0.questions.contains { $0.topic == .grouping } })
        #expect(try split(p, .oneShow) == nil && split(p, .notAShow) == nil)
    }

    @Test(arguments: ["d1t 8, d2t 7", "CD1/ 8, CD2/ 7", "disc one/ 8, disc two/ 7", "set 1/ 8, set 2/ 7", "s1t 8, s2t 7", "Side A/ 4, Side B/ 4", "A 4, B 4", "a- 4, b- 4", "1- 4, 2- 4", "reel1_ 4, reel2_ 4",
                      "tape I  4, tape II  4", "first set  4, second set  4", "acoustic  4, electric  4", "river 8, encore 3", "vol1  4, vol2  4", " 9", "TAPE 3", "river 5, lake 2",
                      "wilco_d1_ 5, wilco_d2_ 5", "1994-07-19 disc 1/ 4, 1994-07-19 disc 2/ 4"])
    func oneShowStaysWhole(_ layout: String) throws { #expect(try split(paths(layout)) == nil) }

    @Test func aTitleOrAnOddCountTellsNothing() throws {
        #expect(try split(["box 3/01 Early Morning Rain", "box 3/02 Late in the Evening", "box 3/03 Too Late"]) == nil)
        #expect(try split(paths("river 5") + ["box 3/lake06", "box 3/lake07", "box 3/lake08"]) == nil)
    }

    /// One page over both: what it says can't be both shows'.
    @Test func aSharedPageSettlesNeither() throws {
        let page = "Wilco\n1994-07-19\nEbbets Field, Denver, CO\n\n1. Long Road\n2. Two Trains\n3. Juliette\n4. Dixie Chicken\n"
        let s = try #require(try split(paths("river 4, lake 4"), page: page))
        #expect(s.allSatisfy { $0.band.value == "Wilco" && $0.date.certainty == .unsure && !$0.isSorted })
        #expect(s.allSatisfy { $0.tracks.allSatisfy { $0.title.certainty == .unsure } })
        // Each has its own night in its files' names.
        let t = try #require(try split(paths("wilco1994-07-19t 4, wilco1994-07-20t 4"), page: page))
        #expect(t.map(\.date.value?.day) == [19, 20] && t[0].date.certainty > .unsure, "\(t.map(\.date)) \(t.map(\.questions))")
    }

    /// Two bands on one night: no question about the day, and each part has its own band.
    @Test func twoBandsMayShareTheNight() throws {
        for (layout, line) in [("wilco 4, hottuna 3", "Wilco, Hot Tuna"), ("ht 3, wil 4", "Wilco with Hot Tuna")] {
            let s = try #require(try split(paths(layout), page: line + "\n1994-07-19\nEbbets Field, Denver, CO\n"))
            #expect(Set(s.compactMap(\.band.value)) == ["Wilco", "Hot Tuna"] && s.allSatisfy { $0.date.certainty > .unsure && !$0.questions.contains { $0.topic == .date } }, "\(layout) \(s.map(\.band))")
        }
    }

    @Test func aPageWithOneShowsNameIsItsOwn() throws {
        let page = "Wilco\n1994-07-19\nEbbets Field, Denver, CO\n\n1. Long Road\n2. Two Trains\n3. Juliette\n4. Dixie Chicken\n"
        let s = try #require(try split(paths("river 4, lake 4"), page: page, pagePath: "river.txt"))
        #expect(s[0].date.value == ShowDate(1994, 7, 19) && s[0].date.certainty > .unsure && s[0].tracks[0].title.value == "Long Road")
        #expect(s[1].date.value == nil && !s[1].isSorted)
    }

    /// Whatever the folder looks like, only the reader's word divides it: neither another word nor the merge alone.
    @Test func onlyTheReadersWordDivides() throws {
        for layout in ["river 8, lake 7", "early/ 4, late/ 5", "wilco1994-07-19t 4, wilco1994-07-20t 4"] {
            let p = paths(layout), files = audio(p)
            #expect(try split(p) != nil && split(p, .oneShow) == nil && split(p, .notAShow) == nil, "\(layout)")
            for show in Sorter.sort(files).shows {
                guard let request = Lookup.anyRequest(for: show, in: files) else { continue }
                for word in [LookupReply.Contains.oneShow, .severalShows, .notAShow] {
                    #expect(Lookup.merge(LookupReply(contains: word), into: show, request: request).tracks.map(\.file) == show.tracks.map(\.file))
                }
            }
        }
    }
}
