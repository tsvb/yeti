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
