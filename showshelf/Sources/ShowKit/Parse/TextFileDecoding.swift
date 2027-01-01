/// Turns the bytes of a text file from any decade into a String.
enum TextFileDecoding {
    static func decode(_ bytes: Bytes, ext: String = "") -> String {
        let b = bytes.count > 1_000_000 ? Array(bytes[..<1_000_000]) : bytes
        let head = b.prefix(400)
        if string(head.prefix(6)) == "{\\rtf1" || head.starts(with: Bytes("{\\rtf".utf8)) { return rtf(b) }
        var s = plain(b)
        // A page whose own tags were escaped once more: "&lt;b&gt;Birth Control&lt;/b&gt;"
        if s.contains("&lt;/") || s.contains("&lt;br") || s.contains("&lt;li") { s = splitOn("&lt;", s).joined(separator: "<"); s = splitOn("&gt;", s).joined(separator: ">"); s = splitOn("&quot;", s).joined(separator: "\"") }
        let look = string(s.utf8.prefix(3000).map(\.lower))
        let lb = Bytes(look.utf8)
        if ext == "html" || ext == "htm" || find("<html", in: lb) != nil || find("<br", in: lb) != nil || find("<body", in: lb) != nil
            || find("<pre>", in: lb) != nil || find("<p>", in: lb) != nil { return html(s) }
        return s
    }

    static func plain(_ b: Bytes) -> String {
        if b.starts(with: [0xEF, 0xBB, 0xBF]) { return String(decoding: b[3...], as: UTF8.self) }
        if b.starts(with: [0xFF, 0xFE]) { return utf16(b[2...], little: true) }
        if b.starts(with: [0xFE, 0xFF]) { return utf16(b[2...], little: false) }
        if b.count >= 8 {
            var even = 0, odd = 0
            let n = min(b.count, 400) & ~1
            for i in stride(from: 0, to: n, by: 2) { if b[i] == 0 { even += 1 }; if b[i + 1] == 0 { odd += 1 } }
            if odd * 10 > n * 3, even * 10 < n { return utf16(b[...], little: true) }
            if even * 10 > n * 3, odd * 10 < n { return utf16(b[...], little: false) }
        }
        if let s = validUTF8(b) { return s }
        return otherScript(b) ?? singleByte(b)
    }

    // MARK: Scripts other than Latin

    private static let japanese = Array(CharsetData.japanese.unicodeScalars), chinese = Array(CharsetData.chinese.unicodeScalars)
    private static let taiwanese = Array(CharsetData.taiwanese.unicodeScalars), korean = Array(CharsetData.korean.unicodeScalars)

    /// "ÊÈÍÎ" → "КИНО": tags written in Cyrillic or Greek and read as Latin letters.
    static func repairAlphabet(_ s: String) -> String {
        if let t = repairCentral(s) { return t }
        var run = 0, found = false
        for u in s.unicodeScalars { if u.value >= 0xC0, u.value <= 0xFF { run += 1; if run >= 3 { found = true; break } } else { run = 0 } }
        guard found, !s.unicodeScalars.contains(where: { $0.value > 0xFF && $0.value != 0x2116 }) else { return s }
        let b = s.unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) }
        let c = alphabet(b, false, 0xE0...0xFF), g = alphabet(b, true, 0xDC...0xFE)
        guard max(c, g) > 0.35 else { return s }
        return read(b, Array((g > c ? CharsetData.greek : CharsetData.cyrillic).unicodeScalars))
    }

    /// Whole words made of high bytes mean Cyrillic, Greek or East Asian text. The reading with the most ordinary letters wins.
    private static func otherScript(_ all: Bytes) -> String? {
        let b = Bytes(all.prefix(20_000))
        var solid = 0, mixed = 0, i = 0
        while i < b.count {
            guard b[i].isLetter || b[i] >= 0x80 else { i += 1; continue }
            var high = 0, low = 0
            while i < b.count, b[i].isLetter || b[i] >= 0x80 { if b[i] >= 0x80 { high += 1 } else { low += 1 }; i += 1 }
            if high >= 3, high >= low { solid += high } else if high > 0 { mixed += high }
        }
        guard solid >= 6, solid > mixed * 2 else {
            // Half of a Big5 or Shift-JIS character may be a plain letter, so the words look broken; only a near-perfect fit counts.
            guard solid + mixed >= 8, let hit = DoubleByte.allCases.map({ ($0, $0.score(b)) }).max(by: { $0.1 < $1.1 }), hit.1 >= 0.85 else { return nil }
            return decode(all, hit.0)
        }
        var best: (score: Double, make: (Bytes) -> String)?
        func offer(_ score: Double, _ make: @escaping (Bytes) -> String) { if score > (best?.score ?? 0.35) { best = (score, make) } }
        for (table, wide) in [(CharsetData.cyrillic, 0xE0...0xFF), (CharsetData.koi, 0xC0...0xDF), (CharsetData.greek, 0xDC...0xFE)] as [(String, ClosedRange<Int>)] {
            offer(alphabet(b, table == CharsetData.greek, wide)) { read($0, Array(table.unicodeScalars)) }
        }
        for set in DoubleByte.allCases { offer(set.score(b)) { decode($0, set) } }
        return best?.make(all)
    }

    /// How well the bytes read as words with small letters after the first; per letter, at most 1.
    private static func alphabet(_ b: Bytes, _ greek: Bool, _ small: ClosedRange<Int>) -> Double {
        var good = 0, n = 0
        for i in b.indices where b[i] >= 0x80 {
            n += 1
            let v = Int(b[i]), before = i > 0 ? Int(b[i - 1]) : 32
            guard v >= 0xA1 else { good -= 1; continue }
            if v < 0xC0, !(greek && [0xA2, 0xB8, 0xB9, 0xBA, 0xBC, 0xBE, 0xBF].contains(v)), v != 0xB8, v != 0xA8 { good -= 1; continue }
            let isSmall = small.contains(v), afterSmall = small.contains(before)
            if greek, v == 0xE0 || v == 0xC0 || v == 0xD2 { good -= 2; continue }
            good += isSmall ? 1 : afterSmall ? -2 : (before >= 0xC0 ? 0 : 1)
        }
        return n == 0 ? 0 : Double(good) / Double(n)
    }

    private static func read(_ b: Bytes, _ table: [Unicode.Scalar]) -> String {
        var out = String.UnicodeScalarView()
        for c in b { if c < 0x80 { out.append(Unicode.Scalar(c)) } else if table[Int(c) - 0x80] != "\u{3013}" { out.append(table[Int(c) - 0x80]) } }
        return String(out)
    }

    private enum DoubleByte: CaseIterable {
        case shiftJIS, eucJapanese, gb, big5, eucKorean

        /// Position in the table, or nil when these two bytes are not a character.
        func index(_ a: UInt8, _ b: UInt8) -> Int? {
            let x = Int(a), y = Int(b)
            switch self {
            case .shiftJIS:
                guard (0x81...0x9F).contains(x) || (0xE0...0xEA).contains(x), y >= 0x40, y != 0x7F, y <= 0xFC else { return nil }
                let row = (x - (x < 0xA0 ? 0x81 : 0xC1)) * 2
                return y >= 0x9F ? (row + 1) * 94 + y - 0x9F : row * 94 + y - (y < 0x7F ? 0x40 : 0x41)
            case .eucJapanese: return x >= 0xA1 && x <= 0xF4 && y >= 0xA1 && y <= 0xFE ? (x - 0xA1) * 94 + y - 0xA1 : nil
            case .gb: return x >= 0xA1 && x <= 0xF7 && y >= 0xA1 && y <= 0xFE ? (x - 0xA1) * 94 + y - 0xA1 : nil
            case .eucKorean: return x >= 0xB0 && x <= 0xC8 && y >= 0xA1 && y <= 0xFE ? (x - 0xB0) * 94 + y - 0xA1 : nil
            case .big5:
                guard x >= 0xA1, x <= 0xF9, (0x40...0x7E).contains(y) || (0xA1...0xFE).contains(y) else { return nil }
                return (x - 0xA1) * 157 + (y < 0x7F ? y - 0x40 : y - 0xA1 + 63)
            }
        }
        var table: [Unicode.Scalar] {
            switch self { case .shiftJIS, .eucJapanese: japanese; case .gb: chinese; case .big5: taiwanese; case .eucKorean: korean }
        }
        /// Everyday characters sit in the first half of each set.
        private func worth(_ i: Int) -> Double {
            let row = switch self { case .big5: i / 157; default: i / 94 }
            switch self {
            case .shiftJIS, .eucJapanese: return row == 3 || row == 4 ? 1.6 : row < 8 ? 0.4 : row < 47 ? 1 : -1
            case .gb: return row < 9 ? 0.2 : row < 55 ? 1 : -1
            case .big5: return row < 3 ? 0.2 : row < 38 ? 1 : -1
            case .eucKorean: return 1.05
            }
        }
        func score(_ b: Bytes) -> Double {
            var i = 0, n = 0, total = 0.0
            while i < b.count {
                guard b[i] >= 0x80 else { i += 1; continue }
                n += 1
                if i + 1 < b.count, let k = index(b[i], b[i + 1]), k < table.count, table[k] != "\u{3013}" { total += worth(k); i += 2 }
                else { total -= self == .shiftJIS && (0xA1...0xDF).contains(b[i]) ? 0 : 1.5; i += 1 }
            }
            return n < 3 ? 0 : total / Double(n)
        }
    }

    private static func decode(_ b: Bytes, _ set: DoubleByte) -> String {
        var out = String.UnicodeScalarView(), i = 0
        let table = set.table
        while i < b.count {
            if b[i] < 0x80 { out.append(Unicode.Scalar(b[i])); i += 1; continue }
            if i + 1 < b.count, let k = set.index(b[i], b[i + 1]), k < table.count {
                if table[k] != "\u{3013}" { out.append(table[k]) } else { out.append(" ") }
                i += 2; continue
            }
            if set == .shiftJIS, (0xA1...0xDF).contains(b[i]) { out.append(Unicode.Scalar(0xFF61 + UInt32(b[i]) - 0xA1)!) }
            i += 1
        }
        return String(out)
    }

    private static func utf16(_ b: ArraySlice<UInt8>, little: Bool) -> String {
        var units: [UInt16] = []; units.reserveCapacity(b.count / 2)
        var i = b.startIndex
        while i + 1 < b.endIndex {
            units.append(little ? UInt16(b[i]) | UInt16(b[i + 1]) << 8 : UInt16(b[i]) << 8 | UInt16(b[i + 1]))
            i += 2
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// Picks the old 8-bit character set whose reading looks most like words.
    private static func singleByte(_ b: Bytes) -> String {
        let tables = [cp1252High, macRomanHigh, cp437High, central, cp852High]
        var score = [2, 0, -2, -1, -3]
        if b.contains(13), !b.contains(10) { score[1] += 3 }
        for i in b.indices where b[i] >= 0x80 {
            let before = i > 0 ? b[i - 1] : 32, after = i + 1 < b.count ? b[i + 1] : 32
            // The same odd byte in a row is a box drawn in DOS.
            if b[i] == before, b[i] == after, b[i] >= 0xB0, b[i] <= 0xDF { score[2] += 4; continue }
            for t in tables.indices { score[t] += fit(tables[t][Int(b[i]) - 0x80], before, after) }
        }
        let best = score.indices.max { score[$0] < score[$1] || (score[$0] == score[$1] && $0 > $1) } ?? 0
        if best == 0 || best == 1 && b.contains(10), isCentral(b) { return read(b, Array(CharsetData.central.unicodeScalars)) }
        var out = String.UnicodeScalarView()
        // The Turkish set is the western one with six letters changed.
        if best == 0, isTurkish(b) {
            let changed: [UInt8: Unicode.Scalar] = [0xD0: "Ğ", 0xDD: "İ", 0xDE: "Ş", 0xF0: "ğ", 0xFD: "ı", 0xFE: "ş"]
            for c in b { if c < 0x80 { out.append(Unicode.Scalar(c)) } else if let u = changed[c] ?? Unicode.Scalar(tables[0][Int(c) - 0x80]) { out.append(u) } }
            return String(out)
        }
        // The Icelandic Mac set puts its own letters over a few symbols.
        let icelandic = best == 1 && zip(b, b.dropFirst()).contains { ($0.isLower || $0 >= 0x80) && ($1 == 0xDD || $1 == 0xDF || $1 == 0xE0) }
        let thorns: [UInt8: Unicode.Scalar] = [0xA0: "Ý", 0xDC: "Ð", 0xDD: "ð", 0xDE: "Þ", 0xDF: "þ", 0xE0: "ý"]
        for c in b {
            if icelandic, let u = thorns[c] { out.append(u); continue }
            if c < 0x80 { out.append(Unicode.Scalar(c)) }
            else if let u = Unicode.Scalar(tables[best][Int(c) - 0x80]) { out.append(u) }
        }
        return String(out)
    }

    private static let central = CharsetData.central.unicodeScalars.map { UInt16(truncatingIfNeeded: $0.value) }

    /// "S èerty nejsou žerty", "Olda je pøítel mùj": no western language writes these letters beside each other, and Czech or Croatian read with the wrong set does.
    private static func isCentral(_ b: Bytes) -> Bool {
        let seen = Set(b.filter { $0 >= 0x80 })
        // Scandinavian, French, German
        if !seen.isDisjoint(with: [0xE5, 0xC5, 0xEA, 0xE0, 0xE7, 0xFB, 0xF1, 0xE3, 0xF5]) { return false }
        let hooks = !seen.isDisjoint(with: [0x8A, 0x8E, 0x9A, 0x9E]), odd = seen.intersection([0xE8, 0xC8, 0xF8, 0xD8, 0xEC, 0xCC, 0xF9, 0xD9, 0xE6, 0xC6, 0xF2, 0xD2, 0xEF, 0xF0])
        return hooks && !odd.isEmpty || !seen.isDisjoint(with: [0xF8, 0xEC, 0xF9]) && !seen.isDisjoint(with: [0xED, 0xFD]) && seen.isDisjoint(with: [0xF0, 0xE6])
    }

    /// "Biz Size Aþýk Olduk": Icelandic has these letters too, and hardly a line of it goes without á, í, ó, ú or é.
    private static func isTurkish(_ b: Bytes) -> Bool {
        b.count { [0xF0, 0xFD, 0xFE, 0xDD, 0xDE, 0xD0].contains($0) } > 1 && !b.contains { [0xE1, 0xED, 0xF3, 0xFA, 0xE9, 0xE6, 0xC1, 0xCD, 0xD3, 0xDA, 0xC6].contains($0) }
    }

    /// The same in a tag or a file's name, where the letters are known but for the set they were read with
    private static func repairCentral(_ s: String) -> String? {
        guard s.unicodeScalars.contains(where: { $0.value >= 0xC0 }) else { return nil }
        var b = Bytes()
        for u in s.unicodeScalars {
            guard let c: UInt8 = u.value < 0x80 || (0xA0...0xFF).contains(u.value) ? UInt8(u.value) : [0x160: 0x8A, 0x17D: 0x8E, 0x161: 0x9A, 0x17E: 0x9E, 0x2019: 0x92, 0x2013: 0x96][u.value] else { return nil }
            b.append(c)
        }
        return isCentral(b) ? read(b, Array(CharsetData.central.unicodeScalars)) : nil
    }

    private static func fit(_ v: UInt16, _ before: UInt8, _ after: UInt8) -> Int {
        let inWord = (before.isLower || before >= 0x80) || (before.isUpper && after.isLower)
        switch v {
        case 0x2019: return before.isLetter || after.isLetter ? 3 : 1
        case 0x2018, 0x201C, 0x201D, 0x2013, 0x2014, 0x2026: return before.isLetter && after.isLetter ? 0 : 2
        case 0xDF...0xFF where v != 0xF7: return inWord || after.isLower ? 3 : 0
        case 0xC0...0xDE where v != 0xD7: return before.isLower ? -3 : (after.isLower ? 2 : 0)
        case 0x161, 0x17E, 0x153: return inWord ? 1 : 0
        case 0x104...0x130, 0x132...0x151, 0x154...0x177, 0x179...0x17C: return after.isLetter || after >= 0x80 ? 3 : 0
        case 0xB2, 0xB3, 0xB9: return after.isLetter && before.isLetter ? -3 : 0
        case 0x2192, 0xA0, 0xB0, 0xA9, 0xAE, 0xBD, 0xBC: return 0
        case 0x2500: return 0
        default: return -2
        }
    }

    private static func rtf(_ b: Bytes) -> String {
        var out = Bytes(), depth = 0, skip: Int? = nil, i = 0, justOpened = false, fallback = 0
        let ignored: Set<String> = ["fonttbl", "colortbl", "stylesheet", "info", "pict", "header", "footer", "listtable", "generator", "themedata"]
        func put(_ s: String) { if skip == nil { out.append(contentsOf: Bytes(s.utf8)) } }
        while i < b.count {
            let c = b[i]
            if c == 123 { depth += 1; justOpened = true; i += 1; continue }
            if c == 125 { if let s = skip, depth <= s { skip = nil }; depth -= 1; i += 1; justOpened = false; continue }
            if c == 92, i + 1 < b.count {
                let n = b[i + 1]
                if n == 39, i + 3 < b.count, let v = UInt8(string(b[(i + 2)...(i + 3)]), radix: 16) {
                    if fallback > 0 { fallback -= 1 }
                    else if v < 0x80 { put(string([v])) }
                    else if let u = Unicode.Scalar(cp1252High[Int(v) - 0x80]) { put(String(u)) }
                    i += 4; continue
                }
                if !n.isLetter || n >= 0x80 {
                    if n == 42, justOpened, skip == nil { skip = depth }
                    else if n == 10 || n == 13 { put("\n") }
                    else if n == 126 { put(" ") }
                    else if n == 92 || n == 123 || n == 125 { put(string([n])) }
                    i += 2; justOpened = false; continue
                }
                var j = i + 1
                while j < b.count, b[j].isLower || b[j].isUpper, j - i < 40 { j += 1 }
                let word = string(b[(i + 1)..<j])
                var k = j
                if k < b.count, b[k] == 45 { k += 1 }
                while k < b.count, b[k].isDigit, k - j < 9 { k += 1 }
                let arg = Int(string(b[j..<k]))
                if k < b.count, b[k] == 32 { k += 1 }
                switch word {
                case "par", "line", "row", "page", "sect": put("\n")
                case "tab", "cell": put("\t")
                case "emdash", "endash": put("-")
                case "lquote", "rquote": put("'")
                case "ldblquote", "rdblquote": put("\"")
                case "bullet": put("* ")
                case "u":
                    if let arg, let u = Unicode.Scalar(UInt32(truncatingIfNeeded: arg < 0 ? arg + 65536 : arg)) { put(String(u)); fallback = 1 }
                default: if justOpened, ignored.contains(word), skip == nil { skip = depth }
                }
                i = k; justOpened = false; continue
            }
            justOpened = false
            if fallback > 0 { fallback -= 1; i += 1; continue }
            if c != 10, c != 13, skip == nil { out.append(c) }
            i += 1
        }
        return String(decoding: out, as: UTF8.self)
    }

    /// A plain page with a stray "<br>" or two keeps its own lines.
    private static func isTyped(_ l: Bytes) -> Bool {
        guard !["<html", "<body", "<p", "<tr", "<li", "<div"].contains(where: { find($0, in: l) != nil }) else { return false }
        var breaks = 0, at = 0
        while let i = find("<br", in: Bytes(l[at...])) { breaks += 1; at += i + 3 }
        return breaks * 3 < l.count(where: { $0 == 10 })
    }

    private static let entities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "rsquo": "'", "lsquo": "'", "ldquo": "\"",
        "rdquo": "\"", "ndash": "-", "mdash": "-", "hellip": "...", "rarr": "->", "eacute": "é", "egrave": "è", "agrave": "à",
        "uuml": "ü", "ouml": "ö", "auml": "ä", "ntilde": "ñ", "oacute": "ó", "iacute": "í", "aacute": "á", "ccedil": "ç", "szlig": "ß",
        "aring": "å", "oslash": "ø", "ecirc": "ê", "ocirc": "ô", "uacute": "ú", "copy": "", "reg": "", "trade": "",
        "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü", "Eacute": "É", "Egrave": "È", "Agrave": "À", "Aacute": "Á", "Oacute": "Ó", "Ccedil": "Ç", "Ntilde": "Ñ", "Aring": "Å", "Oslash": "Ø", "AElig": "Æ", "aelig": "æ", "iuml": "ï", "euml": "ë",
        "acirc": "â", "icirc": "î", "ucirc": "û", "ugrave": "ù", "igrave": "ì", "ograve": "ò", "atilde": "ã", "otilde": "õ", "middot": "·", "bull": "•", "laquo": "\"", "raquo": "\"", "acute": "'", "deg": "°", "sect": "§", "times": "x", "frac12": "1/2"]

    private static let inlineTags: Set<String> = ["b", "i", "u", "s", "em", "strong", "br", "p", "font", "span", "a", "small", "big", "sup", "sub", "div", "li", "td", "tr", "center", "pre", "tt", "h1", "h2", "h3", "h4"]
    /// "<b>Hey &amp; Now</b>", "Don%27t": a name copied out of a page or an address.
    static func withoutMarkup(_ s: String) -> String {
        guard s.utf8.contains(where: { $0 == 60 || $0 == 38 || $0 == 37 }) else { return s }
        let b = Bytes(s.utf8)
        var out = Bytes(), i = 0, changed = false
        while i < b.count {
            if b[i] == 60 {
                var k = i + 1
                if k < b.count, b[k] == 47 { k += 1 }
                let start = k
                while k < b.count, b[k].isWord { k += 1 }
                if inlineTags.contains(string(b[start..<k].map(\.lower))), k < b.count, b[k] == 62 || b[k] == 47 || b[k] == 32, let e = b[k...].prefix(300).firstIndex(of: 62), b[k] != 32 || b[k..<e].contains(61) || trimmed(b[k..<e]) == [47] {
                    out.append(32); i = e + 1; changed = true; continue
                }
            } else if b[i] == 38, let (text, end) = entity(b, i) { out.append(contentsOf: Bytes(text.utf8)); i = end; changed = true; continue }
            else if b[i] == 37, i + 2 < b.count, let c = ["20": 32, "26": 38, "27": 39, "28": 40, "29": 41, "2C": 44, "2c": 44, "21": 33][string(b[(i + 1)...(i + 2)])] as UInt8?, i + 3 >= b.count || !b[i + 3].isDigit {
                out.append(c); i += 3; changed = true; continue
            }
            out.append(b[i]); i += 1
        }
        return changed ? trim(string(out)) : s
    }

    /// "&amp;", "&#39;", "&#x27;" and where it ends
    private static func entity(_ b: Bytes, _ i: Int) -> (String, Int)? {
        var j = i + 1
        while j < b.count, j - i < 10, b[j].isWord || b[j] == 35 { j += 1 }
        guard j < b.count, b[j] == 59, j > i + 1 else { return nil }
        let name = string(b[(i + 1)..<j])
        if name.hasPrefix("#") {
            let digits = String(name.dropFirst())
            let v = digits.lowercased().hasPrefix("x") ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
            return v.flatMap { Unicode.Scalar($0) }.map { (String($0), j + 1) }
        }
        return entities[name].map { ($0, j + 1) }
    }

    private static func html(_ s: String) -> String {
        let b = Bytes(s.utf8)
        var out = Bytes(), i = 0, hidden: String? = nil, count: Int?
        let hasBreaks = { let l = b.map(\.lower); return find("<pre", in: l) == nil && !isTyped(l) && (find("<br", in: l) != nil || find("<p", in: l) != nil || find("<tr", in: l) != nil || find("<li", in: l) != nil) }()
        while i < b.count {
            let c = b[i]
            if c == 60, i + 1 < b.count, b[i + 1].isLetter || b[i + 1] == 47 || b[i + 1] == 33 {
                var j = i + 1
                while j < b.count, b[j] != 62, j - i < 4000 { j += 1 }
                if j < b.count, b[j] == 62 {
                    var k = i + 1
                    let closing = b[k] == 47
                    if closing { k += 1 }
                    let start = k
                    while k < j, b[k].isWord { k += 1 }
                    let name = string(b[start..<k].map(\.lower))
                    if closing, name == hidden { hidden = nil }
                    else if !closing, hidden == nil, name == "style" || name == "script" || name == "title" { hidden = name }
                    switch name {
                    case "br", "p", "div", "tr", "li", "h1", "h2", "h3", "h4", "pre", "table", "ul", "ol", "body":
                        if name == "ol" { count = closing ? nil : 0 }
                        if hidden == nil, name == "br" || (name == "li" || name == "tr" ? out.last != 10 : !closing || out.last != 10) { out.append(10) }
                        // An ordered list shows numbers nobody typed.
                        if name == "li", !closing, hidden == nil, let n = count {
                            count = n + 1
                            if b[(j + 1)...].first(where: { $0 > 32 })?.isDigit != true { out.append(contentsOf: Bytes("\(n + 1). ".utf8)) }
                        }
                    case "td", "th": if !closing { out.append(9) }
                    default: break
                    }
                    i = j + 1; continue
                }
            }
            if hidden != nil { i += 1; continue }
            if c == 38 {
                if let (text, end) = entity(b, i) { out.append(contentsOf: Bytes(text.utf8)); i = end; continue }
            }
            if hasBreaks, c == 10 || c == 13 { out.append(32) } else { out.append(c) }
            i += 1
        }
        return String(decoding: out, as: UTF8.self)
    }
}

let cp1252High: [UInt16] = [
    0x20AC, 0x81, 0x201A, 0x192, 0x201E, 0x2026, 0x2020, 0x2021, 0x2C6, 0x2030, 0x160, 0x2039, 0x152, 0x8D, 0x17D, 0x8F,
    0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x2DC, 0x2122, 0x161, 0x203A, 0x153, 0x9D, 0x17E, 0x178,
] + (0xA0...0xFF).map { UInt16($0) }

let macRomanHigh: [UInt16] = [
    0xC4, 0xC5, 0xC7, 0xC9, 0xD1, 0xD6, 0xDC, 0xE1, 0xE0, 0xE2, 0xE4, 0xE3, 0xE5, 0xE7, 0xE9, 0xE8,
    0xEA, 0xEB, 0xED, 0xEC, 0xEE, 0xEF, 0xF1, 0xF3, 0xF2, 0xF4, 0xF6, 0xF5, 0xFA, 0xF9, 0xFB, 0xFC,
    0x2020, 0xB0, 0xA2, 0xA3, 0xA7, 0x2022, 0xB6, 0xDF, 0xAE, 0xA9, 0x2122, 0xB4, 0xA8, 0x2260, 0xC6, 0xD8,
    0x221E, 0xB1, 0x2264, 0x2265, 0xA5, 0xB5, 0x2202, 0x2211, 0x220F, 0x3C0, 0x222B, 0xAA, 0xBA, 0x3A9, 0xE6, 0xF8,
    0xBF, 0xA1, 0xAC, 0x221A, 0x192, 0x2248, 0x2206, 0xAB, 0xBB, 0x2026, 0xA0, 0xC0, 0xC3, 0xD5, 0x152, 0x153,
    0x2013, 0x2014, 0x201C, 0x201D, 0x2018, 0x2019, 0xF7, 0x25CA, 0xFF, 0x178, 0x2044, 0x20AC, 0x2039, 0x203A, 0xFB01, 0xFB02,
    0x2021, 0xB7, 0x201A, 0x201E, 0x2030, 0xC2, 0xCA, 0xC1, 0xCB, 0xC8, 0xCD, 0xCE, 0xCF, 0xCC, 0xD3, 0xD4,
    0xF8FF, 0xD2, 0xDA, 0xDB, 0xD9, 0x131, 0x2C6, 0x2DC, 0xAF, 0x2D8, 0x2D9, 0x2DA, 0xB8, 0x2DD, 0x2DB, 0x2C7]

/// DOS code page: letters matter, line-drawing characters all become a dash.
let cp437High: [UInt16] = [
    0xC7, 0xFC, 0xE9, 0xE2, 0xE4, 0xE0, 0xE5, 0xE7, 0xEA, 0xEB, 0xE8, 0xEF, 0xEE, 0xEC, 0xC4, 0xC5,
    0xC9, 0xE6, 0xC6, 0xF4, 0xF6, 0xF2, 0xFB, 0xF9, 0xFF, 0xD6, 0xDC, 0xA2, 0xA3, 0xA5, 0x20A7, 0x192,
    0xE1, 0xED, 0xF3, 0xFA, 0xF1, 0xD1, 0xAA, 0xBA, 0xBF, 0x2310, 0xAC, 0xBD, 0xBC, 0xA1, 0xAB, 0xBB,
] + [UInt16](repeating: 0x2500, count: 48) + [
    0x3B1, 0xDF, 0x393, 0x3C0, 0x3A3, 0x3C3, 0xB5, 0x3C4, 0x3A6, 0x398, 0x3A9, 0x3B4, 0x221E, 0x3C6, 0x3B5, 0x2229,
    0x2261, 0xB1, 0x2265, 0x2264, 0x2320, 0x2321, 0xF7, 0x2248, 0xB0, 0x2219, 0xB7, 0x221A, 0x207F, 0xB2, 0x25A0, 0xA0]

/// DOS code page for Polish, Czech, Hungarian and their neighbors.
let cp852High: [UInt16] = [
    0xC7, 0xFC, 0xE9, 0xE2, 0xE4, 0x16F, 0x107, 0xE7, 0x142, 0xEB, 0x150, 0x151, 0xEE, 0x179, 0xC4, 0x106,
    0xC9, 0x139, 0x13A, 0xF4, 0xF6, 0x13D, 0x13E, 0x15A, 0x15B, 0xD6, 0xDC, 0x164, 0x165, 0x141, 0xD7, 0x10D,
    0xE1, 0xED, 0xF3, 0xFA, 0x104, 0x105, 0x17D, 0x17E, 0x118, 0x119, 0xAC, 0x17A, 0x10C, 0x15F, 0xAB, 0xBB,
    0x2500, 0x2500, 0x2500, 0x2500, 0x2500, 0xC1, 0xC2, 0x11A, 0x15E, 0x2500, 0x2500, 0x2500, 0x2500, 0x17B, 0x17C, 0x2500,
    0x2500, 0x2500, 0x2500, 0x2500, 0x2500, 0x2500, 0x102, 0x103, 0x2500, 0x2500, 0x2500, 0x2500, 0x2500, 0x2500, 0x2500, 0xA4,
    0x111, 0x110, 0x10E, 0xCB, 0x10F, 0x147, 0xCD, 0xCE, 0x11B, 0x2500, 0x2500, 0x2500, 0x2500, 0x162, 0x16E, 0x2500,
    0xD3, 0xDF, 0xD4, 0x143, 0x144, 0x148, 0x160, 0x161, 0x154, 0xDA, 0x155, 0x170, 0xFD, 0xDD, 0x163, 0xB4,
    0xAD, 0x2DD, 0x2DB, 0x2C7, 0x2D8, 0xA7, 0xF7, 0xB8, 0xB0, 0xA8, 0x2D9, 0x171, 0x158, 0x159, 0x25A0, 0xA0,
]
