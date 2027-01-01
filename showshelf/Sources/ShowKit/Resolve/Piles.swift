/// Many shows in one folder with nothing but the file names to part them.
enum Piles {
    private static let parts: Set<String> = ["disc", "disk", "cd", "d", "s", "set", "track", "tracks", "trk", "t", "tape", "side", "encore", "enc", "part", "pt", "early", "late", "soundcheck", "reel", "acoustic", "electric", "main", "bonus", "filler", "first",
                                             "second", "third", "one", "two", "three", "night", "show", "audio", "file", "song", "titel", "title", "pista", "piste", "spur", "chapter", "vts", "img", "rec", "zoom", "untitled", "unknown", "live", "new", "recording", "voice", "memo", "the"]

    /// "tlg_gam_1" → "tlg gam": the words in front of the first number
    static func label(_ stem: String) -> String {
        foldKey(string(Bytes(stem.utf8.prefix { !$0.isDigit && $0 != 40 && $0 != 91 })))
    }

    /// "hacksaw01…07", "mmw (1)…(7)", "slip101…203" side by side: each label counts from one. Nil when the folder is one show.
    static func byLabel(_ files: [AudioFile]) -> [(label: String, files: [AudioFile])]? {
        guard files.count > 5, Set(files.map(\.dir)).count == 1 else { return nil }
        var order: [String] = [], groups: [String: [AudioFile]] = [:]
        for f in files {
            let l = label(f.stem)
            guard l.utf8.count > 1, l.utf8.count < 40, !words(l).allSatisfy(parts.contains), !isSide(l) else { return nil }
            if groups[l] == nil { order.append(l); if order.count > 200 { return nil } }
            groups[l, default: []].append(f)
        }
        guard order.count > 1 else { return nil }
        // One album in the tags is one show, however its files are called.
        let albums = Set(files.map { foldKey($0.info.tags.album ?? "") })
        if albums.count == 1, albums.first != "" { return nil }
        for g in groups.values {
            guard g.count > 2 else { return nil }
            let last = g.map { f -> Int in Int(string(Bytes(Bytes(f.stem.utf8).reversed().drop { !$0.isDigit }.prefix { $0.isDigit }.reversed().suffix(8)))) ?? 0 }
            guard last.contains(where: { $0 == 1 || $0 % 100 == 1 }) else { return nil }
        }
        return order.map { ($0, groups[$0]!) }
    }

    /// "side a", "lato b"
    static func isSide(_ s: String) -> Bool { let w = words(s); return w.count == 2 && Draft.sideWords.contains(w[0]) && w[1].utf8.count < 3 }

    /// "tape01a", "tape01b", "tape02a": files called after the tape they came from
    static func byTape(_ files: [AudioFile], _ texts: [TextFile]) -> [(files: [AudioFile], text: TextFile?, page: String?)]? {
        guard files.count > 2, Set(files.map(\.dir)).count == 1 else { return nil }
        var groups: [Int: [AudioFile]] = [:]
        for f in files {
            let b = Bytes(foldKey(f.stem).utf8.filter { $0 != 32 }), w = b.prefix(while: \.isLetter), d = b.dropFirst(w.count).prefix(while: \.isDigit), tail = b.dropFirst(w.count + d.count)
            guard ["tape", "reel", "cassette", "cd", "disc", "md", "dat", "cdr", "dvd", "side"].contains(string(w)), let n = Int(string(d)), tail.isEmpty || tail.count == 1 && tail.first! < 101 || ["sidea", "sideb", "side1", "side2"].contains(string(tail)) else { return nil }
            groups[n, default: []].append(f)
        }
        guard groups.count > 1 else { return nil }
        let numbers = groups.keys.sorted()
        for t in texts where !t.isSidecar {
            let pages = Pages.tapes(t.string, numbers)
            if pages.contains(where: { $0 != nil }) { return zip(numbers, pages).map { (groups[$0]!, $1 == nil ? nil : t, $1) } }
        }
        return nil
    }

    /// Files called "mandrill_1", "war_1" and a page with a line for each: "MANDRILL  1 Mandrill  2 Fencewalk"
    static func byRow(_ piles: [(label: String, files: [AudioFile])], _ texts: [TextFile]) -> [String]? {
        for t in texts where !t.isSidecar && t.bytes.count < 50_000 {
            let lines = splitLines(t.string).map { trim($0) }
            let at = piles.map { p in lines.indices.filter { (foldKey(lines[$0]) + " ").hasPrefix(p.label + " ") } }
            guard at.allSatisfy({ $0.count == 1 }), case let marks = at.map({ $0[0] }), Set(marks).count == marks.count, let top = marks.min(), top > 0 else { continue }
            return marks.map { m in
                let end = marks.filter { $0 > m }.min() ?? lines.count, k = piles[marks.firstIndex(of: m)!].label
                let rest = trim(splitOn(" ", lines[m]).filter { !$0.isEmpty }.dropFirst(words(k).count).joined(separator: " "), " :=-")
                // "SCENE = the Seldom Scene" stands over the songs.
                let named = splitOn(" = ", lines[m])
                if named.count == 2, end > m + 1, !named[1].hasPrefix("1") { return ([trim(named[1])] + lines[..<top] + [""] + lines[(m + 1)..<end]).joined(separator: "\n") }
                // "1 Mandrill  2 Fencewalk  3 Git It All" on one line
                var songs: [String] = [], n = 1, left = rest
                while left.hasPrefix("\(n) ") || left.hasPrefix("\(n). ") { let cut = splitOn(" \(n + 1)", left); songs.append(cut[0]); n += 1; left = cut.count > 1 ? "\(n)" + cut.dropFirst().joined(separator: " \(n)") : "" }
                let name = string(Bytes(lines[m].utf8).prefix(lines[m].utf8.count - (splitOn(rest, lines[m]).count == 2 ? rest.utf8.count : 0)))
                return ([trim(name, " :=-")] + lines[..<top] + [""] + (songs.count > 1 ? songs : [rest]) + lines[(m + 1)..<end]).joined(separator: "\n")
            }
        }
        return nil
    }

    /// One long file to a show, each with a text of its own name: "X Live [id].opus" and "X Live [id].info.txt".
    static func byText(_ files: [AudioFile], _ texts: [TextFile]) -> [(file: AudioFile, text: TextFile?)]? {
        guard files.count > 1, texts.count > 1, Set(files.map(\.dir)).count == 1 else { return nil }
        var named: [String: TextFile] = [:]
        for t in texts where !t.isSidecar {
            var s = t.stem.lowercased()
            for tail in [".info", ".description", ".txt"] where s.hasSuffix(tail) { s = String(s.dropLast(tail.count)) }
            named[s] = t
        }
        let pairs = files.map { ($0, named[$0.stem.lowercased()]) }
        // Texts for songs are lyrics or notes; a show's file is long.
        guard pairs.count(where: { $0.1 != nil }) * 3 >= pairs.count * 2, pairs.count(where: { $0.1 != nil }) > 1 else { return nil }
        guard files.allSatisfy({ f in f.info.seconds.map { $0 > 900 } ?? (f.name.code == nil) }) else { return nil }
        return pairs.map { (file: $0.0, text: $0.1) }
    }

    /// Whether a text's own name says it is about this label.
    static func isAbout(_ t: TextFile, _ label: String) -> Bool {
        let k = foldKey(t.stem), dense = k.split(separator: " ").joined(), l = label.split(separator: " ").joined()
        return dense == l || k.hasPrefix(label + " ") || l.utf8.count > 2 && dense.hasPrefix(l) || k.utf8.count > 3 && label.hasPrefix(k + " ")
    }
}
