/// "029  Kriegel, Volker   Fabrik, Hamburg   22.04.1978": a collector's list of numbered tapes, kept above folders that bear the numbers.
enum Catalog {
    /// Number → that tape's own little page, or nothing when the text is no such list.
    static func pages(_ text: String) -> [Int: String] {
        var rows: [(Int, [(Int, String)], String)] = [], head: [(Int, String)] = [], numbered = 0
        for l in splitLines(text).prefix(4000) {
            var b = Bytes(l.utf8)
            guard b.count > 8, b.count < 400 else { continue }
            guard let s = b.firstIndex(where: { $0 > 32 }), let (n, end) = number(b, s) else {
                if rows.isEmpty { let c = cells(b, 0); if c.count > 1, c.contains(where: { ShowTextParser.labelKind($0.1) != nil }) { head = c } }
                continue
            }
            numbered += 1
            guard let h = DateScanner.scan(Bytes(b[end...])).first(where: \.isComplete) else { continue }
            let lo = end + h.range.lowerBound, hi = end + h.range.upperBound, day = string(b[lo..<hi])
            for i in lo..<hi { b[i] = 1 }
            rows.append((n, cells(b, end), day))
        }
        guard rows.count > 1, rows.count * 2 >= numbered, Set(rows.map(\.0)).count == rows.count else { return [:] }
        let kinds = head.map { (at: $0.0, kind: ShowTextParser.labelKind($0.1)) }
        var out: [Int: String] = [:]
        for (n, all, day) in rows {
            var band: [String] = [], place: [String] = []
            for (k, c) in all.enumerated() {
                let t = trim(string(Bytes(c.1.utf8).map { $0 == 1 ? 32 : $0 }), " -,;|")
                guard t.utf8.contains(where: \.isLetter) else { continue }
                let col = kinds.count > 1 ? kinds.min { abs($0.at - c.0) < abs($1.at - c.0) } : nil
                if let col, abs(col.at - c.0) < 3 {
                    if col.kind == "band" { band.append(t) } else if ["venue", "city", "location"].contains(col.kind) { place.append(t) }
                } else if band.isEmpty, k < 2, place.isEmpty, PlaceParser.parse(t).strength < 3 { band.append(t) }
                else if t.utf8.count > 3, PlaceParser.parse(t).strength > 0 { place.append(t) }
            }
            var page = "Date: " + day
            if let b = band.first { page = "Artist: " + b + "\n" + page }
            if !place.isEmpty { page += "\nLocation: " + place.joined(separator: ", ") }
            out[n] = page
        }
        return out
    }

    /// The number a folder goes by: "029 Kriegel - Hamburg 1978", "Tape 29", "#29".
    static func number(ofFolder name: String) -> Int? {
        let b = Bytes(name.utf8)
        guard let s = b.firstIndex(where: \.isDigit), DateScanner.scan(b).first.map({ !$0.isComplete || $0.range.lowerBound > s }) ?? true else { return nil }
        if words(string(b[..<s])).allSatisfy({ ["tape", "tapes", "no", "nr", "cassette", "kassette", "reel", "dat", "md", "disc", "cd", "cdr", "r", "mc", "c", "c60", "c90", "c100", "show", "item", "cinta", "nastro", "band"].contains($0) }), let e = number(b, s, loose: true) { return e.0 }
        return nil
    }

    private static func number(_ b: Bytes, _ i: Int, loose: Bool = false) -> (Int, Int)? {
        var s = i
        if b[s] == 35 { s += 1 }
        var j = s, v = 0
        while j < b.count, b[j].isDigit, j - s < 5 { v = v * 10 + Int(b[j] - 48); j += 1 }
        guard j > s else { return nil }
        if j >= b.count { return loose ? (v, j) : nil }
        if b[j] == 46 || b[j] == 41 || b[j] == 58 || b[j] == 45, !loose { j += 1; guard j < b.count, b[j] <= 32 else { return nil } }
        return b[j] <= 32 || loose && !b[j].isWord ? (v, j) : nil
    }

    /// Columns parted by tabs or runs of blanks, else by " - "
    private static func cells(_ b: Bytes, _ from: Int) -> [(Int, String)] {
        func cut(_ dashes: Bool) -> [(Int, String)] {
            var out: [(Int, String)] = [], cur = Bytes(), at = from, i = from
            func flush() { if cur.contains(where: \.isWord) || cur.contains(1) { out.append((at, string(trimmed(cur[...])))) }; cur = [] }
            while i < b.count {
                if b[i] == 9 || b[i] == 124 || b[i] == 32 && i + 1 < b.count && b[i + 1] == 32 { flush(); i += 1; continue }
                if dashes, b[i] == 45, i > 0, b[i - 1] == 32, i + 1 < b.count, b[i + 1] == 32 { flush(); i += 1; continue }
                if cur.isEmpty { if b[i] == 32 { i += 1; continue }; at = i }
                cur.append(b[i]); i += 1
            }
            flush()
            return out
        }
        let c = cut(false)
        return c.count > 2 ? c : cut(true)
    }
}

/// "1 = Thursday evening", "Friday: Marlow Pines" on the page of a festival: which day of the weekend a folder is.
enum Weekend {
    static func day(folder: String, page: String, _ span: DateHit) -> ShowDate? {
        guard span.isRange, let last = span.lastDay, let first = span.dates.first, let m = first.month, let d = first.day, last > d, last - d < 14 else { return nil }
        let name = foldKey(folder), number = Int(name.prefix { $0.isNumber })
        let act = number == nil ? name : name.split(separator: " ").dropFirst().joined(separator: " ")
        var found = Set<ShowDate>(), heading: Int?
        for l in splitLines(page).prefix(400) where l.utf8.count < 200 {
            let w = words(l)
            if w.isEmpty { heading = nil; continue }
            let days = Set(w.compactMap { DateScanner.dayNumber($0) })
            if days.count == 1, w.count < 4 { heading = days.first }
            let mine = act.utf8.count > 3 && (" " + w.joined(separator: " ") + " ").contains(" " + act + " ") || number != nil && w.first.flatMap(Int.init) == number && l.utf8.contains(61)
            guard mine, days.count < 2, let day = days.first ?? heading else { continue }
            for k in d...last { if let x = DateScanner.make(first.year, m, k), DateScanner.weekday(x) == day { found.insert(x) } }
        }
        return found.count == 1 ? found.first : nil
    }
}
