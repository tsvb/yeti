import Foundation
import Testing
@testable import ShowKit

// Attempts to make the scorer lie. Every case is invented.

private func audio(_ folder: String, _ n: Int, codec: AudioCodec = .flac) -> [InputFile] {
    var i = AudioInfo()
    i.codec = codec; i.bitDepth = 16; i.sampleRate = 44100
    return (1...n).map { InputFile(path: "\(folder)/t\($0).x", size: 1, audio: i) }
}
private let titles = ["Dark Star", "Bertha", "Deal"]
private func show(_ folder: String = "A") -> SortedShow {
    SortedShow(id: folder, band: Finding("The Band", .sure), date: Finding(ShowDate(1976, 6, 11), .sure),
               place: Finding(Place(venue: "Orpheum Theatre", city: "Boston", region: "MA"), .sure),
               tracks: titles.enumerated().map { SortedTrack(number: $0.offset + 1, title: Finding($0.element, .sure), file: "\(folder)/t\($0.offset + 1).x") },
               order: .sure, folders: [folder])
}
private func answer(_ folder: String = "A") -> AnswerShow {
    AnswerShow(folders: [folder], band: "The Band", date: "1976-06-11", venue: "Orpheum Theatre", city: "Boston", region: "MA", songs: titles,
               songFiles: (1...3).map { "\(folder)/t\($0).x" })
}
private func copy(_ folder: String, _ n: Int = 3) -> DuplicateCopy { DuplicateCopy(folder: folder, files: audio(folder, n).map(\.path), match: .identicalAudio, reason: "") }
private func run(_ shows: [SortedShow], _ answers: [AnswerShow], _ files: [InputFile], loose: [String] = [], notShows: [String]? = nil) -> ScoreReport {
    Scoring.score(SortResult(shows: shows, loose: loose), files: files, answers: AnswerSheet(shows: answers, notShows: notShows))
}
private func one(_ change: (inout SortedShow) -> Void = { _ in }, _ edit: (inout AnswerShow) -> Void = { _ in }) -> ShowScore.Outcome {
    var s = show(), a = answer()
    change(&s); edit(&a)
    let r = run([s], [a], audio("A", 3))
    #expect(r.sheetFaults.isEmpty && r.total == 1, "\(r.sheetFaults)")
    return r.shows[0].outcome
}
private func faults(_ edit: (inout AnswerShow) -> Void) -> Int {
    var a = answer()
    edit(&a)
    return run([show()], [a], audio("A", 3)).sheetFaults.count
}

@Test func auditSamenessOfPlaces() {
    #expect(one() == .right)
    #expect(one { $0.place = Finding(Place(venue: "Orpheum Theatre", city: "Los Angeles", region: "CA"), .likely) } == .confidentlyWrong)
    // The other town hidden in the venue's name, or in the city's.
    #expect(one { $0.place.value!.venue = "Orpheum Theatre, Los Angeles" } == .confidentlyWrong)
    #expect(one { $0.place.value!.venue = "Orpheum Theatre, Boston" } == .right)
    #expect(one({ $0.place.value = Place(venue: "Orpheum Theatre", city: "Boston, NY") }) == .confidentlyWrong)
    #expect(one({ $0.place.value!.region = "NY" }, { $0.city = "Boston, MA"; $0.region = nil }) == .confidentlyWrong)
    #expect(one { $0.place.value!.region = "NY" } == .confidentlyWrong)
    #expect(one { $0.place.value = Place(venue: "Orpheum Theatre", city: "Boston", country: "Canada") } == .confidentlyWrong)
    #expect(one { $0.place = .unknown } == .askedForHelp)
    #expect(one { $0.place.value!.venue = nil } == .confidentlyWrong)
    // A region nobody wrote down can't be checked, so it is counted.
    var a = answer()
    a.region = nil
    #expect(run([show()], [a], audio("A", 3)).regionUnchecked == 1)

    for (x, y, c) in [("Hartford Civic Center", "Civic Center", "Hartford"), ("Berkeley Community Theatre", "Community Theater", "Berkeley"), ("Red Rocks", "Red Rocks Park", "Morrison"),
                      ("Boston Music Hall", "Music Hall", "Boston"), ("Assembly Hall", "University of Illinois Assembly Hall, Champaign", "Champaign"), ("The Forum, Los Angeles", "The Forum", "Inglewood")] {
        #expect(Names.sameVenue(x, y, city: c) && Names.sameVenue(y, x, city: c), "\(x) / \(y)")
    }
    for (x, y, c) in [("State Theatre", "Penn State University Theatre", "State College"), ("New York State Theater", "State Theater", "New York"), ("Boston Garden", "Boston Music Hall", "Boston"),
                      ("Orpheum Theatre", "Paramount Theatre", "Boston"), ("Boston Theatre", "Theatre", "Boston")] {
        #expect(!Names.sameVenue(x, y, city: c) && !Names.sameVenue(y, x, city: c), "\(x) / \(y)")
    }
    #expect(!Names.regionsConflict("Germany", Place(region: "Bavaria")) && Names.regionsConflict("Germany", Place(region: "France")))
    #expect(!Names.regionsConflict("Western Australia", Place(region: "WA", country: "Australia")) && !Names.regionsConflict("ON", Place(region: "Ontario", country: "Canada")))
}

@Test func auditSimilarBandsAndDates() {
    #expect(one { $0.band.value = "Band of Horses" } == .confidentlyWrong)
    for (a, b) in [("The Band", "Band of Horses"), ("Phil & Friends", "Phil Lesh"), ("The Band", "Dave Matthews Band"), ("Grateful Dead", "The Dead")] { #expect(!Names.sameBand(a, b)) }
    // Nothing found, yet marked as settled.
    #expect(one { $0.band.value = nil } == .confidentlyWrong)
    #expect(one { $0.date.value = nil } == .confidentlyWrong)
    #expect(one { $0.date.value = ShowDate(1976, 11, 6) } == .confidentlyWrong)
    #expect(one { $0.showOfDay = "late" } == .confidentlyWrong)
}

@Test func auditSongs() {
    #expect(one { $0.tracks.swapAt(0, 1); $0.tracks[0].number = 1; $0.tracks[1].number = 2 } == .confidentlyWrong)
    #expect(one { $0.tracks[0].title.value = "Dark Hollow" } == .confidentlyWrong)
    #expect(one { $0.tracks.removeLast() } == .confidentlyWrong)
    #expect(one { $0.tracks.append(SortedTrack(number: 4, title: Finding("Jam", .sure), file: "A/t3.x")) } == .confidentlyWrong)
    #expect(Names.sameSong("Fire Pt. II", "Fire, Part 2") && Names.sameSong("Fire Part Two", "Fire part 2") && !Names.sameSong("Fire Part 1", "Fire Part 2") && !Names.sameSong("Fire Part 1", "Fire"))
    // The right titles in the right order, each on another song's file: wrong however unsure the order.
    let misfiled: (inout SortedShow) -> Void = { $0.tracks[0].file = "A/t2.x"; $0.tracks[1].file = "A/t1.x" }
    #expect(one(misfiled) == .confidentlyWrong)
    #expect(one { misfiled(&$0); $0.order = .unsure } == .confidentlyWrong)
    // Each title on its own file, in an order the sorter itself asks about: a question, not a mistake. Claimed, or with a wrong title, it is one.
    let moved: (inout SortedShow) -> Void = { $0.tracks.swapAt(0, 1); $0.tracks[0].number = 1; $0.tracks[1].number = 2 }
    #expect(one { moved(&$0); $0.order = .unsure; $0.questions = [Question(.order, "?")] } == .askedForHelp)
    #expect(one { moved(&$0); $0.order = .likely } == .confidentlyWrong)
    #expect(one { moved(&$0); $0.order = .unsure; $0.tracks[2].title.value = "Dark Hollow" } == .confidentlyWrong)
    // One title unknown besides: the lists differ, yet no title is on a wrong file.
    let partly: (inout SortedShow) -> Void = { moved(&$0); $0.tracks[2].title = .unknown }
    #expect(one { partly(&$0); $0.order = .unsure } == .askedForHelp)
    #expect(one { partly(&$0); $0.order = .likely } == .confidentlyWrong)
    #expect(one({ partly(&$0); $0.order = .unsure }, { $0.songFiles = nil }) == .confidentlyWrong, "nothing says which file is which")
    var a = answer()
    a.songFiles = nil
    var s = show()
    misfiled(&s)
    #expect(run([s], [a], audio("A", 3)).untied == 1, "can't be seen without songFiles, so it is counted")
    // A tuning track may be worded any way that isn't a song.
    let tuning: (inout AnswerShow) -> Void = { $0.songs![0] = "Not a song"; $0.notSongs = [0] }
    #expect(one({ $0.tracks[0].title.value = "Crowd / tuning" }, tuning) == .right)
    #expect(one({ $0.tracks[0].title.value = "Althea" }, tuning) == .confidentlyWrong)
    // Two songs of one long file that both start at the beginning.
    var long = answer()
    long.songFiles = nil
    s = show()
    for i in 0..<3 { s.tracks[i].file = "A/t1.x"; s.tracks[i].startSeconds = i == 1 ? 300 : nil }
    #expect(run([s], [long], audio("A", 1)).shows[0].outcome == .confidentlyWrong)
}

@Test func auditUnsureIsNeverRight() {
    // The venue is known but unsure, while another fact is rightly unknown.
    #expect(one({ $0.place.certainty = .unsure; $0.tracks[2].title = .unknown }, { $0.city = nil; $0.cityAlso = ["Boston"]; $0.songs![2] = nil }) == .askedForHelp)
    #expect(one { $0.order = .unsure } == .askedForHelp)
    // The city was never written down, the app says nothing of it, and everything else is right.
    #expect(one({ $0.place.value!.city = nil }, { $0.city = nil }) == .right)
}

@Test func auditOneShowForTwoAnswers() {
    // Two tapers' tapes run together, and two answers in one folder that only one show turned up for.
    var both = show()
    both.tracks += show("B").tracks.map { var t = $0; t.number += 3; return t }
    #expect(run([both], [answer(), answer("B")], audio("A", 3) + audio("B", 3)).count(.confidentlyWrong) == 2)
    var late = answer(), early = answer()
    early.songFiles = nil; late.songFiles = nil; late.day = "late"
    #expect(run([show()], [early, late], audio("A", 3)).count(.right) <= 1)
    // The same entry pasted twice must not count twice.
    #expect(run([show()], [answer(), answer()], audio("A", 3)).sheetFaults.count == 1)
}

@Test func auditCopies() {
    let files = audio("A", 3) + audio("B", 3), second = AnswerShow(folders: ["B"], duplicateOf: "A")
    var good = show()
    good.duplicates = [copy("B")]
    #expect(run([good], [answer(), second], files).count(.right) == 1)
    #expect(run([show(), show("B")], [answer(), second], files).count(.confidentlyWrong) == 1)
    // Put away and still on the shelf.
    #expect(run([good, show("B")], [answer(), second], files).count(.right) == 0)
    // Two tapers, one of them hidden.
    #expect(run([good], [answer(), answer("B")], files).count(.confidentlyWrong) == 2)
    // The other of two equal copies was kept: the answer's file names say nothing about its files.
    var other = show("B")
    other.duplicates = [copy("A")]
    #expect(run([other], [answer(), second], files).count(.right) == 1)
    var named = second
    named.songFiles = ["B/t2.x", "B/t1.x", "B/t3.x"]
    #expect(run([other], [answer(), named], files).count(.confidentlyWrong) == 1)
    // A lost show's copies still count as copies to find.
    let lost = run([], [answer(), second], files)
    #expect(lost.copies == 1 && lost.copiesFound == 0 && lost.count(.confidentlyWrong) == 1)
    // Half a show whose songs nobody knows, put away as copies of the other half.
    var half = show(), unknown = answer()
    unknown.songs = nil; unknown.songFiles = nil
    half.tracks = [SortedTrack(number: 1, title: .unknown, file: "A/t1.x")]
    half.duplicates = [DuplicateCopy(folder: "A", files: ["A/t2.x", "A/t3.x"], match: .identicalAudio, reason: "")]
    #expect(run([half], [unknown], audio("A", 3)).count(.confidentlyWrong) == 1)
}

@Test func auditNothingLeavesTheCountUnseen() {
    let files = audio("A", 3) + audio("B", 3)
    let r = run([show()], [answer()], files)
    #expect(r.uncovered == 3 && r.setAside == 0)
    let aside = run([show()], [answer()], files, notShows: ["B"])
    #expect(aside.uncovered == 0 && aside.setAside == 3)
    #expect(run([show()], [answer()], files, notShows: ["Bee"]).sheetFaults.count == 1)
    var ghost = show("B")
    #expect(run([show(), ghost], [answer()], files, notShows: ["B"]).invented == 1)
    ghost.questions = [Question(.band, "Who?")]
    #expect(run([show(), ghost], [answer()], files, notShows: ["B"]).askedAboutNonShows == 1)
    // A show the app can't open is a show it failed to sort, not one to drop.
    var b = answer("B")
    b.songs = nil; b.songFiles = nil
    for ext in ["flac", "wma"] {
        let closed = run([show()], [answer(), b], audio("A", 3) + [InputFile(path: "B/one.\(ext)", size: 1)])
        #expect(closed.sheetFaults.isEmpty && closed.total == 2 && closed.count(.askedForHelp) == 1)
    }
    #expect(run([show()], [answer()], audio("A", 3) + [InputFile(path: "A/t4.flac", size: 1)]).count(.right) == 0)
    #expect(run([show()], [answer()], audio("A", 3) + [InputFile(path: "A/._t4.flac", size: 1)]).count(.right) == 1)
}

@Test func auditSheetMistakesAreLoud() throws {
    #expect(faults { _ in } == 0)
    #expect(faults { $0.folders = ["A", "Aa"] } == 1)
    #expect(faults { $0.region = "" } == 1)
    #expect(faults { $0.venue = "  " } == 1)
    #expect(faults { $0.band = "Unknown" } == 1)
    #expect(faults { $0.date = "1976-02-30" } == 1)
    #expect(faults { $0.day = "evening" } == 1)
    #expect(faults { $0.starts = [0] } == 1)
    #expect(faults { $0.songFiles![1] = "A/t9.x" } == 1)
    let json = #"{"shows":[{"folders":["A"],"band":"X","date":null,"venue":null,"city":null,"songs":null,"_filesHere":[],"songFile":["A/t1.x"]}]}"#
    let r = Scoring.score(SortResult(), files: audio("A", 3), answers: try JSONDecoder().decode(AnswerSheet.self, from: Data(json.utf8)))
    #expect(r.sheetFaults.count == 1 && !r.sheetFaults[0].contains("songFile"))
    // One folder, several shows: which one is this a copy of?
    var x = answer(), y = answer()
    x.files = ["A/t1.x"]; y.files = ["A/t2.x"]
    for i in [0, 1] { let f = "A/t\(i + 1).x"; if i == 0 { x.songs = ["Deal"]; x.songFiles = [f] } else { y.songs = ["Bertha"]; y.songFiles = [f] } }
    let files = audio("A", 2) + audio("B", 1)
    #expect(run([], [x, y, AnswerShow(folders: ["B"], duplicateOf: "A")], files).sheetFaults.count == 1)
    #expect(run([], [x, y, AnswerShow(folders: ["B"], duplicateOf: "A/t2.x")], files).sheetFaults.isEmpty)
}

/// The kinder yardstick forgives wording, and no wrong song.
struct FairScoreTests {
    /// One title a file; nil where the app has none.
    private func outcome(_ given: [String?], _ songs: [String?], talk: [Int]? = nil, on files: [Int]? = nil, fair: Bool = true) -> ShowScore.Outcome {
        var s = show(), a = answer()
        s.tracks = given.enumerated().map { SortedTrack(number: $0.offset + 1, title: $0.element.map { Finding($0, .likely) } ?? .unknown, file: "A/t\($0.offset + 1).x") }
        if given.contains(nil) { s.questions = [Question(.songs, "?")] }
        a.songs = songs; a.notSongs = talk; a.songFiles = files?.map { "A/t\($0).x" }
        return Scoring.score(SortResult(shows: [s]), files: audio("A", given.count), answers: AnswerSheet(shows: [a]), fair: fair).shows[0].outcome
    }

    @Test func separatorsInsideATitle() {
        #expect(outcome(["One Trip/The Noise", "Deal"], ["One Trip The Noise", "Deal"]) == .right)
        #expect(outcome(["One Trip/The Noise", "Deal"], ["One Trip The Noise", "Deal"], fair: false) == .confidentlyWrong)
        #expect(outcome(["3 a.m. > Deal > Bertha"], ["3 AM", "Deal", "Bertha"]) == .right)
        #expect(outcome(["One Trip/The Voice", "Deal"], ["One Trip The Noise", "Deal"]) == .confidentlyWrong)
        #expect(outcome(["4 a.m. > Deal > Bertha"], ["3 AM", "Deal", "Bertha"]) == .confidentlyWrong)
    }

    @Test func talkInALongFile() {
        let songs = ["Bertha", "the organ quits", "Deal"]
        #expect(outcome(["Bertha > Deal"], songs, talk: [1]) == .right && outcome(["Bertha > Deal"], songs, talk: [1], fair: false) == .confidentlyWrong)
        #expect(outcome(["Intro > Bertha > Crowd noise > Deal"], ["Bertha", "Deal"]) == .right)
        #expect(outcome(["Bertha > Deal"], songs) == .confidentlyWrong, "the sheet calls it a song")
        #expect(outcome(["Bertha > Sugaree"], songs, talk: [1]) == .confidentlyWrong)
        #expect(outcome(["Bertha > Sugaree > Deal"], songs, talk: [1]) == .confidentlyWrong)
        #expect(outcome(["Bertha > Crowd Surfing > Deal"], ["Bertha", "Deal"]) == .confidentlyWrong)
        #expect(outcome(["Deal > Bertha"], songs, talk: [1]) == .confidentlyWrong)
        #expect(outcome(["Bertha"], songs, talk: [1]) == .confidentlyWrong)
    }

    @Test func aFileWithoutANameBesideJoinedOnes() {
        let songs: [String?] = ["Bertha", "Deal", nil]
        #expect(outcome(["Bertha > Deal", nil], songs) == .rightlyUnknown && outcome(["Bertha > Deal", nil], songs, fair: false) != .rightlyUnknown)
        #expect(outcome(["Bertha > Sugaree", nil], songs) != .rightlyUnknown)
        #expect(outcome([nil, "Bertha > Deal"], songs) != .rightlyUnknown)
        #expect(outcome(["Bertha > Deal", "Sugaree"], songs) == .confidentlyWrong, "nobody knows that one")
        #expect(outcome(["Bertha", nil], ["Bertha", "Deal", "Sugaree"]) != .rightlyUnknown, "it has names")
        // Right songs, one of them on the wrong file
        #expect(outcome(["Bertha > Crowd", "Deal > Sugaree"], ["Bertha", "Deal", "Sugaree"], on: [1, 1, 2]) == .confidentlyWrong)
    }
}
