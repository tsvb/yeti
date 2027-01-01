import Foundation
import Testing
@testable import ShowKit

private func audio(_ paths: [String], artists: [String]? = nil) -> [InputFile] {
    paths.enumerated().map { n, p in
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 31) * 44100; a.audioHash = "\(n)"; a.tags.artist = artists?[n]
        return InputFile(path: "Shelf/\(p).flac", size: Int64(n), audio: a)
    }
}

struct LookupSplitTests {
    private typealias R = LookupReply
    /// Two bands on one page over seven files that say nothing themselves.
    private let paths = (1...7).map { "box 3/0\($0)" }
    private let page = "Marlow Kites opened for Paper Lanterns\nFennimore Hall, Dunmore, 2 Nov 1991\n\nCopper Wire\nSlow Ferry\nTin Roof Waltz\n\nGlass Harbor\nPier Nine\nLow Tide\nLamplighter\n"
    private let day = R.Fact("1991-11-02", .stated, quote: "2 Nov 1991"), hall = R.Location(venue: "Fennimore Hall", city: "Dunmore", .stated, quote: "Fennimore Hall, Dunmore")
    private func band(_ name: String) -> R.Fact { .init(name, .stated, quote: name) }
    private var both: [R.Show] { [.init(files: [1, 2, 3], band: band("Marlow Kites"), date: day, place: hall), .init(files: [4, 5, 6, 7], band: band("Paper Lanterns"), date: day, place: hall)] }
    private var songs: [R.Song] { ["Copper Wire", "Slow Ferry", "Tin Roof Waltz", "Glass Harbor", "Pier Nine", "Low Tide", "Lamplighter"].enumerated().map { .init(file: $0 + 1, $1, .stated, quote: $1) } }

    /// As one show, whatever the sorter itself would say.
    private func whole(_ paths: [String], _ page: String) throws -> (show: SortedShow, request: LookupRequest, files: [InputFile]) {
        let files = audio(paths) + [InputFile(path: "Shelf/box 3/info.txt", size: 9, text: Array(page.utf8))], sound = files.filter { $0.audio != nil }
        let show = SortedShow(id: "x", band: Finding("Ned Farrow", .unsure), date: .unknown, place: .unknown, tracks: sound.enumerated().map { SortedTrack(number: $0 + 1, title: .unknown, file: $1.path) },
                              order: .likely, folders: ["Shelf/box 3"], textFile: "Shelf/box 3/info.txt", questions: [Question(.grouping, "Is this one show?")])
        return (show, try #require(Lookup.anyRequest(for: show, in: files)), files)
    }
    private func split(_ reply: R, _ paths: [String]? = nil, page: String? = nil) throws -> [SortedShow]? {
        let w = try whole(paths ?? self.paths, page ?? self.page)
        let parts = Lookup.split(reply, w.show, request: w.request, in: w.files)
        return parts?.map { part in
            let once = Lookup.merge(part.reply, into: part.show, request: part.request)
            #expect(Lookup.merge(part.reply, into: once, request: part.request) == once)
            return once
        }
    }

    @Test func eachShowGetsItsFilesAndItsFacts() throws {
        let s = try #require(try split(R(songs: songs, order: Array(1...7), contains: .severalShows, shows: both)))
        #expect(s.map(\.band.value) == ["Marlow Kites", "Paper Lanterns"] && s.map { $0.tracks.map(\.number) } == [[1, 2, 3], [1, 2, 3, 4]] && Set(s.map(\.id)).count == 2)
        #expect(s.allSatisfy { $0.date.value == ShowDate(1991, 11, 2) && $0.place.value?.venue == "Fennimore Hall" && $0.questions.isEmpty }, "\(s.map(\.questions))")
        #expect(s[1].tracks.map(\.title.value) == ["Glass Harbor", "Pier Nine", "Low Tide", "Lamplighter"])
    }

    /// What holds for every file may be said once.
    @Test func aFactForEveryFileReachesEachPart() throws {
        var times = both
        for i in 0..<2 { times[i].band = nil; times[i].date = nil; times[i].place = nil; times[i].showOfDay = ["early", "late"][i] }
        let s = try #require(try split(R(band: band("Marlow Kites"), date: day, place: hall, contains: .severalShows, shows: times)))
        #expect(s.map(\.showOfDay) == ["early", "late"] && s.allSatisfy { $0.band.value == "Marlow Kites" && $0.date.value?.day == 2 && $0.place.value?.city == "Dunmore" })
    }

    /// A guess, and a quote that was never sent, are only suggested; what nobody says is asked about.
    @Test func eachFactIsCheckedLikeAnyOther() throws {
        var shows = both
        shows[0].band = .init("Harbor Choir", .stated, quote: "Harbor Choir"); shows[1].band = .init("Paper Lanterns", .guess, quote: "Paper Lanterns"); shows[1].date = nil
        let s = try #require(try split(R(contains: .severalShows, shows: shows)))
        #expect(s.allSatisfy { !$0.isSorted && $0.band.certainty == .unsure })
        #expect(s.map { $0.questions.first { $0.topic == .band }?.choices.first } == ["Harbor Choir", "Paper Lanterns"])
        #expect(s[1].date.value == nil && s[1].questions.contains { $0.topic == .date })
    }

    /// One show in two places in the folder, whichever the reply names first
    @Test func theFilesMayLieAnywhereInTheFolder() throws {
        var shows = both; shows[0].files = [2, 4, 6]; shows[1].files = [1, 3, 5, 7]
        let s = try #require(try split(R(contains: .severalShows, shows: shows)))
        #expect(s.map { $0.tracks.map { String($0.file.suffix(7).prefix(2)) } } == [["01", "03", "05", "07"], ["02", "04", "06"]] && s[0].band.value == "Paper Lanterns")
    }

    /// Which band came first is open for the whole folder, and for neither part.
    @Test func eachPartHasItsOwnOrder() throws {
        func orders(_ paths: [String]) throws -> [Certainty] {
            var w = try whole(paths, page); w.show.order = .unsure
            return try #require(Lookup.split(R(contains: .severalShows, shows: both), w.show, request: w.request, in: w.files)).map { Lookup.merge($0.reply, into: $0.show, request: $0.request).order }
        }
        #expect(try orders((1...3).map { "box 3/KITES \($0) x\($0)" } + (1...4).map { "box 3/PL \($0) x\($0)" }) == [.likely, .likely])
        #expect(try orders(["kiwi", "apple", "plum", "pear", "fig", "lime", "date"].map { "box 3/" + $0 }) == [.unsure, .unsure])
    }

    @Test func onlyAWholeDivisionCounts() throws {
        func says(_ files: [[Int]], _ contains: R.Contains = .severalShows) throws -> Bool { try split(R(contains: contains, shows: files.map { .init(files: $0) })) != nil }
        #expect(try says([[1, 2, 3], [4, 5, 6, 7]]))
        for files in [[[1, 2, 3], [4, 5, 6]], [[1, 2, 3, 4], [4, 5, 6, 7]], [[1, 2, 3], [4, 5, 6, 8]], [[1, 2, 3, 4, 5, 6, 7]], [[1, 2, 3, 4, 5, 6, 7], []], [[0, 1, 2], [3, 4, 5, 6, 7]], []] { #expect(try !says(files), "\(files)") }
        #expect(try !says([[1, 2, 3], [4, 5, 6, 7]], .oneShow) && !says([[1, 2, 3], [4, 5, 6, 7]], .notAShow))
        // At most twelve
        let many = (1...13).map { "box 3/\($0 + 10)" }
        #expect(try split(R(contains: .severalShows, shows: (1...13).map { .init(files: [$0]) }), many) == nil)
    }

    /// A reply from before there was a list of shows: nothing is divided on a hunch, and the merge asks.
    @Test func withoutTheListTheListenerIsAsked() throws {
        let old = try JSONDecoder().decode(R.self, from: Data(#"{"version":1,"band":null,"date":null,"place":null,"songs":null,"order":null,"contains":"severalShows"}"#.utf8))
        let named = (1...4).map { "box 3/early_0\($0)" } + (1...3).map { "box 3/late_0\($0)" }, w = try whole(named, page)
        #expect(old.shows == nil && Lookup.split(old, w.show, request: w.request, in: w.files) == nil)
        let merged = Lookup.merge(old, into: w.show, request: w.request)
        #expect(merged.questions.contains { $0.topic == .grouping } && !merged.isSorted)
    }

    @Test func theMergeNeverDivides() throws {
        let w = try whole(paths, page), s = Lookup.merge(R(contains: .severalShows, shows: both), into: w.show, request: w.request)
        #expect(s.tracks.map(\.file) == w.show.tracks.map(\.file) && s.questions.contains { $0.topic == .grouping })
    }

    /// The sorter alone doesn't divide them, and doesn't pick one of the two either.
    @Test func sidesOfTwoBandsAreAskedAbout() throws {
        let files = audio((1...4).map { "Wilco & Hot Tuna 1994-07-20/a0\($0)" } + (1...4).map { "Wilco & Hot Tuna 1994-07-20/b0\($0)" }, artists: Array(repeating: "Wilco", count: 4) + Array(repeating: "Hot Tuna", count: 4))
        let s = Sorter.sort(files).shows
        #expect(s.allSatisfy { $0.band.certainty == .unsure && !$0.isSorted && $0.questions.contains { $0.topic == .grouping } } || Set(s.compactMap(\.band.value)) == ["Wilco", "Hot Tuna"], "\(s)")
    }
}
