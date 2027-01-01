import Testing
@testable import ShowKit

private func audio(_ paths: [String], artists: [String]? = nil) -> [InputFile] {
    paths.enumerated().map { n, p in
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 31) * 44100; a.audioHash = "\(n)"; a.tags.artist = artists?[n]
        return InputFile(path: "Shelf/\(p).flac", size: Int64(n), audio: a)
    }
}

struct LookupSplitTests {
    /// The sorter's one show, told by the reader that it is several. nil: not split.
    private func split(_ paths: [String], page: String? = nil, _ contains: LookupReply.Contains = .severalShows, pagePath: String = "info.txt", artists: [String]? = nil, folder: String = "box 3", reply: LookupReply = .init()) throws -> [SortedShow]? {
        let paths = paths.map { $0.hasPrefix("box 3/") ? folder + $0.dropFirst(5) : $0 }, files = audio(paths, artists: artists) + (page.map { [InputFile(path: "Shelf/\(folder)/\(pagePath)", size: 9, text: Array($0.utf8))] } ?? []), sound = files.filter { $0.audio != nil }
        // As one show, whatever the sorter itself would say.
        let show = SortedShow(id: "x", band: .unknown, date: .unknown, place: .unknown, tracks: sound.enumerated().map { SortedTrack(number: $0 + 1, title: .unknown, file: $1.path) },
                              order: .likely, folders: ["Shelf/\(folder)"], textFile: page.map { _ in "Shelf/\(folder)/\(pagePath)" })
        let request = try #require(Lookup.anyRequest(for: show, in: files))
        var reply = reply; reply.contains = contains
        return Lookup.split(reply, show, request: request, in: files)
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

    private let night = LookupReply(date: .init("1994-07-19", .stated, quote: "July 19th, 1994"), place: .init(venue: "Ebbets Field", city: "Denver", region: "CO", .stated, quote: "Ebbets Field, Denver, CO"))
    /// The day holds for every file, and "early" and "late" still tell the two apart.
    @Test(arguments: [("early_ 4, late_ 5", ["early", "late"]), ("show1- 4, show2- 4", ["early", "late"]), ("1st show/ 4, 2nd show/ 4", ["early", "late"])])
    func whatTheReplySaysReachesEachPart(_ layout: String, _ times: [String]) throws {
        let s = try #require(try split(paths(layout), page: "recorded July 19th, 1994 by Ned\nat Ebbets Field, Denver, CO, both shows, which were sold out\n", reply: night))
        #expect(s.map(\.showOfDay) == times && Set(s.map(\.id)).count == 2)
        #expect(s.allSatisfy { $0.date.value == ShowDate(1994, 7, 19) && $0.date.certainty > .unsure && $0.place.value?.venue == "Ebbets Field" && $0.place.certainty > .unsure }, "\(s.map(\.date)) \(s.map(\.place))")
        #expect(!s.contains { $0.questions.contains { [.date, .venue, .grouping].contains($0.topic) } })
    }
    /// Without anything to tell the parts apart, the day would make two shows look like one.
    @Test func aDayAloneIsNotCarried() throws {
        for (layout, page) in [("river 4, lake 4", "Ebbets Field, Denver, CO, July 19th, 1994"), ("show1- 4, show2- 4, show3- 4", "Ebbets Field, Denver, CO, July 19th, 1994")] {
            let s = try #require(try split(paths(layout), page: page, reply: night))
            #expect(s.allSatisfy { $0.date.certainty == .unsure && $0.place.value?.venue == "Ebbets Field" }, "\(layout) \(s.map(\.date))")
        }
        // Each has its own night. A day for both is none of theirs.
        let t = try #require(try split(paths("x1994-07-20t 4, x1994-07-21t 4"), page: "July 19th, 1994", reply: night))
        #expect(t.map(\.date.value?.day) == [20, 21])
        // What no text bears out isn't carried: it would be one guess counted twice.
        var guess = night; guess.date?.basis = .guess; guess.place?.basis = .guess
        let g = try #require(try split(paths("early_ 4, late_ 5"), reply: guess))
        #expect(g.allSatisfy { $0.date.value == nil && $0.place.value == nil } && g.map(\.showOfDay) == ["early", "late"])
    }

    /// a01 … and b01 … are sides, unless the folder names two bands and each side goes by one of them.
    @Test func sidesOfTwoBandsAreTwoShows() throws {
        let p = paths("a 4, b 3"), both = "Wilco & Hot Tuna 1994-07-20", tags = Array(repeating: "Wilco", count: 4) + Array(repeating: "Hot Tuna", count: 3)
        let s = try #require(try split(p, page: "late show\n", artists: tags, folder: both))
        #expect(s.map(\.band.value) == ["Wilco", "Hot Tuna"] && s.map(\.tracks.count) == [4, 3] && s.allSatisfy { $0.showOfDay == nil && $0.date.certainty > .unsure })
        let named = (1...4).map { "box 3/a0\($0) Wilco - Long Road \($0)" } + (1...3).map { "box 3/b0\($0) Hot Tuna - Tin Roof \($0)" }
        #expect(try split(named, folder: both)?.map(\.band.value) == ["Wilco", "Hot Tuna"])
        // Nothing says whose each side is; or one band on both; or a guest here and there
        #expect(try split(p, folder: both) == nil && split(p, artists: Array(repeating: "Wilco", count: 7), folder: both) == nil)
        #expect(try split(p, artists: ["Wilco", "Hot Tuna", "Wilco", "Hot Tuna", "Wilco", "Hot Tuna", "Wilco"], folder: both) == nil && split(p, artists: tags) == nil)
    }
    /// The sorter alone doesn't divide them, and doesn't pick one of the two either.
    @Test func sidesOfTwoBandsAreAskedAbout() throws {
        let files = audio((1...4).map { "Wilco & Hot Tuna 1994-07-20/a0\($0)" } + (1...4).map { "Wilco & Hot Tuna 1994-07-20/b0\($0)" }, artists: Array(repeating: "Wilco", count: 4) + Array(repeating: "Hot Tuna", count: 4))
        let s = Sorter.sort(files).shows
        #expect(s.allSatisfy { $0.band.certainty == .unsure && !$0.isSorted && $0.questions.contains { $0.topic == .grouping } } || Set(s.compactMap(\.band.value)) == ["Wilco", "Hot Tuna"], "\(s)")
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
