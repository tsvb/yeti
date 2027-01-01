import Foundation
import Testing
@testable import ShowKit

private func audio(_ folder: String, _ n: Int, codec: AudioCodec = .flac) -> [InputFile] {
    var i = AudioInfo()
    i.codec = codec; i.bitDepth = 16; i.sampleRate = 44100
    return (1...n).map { InputFile(path: (folder.isEmpty ? "" : folder + "/") + "t\($0).x", size: 1, audio: i) }
}
private let titles = ["Dark Star", "St. Stephen", "Truckin'"]
private func track(_ n: Int, _ title: String?, _ file: String, _ c: Certainty = .sure, start: Double? = nil) -> SortedTrack {
    SortedTrack(number: n, title: Finding(title, c), file: file, startSeconds: start)
}
/// A show that answers `sheet` perfectly.
private func show(_ folder: String = "A", titles t: [String?] = titles) -> SortedShow {
    SortedShow(id: folder, band: Finding("Grateful Dead", .sure), date: Finding(ShowDate(1972, 8, 27), .sure),
               place: Finding(Place(venue: "Barton Hall, Cornell University", city: "Ithaca", region: "NY"), .likely),
               tracks: t.enumerated().map { track($0.offset + 1, $0.element, "\(folder)/t\($0.offset + 1).x", $0.element == nil ? .unsure : .sure) },
               order: .sure, folders: [folder])
}
private let sheet = AnswerShow(folders: ["A"], band: "grateful dead", date: "1972-08-27", venue: "Barton Hall", city: "Ithaca", region: "New York",
                               songs: ["Dark Star", "Saint Stephen", "Trucking"])
private func run(_ shows: [SortedShow], _ answers: [AnswerShow], _ files: [InputFile], loose: [String] = []) -> ScoreReport {
    Scoring.score(SortResult(shows: shows, loose: loose), files: files, answers: AnswerSheet(shows: answers))
}
private func one(_ change: (inout SortedShow) -> Void = { _ in }, answer: (inout AnswerShow) -> Void = { _ in }, files: Int = 3) -> ShowScore {
    var s = show(), a = sheet
    change(&s); answer(&a)
    let r = run([s], [a], audio("A", files))
    #expect(r.sheetFaults.isEmpty && r.total == 1)
    return r.shows[0]
}

@Test func scorePerfectShow() { #expect(one().outcome == .right) }

@Test func scoreWrongFactsAreConfidentlyWrong() {
    #expect(one { $0.band = Finding("Phish", .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.date = Finding(ShowDate(1972, 8, 28), .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.date = Finding(ShowDate(1972), .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.place = Finding(Place(venue: "Winterland", city: "Ithaca"), .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.place = Finding(Place(venue: "Barton Hall", city: "Syracuse"), .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.place = Finding(Place(venue: "Barton Hall", city: "Ithaca", region: "MI"), .likely) }.outcome == .confidentlyWrong)
    // Marked sorted with the city or venue silently missing.
    #expect(one { $0.place = Finding(Place(venue: "Barton Hall"), .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.place = Finding(Place(city: "Ithaca"), .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.tracks[1].title = Finding("Not Fade Away", .likely) }.outcome == .confidentlyWrong)
    #expect(one { $0.tracks.removeLast() }.outcome == .confidentlyWrong)
    // Wrong stays wrong even when it asks about something else.
    let s = one { $0.band = Finding("Phish", .sure); $0.questions = [Question(.venue, "Where?")] }
    #expect(s.outcome == .confidentlyWrong)
}

@Test func scoreAskingIsNeverRight() {
    #expect(one { $0.band = Finding("Phish", .unsure) }.outcome == .askedForHelp)
    #expect(one { $0.band.certainty = .unsure }.outcome == .askedForHelp)
    #expect(one { $0.place = .unknown }.outcome == .askedForHelp)
    #expect(one { $0.date.certainty = .unsure }.outcome == .askedForHelp)
    #expect(one { $0.order = .unsure }.outcome == .askedForHelp)
    #expect(one { $0.tracks[2].title = .unknown }.outcome == .askedForHelp)
    for topic in [Question.Topic.band, .date, .venue, .songs, .order, .duplicate, .grouping] {
        #expect(one { $0.questions = [Question(topic, "Sure?")] }.outcome == .askedForHelp)
    }
}

@Test func scoreOrder() {
    let swapped = one { let t = $0.tracks[0].title; $0.tracks[0].title = $0.tracks[1].title; $0.tracks[1].title = t }
    #expect(swapped.outcome == .confidentlyWrong && swapped.problems.map(\.topic) == [.order])
    // Order goes by track number, not by position in the list.
    #expect(one { $0.tracks.reverse() }.outcome == .right)
    #expect(one { $0.tracks[0].number = 9 }.outcome == .confidentlyWrong)
    #expect(one(answer: { $0.songFiles = ["A/t2.x", "A/t1.x", "A/t3.x"] }).outcome == .confidentlyWrong)
    #expect(one(answer: { $0.songFiles = ["A/t1.x", "A/t2.x", "A/t3.x"] }).outcome == .right)
    // Titles in the right order over files out of order can't be judged from the sheet, so it's reported.
    var s = show()
    s.tracks[0].file = "A/t2.x"; s.tracks[1].file = "A/t1.x"
    #expect(run([s], [sheet], audio("A", 3)).oddFileOrder == 1)
}

@Test func scoreUnrevealedFacts() {
    // Guessing where the folder says nothing is wrong at any confidence.
    for c in [Certainty.likely, .sure] {
        #expect(one({ $0.band.certainty = c }, answer: { $0.band = nil }).outcome == .confidentlyWrong)
        #expect(one({ $0.date.certainty = c }, answer: { $0.date = nil }).outcome == .confidentlyWrong)
        #expect(one({ $0.place.certainty = c }, answer: { $0.venue = nil }).outcome == .confidentlyWrong)
        #expect(one({ $0.place.certainty = c }, answer: { $0.city = nil }).outcome == .confidentlyWrong)
        #expect(one({ $0.tracks[1].title.certainty = c }, answer: { $0.songs = ["Dark Star", nil, "Truckin"] }).outcome == .confidentlyWrong)
    }
    #expect(one(answer: { $0.songs = nil }).outcome == .confidentlyWrong)
    // Saying so is its own outcome, and asking about it is fine.
    let known = one({ $0.place = Finding(Place(city: "Ithaca"), .unsure); $0.questions = [Question(.venue, "Where?")] }, answer: { $0.venue = nil })
    #expect(known.outcome == .rightlyUnknown && known.admitted == [.venue])
    #expect(one({ $0.tracks[1].title = .unknown; $0.questions = [Question(.songs, "What?")] }, answer: { $0.songs = ["Dark Star", nil, "Truckin"] }).outcome == .rightlyUnknown)
    // But not asking about something else as well.
    #expect(one({ $0.place = .unknown; $0.questions = [Question(.band, "Who?")] }, answer: { $0.venue = nil; $0.city = nil }).outcome == .askedForHelp)
    // A null region is only something nobody wrote down.
    #expect(one(answer: { $0.region = nil }).outcome == .right)
}

@Test func scorePartialDates() {
    #expect(one({ $0.date = Finding(ShowDate(1972, 8), .likely) }, answer: { $0.date = nil; $0.partialDate = "1972-08" }).outcome == .rightlyUnknown)
    #expect(one({ $0.date = Finding(ShowDate(1972, 9), .likely) }, answer: { $0.date = nil; $0.partialDate = "1972-08" }).outcome == .confidentlyWrong)
    #expect(one(answer: { $0.date = nil; $0.partialDate = "1972-08" }).outcome == .confidentlyWrong)
}

@Test func scoreGrouping() {
    let files = audio("A", 3) + audio("B", 3)
    var b = sheet
    b.folders = ["B"]; b.date = "1972-08-28"
    var second = show("B")
    second.date = Finding(ShowDate(1972, 8, 28), .sure)
    #expect(run([show(), second], [sheet, b], files).count(.right) == 2)
    // Two nights run together.
    var merged = show()
    merged.tracks += second.tracks.map { var t = $0; t.number += 3; return t }
    #expect(run([merged], [sheet, b], files).count(.confidentlyWrong) == 2)
    // One night cut in two.
    var x = show(), y = show()
    x.tracks = Array(x.tracks[..<2]); y.tracks = [track(1, titles[2], "A/t3.x")]; y.id = "y"
    #expect(run([x, y], [sheet], audio("A", 3)).shows[0].problems.contains { $0.topic == .grouping && $0.confident })
    // Left loose: it didn't claim to know. Gone without a trace: worse.
    #expect(run([], [sheet], audio("A", 3), loose: audio("A", 3).map(\.path)).shows[0].outcome == .askedForHelp)
    #expect(run([], [sheet], audio("A", 3)).shows[0].outcome == .confidentlyWrong)
    // An extra file left loose while the show is marked sorted.
    #expect(run([show()], [sheet], audio("A", 4), loose: ["A/t4.x"]).shows[0].outcome == .confidentlyWrong)
}

@Test func scoreShowMadeOfAStudioAlbum() {
    let files = audio("A", 3) + audio("Album", 3)
    var album = show("Album")
    let r = run([show(), album], [sheet], files)
    #expect(r.total == 2 && r.invented == 1 && r.count(.confidentlyWrong) == 1 && r.count(.right) == 1)
    album.date = .unknown
    #expect(run([show(), album], [sheet], files).total == 1)
}

@Test func scoreDuplicates() {
    let files = audio("A", 3) + audio("B", 3)
    let copy = AnswerShow(folders: ["B"], duplicateOf: "A")
    func dup(_ folder: String) -> DuplicateCopy { DuplicateCopy(folder: folder, files: audio(folder, 3).map(\.path), match: .identicalAudio, reason: "") }
    var good = show()
    good.duplicates = [dup("B")]
    let r = run([good], [sheet, copy], files)
    #expect(r.total == 1 && r.count(.right) == 1 && r.copies == 1 && r.copiesFound == 1)
    // Missed: both on the shelf.
    #expect(run([show(), show("B")], [sheet, copy], files).shows[0].problems.contains { $0.topic == .duplicate && $0.confident })
    var asks = show()
    asks.questions = [Question(.duplicate, "Same?")]
    #expect(run([asks, show("B")], [sheet, copy], files).shows[0].outcome == .askedForHelp)
    // Another taper's tape put away as a copy: music hidden.
    var other = sheet
    other.folders = ["B"]
    let hidden = run([good], [sheet, other], files)
    #expect(hidden.count(.confidentlyWrong) == 2)
    // Keeping the other of two equal copies is fine; keeping the MP3 over the FLAC isn't.
    var swapped = show("B")
    swapped.duplicates = [dup("A")]
    #expect(run([swapped], [sheet, copy], files).shows[0].outcome == .right)
    #expect(run([swapped], [sheet, copy], audio("A", 3) + audio("B", 3, codec: .mp3)).shows[0].outcome == .confidentlyWrong)
}

@Test func scoreTwoShowsInOneFolder() {
    var early = sheet, late = sheet
    early.date = "1972-08-27"; late.date = "1972-08-28"; late.songs = ["Bertha", "Deal"]
    var a = show(), b = show(titles: ["Bertha", "Deal"])
    b.id = "b"; b.date = Finding(ShowDate(1972, 8, 28), .sure)
    b.tracks[0].file = "A/t4.x"; b.tracks[1].file = "A/t5.x"
    #expect(run([b, a], [early, late], audio("A", 5)).count(.right) == 2)
    a.tracks += b.tracks.map { var t = $0; t.number += 3; return t }
    #expect(run([a], [early, late], audio("A", 5)).count(.right) == 0)
}

@Test func scoreEarlyAndLate() {
    #expect(one({ $0.showOfDay = "late" }, answer: { $0.day = "late" }).outcome == .right)
    #expect(one({ $0.showOfDay = "early" }, answer: { $0.day = "late" }).outcome == .confidentlyWrong)
    #expect(one(answer: { $0.day = "late" }).outcome == .confidentlyWrong)
}

@Test func scoreOneLongFile() {
    var a = sheet
    a.starts = [0, 600, 900]
    var split = show()
    split.tracks = [track(1, titles[0], "A/t1.x", start: 0), track(2, titles[1], "A/t1.x", start: 602), track(3, titles[2], "A/t1.x", start: 900)]
    #expect(run([split], [a], audio("A", 1)).shows[0].outcome == .right)
    split.tracks[1].startSeconds = 700
    #expect(run([split], [a], audio("A", 1)).shows[0].outcome == .confidentlyWrong)
    var listed = show()
    listed.tracks = [track(1, "Dark Star > St. Stephen > Truckin'", "A/t1.x")]
    #expect(run([listed], [a], audio("A", 1)).shows[0].outcome == .right)
    listed.tracks = [track(1, "Dark Star > Truckin'", "A/t1.x")]
    #expect(run([listed], [a], audio("A", 1)).shows[0].outcome == .confidentlyWrong)
    listed.tracks = [track(1, "1972-08-27", "A/t1.x")]
    #expect(run([listed], [a], audio("A", 1)).shows[0].outcome == .confidentlyWrong)
}

@Test func scoreSheetFaultsAreCaught() throws {
    func faults(_ json: String) throws -> Int {
        let a = try JSONDecoder().decode(AnswerSheet.self, from: Data(json.utf8))
        return Scoring.score(SortResult(shows: [show()]), files: audio("A", 3), answers: a).sheetFaults.count
    }
    let good = #""band":"X","date":"1972-08-27","venue":null,"city":null,"songs":null"#
    #expect(try faults(#"{"shows":[{"folders":["A"],\#(good)}]}"#) == 0)
    // A misspelled key must not read as "unknown".
    #expect(try faults(#"{"shows":[{"folders":["A"],\#(good.replacingOccurrences(of: "venue", with: "vennue"))}]}"#) == 1)
    #expect(try faults(#"{"shows":[{"folders":["A"],\#(good.replacingOccurrences(of: "\"X\"", with: "\"\""))}]}"#) == 1)
    #expect(try faults(#"{"shows":[{"folders":["A"],\#(good.replacingOccurrences(of: "1972-08-27", with: "8/27/72"))}]}"#) == 1)
    #expect(try faults(#"{"shows":[{"folders":["Nope"],\#(good)}]}"#) == 1)
    #expect(try faults(#"{"shows":[{"folders":["A"],"duplicateOf":"Nope"}]}"#) == 1)
}

// MARK: Spelling

@Test func scoreSongSpelling() {
    for (a, b) in [("Truckin'", "Trucking"), ("St. Stephen", "Saint Stephen"), ("The Other One", "Other One"), ("Goin’ Down The Road", "going down the road"), ("GDTRFB", "Goin' Down the Road Feeling Bad"),
                   ("Me & My Uncle", "Me and My Uncle"), ("Café Noir", "Cafe Noir"), ("Good Lovin'", "Goodlovin'"), ("#41", "41"), ("Dark Star ->", "Dark Star"), ("???", "???"), ("東京", "東京")] {
        #expect(Names.sameSong(a, b), "\(a) / \(b)")
    }
    for (a, b) in [("Dark Star", "Dark Hollow"), ("Drums", "Space"), ("???", "..."), ("Tweezer", "Tweezer Reprise"), ("", "Jam"), ("Althea", "Althea Bertha"), ("Dark Star", "01 Dark Star"), ("東京", "京都"), ("Black Peter", "Peter")] {
        #expect(!Names.sameSong(a, b), "\(a) / \(b)")
    }
}

@Test func scoreBandSpelling() {
    for (a, b) in [("The Grateful Dead", "grateful dead"), ("GD", "Grateful Dead"), ("moe.", "Moe"), ("Umphrey’s McGee", "Umphreys McGee"), ("String Cheese Incident, The", "The String Cheese Incident"), ("Medeski, Martin & Wood", "medeski martin and wood"), ("Björk", "Bjork")] {
        #expect(Names.sameBand(a, b), "\(a) / \(b)")
    }
    for (a, b) in [("Jerry Garcia", "Jerry Garcia Band"), ("Phil Lesh", "Phil Lesh & Friends"), ("Dead & Company", "Grateful Dead"), ("Goose", "Moose"), ("The", "Goose"), ("Neil Young", "Neil Young & Crazy Horse")] {
        #expect(!Names.sameBand(a, b), "\(a) / \(b)")
    }
}

@Test func scoreVenueSpelling() {
    let same: [(String, String, String?)] = [
        ("Barton Hall", "Barton Hall, Cornell University", "Ithaca"), ("Cornell University - Barton Hall", "Barton Hall", "Ithaca"), ("Barton Hall Cornell Univ.", "Barton Hall", "Ithaca"),
        ("Red Rocks", "Red Rocks Amphitheatre", "Morrison"), ("Memorial Aud.", "Memorial Auditorium", "Dallas"), ("The Fillmore Auditorium", "Fillmore", "San Francisco"),
        ("Greek Theatre", "Greek Theater, UC Berkeley", "Berkeley"), ("MSG", "Madison Square Garden", "New York"), ("Nassau Coliseum", "Nassau Veterans Memorial Coliseum", "Uniondale"),
        ("Beacon Theatre", "Beacon Theatre, New York, NY", "New York"), ("Boston Music Hall", "Boston Music Hall", "Boston"), ("Cornell University", "Cornell University", "Ithaca")]
    for (a, b, c) in same { #expect(Names.sameVenue(a, b, city: c), "\(a) / \(b)"); #expect(Names.sameVenue(b, a, city: c), "\(b) / \(a)") }
    let different: [(String, String, String?)] = [
        ("Fillmore East", "Fillmore West", nil), ("Fillmore East", "Fillmore", "New York"), ("Capitol Theatre", "Capitol Ballroom", "Passaic"), ("Barton Hall, Cornell University", "Cornell University", "Ithaca"),
        ("Boston Music Hall", "Boston", "Boston"), ("Boston Music Hall", "Boston Garden", "Boston"), ("Chicago Theatre", "Chicago", "Chicago"), ("Memorial Hall", "Memorial Auditorium", "Dallas"),
        ("Greek Theatre, Griffith Park", "Greek Theatre, UC Berkeley", nil), ("Main Stage, Smith Center", "Side Stage, Smith Center", "X"), ("Beacon Theatre", "New York", "New York"), ("Hall", "Barton Hall", "Ithaca"),
        ("Beacon Theatre", "", "New York"), ("Winterland", "Winterland Arena Annex", "San Francisco"), ("Madison Square Garden", "Madison Square Garden Theater", "New York")]
    for (a, b, c) in different { #expect(!Names.sameVenue(a, b, city: c), "\(a) / \(b)"); #expect(!Names.sameVenue(b, a, city: c), "\(b) / \(a)") }
}

@Test func scoreCityAndRegionSpelling() {
    #expect(Names.sameCity("New York", "NYC") && Names.sameCity("St. Louis", "Saint Louis") && Names.sameCity("Boston, MA", "boston"))
    #expect(!Names.sameCity("Portland", "Port") && !Names.sameCity("", ""))
    #expect(!Names.regionsConflict("NY", Place(region: "New York")) && !Names.regionsConflict("NY", Place()) && !Names.regionsConflict("England", Place(country: "UK")))
    #expect(!Names.regionsConflict("CA", Place(region: "California", country: "USA")) && !Names.regionsConflict("Germany", Place(region: "Bavaria", country: "Germany")))
    #expect(Names.regionsConflict("ME", Place(region: "OR")) && Names.regionsConflict("Germany", Place(country: "France")) && Names.regionsConflict("ON", Place(region: "California")) && Names.regionsConflict("GA", Place(country: "Georgia Republic")))
}

@Test func scoreListedAlternatives() {
    let venue = one({ $0.place = Finding(Place(venue: "Collegetown Fair", city: "Ithaca"), .likely) }, answer: { $0.venueAlso = ["Collegetown Fair"] })
    #expect(venue.outcome == .right && venue.alternatives == [.venue])
    #expect(one { $0.band = Finding("Warlocks", .sure) }.outcome == .confidentlyWrong)
    let band = one({ $0.band = Finding("Warlocks", .sure) }, answer: { $0.bandAlso = ["The Warlocks"] })
    #expect(band.outcome == .right && band.alternatives == [.band])
    #expect(one({ $0.band = Finding("Warlords", .sure) }, answer: { $0.bandAlso = ["The Warlocks"] }).outcome == .confidentlyWrong)
    // The folder leaves the city out: silence, or the listed city, but no other.
    #expect(one(answer: { $0.city = nil; $0.cityAlso = ["Ithaca"] }).alternatives == [.venue])
    #expect(one(answer: { $0.city = nil; $0.cityAlso = ["Ithaca"] }).outcome == .right)
    #expect(one(answer: { $0.city = nil; $0.cityAlso = ["Elmira"] }).outcome == .confidentlyWrong)
    #expect(one(answer: { $0.region = "MA"; $0.regionAlso = ["NY"] }).alternatives == [.venue])
    #expect(one(answer: { $0.region = nil; $0.regionAlso = ["MA"] }).outcome == .confidentlyWrong)
    // Not needed, so not counted.
    #expect(one(answer: { $0.bandAlso = ["Warlocks"]; $0.venueAlso = ["Elsewhere"]; $0.notSongs = [0] }).alternatives.isEmpty)
    #expect(run([show()], [sheet], audio("A", 3)).byAlternative == 0)
}

@Test func scoreListedTitles() throws {
    let long = "Everybody Wants to Rule", song = sheet.songs![0]!
    func scored(_ title: String, also: [String: [String]]?, on n: Int = 0) -> ShowScore { one({ $0.tracks[n].title = Finding(title, .sure) }, answer: { $0.songsAlso = also }) }
    #expect(scored(long, also: nil).outcome == .confidentlyWrong)
    let listed = scored(long, also: [song: ["Something Else", "EVERYBODY WANTS TO RULE"]])
    #expect(listed.outcome == .right && listed.alternatives == [.songs])
    // Right as it is, so not counted; and a name listed for one song doesn't excuse another.
    #expect(scored(song, also: [song: [long]]).alternatives.isEmpty)
    #expect(scored(long, also: [song: [long]], on: 1).outcome == .confidentlyWrong)
    #expect(scored("Something Worse", also: [song: [long]]).outcome == .confidentlyWrong)
    #expect(one({ $0.tracks[0].title = Finding(long, .unsure) }, answer: { $0.songsAlso = [song: [long]] }).outcome == .askedForHelp)
    // The right songs in the wrong places are still out of order.
    let turned = one({ let t = $0.tracks[1].title; $0.tracks[1].title = Finding(long, .sure); $0.tracks[0].title = t }, answer: { $0.songsAlso = [song: [long]] })
    #expect(turned.outcome == .confidentlyWrong && turned.problems.contains { $0.topic == .order })
    func faults(_ also: [String: [String]]) -> [String] { var a = sheet; a.songsAlso = also; return run([show()], [a], audio("A", 3)).sheetFaults }
    #expect(faults([song: [long]]).isEmpty && faults([song: [" "]]).count == 1 && faults(["No Such Song": [long]]).count == 1)
    var a = sheet; a.songsAlso = [song: [long]]
    let back = try JSONDecoder().decode(AnswerShow.self, from: JSONEncoder().encode(a))
    #expect(back == a && back.unread == 0)
}

/// One file with two songs the sheet lists apart, and other names listed for its songs or the rest.
@Test func scoreListedTitlesBesideAJoinedOne() {
    func scored(_ joined: String, _ last: String, also: [String: [String]]?) -> ShowScore {
        one({ $0.tracks = [track(1, joined, "A/t1.x"), track(2, last, "A/t2.x")] },
            answer: { $0.songs = ["Dark Star", "Saint Stephen", "Trucking"]; $0.songsAlso = also }, files: 2)
    }
    let also = ["Dark Star": ["Dark Star Jam", "Dark"], "Trucking": ["Truckin Blues"]]
    #expect(scored("Dark Star > St. Stephen", "Truckin'", also: nil).outcome == .right && scored("Dark Star > St. Stephen", "Truckin'", also: also).alternatives.isEmpty)
    for (joined, last) in [("Dark Star > St. Stephen", "Truckin Blues"), ("Dark Star Jam > St. Stephen", "Truckin'"), ("Dark > St. Stephen", "Truckin Blues")] {
        #expect(scored(joined, last, also: also).alternatives == [.songs] && scored(joined, last, also: also).outcome == .right)
        #expect(scored(joined, last, also: nil).outcome == .confidentlyWrong)
    }
    // Out of order, one left out, one song's other name for another.
    for (joined, last) in [("St. Stephen > Dark Star Jam", "Truckin'"), ("Dark Star Jam", "Truckin'"), ("Dark Star > Truckin Blues", "Truckin'")] {
        #expect(scored(joined, last, also: also).outcome == .confidentlyWrong)
    }
}

@Test func scoreTracksThatAreNotSongs() {
    let talk = one({ $0.tracks[0].title = Finding("Crowd noise", .likely) }, answer: { $0.songs![0] = "Intro"; $0.notSongs = [0] })
    #expect(talk.outcome == .right && talk.alternatives == [.songs])
    #expect(one({ $0.tracks[0].title = Finding("St. Stephen", .likely) }, answer: { $0.songs![0] = "Intro"; $0.notSongs = [0] }).outcome == .confidentlyWrong)
    #expect(one({ $0.tracks[0].title = .unknown }, answer: { $0.songs![0] = "Intro"; $0.notSongs = [0] }).outcome == .askedForHelp)
    #expect(one({ $0.tracks.removeFirst() }, answer: { $0.songs![0] = "Intro"; $0.notSongs = [0] }).outcome == .confidentlyWrong)
}

@Test func scoreEitherCopy() {
    var kept = show("B"), a = sheet
    kept.duplicates = [DuplicateCopy(folder: "A", files: audio("A", 3).map(\.path), match: .sameRecordingOtherFormat, reason: "")]
    a.dupEither = true
    let r = run([kept], [a, AnswerShow(folders: ["B"], duplicateOf: "A")], audio("A", 3) + audio("B", 3, codec: .mp3))
    #expect(r.shows[0].outcome == .right && r.byAlternative == 1)
}

@Test func anArticleMayBeLeftOut() {
    for (a, b) in [("Los Faros", "Faros"), ("Die Laternen", "laternen"), ("Les Marées", "Marees"), ("The Copper Moon", "Copper Moon")] { #expect(Names.sameBand(a, b) && Names.sameBand(b, a)) }
    for (a, b) in [("La Sombra", "El Sombra"), ("Los Faros", "Los"), ("Die", "Der"), ("Los Faros", "Faros del Sur"), ("Lake Faros", "Faros")] { #expect(!Names.sameBand(a, b)) }
    for (a, b) in [("Copper Wire > The Ferry", "Copper Wire > Ferry"), ("The Ferry / The Wire", "Ferry / Wire"), ("Copper Wire -> The Ferry", "Copper Wire > Ferry")] { #expect(Names.sameSong(a, b)) }
    for (a, b) in [("Copper the Wire", "Copper Wire"), ("Copper Wire > The", "Copper Wire"), ("Over the Ferry", "Over Ferry")] { #expect(!Names.sameSong(a, b)) }
}
