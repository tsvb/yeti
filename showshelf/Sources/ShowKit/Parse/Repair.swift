/// Undoes what mail programs, forums, scanners and wrong alphabets do to a page, before anyone reads it.
enum Repair {
    static func page(_ s: String) -> String {
        guard s.utf8.count < 300_000 else { return s }
        var t = quotedPrintable(s)
        t = letters(t)
        t = fields(t)
        t = mail(t)
        t = marks(t)
        return scanned(t)
    }

    // MARK: Mail

    /// "Fish And Whistle=20", "G=F6teborg"
    private static func quotedPrintable(_ s: String) -> String {
        let b = Bytes(s.utf8)
        func hex(_ c: UInt8) -> UInt8? { c.isDigit ? c - 48 : (65...70).contains(c) ? c - 55 : nil }
        var hits = 0, ends = 0
        for i in b.indices where b[i] == 61 {
            if i + 2 < b.count, let h = hex(b[i + 1]), hex(b[i + 2]) != nil, h > 1 { hits += 1; if i + 3 >= b.count || b[i + 3] == 10 || b[i + 3] == 13 { ends += 1 } }
        }
        guard ends > 1 || hits > 1 && find("quoted-printable", in: b.map(\.lower)) != nil else { return s }
        var out = Bytes(), i = 0
        while i < b.count {
            if b[i] == 61, i + 2 < b.count, let h = hex(b[i + 1]), let l = hex(b[i + 2]) { out.append(h << 4 | l); i += 3 }
            else if b[i] == 61, i + 1 < b.count, b[i + 1] == 10 { i += 2 }
            else if b[i] == 61, i + 2 < b.count, b[i + 1] == 13, b[i + 2] == 10 { i += 3 }
            else { out.append(b[i]); i += 1 }
        }
        return TextFileDecoding.plain(out)
    }

    private static let headers: Set<String> = ["return-path", "received", "date", "from", "to", "cc", "bcc", "sent", "subject", "message-id", "x-mailer", "content-type", "content-transfer-encoding", "mime-version", "reply-to", "in-reply-to", "references", "delivered-to", "importance", "x-priority", "user-agent", "attachments", "attachment", "subj", "posted", "joined", "posts"]
    private static let telling: Set<String> = ["return-path", "received", "message-id", "x-mailer", "content-type", "content-transfer-encoding", "mime-version", "from", "to", "sent", "subject", "subj"]

    /// Headers, quote marks and "On Sunday Marcia wrote:" say when a letter was sent, not when a band played.
    private static func mail(_ s: String) -> String {
        var lines = splitLines(s)
        guard lines.count < 6000 else { return s }
        func bare(_ l: String) -> String { trim(string(l.utf8.drop { $0 == 62 || $0 == 32 })) }
        func header(_ l: String) -> String? {
            guard let c = l.utf8.firstIndex(of: 58) else { return nil }
            let k = l[..<c].lowercased()
            return headers.contains(k) ? k : nil
        }
        let told = lines.count { header(bare($0)).map(telling.contains) ?? false }
        let wrote = lines.contains { let l = bare($0).lowercased(); return l.hasSuffix(" wrote:") || l.hasSuffix(" said:") || l.hasSuffix(" writes:") }
        let sent = lines.contains { let l = bare($0).lowercased(); return l.hasPrefix("return-path:") || l.hasPrefix("message-id:") || l.hasPrefix("subject:") || l.hasPrefix("subj:") || l.contains("forwarded message") || l.contains("original message") }
        guard told > 1 && sent || wrote else { return s }
        lines = lines.compactMap { raw in
            let l = bare(raw), low = l.lowercased()
            if header(l) != nil { return nil }
            if low.hasSuffix(" wrote:") || low.hasSuffix(" said:") || low.hasSuffix(" writes:") || low.contains("forwarded message") || low.contains("original message") || low.hasPrefix("--=_") || low.hasPrefix("from ") && DateScanner.scan(l).contains(where: { !$0.readings.isEmpty }) && l.utf8.filter({ $0 == 58 }).count > 1 { return nil }
            return l
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Letters

    /// "Bia³a flaga" → "Biała flaga", "Czarne sÅ‚oÅ„ca" → "Czarne słońca"
    static func letters(_ s: String) -> String {
        guard s.utf8.contains(where: { $0 > 127 }) else { return s }
        let t = repairDoubleEncoding(s)
        return polish(t) ?? t
    }

    private static let eastern: [Unicode.Scalar: Unicode.Scalar] = ["³": "ł", "£": "Ł", "¹": "ą", "¥": "Ą", "ê": "ę", "Ê": "Ę", "æ": "ć", "Æ": "Ć", "ñ": "ń", "Ñ": "Ń", "œ": "ś", "Œ": "Ś", "¿": "ż", "¯": "Ż", "Ÿ": "ź"]

    /// Polish read as West European: a superscript or an upside-down question mark inside a word gives it away.
    private static func polish(_ s: String) -> String? {
        let u = Array(s.unicodeScalars)
        guard u.count < 100_000 else { return nil }
        var inside = 0, kinds: Set<Unicode.Scalar> = []
        for i in u.indices where eastern[u[i]] != nil {
            let a = i > 0 && u[i - 1].properties.isAlphabetic, z = i + 1 < u.count && u[i + 1].properties.isAlphabetic
            kinds.insert(u[i])
            if a && z, ["³", "¹", "¿"].contains(u[i]) || a && z && u[i] == "œ" && u[i + 1] == "æ" { inside += 1 } else if a, u[i] == "³" || u[i] == "¹" { inside += 1 }
        }
        guard inside > 0, kinds.count > 1 || inside > 1 else { return nil }
        var out = String.UnicodeScalarView()
        for (i, c) in u.enumerated() {
            let near = i > 0 && u[i - 1].properties.isAlphabetic || i + 1 < u.count && u[i + 1].properties.isAlphabetic
            out.append(near ? eastern[c] ?? c : c)
        }
        return String(out)
    }

    // MARK: Fields

    /// `{"artist":"Spafford","set1":["Eternity","Electric Taco Stand"]}` and "ARTIST=…; WHERE=…; TITLES=a, b"
    private static func fields(_ s: String) -> String {
        let t = trim(s)
        if t.utf8.first == 123, t.utf8.last == 125, let f = json(Bytes(t.utf8)) { return f }
        let names: [String: String] = ["artist": "Artist", "band": "Artist", "who": "Artist", "where": "Location", "venue": "Venue", "place": "Location", "location": "Location", "city": "City", "when": "Date", "date": "Date", "titles": "Setlist", "songs": "Setlist", "setlist": "Setlist", "src": "Source", "source": "Source"]
        let cells = splitOn(";", t).flatMap { splitLines($0) }.map { trim($0) }.filter { !$0.isEmpty }
        let keyed = cells.map { c -> (String, String)? in
            guard let e = c.utf8.firstIndex(of: 61), let n = names[c[..<e].lowercased()] else { return nil }
            return (n, trim(String(c[c.utf8.index(after: e)...])))
        }
        guard keyed.count > 1, keyed.count < 40, keyed.count(where: { $0 != nil }) * 3 > keyed.count * 2 else { return s }
        return keyed.compactMap { k in k.map { $0.0 == "Setlist" ? "\n" + numbered(splitOn(",", $0.1).map { trim($0) }) : "\($0.0): \($0.1)" } }.joined(separator: "\n")
    }

    private static func numbered(_ t: [String]) -> String { t.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n") }

    private static func json(_ b: Bytes) -> String? {
        var i = 1, out: [String] = [], songs: [String] = []
        func skip() { while i < b.count, b[i] <= 32 || b[i] == 44 { i += 1 } }
        func text() -> String? {
            guard i < b.count, b[i] == 34 else { return nil }
            var o = Bytes(); i += 1
            while i < b.count, b[i] != 34 { if b[i] == 92, i + 1 < b.count { i += 1; o.append(b[i] == 110 ? 10 : b[i]) } else { o.append(b[i]) }; i += 1 }
            i += 1
            return string(o)
        }
        while true {
            skip()
            guard i < b.count, b[i] != 125 else { break }
            guard let k = text() else { return nil }
            while i < b.count, b[i] <= 32 || b[i] == 58 { i += 1 }
            guard i < b.count else { return nil }
            if b[i] == 91 {
                i += 1
                var list: [String] = []
                while true { skip(); guard i < b.count else { return nil }; if b[i] == 93 { i += 1; break }; guard let t = text() else { return nil }; list.append(t) }
                let set = k.lowercased()
                if set.hasPrefix("set") || set.hasPrefix("enc") || set.contains("song") || set.contains("track") { if set.hasPrefix("enc") { songs.append("Encore:") } else if set.last?.isNumber == true { songs.append("Set \(set.last!):") }; songs += list }
            } else if b[i] == 34 { if let v = text() { out.append("\(k.prefix(1).uppercased() + k.dropFirst()): \(v)") } }
            else if b[i] == 123 { return nil }
            else { while i < b.count, b[i] != 44, b[i] != 125 { i += 1 } }
        }
        return out.isEmpty && songs.isEmpty ? nil : (out + [""] + songs).joined(separator: "\n")
    }

    // MARK: Signs

    /// "[[Asbury Park|Asbury Park, NJ]]", "'''Date''': {{date|2023|11|24}}", "**BLACK STAR**"
    private static func marks(_ s: String) -> String {
        var t = s
        if t.contains("[[") {
            var out = ""
            for (n, p) in splitOn("[[", t).enumerated() {
                if n == 0 { out += p; continue }
                let c = splitOn("]]", p)
                out += c.count < 2 ? "[[" + p : (splitOn("|", c[0]).last ?? "") + c.dropFirst().joined(separator: "]]")
            }
            t = out
        }
        if t.contains("{{") {
            var out = ""
            for (n, p) in splitOn("{{", t).enumerated() {
                if n == 0 { out += p; continue }
                let c = splitOn("}}", p), cells = splitOn("|", c[0]).dropFirst()
                out += c.count < 2 ? "{{" + p : cells.joined(separator: cells.allSatisfy { Int($0) != nil } ? "-" : " ") + c.dropFirst().joined(separator: "}}")
            }
            t = out
        }
        if t.contains("'''") { t = splitOn("'''", t).joined() }
        if t.contains("**") { t = splitLines(t).map { l in let p = splitOn("**", l); return p.count > 2 && p.count % 2 == 1 ? p.joined() : l }.joined(separator: "\n") }
        return t
    }

    // MARK: Scans

    /// "Gratefu1 Dead", "l0/2/77", "Love 1n The Afternoon": a reader of scanned paper took letters for figures. Only a page that does it again and again is mended.
    static func scanned(_ s: String) -> String {
        guard s.utf8.count < 20_000 else { return s }
        let b = Bytes(s.utf8)
        func inWord(_ i: Int) -> Bool { b[i].isLetter || b[i].isDigit || b[i] == 33 }
        var hits: Set<Bytes> = [], i = 0
        while i < b.count {
            guard b[i].isLetter || b[i].isDigit else { i += 1; continue }
            var j = i; while j < b.count, inWord(j) { j += 1 }
            let w = b[i..<j]
            if w.count > 2, w.indices.dropFirst().dropLast().contains(where: { (w[$0] == 48 || w[$0] == 49 || w[$0] == 53 || w[$0] == 33) && w[$0 - 1].isLetter && w[$0 + 1].isLetter }), w.count(where: \.isLetter) > w.count(where: \.isDigit) + 1, !w.contains(where: { $0.isDigit && $0 != 48 && $0 != 49 && $0 != 53 }) { hits.insert(Bytes(w)) }
            i = j
        }
        guard hits.count > 2 else { return s }
        func isVowel(_ c: UInt8) -> Bool { [97, 101, 105, 111, 117, 121].contains(c.lower) }
        var out = Bytes(); i = 0
        while i < b.count {
            guard inWord(i) || b[i] == 47 || b[i] == 45 else { out.append(b[i]); i += 1; continue }
            // A figure group: "l0/2/77", "l98O"
            var j = i; while j < b.count, b[j].isDigit || [108, 79, 73, 47, 45].contains(b[j]) { j += 1 }
            if j > i + 1, j >= b.count || !inWord(j), b[i..<j].contains(where: \.isDigit) {
                for c in b[i..<j] { out.append(c == 108 || c == 73 ? 49 : c == 79 ? 48 : c) }
                i = j; continue
            }
            guard inWord(i) else { out.append(b[i]); i += 1; continue }
            j = i; while j < b.count, inWord(j) { j += 1 }
            var w = Bytes(b[i..<j])
            if w.count > 1, w.contains(where: \.isLetter), !w.contains(where: { $0.isDigit && $0 != 48 && $0 != 49 && $0 != 53 }) {
                let capitals = w.count(where: { $0.isLetter && $0 != $0.lower }) > w.count(where: { $0.isLetter && $0 == $0.lower }), end = w.last == 33 ? w.count - 1 : w.count
                for k in 0..<end {
                    let front = k == 0 && !capitals, before = k > 0 ? w[k - 1] : 32, after = k + 1 < w.count ? w[k + 1] : 32
                    switch w[k] {
                    case 48: w[k] = capitals || front ? 79 : 111
                    case 53: w[k] = capitals || front ? 83 : 115
                    case 49, 33:
                        let l = !after.isLetter || isVowel(after) || before.isLetter && (isVowel(before) || before.lower == 114 && k > 1)
                        w[k] = capitals ? (l && !(before.isLetter && !isVowel(before)) ? 76 : 73) : front ? 73 : l && !(w[k] == 33) ? 108 : 105
                    case 108 where capitals: w[k] = 73
                    default: break
                    }
                }
            }
            out += w; i = j
        }
        return string(out)
    }
}
