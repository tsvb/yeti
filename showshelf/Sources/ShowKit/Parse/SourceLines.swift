/// Ways of writing that would hide a song list, undone before anything reads the page.
enum SourceLines {
    static func tidied(_ source: [String]) -> [String] {
        var s = source
        // A mail program's "=20" and "=" at the end of a line
        if s.count(where: { $0.hasSuffix("=20") || $0.hasSuffix("=") }) >= 3 || s.contains(where: { foldKey($0).hasSuffix("encoding quoted printable") }) { s = s.map(unquoted) }
        s = s.map(plain)
        s = wiki(s)
        s = leaders(s)
        s = counted(s)
        s = legend(s)
        s = s.flatMap(sorted)
        if s.count > 1, s.reduce(0, { n, l in n + l.split(separator: " ").count(where: { isScanned(Bytes($0.utf8)) }) }) >= 3 { s = s.map { l in l.split(separator: " ", omittingEmptySubsequences: false).map { unscanned(String($0)) }.joined(separator: " ") } }
        return s
    }

    private static func unquoted(_ l: String) -> String {
        let b = Bytes(l.utf8)
        guard b.contains(61) else { return l }
        func hex(_ c: UInt8) -> UInt8? { c.isDigit ? c - 48 : c >= 65 && c <= 70 ? c - 55 : nil }
        var out = Bytes(), i = 0
        while i < b.count {
            if b[i] == 61, i + 2 < b.count, let h = hex(b[i + 1]), let v = hex(b[i + 2]) { out.append(h * 16 + v); i += 3; continue }
            if b[i] == 61, i + 1 == b.count { break }
            out.append(b[i]); i += 1
        }
        return validUTF8(out) ?? string(b)
    }

    private static let eastern: [Character: Int] = ["一": 1, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
    /// Full-width letters, "一、", "17分20秒", « »
    private static func plain(_ l: String) -> String {
        guard l.utf8.contains(where: { $0 > 127 }) else { return l }
        var t = String(String.UnicodeScalarView(l.unicodeScalars.map { u in u.value >= 0xFF01 && u.value <= 0xFF5E ? Unicode.Scalar(u.value - 0xFEE0)! : u.value == 0x3000 ? " " : u }))
        if t.contains("«"), t.contains("»") { t = String(t.compactMap { $0 == "«" || $0 == "»" ? nil : $0 }) }
        let c = Array(t.drop { $0 == " " }), d = c.prefix { eastern[$0] != nil || $0 == "十" }
        if (1...3).contains(d.count), d.count < c.count, ["、", "．", "."].contains(c[d.count]) {
            var v = 0
            for x in d { if x == "十" { v = max(v, 1) * 10 } else { v += eastern[x]! } }
            t = "\(v). " + String(c[(d.count + 1)...])
        }
        if t.contains("分"), let m = t.lastIndex(of: "分") {
            let mins = t[..<m].reversed().prefix { $0.isASCII && $0.isNumber }, secs = t[t.index(after: m)...].prefix { $0.isASCII && $0.isNumber }
            var tail = t[t.index(after: m)...].dropFirst(secs.count)
            if tail.first == "秒" { tail = tail.dropFirst() }
            if !mins.isEmpty, mins.count < 4, secs.count < 3 { t = trim(String(t[..<m].dropLast(mins.count)), " (") + " " + String(mins.reversed()) + ":" + (secs.count == 2 ? "" : secs.isEmpty ? "00" : "0") + secs + trim(String(tail), " )") }
        }
        return t
    }

    /// "=== Set one ===", "# Copper Kettle", "[[Boat House|The Boat House]]"
    private static func wiki(_ s: [String]) -> [String] {
        guard s.count(where: { $0.hasPrefix("==") && trim($0).hasSuffix("==") && $0.utf8.contains(where: \.isLetter) }) > 0 else { return s }
        return s.map { l in
            var t = l
            if t.hasPrefix("=="), trim(t).hasSuffix("==") { t = trim(t, "= ") }
            if t.hasPrefix("# ") { t = String(t.dropFirst(2)) }
            t = splitOn("'''", t).joined()
            if t.utf8.contains(91), case let p = splitOn("[[", t), p.count > 1 {
                t = p[0] + p.dropFirst().map { x in
                    let q = splitOn("]]", x)
                    return q.count > 1 ? (splitOn("|", q[0]).last ?? "") + q.dropFirst().joined(separator: "]]") : x
                }.joined()
            }
            return t
        }
    }

    /// "COPPER KETTLE .......... A": the side it is on; "Slow Boat 5 min 40"
    private static func leaders(_ s: [String]) -> [String] {
        func side(_ l: String) -> Int? {
            let b = Bytes(trim(l).utf8)
            guard b.count > 8, let z = b.last, z.isLetter, case let d = b.dropLast().reversed().drop(while: { $0 == 32 }).prefix(while: { $0 == 46 || $0 == 95 }), d.count >= 4, z.lower < 101 else { return nil }
            return b.count - 1 - b.dropLast().reversed().prefix { $0 == 32 || $0 == 46 || $0 == 95 }.count
        }
        let sided = s.count { side($0) != nil } >= 3
        return s.map { l in
            if sided, let n = side(l) { return string(Bytes(trim(l).utf8)[..<n]) }
            let w = l.split(separator: " ")
            if w.count > 3, w[w.count - 2] == "min", let m = Int(w[w.count - 3]), let sec = Int(w[w.count - 1]), m < 100, sec < 60 { return w.dropLast(3).joined(separator: " ") + " \(m):\(sec < 10 ? "0" : "")\(sec)" }
            return l
        }
    }

    private static let ends: Set<String> = ["end", "end of tape", "end of show", "end of recording", "end of disc", "tape ends", "tape end", "fin", "ende", "koniec", "fine", "slut", "終わり", "終了", "おわり"]
    private static let instruments: Set<String> = ["tp", "tpt", "tb", "as", "ts", "ss", "bs", "p", "b", "d", "dr", "ds", "g", "gtr", "voc", "vcl", "org", "vib", "vibes", "cl", "fl", "perc", "cga", "vln", "bjo", "key", "keys", "el", "flh", "reeds", "bass", "drums", "piano", "guitar", "vocals"]
    /// Lines that say no song, or several things at once
    private static func sorted(_ l: String) -> [String] {
        let b = Bytes(trim(l).utf8)
        guard b.count > 4, b.count < 400 else { return [l] }
        // "25:10  end of tape"
        if b[0].isDigit, let (_, e) = TitleCleaner.time(b, 0), ends.contains(foldKey(string(b[e...]))) { return [] }
        // "T. Reed tp, Z. Marsh as, K. Stone p"
        let p = splitOn(",", splitOn(";", splitOn(" / ", string(b)).joined(separator: ",")).joined(separator: ",")).filter { $0.utf8.contains(where: \.isWord) }
        if p.count >= 3, p.allSatisfy({ let w = $0.split(separator: " "); return w.count > 1 && instruments.contains(trim(String(w.last!), "(). ").lowercased()) && w[0].first!.isUppercase }) { return [""] }
        // "(III) Copper Kettle, Slow Boat"
        for (m, n) in [("(I) ", 1), ("(II) ", 2), ("(III) ", 3), ("(IV) ", 4)] where l.hasPrefix(m) && (l.utf8.contains(44) || l.utf8.contains(62)) { return ["Set \(n): " + l.dropFirst(m.count)] }
        // "Setlist, in order, no breaks marked: Copper Kettle, … . Lost the last two."
        if let c = b.prefix(60).firstIndex(of: 58), c > 8, c + 2 < b.count, case let h = words(string(b[..<c])), h.count > 1, ["setlist", "songs", "tracklist"].contains(h[0]) || h[0] == "set" && h[1] == "list", b[..<c].contains(44) || h.count > 3 {
            let rest = b[(c + 1)...]
            // The sentence with the songs ends where a word of some length does.
            let e = rest.indices.first { i in i > c + 4 && b[i] == 46 && i + 1 < b.count && b[i + 1] == 32 && b[(i - 4)..<i].allSatisfy(\.isLetter) } ?? b.count
            return ["Setlist: " + trim(string(b[(c + 1)..<e]))] + (e < b.count ? ["", trim(string(b[(e + 1)...]))] : [])
        }
        // "II (d2)"
        if let k = ["I", "II", "III", "IV"].firstIndex(where: { l.hasPrefix($0 + " (") }), b.last == 41, b.count < 14 { return ["Set \(k + 1)"] }
        // "E1 Icarus   E2 Distant Hills   E3 Yellow Bell"
        var at: [Int] = [], want = 1
        for i in b.indices.dropLast(3) where b[i].isUpper && (i == 0 || b[i - 1] == 32) && b[i + 1] == UInt8(48 + want % 10) && b[i + 2] == 32 && want < 10 && (at.isEmpty || b[at[0]] == b[i]) { at.append(i); want += 1 }
        if at.count >= 3 { return (at[0] > 0 ? [string(b[..<at[0]])] : []) + zip(at, at.dropFirst() + [b.count]).enumerated().map { n, r in "\(n + 1). " + trim(string(b[(r.0 + 2)..<r.1]), " ,;") } }
        return [l]
    }

    /// "one....Copper Kettle"; "[02+03] Long Suite" for a song cut in two
    private static func counted(_ s: [String]) -> [String] {
        let names = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
        func spelled(_ l: String) -> (Int, Int)? {
            let w = l.prefix { $0.isLetter }, dots = l.dropFirst(w.count).prefix { $0 == "." }
            guard dots.count > 1, let v = names.firstIndex(of: w.lowercased()) else { return nil }
            return (v + 1, w.count + dots.count)
        }
        let inWords = s.count { spelled($0) != nil } >= 3
        return s.flatMap { l -> [String] in
            if inWords, let (v, n) = spelled(l) { return ["\(v). " + l.dropFirst(n)] }
            let b = Bytes(trim(l).utf8), open = b.first == 91 || b.first == 40 ? 1 : 0, a = b.dropFirst(open).prefix { $0.isDigit }
            guard (1...2).contains(a.count), open + a.count + 1 < b.count, b[open + a.count] == 43 || b[open + a.count] == 38 else { return [l] }
            let j = open + a.count + 1, z = b[j...].prefix { $0.isDigit }, e = j + z.count
            guard let x = Int(string(a)), Int(string(z)) == x + 1, e < b.count, !b[e].isWord, b[e...].contains(where: \.isLetter) else { return [l] }
            let rest = trim(string(b[e...]), "]). :-")
            return ["\(x). " + rest, "\(x + 1). " + rest]
        }
    }

    /// Marks behind the songs that lines further down explain: "Slow Boat{1,5}" and "{1} with a fiddler", "Harvestá" and "á long intro"
    private static func legend(_ s: [String]) -> [String] {
        var s = s
        if s.contains(where: { $0.hasPrefix("{1}") }) {
            s = s.map { l in
                guard l.utf8.contains(123) else { return l }
                var out = "", inner: String?
                for c in l {
                    if c == "{" { inner = "" } else if c == "}", let i = inner { if out.isEmpty { out = "[" + i + "]" }; inner = nil } else if inner != nil { inner!.append(c) } else { out.append(c) }
                }
                return out + (inner.map { "{" + $0 } ?? "")
            }
        }
        // "Kite -1 / Wren" with "-1: K. Stone also sings"
        if s.contains(where: { $0.contains("-1: ") }) {
            s = s.map { l in l.contains("-1: ") || l.contains("-2: ") ? l : splitOn(" / ", l).map { t in
                let b = Bytes(trim(t).utf8), k = b.count
                return k > 5 && b[k - 1].isDigit && b[k - 2] == 45 && b[k - 3] == 32 ? string(b[..<(k - 3)]) : t
            }.joined(separator: " / ") }
        }
        var marks: [Character: Int] = [:]
        for l in s { if let c = l.first, !c.isASCII, c.isLetter || c.isNumber || c.isSymbol, l.dropFirst().first == " ", l.count > 4, marks[c] == nil { marks[c] = marks.count + 1 } }
        guard marks.count > 1, marks.keys.contains(where: { m in s.contains { $0.last == m } }) else { return s }
        return s.map { l in
            if let c = l.first, let k = marks[c], l.dropFirst().first == " " { return "[\(k)]" + l.dropFirst() }
            let tail = l.reversed().prefix { marks[$0] != nil }
            return tail.isEmpty || tail.count == l.count ? l : String(l.dropLast(tail.count)) + tail.reversed().map { "[\(marks[$0]!)]" }.joined()
        }
    }

    // MARK: Scanned cards

    /// "Gratefu1", "S1DE", "0f": a scanner took letters for figures. "d1t01" and "1st" are meant.
    private static func isScanned(_ b: Bytes) -> Bool {
        let letters = b.count(where: \.isLetter), digits = b.filter(\.isDigit)
        guard !digits.isEmpty, digits.count < 3, letters > 0, digits.allSatisfy({ $0 == 48 || $0 == 49 || $0 == 53 }) else { return false }
        if b.count == 2, b[0] == 48, b[1].isLower { return true }
        guard letters >= 3, digits.count * 2 <= letters else { return false }
        let last = b.last { $0.isWord }!, inside = b.indices.contains { i in b[i].isDigit && i > 0 && i + 1 < b.count && b[i - 1].isLetter && b[i + 1].isLetter }
        return inside && !(b[0].lower == 100 && b[1].isDigit) || b[0].isDigit && b[1].isLower && !["st", "th"].contains(string(b[1...].prefix(2))) || last.isDigit && letters > 5
    }

    private static func unscanned(_ w: String) -> String {
        var b = Bytes(w.utf8)
        guard b.contains(where: \.isDigit) else { return w }
        let odd = b.filter(\.isDigit), letters = b.count(where: \.isLetter)
        // On such a page even "1n" and "Dea1" are the scanner's.
        if isScanned(b) || odd.allSatisfy({ $0 == 48 || $0 == 49 || $0 == 53 }) && odd.count <= max(2, letters) && letters > 0 && b.contains(where: \.isLower) && !["st", "th"].contains(string(b.filter(\.isLetter))) && !b.allSatisfy({ $0.isDigit || $0 == 108 || $0 == 79 || $0 == 47 }) {
            let shout = b.count(where: \.isUpper) > b.count(where: \.isLower)
            for i in b.indices where b[i].isDigit {
                let before = i > 0 ? b[i - 1].lower : 32, after = i + 1 < b.count ? b[i + 1].lower : 32
                let up = shout || !before.isLetter && before != 39 && i == 0
                func vowel(_ c: UInt8) -> Bool { [97, 101, 105, 111, 117, 121].contains(c) }
                switch b[i] {
                case 48: b[i] = up ? 79 : 111
                case 53: b[i] = up ? 83 : 115
                default:
                    let isI = before.isLetter && after.isLetter && !vowel(before) && !vowel(after) && after != 49 && before != 49 && !(before == 114 && after == 100)
                    b[i] = shout ? (vowel(before) && !vowel(after) || before == after ? 76 : 73) : isI || i == 0 && after == 110 ? 105 : 108
                }
            }
            return string(b)
        }
        // "l0/2/77", "l98O"
        if b.count(where: \.isDigit) > 0, b.contains(where: \.isLetter), b.allSatisfy({ $0.isDigit || $0 == 108 || $0 == 79 || $0 == 73 || $0 == 47 || $0 == 45 || $0 == 44 || $0 == 46 }) {
            return string(b.map { $0 == 108 || $0 == 73 ? 49 : $0 == 79 ? 48 : $0 })
        }
        return w
    }
}
