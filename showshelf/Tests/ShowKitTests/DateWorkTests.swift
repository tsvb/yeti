import Testing
@testable import ShowKit

/// Dates that no single line gives in full.
private func files(_ folder: String, _ stem: String = "0", comment: String? = nil, date: String? = nil, seed: Int = 0) -> [InputFile] {
    (1...5).map { n in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(200 + n * 17 + seed * 7) * 44100; a.tags.comment = comment; a.tags.date = date; return InputFile(path: "\(folder)/\(stem)\(n).flac", size: Int64(n), audio: a) }
}
private func note(_ folder: String, _ head: String) -> InputFile { InputFile(path: folder + "/info.txt", size: 9, text: Array((head + "\n\n1. Willin'\n2. Two Trains\n3. Fat Man\n4. Tripe Face Boogie\n5. Dixie Chicken\n").utf8)) }
private func date(_ all: [InputFile], _ folder: String) -> String? {
    Sorter.sort(all).shows.first { $0.folders.contains(folder) }.flatMap { $0.date.certainty > .unsure ? $0.date.value?.text : nil }
}

struct DateWorkTests {
    @Test(arguments: [("the third Thursday of July 1973", "1973-07-19"), ("July the 19th, 1973", "1973-07-19"), ("Christmas Eve 1973", "1973-12-24"), ("Thanksgiving 1973", "1973-11-22"), ("Labor Day 1973", "1973-09-03"), ("last Monday in May 1973", "1973-05-28"), ("Thursday Night Live 1973", "nil"), ("The Third Man 1973", "nil")])
    func daysByName(_ text: String, _ wanted: String) {
        #expect(DateScanner.scan(text).first(where: \.isComplete)?.dates.first?.text ?? "nil" == wanted)
    }

    @Test func theYearIsInTheTags() {
        #expect(date(files("Box/feat", date: "1973") + [note("Box/feat", "Little Feat\nEbbets Field, Denver\nThursday, July 19")], "Box/feat") == "1973-07-19")
    }

    @Test func theMonthHereTheDayThere() {
        #expect(date(files("Box/Little Feat 1973-07") + [note("Box/Little Feat 1973-07", "Little Feat\nEbbets Field, Denver\nThursday the 19th")], "Box/Little Feat 1973-07") == "1973-07-19")
    }

    @Test func aWeekdaySettlesTheOrder() {
        // September 11, 1989 was a Monday, November 9 a Thursday.
        #expect(date(files("Box/feat") + [note("Box/feat", "Little Feat\nEbbets Field, Denver\n11/9/89\nMonday night")], "Box/feat") == "1989-09-11")
        #expect(date(files("Box/feat") + [note("Box/feat", "Little Feat\nEbbets Field, Denver\n11/9/89\nThursday night")], "Box/feat") == "1989-11-09")
    }

    @Test func otherFoldersShowTheOrder() {
        var all = files("Box/feat 1989") + [note("Box/feat 1989", "Little Feat\n11/9/89")]
        for (i, (iso, short)) in [("1991-04-03", "3/4/91"), ("1992-08-05", "5/8/92")].enumerated() { all += files("Box/Hot Tuna \(iso)", seed: i + 1) + [note("Box/Hot Tuna \(iso)", "Hot Tuna\n\(short)")] }
        #expect(date(all, "Box/feat 1989") == "1989-09-11")
    }

    @Test func oneDayOfAFestival() {
        let up = "Fests/Pine Fest June 10-12 1994"
        #expect(date(files(up + "/Saturday/Little Feat"), up + "/Saturday/Little Feat") == "1994-06-11")
        let all = files("Fests/Pine Fest 1994/Fri - Hot Tuna") + [note("Fests/Pine Fest 1994/Fri - Hot Tuna", "Hot Tuna\nJune 10, 1994")] + files("Fests/Pine Fest 1994/Sun - Little Feat", seed: 3)
        #expect(date(all, "Fests/Pine Fest 1994/Sun - Little Feat") == "1994-06-12")
    }

    @Test func aCommentCarriesTheNight() {
        #expect(date(files("Box/Little Feat", comment: "Ebbets Field, Denver, July 19 1973. FM.", date: "2001"), "Box/Little Feat") == "1973-07-19")
        #expect(date(files("Box/Little Feat", comment: "transferred March 3 2004", date: "2001"), "Box/Little Feat") == nil)
    }

    @Test func aBroadcastIsNoShow() {
        #expect(date(files("Box/Little Feat 1973-07-19") + [note("Box/Little Feat 1973-07-19", "File date is when it was on the air here.\nLittle Feat")], "Box/Little Feat 1973-07-19") == nil)
    }
}
