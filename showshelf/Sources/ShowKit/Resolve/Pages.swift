/// One text about several shows, cut into a page for each: "4/18 …" over the folder "0418", "n2 = …" over "n2 Chattanooga", "JD = …" over "JD1.wav".
enum Pages {
    struct Part { var page: String; var files: Range<Int>?; var side: Int?; var showOfDay: String? }

    private static let folderTalk: Set<String> = ["folder", "folders", "files", "file", "names", "dir", "directory"]

    /// What a folder may be called at the front of a line.
    static func keys(_ folder: String) -> (words: [String], day: (Int, Int)?) {
        let k = foldKey(folder), w = k.split(separator: " ").map(String.init)
        var out: [String] = []
        if k.utf8.count > 1, k.utf8.count < 60 { out.append(k) }
        if let f = w.first, w.count > 1, f.utf8.count < 6, f.utf8.contains(where: \.isDigit), f.utf8.contains(where: \.isLetter) { out.append(f) }
        var day: (Int, Int)?
        if let d = DateScanner.scan(folder).first, !d.isComplete, d.monthDay.count == 1 { day = d.monthDay[0] }
        else if folder.utf8.count == 4, let n = Int(folder), (1...12).contains(n / 100), (1...31).contains(n % 100) { day = (n / 100, n % 100) }
        return (out, day)
    }

    /// A page for every folder the text has an entry for; fewer than two entries and it isn't that kind of text.
    static func cut(_ text: String, _ folders: [String]) -> [String?] {
        let none = [String?](repeating: nil, count: folders.count)
        guard folders.count > 1, folders.count < 400, text.utf8.count < 200_000 else { return none }
        let lines = splitLines(text).prefix(3000).map { trim($0) }, folded = lines.map { foldKey($0) }
        let days = lines.map { l -> DateHit? in
            guard l.utf8.count < 200, l.utf8.prefix(12).contains(where: \.isDigit), let h = DateScanner.scan(Bytes(l.utf8.prefix(24))).first, !h.isComplete, !h.monthDay.isEmpty, h.range.lowerBound < 6 else { return nil }
            return h
        }
        var starts: [Int?] = [], used = Set<Int>()
        for f in folders {
            let k = keys(f)
            var at = folded.firstIndex { l in k.words.contains { !l.isEmpty && (l == $0 || l.hasPrefix($0 + " ")) } }
            // A sentence that begins with the band's name is no entry.
            if let a = at, lines[a].utf8.count > 160 || folded[a] == foldKey(folders[0]) && a == 0 && folders.count > 1 && !lines[a].utf8.contains(61) { at = nil }
            if at == nil, let d = k.day { at = days.firstIndex { h in h?.monthDay.contains { $0 == d } ?? false } }
            if let a = at, !used.insert(a).inserted { return none }
            starts.append(at)
        }
        let marks = starts.compactMap { $0 }.sorted()
        guard marks.count > 1, let top = marks.first else { return none }
        let single = zip(marks, marks.dropFirst()).contains { $1 == $0 + 1 }
        let head = lines[..<top].filter { !$0.isEmpty && folderTalk.isDisjoint(with: words($0)) }.prefix(6)
        let year = onlyYear(head.joined(separator: " "))
        var out: [String?] = []
        for (n, s) in starts.enumerated() {
            guard let s else { out.append(nil); continue }
            var end = s + 1
            if !single { while end < lines.count, !marks.contains(end), days[end] == nil { end += 1 } }
            var first = lines[s]
            let k = keys(folders[n])
            if let w = k.words.first(where: { folded[s] == $0 || folded[s].hasPrefix($0 + " ") }) { first = dropWords(first, w.split(separator: " ").count) }
            out.append(page(Array(head), [first] + lines[(s + 1)..<end], year))
        }
        return out
    }

    /// Files called "JD1", "LRB2", "SCENE3" under a page with a section for each label.
    static func cut(_ text: String, labels: [String]) -> [String?] {
        let none = [String?](repeating: nil, count: labels.count), keys = labels.map { foldKey($0) }
        guard labels.count > 1, labels.count < 20, keys.allSatisfy({ $0.utf8.count > 1 && $0.utf8.count < 16 }), text.utf8.count < 200_000 else { return none }
        let lines = splitLines(text).prefix(3000).map { trim($0) }
        func owner(_ l: String) -> (Int, Bool)? {
            guard let f = l.split(whereSeparator: { $0 == " " || $0 == "=" || $0 == ":" || $0 == "." || $0 == "-" || $0 == "_" || $0 == "\t" }).first.map(String.init) else { return nil }
            let k = foldKey(f)
            if let i = keys.firstIndex(of: k) { return (i, true) }
            let bare = String(k.prefix { !$0.isNumber })
            return bare != k && !bare.isEmpty ? keys.firstIndex(of: trim(bare)).map { ($0, false) } : nil
        }
        var starts = [Int?](repeating: nil, count: labels.count), named = Set<Int>()
        for (n, l) in lines.enumerated() where !l.isEmpty && l.utf8.count < 300 {
            guard let (i, name) = owner(l), starts[i] == nil else { continue }
            var a = n
            if name { named.insert(i) } else { while a > 0, n - a < 4, !lines[a - 1].isEmpty, owner(lines[a - 1]) == nil { a -= 1 } }
            starts[i] = a
        }
        let marks = starts.compactMap { $0 }.sorted()
        guard marks.count == labels.count, Set(marks).count == marks.count, let top = marks.first else { return none }
        let head = lines[..<top].filter { !$0.isEmpty }.prefix(6), year = onlyYear(head.joined(separator: " "))
        return starts.enumerated().map { i, s in
            let s = s!, end = marks.first { $0 > s } ?? lines.count
            var body = Array(lines[s..<end])
            if named.contains(i) { body[0] = dropWords(body[0], 1) }
            // "SD1 HOLD ON IM COMIN": the label goes, its number stays.
            body = body.map { l in
                guard let (k, name) = owner(l), k == i, !name else { return l }
                return trim(string(Bytes(l.utf8).dropFirst(labels[i].utf8.count)), " _-")
            }
            // "1 Sorry County Blues, 2 Am I a Fool, …" stays as it is; the band stands on a line of its own.
            return page([], [body[0]] + head + [""] + body.dropFirst(), year)
        }
    }

    /// "SHARK WEEK (files 01-06) …" over "MUNICIPAL WASTE (files 07-14): …"
    static func ranges(_ text: String, files: Int) -> [Part] {
        guard files > 3, text.utf8.count < 100_000 else { return [] }
        let lines = splitLines(text).prefix(1000).map { trim($0) }
        var found: [(at: Int, name: String, rest: String, files: Range<Int>)] = []
        for (n, l) in lines.enumerated() where l.utf8.count < 400 && l.utf8.contains(45) {
            let b = Bytes(l.utf8), low = b.map(\.lower)
            for w in ["files ", "file ", "tracks ", "trks ", "tks "] {
                guard let i = find(w, in: low), i > 2 else { continue }
                var j = i + w.utf8.count, a = 0, z = 0
                while j < b.count, b[j].isDigit, a < 1000 { a = a * 10 + Int(b[j] - 48); j += 1 }
                while j < b.count, b[j] == 32 || b[j] == 45 { j += 1 }
                while j < b.count, b[j].isDigit, z < 1000 { z = z * 10 + Int(b[j] - 48); j += 1 }
                guard a > 0, z >= a, z <= files else { break }
                let name = trim(string(b[..<i]), " -:([=,"), w = Set(words(name))
                guard name.utf8.contains(where: \.isLetter), name.utf8.count < 60, w.isDisjoint(with: ["set", "disc", "cd", "side", "encore", "tape", "reel", "on", "from", "first", "second", "source", "all", "filler", "note"]) else { break }
                found.append((n, name, trim(string(b[j...]), " )]:-,"), (a - 1)..<z)); break
            }
        }
        guard found.count > 1, let top = found.first, top.files.lowerBound == 0, found.last!.files.upperBound == files, zip(found, found.dropFirst()).allSatisfy({ $0.files.upperBound == $1.files.lowerBound }),
              Set(found.map { foldKey($0.name) }).count == found.count else { return [] }
        let head = Array(lines[..<top.at].filter { !$0.isEmpty }.prefix(6))
        return found.enumerated().map { k, f in
            let next = k + 1 < found.count ? found[k + 1].at : lines.count
            var songs = f.rest
            for l in lines[(f.at + 1)..<next] { if l.isEmpty || !songs.hasSuffix(",") { break }; songs += " " + l }
            let list = splitOn(",", songs).map { trim($0) }.filter { !$0.isEmpty }
            let body = list.count == f.files.count ? [""] + list.enumerated().map { "\($0 + 1). \($1)" } : []
            return Part(page: ([f.name] + head + body).joined(separator: "\n"), files: f.files)
        }
    }

    /// "side A = X    side B = THE BLASTERS   both 9.1.83 Olympic Auditorium, Los Angeles", then "A1 …", "B1 …"
    static func sides(_ text: String) -> [Part] {
        guard text.utf8.count < 100_000 else { return [] }
        let lines = splitLines(text).prefix(500).map { trim($0) }
        for (n, l) in lines.prefix(12).enumerated() {
            let b = Bytes(l.utf8), low = b.map(\.lower)
            guard b.count < 300, let i = find("side a", in: low), let j = find("side b", in: low), i < j else { continue }
            func name(_ from: Int, _ to: Int) -> (String, String)? {
                let raw = string(b[from..<to]), s = trim(raw, " =:-")
                guard s != trim(raw) else { return nil }
                let p = splitOn("  ", s).map { trim($0) }.filter { !$0.isEmpty }
                return p.first.map { ($0, p.dropFirst().joined(separator: ", ")) }
            }
            guard let x = name(i + 6, j), let y = name(j + 6, b.count), foldKey(x.0) != foldKey(y.0), x.0.utf8.count < 60, y.0.utf8.count < 60 else { continue }
            var shared = trim([x.1, y.1].filter { !$0.isEmpty }.joined(separator: ", "))
            for w in ["both ", "same day ", "all "] where shared.lowercased().hasPrefix(w) { shared = trim(String(shared.dropFirst(w.count))) }
            let head = lines[..<n].filter { !$0.isEmpty }
            return [x.0, y.0].enumerated().map { k, band in
                let mark: UInt8 = k == 0 ? 97 : 98
                let songs = lines[(n + 1)...].compactMap { l -> String? in let u = Bytes(l.utf8); return u.count > 3 && u[0].lower == mark && u[1].isDigit ? string(u[1...]) : nil }
                return Part(page: ([band] + [shared] + head + [""] + songs).joined(separator: "\n"), side: k + 1)
            }
        }
        return []
    }

    private static let early: Set<String> = ["early", "early show", "first show", "1st show", "matinee", "afternoon show", "afternoon"]
    private static let late: Set<String> = ["late", "late show", "second show", "2nd show", "evening show", "evening"]

    /// "EARLY" and "LATE" standing over their own songs
    static func twoShows(_ text: String) -> [Part] {
        guard text.utf8.count < 100_000 else { return [] }
        let lines = splitLines(text).prefix(500).map { trim($0) }, keys = lines.map { foldKey($0) }
        let a = keys.indices.filter { early.contains(keys[$0]) }, z = keys.indices.filter { late.contains(keys[$0]) }
        guard a.count == 1, z.count == 1, a[0] < z[0], a[0] > 0 else { return [] }
        let head = lines[..<a[0]]
        func songs(_ r: Range<Int>) -> [String] {
            var k = 0
            return lines[r].map { l in
                // Numbers that run on from the early show begin again.
                let d = l.prefix { $0.isNumber }
                guard !d.isEmpty, d.count < 3, l.dropFirst(d.count).first.map({ ". )-".contains($0) }) ?? false else { return l }
                k += 1; return "\(k)" + l.dropFirst(d.count)
            }
        }
        return [Part(page: (head + [""] + songs((a[0] + 1)..<z[0])).joined(separator: "\n"), showOfDay: "early"), Part(page: (head + [""] + songs((z[0] + 1)..<lines.count)).joined(separator: "\n"), showOfDay: "late")]
    }

    private static func onlyYear(_ s: String) -> Int? {
        let y = Set(DateScanner.scan(s).filter { !$0.readings.isEmpty }.map { $0.readings[0].date.year })
        return y.count == 1 ? y.first : nil
    }

    private static func dropWords(_ s: String, _ n: Int) -> String {
        var b = Bytes(s.utf8)[...]
        for _ in 0..<n { b = b.drop { !$0.isWord }.drop { $0.isWord } }
        return trim(string(b), " =:-.)\t")
    }

    private static func page(_ head: [String], _ body: [String], _ year: Int?) -> String {
        var body = body
        for i in body.indices.prefix(3) { if let y = year { body[i] = DateScanner.withYear(body[i], y) } }
        // "Pot Kettle Black, War on War, …" under the line that says where
        if let i = body.indices.dropFirst().first(where: { !body[$0].isEmpty }), !body[i].hasPrefix("("), body[i].first?.isNumber == false, splitOn(",", body[i]).count > 2, PlaceParser.parse(body[i]).strength < 3 { body[i] = "Setlist: " + body[i] }
        // The band's line on top would otherwise give the whole tour's year for the date.
        return (head.map { h in year.map { y in trim(h.replacingYear(y)) } ?? h } + [""] + body).joined(separator: "\n")
    }
}

private extension String {
    /// "WILCO, SPRING 2002" → "WILCO"; the year has gone to the day it belongs to.
    func replacingYear(_ y: Int) -> String {
        guard !DateScanner.scan(self).contains(where: \.isComplete), let i = find("\(y)", in: Bytes(utf8)) else { return self }
        var b = Bytes(utf8); b.removeSubrange(i..<(i + 4))
        let seasons: Set<String> = ["spring", "summer", "fall", "autumn", "winter", "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december", "tour"]
        return splitOn(",", string(b)).filter { p in let w = words(p); return !w.isEmpty && !w.allSatisfy(seasons.contains) }.map { trim($0) }.joined(separator: ", ")
    }
}
