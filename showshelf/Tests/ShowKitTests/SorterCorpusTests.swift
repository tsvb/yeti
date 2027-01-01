import Foundation
import Testing
@testable import ShowKit
@testable import showsort

/// Every made-up show, sorted and marked. The floors only ever go up. They measure what the sorter finds out, so a band that is only
/// likely counts as found here; `onlyLikelyBandsAreAsked` has what asking about it changes.
private let floors: [(name: String, right: Double, wrong: Double)] = [("dev-", 0.94, 0.0325), ("messy-", 0.785, 0.032), ("layouts-", 0.84, 0.02), ("sorter-", 0.85, 0.004), ("songs-", 0.94, 0.0)]

private func corpora(_ prefix: String) throws -> [Corpus.Case] {
    let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Corpus")
    return try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.hasPrefix(prefix) }
        .sorted { $0.path < $1.path }.flatMap { try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: $0)).cases }
}

@Test(arguments: floors.map(\.name)) func corpusStaysSorted(prefix: String) throws {
    let floor = floors.first { $0.name == prefix }!
    var outcomes: [ShowScore.Outcome] = []
    for c in try corpora(prefix) {
        let files = c.files.map(\.input)
        outcomes += Scoring.score(Sorter.examine(files, askingLikelyBands: false).result, files: files, answers: c.answer).shows.map(\.outcome)
    }
    #expect(outcomes.count > 100)
    let n = Double(outcomes.count)
    #expect(Double(outcomes.count { $0 == .right || $0 == .rightlyUnknown }) / n >= floor.right)
    print(prefix, Double(outcomes.count { $0 == .right || $0 == .rightlyUnknown }) / n, Double(outcomes.count { $0 == .confidentlyWrong }) / n)
    #expect(Double(outcomes.count { $0 == .confidentlyWrong }) / n <= floor.wrong)
}

/// The listener's own result: a show whose band is only likely is asked about, and nothing else about it changes.
@Test func onlyLikelyBandsAreAsked() throws {
    var right = (found: 0, now: 0), wrong = (found: 0, now: 0), asked = 0
    for c in try corpora("messy-") {
        let files = c.files.map(\.input), found = Sorter.examine(files, askingLikelyBands: false).result, now = Sorter.sort(files)
        for (a, b) in zip(found.shows, now.shows) where a != b {
            #expect(a.isSorted && a.band.certainty == .likely && !b.isSorted && b.questions.map(\.topic) == [.band] && b.band.value == a.band.value)
            var same = b; same.band = a.band; same.questions = []
            #expect(same == a)
            asked += 1
        }
        let x = Scoring.score(found, files: files, answers: c.answer).shows.map(\.outcome), y = Scoring.score(now, files: files, answers: c.answer).shows.map(\.outcome)
        right.found += x.count { $0 == .right }; right.now += y.count { $0 == .right }
        wrong.found += x.count { $0 == .confidentlyWrong }; wrong.now += y.count { $0 == .confidentlyWrong }
    }
    #expect(asked > 0 && right.found - right.now <= asked && wrong.now <= wrong.found, "\(asked) \(right) \(wrong)")
}

/// Retagging or renaming a folder must not make it a new show: favorites and notes hang on the id.
@Test func idsSurviveRenamingAndRetagging() throws {
    for c in try corpora("sorter-") {
        let files = c.files.map(\.input)
        let renamed = files.map { f -> InputFile in
            var g = f; g.path = "Moved/" + f.path
            if var a = g.audio { a.tags.album = "Another album"; a.tags.comment = "edited"; g.audio = a }
            return g
        }
        let a = Sorter.sort(files).shows, b = Sorter.sort(renamed).shows
        guard a.map({ $0.tracks.map(\.file) }) == b.map({ $0.tracks.map { String($0.file.dropFirst(6)) } }) else { continue }
        #expect(a.map(\.id) == b.map(\.id), "\(c.name)")
    }
}

/// Every audio file ends up in a show, among the loose ones or in a copy, once.
@Test func noFileIsLostOrShownTwice() throws {
    for c in try corpora("sorter-") + corpora("dev-") + corpora("messy-") {
        let files = c.files.map(\.input), r = Sorter.sort(files)
        let audio = Set(files.filter { $0.audio != nil }.map(\.path))
        var seen: [String: Int] = [:]
        for s in r.shows { for f in Set(s.tracks.map(\.file)).union(s.duplicates.flatMap(\.files)) { seen[f, default: 0] += 1 } }
        for f in r.loose { seen[f, default: 0] += 1 }
        #expect(audio.isSubset(of: seen.keys), "\(c.name): lost \(audio.subtracting(seen.keys).prefix(3))")
        #expect(!seen.values.contains { $0 > 1 }, "\(c.name)")
    }
}

/// The order files are handed over in is an accident of the disk.
@Test func handingFilesOverInAnotherOrderChangesNothing() throws {
    for c in try corpora("sorter-") {
        let files = c.files.map(\.input)
        let a = Sorter.sort(files), b = Sorter.sort(files.reversed())
        #expect(Set(a.shows.map(\.id)) == Set(b.shows.map(\.id)), "\(c.name)")
        #expect(Set(a.shows.map { "\($0.band.value ?? "-") \($0.date.value?.text ?? "-") \($0.tracks.map { $0.title.value ?? "-" })" }) == Set(b.shows.map { "\($0.band.value ?? "-") \($0.date.value?.text ?? "-") \($0.tracks.map { $0.title.value ?? "-" })" }), "\(c.name)")
    }
}

private let flac = { var a = AudioInfo(); a.codec = .flac; return a }()

private struct Dice { var s: UInt64; mutating func roll(_ n: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(max(1, n))) } }

/// Cut, swapped, repeated and scrambled bytes in names, tags and text files: any answer will do, a crash won't.
@Test(arguments: 1...6) func damagedInputNeverTraps(seed: UInt64) throws {
    var d = Dice(s: seed &* 7919)
    let cases = try corpora("dev-") + corpora("messy-")
    let odd: [[UInt8]] = [[0], [0xFF, 0xFE], [0xC3], [0x28], [0x29], [0x3E, 0x3E], [0x2D], [0x3A], [0x2F], [0x20, 0x20], [0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39, 0x39], [0xE2, 0x80], [0x0A], [0x3C, 0x6C, 0x69], [0x7B, 0x5C, 0x72, 0x74, 0x66], [0x5B]]
    func hurt(_ b: [UInt8]) -> [UInt8] {
        var b = b
        for _ in 0..<(1 + d.roll(6)) {
            let i = d.roll(b.count + 1)
            switch d.roll(4) {
            case 0: b.insert(contentsOf: odd[d.roll(odd.count)], at: i)
            case 1: b.removeSubrange(i..<min(b.count, i + d.roll(30)))
            case 2: if i < b.count { b[i] = UInt8(d.roll(256)) }
            default: b = Array(b[i...] + b[..<i])
            }
        }
        return b
    }
    for _ in 0..<400 {
        var files = cases[d.roll(cases.count)].files.map(\.input)
        for i in files.indices {
            if let t = files[i].text { files[i].text = hurt(t) }
            if d.roll(3) == 0 { files[i].path = String(decoding: hurt(Array(files[i].path.utf8)), as: UTF8.self) }
            if d.roll(3) == 0, var a = files[i].audio {
                a.tags.title = a.tags.title.map { String(decoding: hurt(Array($0.utf8)), as: UTF8.self) }
                a.tags.album = a.tags.album.map { String(decoding: hurt(Array($0.utf8)), as: UTF8.self) }
                a.tags.artist = a.tags.artist.map { String(decoding: hurt(Array($0.utf8)), as: UTF8.self) }
                a.frames = [nil, 0, -1, .max, .min, 44_100][d.roll(6)]; a.sampleRate = [nil, 0, 1, -5, .max, 44_100][d.roll(6)]
                files[i].audio = a
            }
        }
        _ = Sorter.sort(files)
    }
}

/// Text made to be slow: long runs of whatever the reader looks for.
@Test(.timeLimit(.minutes(4))) func hostileTextStaysQuick() {
    for bit in ["(", "[", "((((>", "1. ", "a, ", "> ", "12/12/12 ", "- ", "not ", "labeled ", "Set 1: ", "é", "\t", "* ", "Fillmore ", "\n", "x\n", "1. a\n", "Set 1\n", "5/8/77\nBertha\nDeal\nLoser\n", "<li>", "{\\rtf1 "] {
        let text = Array(String(repeating: bit, count: 400_000 / bit.utf8.count).utf8)
        let clock = ContinuousClock(), start = clock.now
        _ = Sorter.sort((1...12).map { InputFile(path: "a/t\($0).flac", size: 1, audio: flac) } + [InputFile(path: "a/x.txt", size: 1, text: text)])
        let took = clock.now - start
        #expect(took < .seconds(10), "\(bit.debugDescription) took \(took)")
    }
}

/// 50,000 files in about 2,500 folders, each with its text file.
@Test func aBigShelfSortsQuickly() {
    var files: [InputFile] = []
    for n in 0..<2500 {
        let date = "\(1970 + n % 50)-0\(1 + n % 9)-\(10 + n % 18)", dir = "Shelf/Band \(n % 60)/b\(n % 60)-\(date).\(n)"
        for t in 1...20 { files.append(InputFile(path: "\(dir)/d1t\(t < 10 ? "0" : "")\(t).flac", size: Int64(1_000_000 + n * 100 + t), audio: flac)) }
        files.append(InputFile(path: "\(dir)/info.txt", size: 400, text: Array("Iron Lark\n\(date)\nTurner Hall\nMilwaukee, WI\n\nSource: SBD > DAT > FLAC\n\nSet 1:\n\((1...20).map { "\($0). Song Number \($0) \(n)" }.joined(separator: "\n"))\n".utf8)))
    }
    let clock = ContinuousClock(), start = clock.now
    let r = Sorter.sort(files)
    let took = clock.now - start
    print("52,500 files sorted in \(took)")
    #expect(r.shows.count == 2500)
    // Debug builds on a busy machine are slow; quadratic work would take many minutes.
    #expect(took < .seconds(300))
}
