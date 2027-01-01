/// Songs that lie about with no date: one band's, numbered, and on no record.
/// A record's album tag is a title of its own ("Being There"), and its songs are named; nothing in it speaks of a night. That stays out.
enum LooseSongs {
    /// "Tape 3", "Wilco misc live stuff", "Disc 1": where somebody put the songs, not what a record is called.
    static func isNoTitle(album: String, artist: String?) -> Bool {
        let who = Set(words(artist ?? "")), left = words(album).filter { !who.contains($0) && !$0.utf8.allSatisfy(\.isDigit) && !["the", "of", "my", "and", "a", "b"].contains($0) }
        return !left.isEmpty && left.allSatisfy(carriers.contains)
    }
    private static let carriers: Set<String> = ["tape", "tapes", "cassette", "reel", "disc", "disk", "discs", "cd", "cds", "cdr", "side", "misc", "miscellaneous", "stuff", "live", "show", "shows", "gig", "gigs", "concert", "concerts", "boot", "boots", "bootleg", "bootlegs",
                                                "recording", "recordings", "soundboard", "sbd", "aud", "audience", "unknown", "unlabeled", "unsorted", "random", "assorted", "songs", "tracks", "track", "set", "part", "date", "no"]

    /// Two songs are enough when they are numbered one and two and every name says the same band.
    static func isPair(_ files: [AudioFile], _ tags: TagSummary) -> Bool {
        files.count == 2 && tags.album == nil && Set(files.compactMap { $0.name.code?.track }) == [1, 2] && (front(files.map(\.stem)) ?? (tags.artistShare == 1 ? tags.artist : nil)).map { Gazetteer.band($0) != nil } ?? false
    }

    /// A folder about nothing where several bands' numbered songs lie together, or one band's beside odd files: each band's own, then the rest.
    /// nil unless every band has three songs or more, one of each number, counted from one.
    static func byBand(_ files: [AudioFile], folder: String) -> [[AudioFile]]? {
        guard files.count > 3, Set(files.map(\.dir)).count == 1, !files.contains(where: { $0.name.date != nil || $0.info.tags.album != nil }),
              splitPath(folder).last.map({ words($0).allSatisfy(Draft.shelfWords.contains) }) ?? true else { return nil }
        var by: [String: [AudioFile]] = [:], order: [String] = [], rest: [AudioFile] = []
        for f in files {
            guard let b = (f.info.tags.artist ?? front(f.stem)).flatMap(Gazetteer.band)?.name else { rest.append(f); continue }
            if by[b] == nil { order.append(b) }
            by[b, default: []].append(f)
        }
        guard order.count + (rest.isEmpty ? 0 : 1) > 1, order.count < 9, rest.count < 3, by.values.allSatisfy({ g in
            let n = g.map { number($0) }
            return g.count > 2 && !n.contains(nil) && Set(n).count == g.count && n.contains(1)
        }) else { return nil }
        return order.map { by[$0]! } + (rest.isEmpty ? [] : [rest])
    }
    /// The first number in "01 Wilco - Hey Marie" or "Wilco - 01 - Hey Marie"
    private static func number(_ f: AudioFile) -> Int? {
        let d = Bytes(f.stem.utf8).drop { !$0.isDigit }.prefix(while: \.isDigit)
        return f.info.tags.track ?? (d.count < 3 ? Int(string(Bytes(d))) : nil)
    }
    private static func front(_ stem: String) -> String? {
        let b = Bytes(Bytes(tidy(stem).utf8).drop { !$0.isLetter && $0 < 128 })
        let end = find(" - ", in: b) ?? b.firstIndex(where: \.isDigit) ?? b.count
        return trim(string(Bytes(b[..<min(end, b.firstIndex(where: \.isDigit) ?? end)])), " -_.")
    }

    /// "Wilco" of "Wilco - 01 - Hey Marie", "01 Wilco - Hey Marie" and "01 - Hey Marie - Wilco": what stands at one end of every name, parted from the song.
    static func front(_ stems: [String]) -> String? {
        guard stems.count > 1 else { return nil }
        let all = stems.map { Bytes(tidy(splitOn("_", $0).joined(separator: " ")).utf8) }
        func isMark(_ c: UInt8) -> Bool { [32, 45, 46, 40, 41, 91, 93].contains(c) }
        let bodies = all.map { Bytes($0.drop { $0.isDigit || isMark($0) }) }, least = bodies.map(\.count).min()!, one = bodies[0]
        func name(_ b: Bytes) -> String? { let s = trim(string(b), " -_.,()[]"); return s.utf8.count > 2 && words(s).count < 6 && s.utf8.contains(where: \.isLetter) ? s : nil }
        var n = 0
        while n < least, bodies.allSatisfy({ $0[n] == one[n] }) { n += 1 }
        // A number or a dash must end it: "The Lake" and "The River" are two songs, and no band's.
        var cut = Bytes(one[..<n])
        while cut.last?.isDigit == true { cut.removeLast() }
        let isNumbered = cut.last.map(isMark) ?? false && bodies.allSatisfy { $0.count > cut.count && $0[cut.count].isDigit }
        while let c = cut.last, c != 45, !isNumbered { cut.removeLast(); if c == 32, cut.last == 45 { break } }
        if let s = name(cut) { return s }
        var m = 0
        while m < least, bodies.allSatisfy({ $0[$0.count - 1 - m] == one[one.count - 1 - m] }) { m += 1 }
        let tail = Bytes(one[(one.count - m)...])
        guard let i = find(" - ", in: tail) else { return nil }
        return name(Bytes(tail[(i + 3)...]))
    }
}
