import Foundation
import Testing
@testable import ShowKit
@testable import showsort

private struct Folder: ~Copyable {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("audit-" + UUID().uuidString)
    init() throws { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: url) }
    func add(_ path: String, _ bytes: [UInt8]) throws {
        let f = url.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(bytes).write(to: f)
    }
    func run(_ args: String...) -> (code: Int32, text: String) {
        var out = ""
        let code = CLI.run(args) { out += $0 + "\n" }
        return (code, out)
    }
}
private let head = AnswerCSV.columns.joined(separator: ",")
private func read(_ rows: String...) -> AnswerCSV.Reading { AnswerCSV.read(Data(([head] + rows).joined(separator: "\n").utf8)) }

@Test func auditVerdictNeverRoundsUp() {
    func text(_ right: Int, _ total: Int, wrong: Int = 0) -> String {
        var r = ScoreReport(), out = ""
        for i in 0..<total { r.shows.append(ShowScore(answer: i, outcome: i < right ? .right : i < right + wrong ? .confidentlyWrong : .askedForHelp, problems: [], admitted: [])) }
        #expect(CLI.totals(r, unreadable: 0) { out += $0 + "\n" } == 0)
        CLI.verdict(r) { out += $0 + "\n" }
        return out
    }
    let near = text(2374, 2500)
    #expect(near.contains("(94.9%)") && !near.contains("95.0%") && near.contains("NOT REACHED"))
    #expect(!text(95, 100).contains("NOT REACHED") && text(94, 100).contains("NOT REACHED") && text(95, 101).contains("NOT REACHED"))
    #expect(text(97, 100, wrong: 3).contains("Confident wrong answers: 3"))
    #expect(text(20, 20).contains("trial run") && !text(100, 100).contains("trial run"))
}

@Test func auditScoreRefusesAndNamesNothing() throws {
    let f = try Folder()
    for n in [1, 2, 10] { try f.add("shows/Secret Band/\(n) Hidden, Song.flac", TagFixtures.bytes("a.flac")) }
    try f.add("shows/Private Tape/broken.flac", Array("no music".utf8))
    let shows = f.url.path + "/shows", sheet = f.url.path + "/sheet.csv"
    #expect(f.run("answers", shows, "-o", shows + "/sheet.csv").code == 1, "nothing is written among the recordings")
    #expect(f.run("answers", shows, "-o", sheet).code == 0)
    #expect(f.run("answers", shows, "-o", sheet).code == 1)
    let blank = try String(contentsOfFile: sheet, encoding: .utf8)
    let rows = try #require(AnswerCSV.parse(blank))
    #expect(rows.count == 5 && rows.dropFirst().map { $0[2] } == ["broken.flac", "1 Hidden, Song.flac", "2 Hidden, Song.flac", "10 Hidden, Song.flac"])

    var said = ""
    func score(_ rows: [[String]], _ separator: String = ",", _ end: String = "\r\n") throws -> (code: Int32, text: String) {
        try rows.map { $0.map { "\"" + $0 + "\"" }.joined(separator: separator) }.joined(separator: end).write(toFile: sheet, atomically: true, encoding: .utf8)
        let r = f.run("score", shows, sheet)
        said += r.text
        return r
    }
    #expect(try score(rows).text.contains("NO SCORE"))
    var filled = rows
    for i in 1...4 { filled[i][3] = "Quiet Title" }
    for i in [1, 2] { filled[i].replaceSubrange(4..<11, with: ["Hush Quartet", "2001", "2", "3", "Whisper Hall", "Mumbleton", "OH"]) }
    let whole = try score(filled)
    #expect(whole.code == 0 && whole.text.contains("2 shows") && whole.text.contains("NOT REACHED") && whole.text.contains("trial run"))
    #expect(try score(filled, ";", "\r").text == whole.text)
    // Blank cells, a deleted row, a changed file name, a deleted show: never a smaller test.
    for (row, column) in [(1, 3), (2, 4), (2, 5), (2, 8), (2, 9), (2, 10), (3, 3)] {
        var part = filled
        part[row][column] = ""
        #expect(try score(part).code == 2, "row \(row) column \(column)")
    }
    var part = filled
    part.remove(at: 4)
    #expect(try score(part).code == 2)
    part = filled; part[3][2] = "Mistyped.flac"
    #expect(try score(part).code == 2)
    part = filled; part.remove(at: 1)
    #expect(try score(part).code == 2)
    part[0][3] = "Tune"
    #expect(try score(part).code == 2)
    part = filled; part[1][0] = "none"
    let aside = try score(part)
    #expect(aside.code == 0 && aside.text.contains("1 shows") && aside.text.contains("Left out as not concerts, by the sheet: 1"))
    try Data([0xD0, 0xCF, 0x11, 0xE0, 0xFF]).write(to: URL(fileURLWithPath: sheet))
    for r in [f.run("score", shows, sheet), f.run("score", shows, sheet, "--json"), f.run("score", shows + "/Secret Nowhere", sheet), f.run("score", shows, f.url.path + "/Private.csv")] {
        #expect(r.code != 0)
        said += r.text
    }
    // JSON: a deleted entry is noticed too.
    let json = f.url.path + "/sheet.json"
    try #"{"shows":[{"folders":["Secret Band"],"band":"Hush Quartet","date":null,"venue":null,"city":null,"songs":null}]}"#.write(toFile: json, atomically: true, encoding: .utf8)
    let short = f.run("score", shows, json)
    #expect(short.code == 2 && short.text.contains("nowhere on the sheet"))
    said += short.text
    try #"{"shows":[],"notShows":["Secret Band","Private Tape"]}"#.write(toFile: json, atomically: true, encoding: .utf8)
    #expect(f.run("score", shows, json).code == 2)
    for word in ["Secret", "Hidden", "Private", "broken", "Quiet", "Hush", "Whisper", "Mumble", "2001", "OH", "Mistyped", "Tune", ".flac", "sheet.csv", f.url.path] {
        #expect(!said.contains(word), "\(word)")
    }
}

@Test func auditSpreadsheetSaysWhatItMeans() throws {
    let r = read(#"7,A,1.x,"Dark, ""Star""",Phish OR Phish Trio,1997,12,unknown,Hall,unknown OR Morrison,CO,Early,,"#, "7,A,2.x,not a song,,,,,,,,,,", "7,A,3.x,unknown,,,,,,,,,,", "7,A,3b.x,repeat,,,,,,,,,,",
                 "8,B,1.x,,,,,,,,,,7,", "none,C,1.x,,,,,,,,,,,",
                 "9,D,1.x,One,X,1999,1,2,unknown,unknown,unknown,,,0:00", "9,D,1.x,Two,,,,,,,,,,12:30", "9,D,1.x,Three,,,,,,,,,,75:00:00")
    #expect(r.faults.isEmpty, "\(r.faults)")
    let a = r.sheet.shows[0], c = r.sheet.shows[2]
    #expect(a.songs == [#"Dark, "Star""#, "Not a song", nil] && a.notSongs == [1] && a.songFiles == ["A/1.x", "A/2.x", "A/3.x"] && a.files?.count == 4)
    #expect(a.band == "Phish" && a.bandAlso == ["Phish Trio"] && a.date == nil && a.partialDate == "1997-12" && a.city == nil && a.cityAlso == ["Morrison"] && a.day == "early")
    #expect(r.sheet.shows[1].duplicateOf == "A/1.x" && r.sheet.notShows == ["C/1.x"])
    #expect(c.date == "1999-01-02" && c.venue == nil && c.starts == [0, 750, 4500] && c.songs?.count == 3)
    #expect(r.labels[2] == "Show 9 (row 8)")
    for bad in ["x,A,1.x,S,B,1999,1,2,V,C,OH,,,", "1,A,1.x,S,B,99,1,2,V,C,OH,,,", "1,A,1.x,S,B,1999,May,2,V,C,OH,,,", "1,A,1.x,,,,,,,,,,1,", "1,A,1.x,,,,,,,,,,5,", "1,A,,S,B,1999,1,2,V,C,OH,,,"] {
        #expect(read(bad).faults.count == 1, "\(bad): \(read(bad).faults)")
    }
    #expect(read("1,A,1.x,S,B,1999,1,2,V,C,OH,,,", "1,A,2.x,S,Other,,,,,,,,,").faults.count == 1)
    #expect(AnswerCSV.read(Data("\"open".utf8)).faults.count == 1)
}

/// The best an app could do, scored through a filled-in spreadsheet.
@Test func auditSpreadsheetCanBePassed() throws {
    var info = AudioInfo()
    info.codec = .flac
    let files = [("Ä", "1.x"), ("Ä", "2.x")]
    var rows = try #require(AnswerCSV.parse(String(decoding: AnswerCSV.blank([files]), as: UTF8.self)))
    rows[1].replaceSubrange(3..<11, with: ["One", "X", "1999", "1", "2", "Some Hall", "Akron", "OH"])
    rows[2][3] = "Two"
    let r = AnswerCSV.read(Data(rows.map { $0.joined(separator: ",") }.joined(separator: "\n").utf8))
    #expect(r.faults.isEmpty)
    var s = SortedShow(id: "1", band: Finding("X", .sure), date: Finding(ShowDate(1999, 1, 2), .sure), place: Finding(Place(venue: "Some Hall", city: "Akron", region: "OH"), .sure),
                       tracks: [SortedTrack(number: 1, title: Finding("One", .sure), file: "Ä/1.x"), SortedTrack(number: 2, title: Finding("Two", .sure), file: "Ä/2.x")], order: .sure, folders: ["Ä"])
    let input = files.map { InputFile(path: $0.0 + "/" + $0.1, size: 1, audio: info) }
    let good = Scoring.score(SortResult(shows: [s]), files: input, answers: r.sheet, labels: r.labels)
    #expect(good.sheetFaults.isEmpty && good.count(.right) == 1 && good.untied == 0 && good.uncovered == 0)
    s.tracks[0].file = "Ä/2.x"; s.tracks[1].file = "Ä/1.x"
    #expect(Scoring.score(SortResult(shows: [s]), files: input, answers: r.sheet).count(.confidentlyWrong) == 1)
}
