import Testing
@testable import ShowKit

private func isSafe(_ path: String) -> Bool {
    let parts = path.split(separator: "/", omittingEmptySubsequences: false)
    return !parts.isEmpty && parts.count <= 4 && path.utf8.count < 700 && parts.allSatisfy { part in
        !part.isEmpty && !part.hasPrefix(".") && part.utf8.count <= 200
            && !part.unicodeScalars.contains { $0.value < 32 || $0 == "/" || $0 == ":" || $0 == "\\" || $0 == "\u{202E}" }
    }
}

@Test func namesKeepTheShowFolderAndDropWhatIsAbove() {
    #expect(SyncNames.localPaths(for: ["Live/GD/gd77-05-08.sbd/CD1/01.flac", "Live/GD/gd77-05-08.sbd/CD2/01.flac", "Live/GD/gd77-05-08.sbd/info.txt"])
        == ["gd77-05-08.sbd/CD1/01.flac", "gd77-05-08.sbd/CD2/01.flac", "gd77-05-08.sbd/info.txt"])
    #expect(SyncNames.localPaths(for: ["01.flac"]) == ["01.flac"])
    #expect(SyncNames.localPaths(for: []) == [])
}

@Test func namesNeverEscape() {
    let nasty = ["../../../etc/passwd", "/etc/passwd", "..", ".", "", "/", "a/../../b", "a//b", ".hidden", "~/x", "a\0b", "C:\\x\\y",
                 "\u{202E}cod.exe", "a\nb", "...", " ", "x/. /y", "\u{2024}\u{2024}/x"]
    let names = SyncNames.localPaths(for: nasty)
    #expect(names.count == nasty.count)
    #expect(names.allSatisfy(isSafe), "\(names)")
    #expect(Set(names.map(SyncNames.fold)).count == nasty.count)
}

@Test func namesNeverCollide() {
    let tricky = ["d/Song.flac", "d/song.FLAC", "d/caf\u{E9}.flac", "d/cafe\u{301}.flac", "d/stra\u{DF}e.flac", "d/strasse.flac",
                  "d/a:b.flac", "d/a_b.flac", "d/x", "d/x/y.flac", "d/song (2).flac"]
    let names = SyncNames.localPaths(for: tricky)
    #expect(Set(names.map(SyncNames.fold)).count == tricky.count)
    #expect(!names.contains("d/x"), "a file must not take a folder's name")
}

@Test func longNamesAreCutWithTheirEndingKept() {
    let long = String(repeating: "é", count: 5_000)
    let zalgo = "o" + String(repeating: "\u{0301}", count: 9_000)
    let names = SyncNames.localPaths(for: ["\(long)/\(long)1.flac", "\(long)/\(long)2.flac", "\(long)/\(zalgo).mp3",
                                           String(repeating: "deep/", count: 800) + "end.flac"])
    #expect(names.allSatisfy(isSafe))
    #expect(names[0].hasSuffix(".flac") && names[1].hasSuffix(".flac") && names[0] != names[1])
    #expect(names == SyncNames.localPaths(for: ["\(long)/\(long)1.flac", "\(long)/\(long)2.flac", "\(long)/\(zalgo).mp3",
                                                String(repeating: "deep/", count: 800) + "end.flac"]))
}

@Test func manyEqualNamesStayQuick() {
    let names = SyncNames.localPaths(for: (0..<5_000).map { String(repeating: ".", count: $0 % 50) })
    #expect(Set(names).count == 5_000)
}

@Test func namesFuzz() {
    var rng = SystemRandomNumberGenerator()
    let pool: [Unicode.Scalar] = Array("ab.. //\\:\0\n~é\u{0301}\u{200D}\u{202E}ßſSs🎸\u{E000}\u{FFFF}\u{0378}".unicodeScalars)
    for _ in 0..<3_000 {
        let paths = (0..<8).map { _ in
            var s = String.UnicodeScalarView()
            for _ in 0..<Int.random(in: 0...30, using: &rng) { s.append(pool.randomElement(using: &rng)!) }
            return String(s)
        }
        let names = SyncNames.localPaths(for: paths)
        #expect(names.allSatisfy(isSafe), "\(names.filter { !isSafe($0) }.map { Array($0.unicodeScalars) }) \(paths.map { Array($0.unicodeScalars) })")
        #expect(Set(names.map(SyncNames.fold)).count == paths.count)
    }
}

@Test func showKeysArePlainAndDistinct() {
    #expect(SyncNames.key(for: "../..").allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") })
    #expect(SyncNames.key(for: "").count == SyncNames.key(for: "abc").count)
    #expect(Set((0..<2_000).map { SyncNames.key(for: "\($0)") }).count == 2_000)
}

private func entry(_ id: String, _ bytes: Int64 = 100, files: String = "f", answer: String = "a") -> SyncEntry {
    SyncEntry(id: id, title: id, bytes: bytes, filesStamp: files, answerStamp: answer)
}
private func plan(_ list: SyncList, copies: [String: SyncCopy] = [:], staged: [String: Int64] = [:], removedHere: Set<String> = [],
                  free: Int64 = 10_000, allowed: (String) -> Bool = { _ in true }) -> SyncPlan {
    SyncPlanner.plan(list, copies: copies, staged: staged, removedHere: removedHere, free: free, margin: 1_000, allowed: allowed)
}

@Test func planSortsShowsIntoWhatNeedsDoing() {
    let copies = ["same": SyncCopy(filesStamp: "f", answerStamp: "a", bytes: 100),
                  "edited": SyncCopy(filesStamp: "f", answerStamp: "old", bytes: 100),
                  "changed": SyncCopy(filesStamp: "old", answerStamp: "a", bytes: 100),
                  "off": SyncCopy(filesStamp: "f", answerStamp: "a", bytes: 100),
                  "unlisted": SyncCopy(filesStamp: "f", answerStamp: "a", bytes: 100)]
    let p = plan(SyncList(entries: ["same", "edited", "changed", "new", "new", "gone"].map { entry($0) }, removals: ["off", "never-had"]),
                 copies: copies, removedHere: ["gone"])
    #expect(p.upToDate == ["same"])
    #expect(p.refresh.map(\.id) == ["edited"])
    #expect(p.copy.map(\.id) == ["changed", "new"])
    #expect(p.remove == ["off"], "a show missing from the list is never removed")
    #expect(p.bytes == 200)
}

@Test func planLeavesRoomAndLetsSmallerShowsThrough() {
    let list = SyncList(entries: [entry("big", 5_000), entry("small", 400), entry("half", 900)])
    let p = plan(list, staged: ["half": 500], free: 1_900)
    #expect(p.noRoom.map(\.id) == ["big"])
    #expect(p.copy.map(\.id) == ["small", "half"])
    #expect(p.bytes == 800)
    #expect(plan(list, free: 100).copy.isEmpty)
    #expect(plan(SyncList(entries: [entry("a", 500)], removals: ["old"]),
                 copies: ["old": SyncCopy(filesStamp: "", answerStamp: "", bytes: 600)], free: 1_000).copy.map(\.id) == ["a"])
}

@Test func planHonorsTheFreeAllowance() {
    var used = 0
    let p = plan(SyncList(entries: (1...5).map { entry("\($0)") })) { _ in used += 1; return used <= 3 }
    #expect(p.copy.count == 3 && p.locked.map(\.id) == ["4", "5"])
}

@Test func planSurvivesAbsurdNumbers() {
    let p = plan(SyncList(entries: [entry("a", .max), entry("b", .max), entry("c", -5)], removals: ["x"]),
                 copies: ["x": SyncCopy(filesStamp: "", answerStamp: "", bytes: .max)], staged: ["a": -1, "c": .max], free: .max)
    #expect(p.remove == ["x"])
    _ = plan(SyncList(entries: [entry("a")]), free: .min)
}

@Test func halfCopiedFilesResume() {
    let file = SyncFile(path: "a", size: 100, hash: [UInt8](repeating: 1, count: 32)), h = file.hashText
    #expect(SyncPlanner.step(for: file, verified: [h: 100], partial: [:]) == .ready)
    #expect(SyncPlanner.step(for: file, verified: [h: 99], partial: [:]) == .fetch(from: 0))
    #expect(SyncPlanner.step(for: file, verified: [:], partial: [h: 40]) == .fetch(from: 40))
    #expect(SyncPlanner.step(for: file, verified: [:], partial: [h: 100]) == .fetch(from: 0))
    #expect(SyncPlanner.step(for: file, verified: [:], partial: [h: 101]) == .fetch(from: 0))
}

@Test func answersPointAtTheCopies() {
    var show = SortedShow(id: "s", band: .init("B", .sure), date: .init(ShowDate(1977, 5, 8), .sure), place: .unknown,
                          tracks: [SortedTrack(number: 1, title: .init("One", .sure), file: "x/01.flac")], order: .sure, folders: ["x"],
                          textFile: "x/info.txt", artwork: "x/lost.jpg")
    show.duplicates = [DuplicateCopy(folder: "y", files: ["y/01.flac"], match: .identicalAudio, reason: "")]
    let moved = show.relocated(["x/01.flac": "k/x/01.flac", "x/info.txt": "k/x/info.txt"])
    #expect(moved?.tracks[0].file == "k/x/01.flac" && moved?.folders == ["k/x"] && moved?.textFile == "k/x/info.txt")
    #expect(moved?.artwork == nil && moved?.duplicates.isEmpty == true)
    #expect(show.relocated([:]) == nil)
}
