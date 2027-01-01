import Testing
@testable import ShowKit

private let songs = ["Long Road", "Two Trains", "Juliette", "Tin Roof", "Slow Ferry"]
private func shows(_ dir: String, seconds: [Double] = [313, 326, 339, 352, 365], titles: [String]? = nil, page: String? = nil) -> [SortedShow] {
    var all = seconds.enumerated().map { i, s in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(s * 44100); a.audioHash = "h\(i)"; a.tags.title = titles?[i]; return InputFile(path: "\(dir)/0\(i + 1).flac", size: 9, audio: a) }
    if let page { all.append(InputFile(path: dir + "/info.txt", size: 9, text: Array(page.utf8))) }
    return Sorter.sort(all).shows
}
private func days(_ s: String) -> [String] { DateScanner.scan(tidy(s)).filter(\.isComplete).flatMap(\.dates).map(\.text) }

@Suite struct WrittenDateTests {
    @Test(arguments: [("12 ene 1998", "1998-01-12"), ("Ene 12, 1998", "1998-01-12"), ("9 abr 2004", "2004-04-09"), ("20/ago/2001", "2001-08-20"), ("3 dic. 2001", "2001-12-03"), ("15 set 1997", "1997-09-15"), ("15 de set de 1997", "1997-09-15"),
                      ("3-gen-98", "1998-01-03"), ("12 mag 1987", "1987-05-12"), ("7 giu 1991", "1991-06-07"), ("12 lug 1988", "1988-07-12"), ("5 ott 1990", "1990-10-05"), ("14 févr 1999", "1999-02-14"), ("14 avr. 1999", "1999-04-14"), ("2 juil 1984", "1984-07-02"), ("3 déc 1979", "1979-12-03"),
                      ("8 fev 1993", "1993-02-08"), ("7 out 2003", "2003-10-07"), ("18 des 1991", "1991-12-18"), ("6 Jänner 1980", "1980-01-06")])
    func shortMonths(_ text: String, _ day: String) { #expect(days(text) == [day]) }
    /// Sets, copies and names that only look like a month
    @Test(arguments: ["2 set 1999", "3 gen 1999", "3rd gen 1999", "disc 1 set 2 1999", "Ott 2012", "set 12 1999", "mag 4 1999", "1999 set 2"])
    func wordsThatAreNoMonth(_ text: String) { #expect(days(text).isEmpty) }

    @Test(arguments: [("Thanksgiving 1994", "1994-11-24"), ("Thanksgiving Eve 1994", "1994-11-23"), ("the night before Thanksgiving 1990", "1990-11-21"), ("Halloween Eve 2003", "2003-10-30"), ("Eve of Halloween 2003", "2003-10-30"), ("Halloween show 1999", "1999-10-31"), ("1999 Halloween", "1999-10-31"),
                      ("St. Paddy's Day '92", "1992-03-17"), ("Cinco de Mayo 1992", "1992-05-05"), ("Fourth of July 1976", "1976-07-04"), ("Independence Day eve 1989", "1989-07-03"), ("Easter Sunday 1977", "1977-04-10"), ("Fat Tuesday 1995", "1995-02-28"), ("Memorial Day 1969", "1969-05-30"),
                      ("Memorial Day 1977", "1977-05-30"), ("Labor Day '82", "1982-09-06"), ("Mother's Day 1971", "1971-05-09"), ("New Year's Eve eve 1990", "1990-12-30"), ("New Year's Eve 1990", "1990-12-31"), ("Black Friday 2008", "2008-11-28"), ("Thanksgiving 94 Long Road", "1994-11-24"), ("Thanksgiving '03 Ebbets Field", "2003-11-27"), ("Thanksgiving 03", "2003-11-27"), ("MLK Day 1994", "1994-01-17")])
    func holidays(_ text: String, _ day: String) { #expect(days(text) == [day]) }
    /// A season, a count, or a night nobody can name
    @Test(arguments: ["Christmas 1994", "Mardi Gras 1999", "Halloween 3", "before Halloween 1999", "Thanksgiving", "Easter tour 1977", "NYE 01 - Long Road", "Halloween 03 Juliette", "Easter Sunday 02 - Two Trains", "Thanksgiving 01 - Long Road", "New Year's Eve 02 - Two Trains"])
    func noNightOfTheirOwn(_ text: String) { #expect(days(text).isEmpty) }

    @Test(arguments: ["audience 7/10", "Quality: 4/5", "SBD 9/10", "sound 8.5/10", "very good 9/10", "aud - 8/10, a few cuts"])
    func aRatingIsNoDay(_ text: String) { #expect(DateScanner.scan(tidy(text)).isEmpty) }
    @Test(arguments: ["recorded 7/10", "7/10 audience", "SBD 7/10 1982", "Fox Theatre 7/10", "quality 11/10", "audience 7/12"])
    func aDayIsNoRating(_ text: String) { #expect(DateScanner.scan(tidy(text)).contains { !$0.monthDay.isEmpty }) }
    @Test func aRatingLeavesTheDate() { #expect(days("aud 7/10/92").contains("1992-07-10")) }

    @Test func questionsSayDatesInWords() {
        #expect(Facts.spoken(ShowDate(2019)) == "sometime in 2019" && Facts.spoken(ShowDate(2019, 5)) == "May 2019, day unknown" && Facts.spoken(ShowDate(2019, 5, 8)) == "May 8, 2019")
        for (d, text) in [("1994", "sometime in 1994"), ("July 1994", "July 1994, day unknown")] {
            let q = shows("tape 4", page: "Wilco\n\(d)\nEbbets Field, Denver, CO\n\n" + songs.joined(separator: "\n")).first?.questions.first { $0.topic == .date }
            #expect(q?.text.contains(text) == true && q?.text.contains("??") == false, "\(q?.text ?? "none")")
        }
    }
}

@Suite struct TitleRuleTests {
    private func titles(_ t: [String], page: Bool) -> [String?] {
        shows("Wilco 1999-07-19", titles: page ? nil : t, page: page ? "Wilco\n1999-07-19\nEbbets Field, Denver, CO\n\n" + t.enumerated().map { "\($0 + 1). \($1)" }.joined(separator: "\n") + "\n" : nil).first?.tracks.map { $0.title.certainty > .unsure ? $0.title.value : nil } ?? []
    }
    @Test(arguments: ["7:30 Train", "4:20 Shuffle", "12:15", "3:05 AM Waltz"], [true, false]) func anHourInANameStays(_ name: String, _ page: Bool) {
        var t = songs; t[3] = name
        #expect(titles(t, page: page) == t)
    }
    @Test(arguments: [true, false]) func lengthsInFrontComeOff(_ page: Bool) {
        #expect(titles(songs.enumerated().map { "\($0 + 4):15 \($1)" }, page: page) == songs)
        var t = songs; t[3] = "05:32 Tin Roof"
        #expect(titles(t, page: page) == songs, "nobody writes an hour that way")
    }
    @Test(arguments: ["one file", "One File", "two tracks", "split across two tracks", "same track", "tracked together", "continues on disc 2"]) func aRemarkAboutTheFilesIsNoName(_ r: String) { #expect(TitleCleaner.clean("Long Road (\(r))").title == "Long Road") }
    @Test(arguments: ["Long Road (Part 2)", "Long Road (Reprise)", "Long Road (The Track of My Shoes)", "Long Road (One More Mile)", "(One Track Mind) Long Road"]) func otherBracketsStay(_ s: String) { #expect(TitleCleaner.clean(s).title == s) }
    @Test(arguments: [("Track 04 (banter)", "Banter"), ("Track 04 [applause]", "Applause"), ("04 (crowd noise)", "Crowd noise"), ("(banter)", "(banter)")]) func aStageWordAloneIsTheTitle(_ s: String, _ t: String) {
        #expect(TitleCleaner.clean(s).title == t && Songs.isBetweenSongs(t))
        #expect(TitleCleaner.clean("Long Road (banter)").title == "Long Road")
        #expect(TitleCleaner.clean("º Long Road").title == "Long Road" && TitleCleaner.clean("Long Road (bis)").title == "Long Road")
        #expect(TitleCleaner.isGeneric("não sei o nome") && !TitleCleaner.isGeneric("I Don't Know") && !TitleCleaner.isGeneric("The Name of the Road"))
    }
    @Test func encoreOnAShortTrack() throws {
        var t = songs; t[3] = "Encore"
        func title(_ s: Double) throws -> Finding<String> { try #require(shows("Wilco 1999-07-19", seconds: [313, 326, 339, s, 365], titles: t).first).tracks[3].title }
        #expect(try title(50).value == "Encore" && title(50).certainty > .unsure)
        #expect(try title(400).value == nil, "a song whose name nobody wrote")
    }
}

@Suite struct VagueRoomTests {
    @Test(arguments: [("some club near Tulsa, OK", "Tulsa"), ("Some bar in Denver, CO", "Denver"), ("some club, Tulsa, OK", "Tulsa"), ("unknown club in Boston", "Boston"), ("a small club outside Austin, TX", "Austin"), ("somewhere near Denver", "Denver"), ("some college gym, Ames, IA", "Ames")])
    func theTownCountsTheRoomDoesNot(_ line: String, _ town: String) {
        let p = PlaceParser.parse(line)
        #expect(p.unknownRoom && p.place.venue == nil && p.place.city == town)
    }
    @Test(arguments: [("Somewhere Else Tavern, Greensboro, NC", "Somewhere Else Tavern"), ("Some Place Else, Denver, CO", "Some Place Else"), ("A Place in the Sun, Denver, CO", "A Place in the Sun"), ("Smalls, New York, NY", "Smalls")])
    func roomsThatAreCalledSo(_ line: String, _ room: String) { #expect(PlaceParser.parse(line).place.venue == room) }
    /// No other word may take the empty place.
    @Test(arguments: [("Wilco 1994-07-20 Golden Reel", "some club near Tulsa, OK"), ("tape 4", "some club near Tulsa, OK\nPaper Lantern"), ("Golden Reel/Wilco 1994-07-20", "Venue: a small bar outside Tulsa, OK")]) func nothingFillsTheGap(_ dir: String, _ place: String) throws {
        let s = try #require(shows(dir, page: "Wilco\n7/20/94\n\(place)\n\n" + songs.joined(separator: "\n") + "\n").first)
        #expect(s.place.value?.venue == nil && s.place.value?.city == "Tulsa" && s.questions.contains { $0.topic == .venue }, "\(s.place)")
    }
    @Test func aRoomSomebodyKnewStillCounts() throws {
        let s = try #require(shows("Wilco/1994-07-20 Cain's Ballroom", page: "Wilco\n7/20/94\nsome club in Tulsa, OK\n\n" + songs.joined(separator: "\n") + "\n").first)
        #expect(s.place.value?.venue == "Cain's Ballroom")
    }
}

/// An album named like a room or a town is a show only when the stage can be heard in it, and then it asks.
@Suite struct RoomAlbumTests {
    private func sorted(_ album: String, _ titles: [String], artist: String = "Marlow Kites") -> SortResult {
        Sorter.sort(titles.enumerated().map { i, x in
            var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + i * 31) * 44100; a.audioHash = "h\(i)"; a.tags.artist = artist; a.tags.album = album; a.tags.title = x; a.tags.date = "1994"
            return InputFile(path: "Music/\(artist)/\(album)/0\(i + 1) \(x).flac", size: Int64(i), audio: a)
        })
    }
    @Test(arguments: ["The Blue Heron Room", "Dunmore Tavern", "Tulsa"]) func theStageMakesItAShow(_ album: String) {
        for t in [songs.map { $0 + " (live)" }, songs + ["Stage Banter"]] {
            let r = sorted(album, t)
            #expect(r.loose.isEmpty && r.shows.count == 1 && r.shows.allSatisfy { !$0.isSorted })
        }
        #expect(sorted(album, songs).shows.isEmpty, "a record")
        #expect(sorted(album, songs.dropLast() + ["Slow Ferry (live)"]).shows.isEmpty, "one bonus song")
    }
    @Test(arguments: [("Paper Lantern", "Marlow Kites"), ("Boston", "Boston"), ("The Basement Studio Sessions", "Marlow Kites")]) func otherRecordsStayLoose(_ album: String, _ artist: String) { #expect(sorted(album, songs.map { $0 + " (live)" }, artist: artist).shows.isEmpty) }
    @Test func anIntroIsOnManyRecords() { #expect(sorted("House", ["Intro"] + songs).shows.isEmpty) }
}
