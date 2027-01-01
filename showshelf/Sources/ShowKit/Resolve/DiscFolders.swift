/// Folders side by side that differ only in a count: "… A" and "… B", "I" and "II", "pt1" and "pt2", "CD1 …" and "CD2 …".
/// Such names are no proof by themselves, so something else has to say it is one show: a folder above that holds
/// just "A" and "B", the night in the shared name, one page whose songs fill all the folders, or file numbers that run on.
enum DiscFolders {
    private static let marks: Set<String> = ["cd", "disc", "disk", "d", "pt", "part", "tape", "reel", "side", "set"]

    /// Every way to read a name as a count and what is left of it. Unlike `NameParser.part`, which takes only what is plainly a disc.
    static func readings(_ name: String) -> [(kind: String, stem: String, n: Int)] {
        let b = Bytes(tidy(name).utf8)
        var toks: [(key: String, range: Range<Int>)] = [], i = 0
        while i < b.count {
            guard b[i].isWord else { i += 1; continue }
            var j = i; let digit = b[i].isDigit
            while j < b.count, b[j].isWord, b[j].isDigit == digit { j += 1 }
            toks.append((foldKey(string(b[i..<j])), i..<j)); i = j
        }
        guard let last = toks.last else { return [] }
        func count(_ k: String) -> (String, Int)? {
            if let n = Int(k) { return k.utf8.count < 3 && n > 0 && n < 9 ? ("number", n) : nil }
            if let r = ["i", "ii", "iii", "iv", "v", "vi"].firstIndex(of: k) { return ("roman", r + 1) }
            if k.utf8.count == 1, let c = k.utf8.first, (97...104).contains(c) { return ("letter", Int(c) - 96) }
            return nil
        }
        func rest(_ s: ArraySlice<UInt8>) -> String { foldKey(string(s)) }
        var out: [(String, String, Int)] = []
        if let (kind, n) = count(last.key) {
            var a = last.range.lowerBound, k = kind
            if toks.count > 1, marks.contains(toks[toks.count - 2].key) { a = toks[toks.count - 2].range.lowerBound; k = "mark " + kind }
            // "1978-05-1" and "1978-05-2" are two days.
            if k != "number" || a == 0 || b[a - 1] == 32 || b[a - 1] == 40 || b[a - 1] == 91 { out.append((k + " behind", rest(b[..<a]), n)) }
        }
        if toks.count > 1, let (kind, n) = count(toks[0].key), kind == "number", b[toks[0].range.upperBound] != 45 || b.dropFirst(toks[0].range.upperBound + 1).first?.isDigit != true { out.append(("number before", rest(b[toks[0].range.upperBound...]), n)) }
        if toks.count > 2, marks.contains(toks[0].key), let (kind, n) = count(toks[1].key) { out.append(("mark \(kind) before", rest(b[toks[1].range.upperBound...]), n)) }
        // "… LAd1", "… LAd2"
        if toks.count > 2, let n = Int(last.key), n > 0, n < 9, let w = toks.dropLast().last, w.key.utf8.count > 1, w.key.hasSuffix("d"), w.range.upperBound == last.range.lowerBound { out.append(("glued d", rest(b[..<(w.range.upperBound - 1)]), n)) }
        // Two shows of one day, two nights of a stand
        return out.filter { r in !["show", "night", "day", "concert", "gig", "vol", "volume", "week", "early", "late", "track", "song"].contains { r.1 == $0 || r.1.hasSuffix(" " + $0) } }
    }

    /// Folder to count and the name they share, for the folders that are parts of one show.
    /// `open`: nothing speaks against it and nothing for it.
    static func find(_ files: [InputFile], open: inout [String: [String]]) -> [String: (key: String, n: Int)] {
        var audio: [String: [InputFile]] = [:]
        for f in files where f.audio != nil { audio[Grouping.dirName(f.path).0, default: []].append(f) }
        var rows: [String: [(dir: String, n: Int)]] = [:]
        for d in audio.keys {
            let (up, name) = Grouping.dirName(d)
            guard name.utf8.count < 200, NameParser.part(name) == nil else { continue }
            for r in readings(name) { rows["\(up)/\(r.stem)\u{1}\(r.kind)", default: []].append((d, r.n)) }
        }
        rows = rows.filter { r in r.value.count > 1 && r.value.count < 7 && Set(r.value.map(\.n)) == Set(1...r.value.count) }
        guard !rows.isEmpty else { return [:] }
        var texts: [String: [InputFile]] = [:]
        for f in files where f.audio == nil { if let t = f.text, !t.isEmpty, t.count < 100_000 { texts[Grouping.dirName(f.path).0, default: []].append(f) } }
        func pages(_ d: String) -> [String] {
            (texts[d] ?? []).compactMap { f in
                let (st, ext) = stem(Grouping.dirName(f.path).1), t = TextFile(path: f.path, dir: d, stem: st, ext: ext, bytes: f.text!)
                return t.isSidecar ? nil : t.string
            }
        }
        var out: [String: (key: String, n: Int)] = [:]
        for (key, row) in rows.sorted(by: { $0.key < $1.key }) where !row.contains(where: { out[$0.dir] != nil }) {
            let dirs = row.sorted { $0.n < $1.n }.map(\.dir), up = Grouping.dirName(dirs[0]).0
            // The same songs in each are copies.
            let lengths = dirs.map { audio[$0]!.compactMap { $0.audio?.seconds.flatMap { $0 >= 0 && $0 < 1e6 ? Int($0 * 4) : nil } } }
            if zip(lengths, lengths.dropFirst()).contains(where: { a, b in b.count { a.contains($0) } * 2 > b.count && !b.isEmpty }) { continue }
            let own = dirs.map(pages), nights = own.map { Set($0.compactMap(ShowTextParser.topDate).flatMap { $0 }) }.filter { !$0.isEmpty }
            if zip(nights, nights.dropFirst()).contains(where: { $0.isDisjoint(with: $1) }) { continue }
            let files = dirs.map { d in FileNames.parse(audio[d]!.map { stem(Grouping.dirName($0.path).1).0 }) }
            // Nights of their own in the files' names
            let dated = files.map { Set($0.compactMap { $0.date?.dates.first }) }.filter { !$0.isEmpty }
            if zip(dated, dated.dropFirst()).contains(where: { $0.isDisjoint(with: $1) }) { continue }
            let name = Grouping.dirName(dirs[0]).1, isWhole = key.contains("/\u{1}")
            func hasNight(_ s: String) -> Bool { DateScanner.scan(tidy(s)).contains { $0.isComplete && !$0.isRange } }
            let numbers = files.map { $0.compactMap { $0.code?.track } }
            let runsOn = zip(numbers, numbers.dropFirst()).allSatisfy { a, b in a.max().map { $0 + 1 == b.min() } ?? false }
            let total = dirs.reduce(0) { $0 + audio[$1]!.count }
            let fills = (own.flatMap { $0 } + pages(up)).contains { p in ShowTextParser.parseAll(p, path: "", files: total).contains { t in t.lists.contains { $0.tracks.count == total } } }
            guard runsOn || fills || hasNight(name) || isWhole && Grouping.dirName(up).1.utf8.count > 3 else {
                for d in dirs { open[d] = dirs }
                continue
            }
            for (d, n) in row { out[d] = (key, n) }
        }
        return out
    }

    /// "Ani DiFranco/Newport" holds songs 1-5 and 7, "Ani DiFranco & Greg Brown/Newport" holds 6 and 8: a music app
    /// files each song under its own artist. The numbers have to fit into each other without a gap.
    static func guests(_ files: [InputFile]) -> [String: String] {
        var audio: [String: [InputFile]] = [:]
        for f in files where f.audio != nil { audio[Grouping.dirName(f.path).0, default: []].append(f) }
        var sides: [String: [String]] = [:]
        for d in audio.keys {
            let (artist, album) = Grouping.dirName(d), (up, name) = Grouping.dirName(artist)
            if !name.isEmpty, album.utf8.count > 4 { sides[up + "\u{1}" + foldKey(album), default: []].append(d) }
        }
        var out: [String: String] = [:]
        for dirs in sides.values where dirs.count > 1 && dirs.count < 9 {
            let sorted = dirs.sorted { (audio[$0]!.count, $1) > (audio[$1]!.count, $0) }, main = sorted[0]
            func artist(_ d: String) -> String { " " + foldKey(Grouping.dirName(Grouping.dirName(d).0).1) + " " }
            guard sorted.dropFirst().allSatisfy({ artist($0).contains(artist(main)) }) else { continue }
            let all = sorted.flatMap { audio[$0]! }
            let numbers = FileNames.parse(all.map { stem(Grouping.dirName($0.path).1).0 }).compactMap { $0.code?.track }
            guard all.count > 3, numbers.count == all.count, Set(numbers) == Set(1...all.count) else { continue }
            for d in sorted.dropFirst() { out[d] = main }
        }
        return out
    }
}
