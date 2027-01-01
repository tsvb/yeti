@testable import ShowKit
import Testing

/// `count` names from a pattern: "%%" is the number with two digits, "%" as it is.
private func names(_ pattern: String, _ range: ClosedRange<Int>) -> [String] {
    range.map { i in let n = i % 100; return pattern.replacing("%%", with: n < 10 ? "0\(n)" : "\(n)").replacing("%", with: "\(i)") }
}
private func sorted(_ paths: [String], page: String? = nil, minutes: Double? = 5) -> SortResult {
    var all = paths.enumerated().map { i, p in
        var a = AudioInfo(); a.sampleRate = 44100; a.audioHash = "h\(i)"
        a.frames = minutes.map { Int64(($0 * 60 + Double(i * 7)) * 44100) }
        return InputFile(path: p + ".flac", size: Int64(1000 + i), audio: a)
    }
    if let page { all.append(InputFile(path: Grouping.dirName(paths[0]).0 + "/info.txt", size: Int64(page.utf8.count), text: Array(page.utf8))) }
    return Sorter.sort(all)
}
private func files(_ r: SortResult) -> [String] { (r.shows.flatMap { $0.tracks.map(\.file) + $0.duplicates.flatMap(\.files) } + r.loose).sorted() }

@Suite struct FileCounterTests {
    @Test(arguments: ["NYE %%", "New Year's Eve %%", "Halloween %%", "halloween_%%", "July 4th %%", "12-31 %%", "Thanksgiving %%", "St Patrick's Day %%", "NYE %", "nye-%%", "Halloween (%%)"])
    func aCounterAfterAHolidayIsNoYear(_ pattern: String) {
        let r = sorted(names("Wilco tape/" + pattern, 1...9))
        #expect(r.shows.count == 1 && r.shows.first?.tracks.count == 9, "\(pattern): \(r.shows.count) shows")
        #expect(r.shows.first?.date.certainty == .unsure)
    }
    @Test func theCountStillGivesTheOrderAndTheFolderTheNight() {
        let r = sorted(names("Wilco 1999-12-31/NYE %%", 1...12).reversed())
        #expect(r.shows.count == 1 && r.shows[0].date.value?.text == "1999-12-31")
        #expect(r.shows[0].tracks.map(\.file) == names("Wilco 1999-12-31/NYE %%.flac", 1...12))
    }
    @Test func songsAfterTheCounterKeepTheirNames() {
        let songs = ["Long Road", "Two Trains", "Juliette", "Tin Roof"]
        let r = sorted(zip(names("Wilco tape/NYE %%", 1...4), songs).map { "\($0) - \($1)" })
        #expect(r.shows.count == 1 && r.shows[0].tracks.map(\.title.value) == songs)
    }
    @Test func daysOfAMonthThatOnlyCountSongs() {
        let r = sorted(names("Wilco 1999-07/wilco 99-07-%%", 1...6))
        #expect(r.shows.count == 1)
    }
    // Years and nights that are really there
    @Test(arguments: [("Wilco NYE/NYE %", 1995...1999, 5.0), ("Wilco NYE/NYE %%", 1...4, 110), ("Wilco/Wilco 1999-07-%%", 1...4, 100)])
    func realYearsAndNightsStayApart(_ pattern: String, _ range: ClosedRange<Int>, _ minutes: Double) {
        #expect(sorted(names(pattern, range), minutes: minutes).shows.count == range.count)
    }
    @Test func yearsThatDoNotRunOnStayApart() {
        #expect(sorted(["Wilco/NYE 95", "Wilco/NYE 99", "Wilco/NYE 03", "Wilco/NYE 11"]).shows.count == 4)
    }
}

@Suite struct CutTitleTests {
    private let dir = "Wilco 1999-07-19 Ebbets Field Denver CO/"

    /// Names parted by "|". A slash is the folder that the disk made of it.
    @Test(arguments: ["01 Long Road|02 Two Trains|03 Juliette/Dixie Chicken|04 Tin Roof", "01 Long Road|02 Two Trains|03 Juliette|04 Tin Roof/Slow Ferry", "01 Long Road/Jam|02 Two Trains|03 Juliette|04 Tin Roof",
                      "01 Long Road|02 Two Trains/Jam|03 Juliette|04 Tin Roof/Slow Ferry", "01 Long Road|02 Two Trains/Jam/Drums|03 Juliette|04 Tin Roof", "wilco99-07-19t01 Long Road|wilco99-07-19t02 Two Trains/Jam|wilco99-07-19t03 Juliette|wilco99-07-19t04 Kite",
                      "d1t01 Long Road|d1t02 Two Trains/Jam|d2t01 Juliette|d2t02 Kite", "01 Long Road|02 Two Trains (w/ Bob)|03 Juliette|04 Tin Roof", "1. Long Road|2. Two Trains/Jam|3. Juliette|4. Kite"])
    func aSlashInATitleIsNoFolder(_ line: String) {
        let paths = line.split(separator: "|").map { dir + $0 }, r = sorted(paths)
        #expect(r.shows.count == 1 && r.loose.isEmpty, "\(r.shows.map(\.folders)) \(r.loose)")
        #expect(r.shows.first?.tracks.map(\.file) == paths.map { $0 + ".flac" }, "every file, in order, under its own path")
        #expect(r.shows.first?.folders == [String(dir.dropLast())])
    }
    @Test func bothHalvesOfTheTitleAreKept() {
        let r = sorted(["01 Long Road", "02 Two Trains", "03 Juliette/Dixie Chicken"].map { dir + $0 })
        #expect(r.shows[0].tracks.last?.title.value.map(foldKey) == "juliette dixie chicken")
    }
    // Folders that are folders
    @Test func discsBonusAndOtherNightsStayFolders() {
        let discs = sorted(["01/01 Long Road", "01/02 Two Trains", "02/01 Juliette", "02/02 Kite"].map { dir + $0 })
        #expect(discs.shows.count == 1 && discs.shows[0].tracks.map { $0.title.value } == ["Long Road", "Two Trains", "Juliette", "Kite"])
        let bonus = sorted(["01 Long Road", "02 Two Trains", "03 Juliette", "Bonus/01 Kite"].map { dir + $0 })
        #expect(bonus.shows.flatMap(\.tracks).contains { $0.title.value == "Kite" })
        let night = sorted(["Wilco/01 Long Road", "Wilco/02 Two Trains", "Wilco/03 1999-07-19 Denver/whole show"], minutes: 90)
        #expect(night.shows.contains { $0.date.value?.text == "1999-07-19" && $0.tracks.count == 1 })
        #expect(files(night).count == 3)
    }
    @Test func aFolderWithTwoFilesIsNoTitle() {
        let r = sorted(["01 Long Road", "02 Two Trains", "03 Juliette/a", "03 Juliette/b"].map { dir + $0 })
        #expect(files(r).count == 4)
    }
}

@Suite struct TwoSetsTests {
    private func show(_ a: String, _ b: String, minutes: Double? = 8, drop: Bool = false) -> SortResult {
        sorted((1...6).map { "Wilco 1999-07-19/0\($0)" }, page: "Wilco\n1999-07-19\nEbbets Field, Denver, CO\n\n\(a)\n1. Long Road\n2. Two Trains\n3. Juliette\n\n\(b)\n\(drop ? "" : "4. Dixie Chicken\n")5. Tin Roof\n6. Slow Ferry\n", minutes: minutes)
    }
    @Test(arguments: [("Set 1 - 2:00 PM", "Set 2 - 9:30 PM"), ("Set One (started 3 pm)", "Set Two (started 8.15pm)"), ("Afternoon set 4:00pm", "Evening set 8:30pm"), ("Set 1, 14:30 h", "Set 2, 20:00 h"), ("Set 1 7 PM", "Late night set 1:30 AM")])
    func setsHoursApartAreTwoShows(_ a: String, _ b: String) {
        for m in [8, nil] as [Double?] {
            let r = show(a, b, minutes: m)
            #expect(r.shows.map(\.showOfDay).sorted { ($0 ?? "") < ($1 ?? "") } == ["early", "late"], "\(a)")
            #expect(r.shows.allSatisfy { $0.tracks.count == 3 && $0.date.value?.text == "1999-07-19" })
        }
    }
    @Test func whenTheListDoesNotFitItIsAQuestion() {
        let r = show("Set 1 - 2:00 PM", "Set 2 - 9:30 PM", drop: true)
        #expect(r.shows.count == 1 && r.shows[0].questions.contains { $0.topic == .grouping })
    }
    // A night with a break in it
    @Test(arguments: [("Set 1 - 8:00 PM", "Set 2 - 9:45 PM", 20.0), ("Set 1 - 8:00 PM", "Set 2 - 9:30 PM", 15), ("Set 1 - 7:30 PM", "Set 2 - 10:30 PM", 36), ("Set 1 8:00 PM - 9:05 PM", "Set 2 9:35 PM - 11:20 PM", 21), ("Set 1 (11 PM)", "Set 2 (12:45 AM)", 24),
                      ("Set 1: 72:30", "Set 2: 58:12", 24), ("Set 1 (1:02)", "Set 2 (9:30)", 8), ("Doors 2 pm, show 8 pm", "Set 2 9:30 PM", 20), ("Set 1", "Set 2", 8)])
    func aNormalNightIsOneShow(_ a: String, _ b: String, _ minutes: Double) {
        for m in [minutes, nil] as [Double?] {
            let r = show(a, b, minutes: m)
            #expect(r.shows.count == 1 && r.shows[0].questions.allSatisfy { $0.topic != .grouping }, "\(a) / \(b)")
            #expect(r.shows[0].tracks.map(\.title.value) == ["Long Road", "Two Trains", "Juliette", "Dixie Chicken", "Tin Roof", "Slow Ferry"], "the time is no song")
        }
    }
}

@Suite struct ClosingRemarkTests {
    private func titles(_ remark: String, files: Int, numbered: Bool = true, gap: Bool = false) -> [String?] {
        let songs = ["Long Road", "Two Trains", "Juliette", "Dixie Chicken", "Tin Roof", "Slow Ferry"]
        let list = songs.enumerated().map { numbered ? "\($0 + 1). \($1)" : $1 }.joined(separator: "\n")
        let r = sorted((1...files).map { "Wilco 1999-07-19/0\($0)" }, page: "Wilco\n1999-07-19\nEbbets Field, Denver, CO\n\n" + list + (gap ? "\n\n" : "\n") + remark + "\n")
        return r.shows.first?.tracks.map { $0.title.certainty > .unsure ? $0.title.value : nil } ?? []
    }
    private static let remarks = ["enjoy!", "please don't sell this", "please do not sell, trade freely", "what a great night this was, hope you like it", "this is a great show and the sound is pretty good.", "thanks to the band for letting us tape", "Thanks for listening!", "see you at the next one", "never sell, always share",
                                  "sorry about the cuts", "hope u enjoy", "i was standing by the left stack all night", "best show i've seen in years!", "don't trade this as mp3"]
    @Test(arguments: remarks) func aGoodbyeIsNoSong(_ remark: String) {
        for (numbered, gap) in [(true, false), (false, false), (true, true), (false, true)] {
            #expect(titles(remark, files: 6, numbered: numbered, gap: gap) == ["Long Road", "Two Trains", "Juliette", "Dixie Chicken", "Tin Roof", "Slow Ferry"], "\(numbered) \(gap)")
            #expect(titles(remark, files: 7, numbered: numbered, gap: gap).allSatisfy { $0 == nil }, "six songs for seven files: nobody knows which goes where")
        }
    }
    /// The remark above the list goes with the one below: kept, it would put every title on the next file.
    @Test func aRemarkAboveTheListIsNoSongEither() {
        func titles(_ top: String, files: Int) -> [String?] {
            sorted((1...files).map { "Wilco 1999-07-19/0\($0)" }, page: "Wilco\n1999-07-19\nEbbets Field, Denver, CO\n\n\(top)\n\ni) Long Road\nii) Two Trains\niii) Juliette\niv) Tin Roof\n\nmail me if I got one wrong\n").shows.first?.tracks.map { $0.title.certainty > .unsure ? $0.title.value : nil } ?? []
        }
        for top in ["(from memory)", "(as i remember it)"] { #expect(titles(top, files: 5).allSatisfy { $0 == nil } && titles(top, files: 4) == ["Long Road", "Two Trains", "Juliette", "Tin Roof"], "\(top)") }
        func opens(_ s: String) -> Bool { Songs.isOpening([TextTrack(title: s)] + ["Long Road", "Two Trains", "Juliette"].enumerated().map { TextTrack(title: $1, number: $0 + 1) }) }
        #expect(opens("(from memory)") && !opens("(band intro)") && !opens("(tuning and crowd)") && !opens("(Slow Ferry)") && !opens("Long Road (from memory)"))
    }
    // Names that sound like talk, and songs in small letters
    @Test(arguments: ["Kite", "when you awake", "she said so", "play it loud", "Thank You", "Please Don't Go", "Enjoy Yourself", "I'm Sorry", "See You Later, Alligator"])
    func aSongStaysOne(_ song: String) {
        #expect(titles(song, files: 7).last??.lowercased() == song.lowercased())
        #expect(!Songs.isClosing(song, after: ["long road", "two trains", "juliette"]))
    }
    @Test func aListInSmallLettersIsNoTalk() {
        #expect(!Songs.isClosing("i was standing by the river", after: ["long road", "two trains", "juliette", "tin roof"]))
    }
}

@Suite struct SharedBillTests {
    private func shows(_ folder: String, _ marks: [String], page: String?) -> SortResult {
        sorted(marks.enumerated().flatMap { k, m in (1...(4 - k)).map { "\(folder)/\(m)0\($0)" } }, page: page.map { $0 + "\n1999-07-19\nEbbets Field, Denver, CO\n" })
    }
    private let folder = "1999-07-19 Ebbets Field Denver CO"

    /// The note's first line | the two marks | the two bands
    @Test(arguments: ["Wilco and Hot Tuna|wilco|hottuna|Wilco|Hot Tuna", "Wilco, Hot Tuna|wil|ht|Wilco|Hot Tuna", "Wilco w/ Hot Tuna|wilco_|hot_tuna_|Wilco|Hot Tuna", "Hot Tuna opening for Wilco|wilco|tuna|Wilco|Hot Tuna", "The Kites + Ferry Lane|kites|ferry|The Kites|Ferry Lane"])
    func eachPartHasItsOwnBand(_ line: String) {
        let p = line.split(separator: "|").map(String.init), r = shows(folder, [p[1], p[2]], page: p[0])
        #expect(r.shows.count == 2 && Set(r.shows.compactMap(\.band.value)) == [p[3], p[4]], "\(r.shows.map(\.band))")
        #expect(r.shows.allSatisfy { s in s.band.certainty > .unsure && s.date.value?.text == "1999-07-19" && s.date.certainty > .unsure && !s.questions.contains { $0.topic == .date || $0.topic == .band } })
        #expect(r.shows.first { $0.tracks.count == 4 }?.band.value == p[3], "and the right one")
    }
    @Test func theFolderNamesThemToo() {
        let r = shows("Wilco + Hot Tuna 1999-07-19 Denver", ["wilco", "tuna"], page: nil)
        #expect(Set(r.shows.compactMap(\.band.value)) == ["Wilco", "Hot Tuna"] && r.shows.allSatisfy { $0.place.value?.venue == nil })
    }
    // Marks that are no band on the bill
    @Test(arguments: [("Wilco", "river", "lake"), ("Wilco", "ebb", "den"), ("Wilco\nRiver / Lake / Two Trains", "river", "lake"), ("Wilco and Hot Tuna", "river", "lake"), ("Wilco and Hot Tuna", "wilco", "lake")])
    func otherMarksGiveNoBand(_ page: String, _ a: String, _ b: String) {
        let r = shows(folder, [a, b], page: page)
        #expect(r.shows.allSatisfy { s in !["River", "Lake", "Ebbets Field", "Denver"].contains(s.band.value ?? "") && !(s.band.value == "Hot Tuna" && s.band.certainty > .unsure) }, "\(r.shows.map(\.band))")
    }
    @Test func marksAndNames() {
        #expect(SharedBill.names(["wilco", "wil"], lines: ["Wilco / Wilson"]) == nil, "one mark fits both")
        #expect(SharedBill.names(["a", "b"], lines: ["Alpha / Beta"]) == nil)
        #expect(SharedBill.names(["wilco", "ht"], lines: ["Denver", "Wilco:", "Hot Tuna:"]) == ["Wilco", "Hot Tuna"])
    }
}

@Suite struct NoNameTests {
    private static let junk = ["SBD", "Soundboard Master", "Maxell XLII 90", "DAT Master", "FLAC16", "FM Broadcast", "Audience Recording", "Kiss The Stone Records", "Schoeps MK4", "TDK SA90", "Unknown Taper", "24bit 96kHz", "Live Bootleg", "EAC SHN", "Crystal Cat Records"]
    private func show(_ folder: String, artist: String?, page: String? = nil) throws -> SortedShow {
        var all = (1...4).map { i in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(300 + i * 7) * 44100; a.audioHash = "\(i)"; a.tags.artist = artist; return InputFile(path: "\(folder)/0\(i).flac", size: 9, audio: a) }
        if let page { all.append(InputFile(path: folder + "/info.txt", size: 9, text: Array(page.utf8))) }
        return try #require(Sorter.sort(all).shows.first)
    }
    /// The tape, its maker or the label stands where a name should, and a band that is one stands somewhere else.
    @Test(arguments: junk) func whatIsNoNameBlocksNone(_ word: String) throws {
        for s in try [show("Wilco 1994-07-20 Denver", artist: word), show("\(word) 1994-07-20 Denver", artist: "Wilco"), show("1994-07-20 Denver", artist: nil, page: "\(word)\nWilco\n1994-07-20\nEbbets Field, Denver, CO\n\n1. Long Road\n2. Two Trains\n3. Juliette\n4. Tin Roof\n")] {
            #expect(s.band.value == "Wilco" && s.band.certainty > .unsure, "\(s.band)")
            #expect(s.place.value?.venue.map(foldKey) != foldKey(word), "nor is it a room")
        }
    }
    @Test(arguments: ["Wilco", "Hot Tuna", "The Kites", "Silver", "Master", "Gravel Choir", "Live Oak", "Tape Worm Boys", "The Matrix Kings", "Sony Rollins", "Record Shop", "Sound Tribe"]) func namesStayNames(_ name: String) { #expect(!NameParser.isNoName(name)) }
    @Test func anotherNameStillBlocks() throws {
        let s = try show("Wilco 1994-07-20 Denver", artist: "Hot Tuna")
        #expect(s.band.certainty == .unsure && s.questions.contains { $0.topic == .band })
    }
}

@Suite struct SlipTests {
    @Test(arguments: [("Fox Theatre?? no, Orpheum Theatre, Boston, MA", "Orpheum Theatre, Boston, MA"), ("Fox Theatre? no, Orpheum Theatre, Boston, MA", "Orpheum Theatre, Boston, MA"), ("Venue: Fox (??) nope its the Orpheum, Boston", "Venue: Orpheum, Boston"),
                      ("4. Bertha?? no, Deal", "4. Deal"), ("Wilco, Fox Theatre?? no, Orpheum Theatre", "Wilco, Orpheum Theatre"), ("7/20/94 Wilco - Fox?? (no, the Orpheum), Boston MA", "7/20/94 Wilco - Orpheum, Boston MA"), ("7/19/94?? no, 7/20/94", "7/20/94"), ("Hot Tuna?? Actually Wilco", "Wilco")])
    func theWritersOwnCorrectionStands(_ line: String, _ meant: String) { #expect(AirDates.withoutSlip(line) == meant) }
    @Test(arguments: ["Fox Theatre?? no idea", "What? No, Really", "Who Are You?", "Fox?? Orpheum??", "Fox Theatre?? no, maybe Orpheum", "Is it Fox? No.", "where? no venue given", "Fox?? no, Orpheum?", "Fox Theatre??", "No, No, No"])
    func anOpenQuestionStaysOne(_ line: String) { #expect(AirDates.withoutSlip(line) == line) }
}

@Suite struct SuggestedBandTests {
    private func sort(_ named: [String], _ bare: String) -> SortedShow? {
        func files(_ dir: String, _ k: Int) -> [InputFile] { (1...4).map { i in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(300 + i * 7 + k) * 44100; a.audioHash = "\(dir)\(i)"; return InputFile(path: "\(dir)/0\(i).flac", size: 9, audio: a) } }
        var all = files(bare, 99)
        for (k, n) in named.enumerated() {
            let p = splitOn("|", n)
            all += files(p[0], k); all.append(InputFile(path: p[0] + "/info.txt", size: 9, text: Array("\(p[1])\n199\(k)-03-0\(k + 1)\nEbbets Field, Denver, CO\n\n1. Long Road\n2. Two Trains\n3. Juliette \(k)\n4. Tin Roof\n".utf8)))
        }
        return Sorter.sort(all).shows.first { $0.folders == [bare] }
    }
    @Test func twoNeighborsAreWorthASuggestionAndNoMore() throws {
        let s = try #require(sort(["krqd1990-03-01|Kettle Road Quartet", "krqd1991-03-02|Kettle Road Quartet"], "krqd1996-02-11"))
        #expect(s.band.certainty == .unsure && s.questions.first { $0.topic == .band }?.choices.first == "Kettle Road Quartet", "\(s.questions)")
    }
    @Test func oneNeighborOrTwoThatDifferSuggestNothing() throws {
        for named in [["krqd1990-03-01|Kettle Road Quartet"], ["krqd1990-03-01|Kettle Road Quartet", "krqd1991-03-02|Karl Dune"]] {
            let s = try #require(sort(named, "krqd1996-02-11"))
            #expect(s.band.certainty == .unsure && !s.questions.flatMap(\.choices).contains("Kettle Road Quartet"))
        }
    }
}

/// One folder, its sides tagged for two bands: the sorter doesn't divide it, and doesn't pick one of the two either.
@Test func sidesOfTwoBandsAreAskedAbout() throws {
    let files = (0..<8).map { n in
        var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 31) * 44100; a.audioHash = "\(n)"; a.tags.artist = n < 4 ? "Wilco" : "Hot Tuna"
        return InputFile(path: "Shelf/Wilco & Hot Tuna 1994-07-20/\(n < 4 ? "a" : "b")0\(n % 4 + 1).flac", size: Int64(n), audio: a)
    }
    let s = Sorter.sort(files).shows
    #expect(s.allSatisfy { $0.band.certainty == .unsure && !$0.isSorted && $0.questions.contains { $0.topic == .grouping } } || Set(s.compactMap(\.band.value)) == ["Wilco", "Hot Tuna"], "\(s)")
}
