import Foundation
import Testing
@testable import ShowKit
@testable import showsort

private struct Folder: ~Copyable {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("cli-" + UUID().uuidString)
    init() throws { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: url) }
    func add(_ path: String, _ bytes: [UInt8]) throws {
        let f = url.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(bytes).write(to: f)
    }
    func run(_ args: String...) -> (Int32, String) {
        var out = ""
        let code = CLI.run(args) { out += $0 + "\n" }
        return (code, out)
    }
}

@Test func cliScanSkipsWhatItShould() throws {
    let f = try Folder()
    try f.add("shows/Secret Band/CD1/01.flac", TagFixtures.bytes("a.flac"))
    try f.add("shows/Secret Band/CD1/._01.flac", TagFixtures.bytes("a.flac"))
    try f.add("shows/Secret Band/.hidden/02.flac", TagFixtures.bytes("a.flac"))
    try f.add("shows/Secret Band/info.txt", Array("hello".utf8))
    try f.add("shows/Secret Band/bad.mp3", Array("not music at all".utf8))
    try f.add("elsewhere/03.flac", TagFixtures.bytes("a.flac"))
    try FileManager.default.createSymbolicLink(at: f.url.appendingPathComponent("shows/link"), withDestinationURL: f.url.appendingPathComponent("elsewhere"))
    let scan = try #require(FolderScan(f.url.path + "/shows/"))
    #expect(scan.files.map(\.path) == ["Secret Band/CD1/01.flac", "Secret Band/bad.mp3", "Secret Band/info.txt"])
    #expect(scan.unreadable == ["Secret Band/bad.mp3"])
    #expect(scan.files[0].audio?.codec == .flac && scan.files[2].text == Array("hello".utf8))
    #expect(FolderScan(f.url.path + "/nope") == nil)
}

@Test func cliAnswerSheetAndScoreNameNothing() throws {
    let f = try Folder()
    for d in ["CD1", "CD2"] { for n in 1...2 { try f.add("shows/Secret Band/\(d)/0\(n) Hidden Song.flac", TagFixtures.bytes("a.flac")) } }
    let shows = f.url.path + "/shows", sheet = f.url.path + "/sheet.json"
    #expect(f.run("answers", shows, "-o", sheet).0 == 0)
    #expect(f.run("answers", shows, "-o", sheet).0 == 1, "never overwrite a sheet")
    var text = try String(contentsOfFile: sheet, encoding: .utf8)
    #expect(text.contains("Secret Band/CD1") && text.contains("Secret Band/CD2") && text.contains("duplicateOf"))
    let blank = f.run("score", shows, sheet)
    #expect(blank.0 == 2 && blank.1.contains("blanks"))
    text = text.replacingOccurrences(of: "\"\"", with: "\"Secret\"").replacingOccurrences(of: "\"date\" : \"Secret\"", with: "\"date\" : \"2001-02-03\"")
    try text.write(toFile: sheet, atomically: true, encoding: .utf8)
    let scored = f.run("score", shows, sheet)
    #expect(scored.0 == 0 && scored.1.contains("1 shows") && scored.1.contains("CONFIDENTLY WRONG"))
    for word in ["Secret", "Hidden", "CD1", "2001", "sheet.json"] { #expect(!blank.1.contains(word) && !scored.1.contains(word)) }
    try "{ \"Secret".write(toFile: sheet, atomically: true, encoding: .utf8)
    let broken = f.run("score", shows, sheet)
    #expect(broken.0 == 2 && !broken.1.contains("Secret"))
}

/// `--doubt`: a question for what is only likely, and for a venue that is nowhere a name of its own. Off, nothing changes.
@Test func doubtAsksAboutWhatIsOnlyLikely() {
    func show(_ note: String, band: Certainty = .sure, place: Certainty = .sure) -> ([InputFile], SortedShow) {
        let files = [InputFile(path: "box/01 Fennimore Hall.flac", size: 5, audio: AudioInfo()), InputFile(path: "box/x.txt", size: 5, text: Array(note.utf8))]
        return (files, SortedShow(id: "a", band: Finding("Marlow Kites", band), date: Finding(ShowDate(1991, 11, 2), .sure), place: Finding(Place(venue: "Fennimore Hall", city: "Dunmore"), place),
                                  tracks: [SortedTrack(number: 1, title: Finding("Copper Wire", .likely), file: files[0].path)], order: .sure, folders: ["box"]))
    }
    func asked(_ x: ([InputFile], SortedShow)) -> [Question.Topic] { Doubt.doubted(x.1, x.0).questions.map(\.topic) }
    let plain = show("Marlow Kites\nFennimore Hall, Dunmore")
    #expect(Doubt.doubted(plain.1, plain.0) == plain.1)
    #expect(asked(show("Fennimore Hall, Dunmore", band: .likely)) == [.band])
    #expect(asked(show("Fennimore Hall, Dunmore", place: .likely)) == [.venue])
    // In a sentence and in a file's name only.
    let loose = show("we got to Fennimore Hall late")
    #expect(asked(loose) == [.venue] && !Doubt.doubted(loose.1, loose.0).isSorted)
    #expect(Doubt.sort(plain.0, false) == Sorter.sort(plain.0))
}

@Test func cliCorpusFormat() throws {
    let f = try Folder()
    let json = #"{"cases":[{"name":"one","files":[{"path":"a/1.flac","size":5,"audio":{"codec":"flac","tags":{"other":{},"hasPicture":false}}},{"path":"a/x.txt","size":2,"textString":"é"},{"path":"a/y.txt","size":2,"textBase64":"//4="}],"answer":{"shows":[{"folders":["a"],"band":"X","date":null,"venue":null,"city":null,"region":null,"songs":["Y"],"duplicateOf":null}]}}]}"#
    try f.add("c.json", Array(json.utf8))
    let c = try JSONDecoder().decode(Corpus.self, from: Data(json.utf8))
    #expect(c.cases[0].files[1].input.text == [0xC3, 0xA9] && c.cases[0].files[2].input.text == [0xFF, 0xFE])
    let r = f.run("score-corpus", f.url.path + "/c.json", "--detail")
    #expect(r.0 == 0 && r.1.contains("1 shows"))
    #expect(f.run("score-corpus").0 == 2 && f.run().0 == 2 && f.run("--help").0 == 0)
}

/// A sorter that copies the answer sheet must score full marks on every made-up case, and one that then swaps in a
/// wrong band must score none. Guards against a sheet, or a scorer, no engine could satisfy.
@Test func cliCorpusAnswersCanBeMet() throws {
    let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Corpus")
    for url in try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) where url.pathExtension == "json" {
        for c in try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: url)).cases {
            let files = c.files.map(\.input)
            func own(_ a: AnswerShow) -> [String] {
                if let f = a.files { return f }
                // A folder means what it holds, disc folders included, unless another answer names those.
                let named = Set(c.answer.shows.flatMap(\.folders))
                return files.filter { f in
                    guard f.audio != nil else { return false }
                    var folder = f.path.split(separator: "/").dropLast()
                    while !folder.isEmpty, !named.contains(folder.joined(separator: "/")) { folder.removeLast() }
                    return a.folders.contains(folder.joined(separator: "/"))
                }.map(\.path)
            }
            var shows: [SortedShow] = []
            for (i, a) in c.answer.shows.enumerated() where a.duplicateOf == nil {
                let mine = own(a), songs = a.songs ?? mine.map { _ in nil }
                let place = Place(venue: a.venue, city: a.city, region: a.region)
                var s = SortedShow(id: "\(i)", band: Finding(a.band, .sure), date: Finding((a.date ?? a.partialDate).flatMap(Names.date), .sure), showOfDay: a.day,
                                   place: Finding(place, a.venue == nil && a.city == nil ? .unsure : .sure),
                                   tracks: songs.enumerated().map { n, t in SortedTrack(number: n + 1, title: Finding(t, .sure), file: a.songFiles?[n] ?? mine[songs.count > mine.count ? n * mine.count / songs.count : n]) },
                                   order: .sure, folders: a.folders)
                if songs.count > mine.count, let starts = a.starts { for n in songs.indices { s.tracks[n].startSeconds = starts[n] } }
                let copies = c.answer.shows.filter { d in d.duplicateOf.map { a.folders.contains($0) } ?? false }
                s.duplicates = copies.map { DuplicateCopy(folder: $0.folders[0], files: own($0), match: .identicalAudio, reason: "") }
                if mine.count > songs.count { s.duplicates.append(DuplicateCopy(folder: a.folders[0], files: Array(mine[songs.count...]), match: .identicalAudio, reason: "")) }
                shows.append(s)
            }
            let r = Scoring.score(SortResult(shows: shows), files: files, answers: c.answer)
            #expect(r.sheetFaults.isEmpty, "\(c.name): \(r.sheetFaults)")
            // The first answer must do by itself, except where the sheet leaves a fact blank and lists what else is fair.
            let blanks = c.answer.shows.count { ($0.region == nil && !($0.regionAlso ?? []).isEmpty) || ($0.city == nil && !($0.cityAlso ?? []).isEmpty) || ($0.venue == nil && !($0.venueAlso ?? []).isEmpty) }
            #expect(r.count(.right) + r.count(.rightlyUnknown) == r.total && r.byAlternative <= blanks, "\(c.name): \(r.shows.flatMap(\.problems))")
            for i in shows.indices { shows[i].band = Finding("Somebody Else", .sure) }
            let bad = Scoring.score(SortResult(shows: shows), files: files, answers: c.answer)
            #expect(bad.count(.confidentlyWrong) == bad.total, "\(c.name)")
        }
    }
}
