/// Turns the bytes of a text file from any decade into a String.
enum TextFileDecoding {
    static func decode(_ bytes: Bytes, ext: String = "") -> String {
        let b = bytes.count > 1_000_000 ? Array(bytes[..<1_000_000]) : bytes
        let head = b.prefix(400)
        if string(head.prefix(6)) == "{\\rtf1" || head.starts(with: Bytes("{\\rtf".utf8)) { return rtf(b) }
        let s = plain(b)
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
        return singleByte(b)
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
        let tables = [cp1252High, macRomanHigh, cp437High]
        var score = [2, 0, -2]
        if b.contains(13), !b.contains(10) { score[1] += 3 }
        for i in b.indices where b[i] >= 0x80 {
            let before = i > 0 ? b[i - 1] : 32, after = i + 1 < b.count ? b[i + 1] : 32
            // The same odd byte in a row is a box drawn in DOS.
            if b[i] == before, b[i] == after, b[i] >= 0xB0, b[i] <= 0xDF { score[2] += 4; continue }
            for t in 0..<3 { score[t] += fit(tables[t][Int(b[i]) - 0x80], before, after) }
        }
        let best = score.indices.max { score[$0] < score[$1] || (score[$0] == score[$1] && $0 > $1) } ?? 0
        var out = String.UnicodeScalarView()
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

    private static func fit(_ v: UInt16, _ before: UInt8, _ after: UInt8) -> Int {
        let inWord = (before.isLower || before >= 0x80) || (before.isUpper && after.isLower)
        switch v {
        case 0x2019: return before.isLetter || after.isLetter ? 3 : 1
        case 0x2018, 0x201C, 0x201D, 0x2013, 0x2014, 0x2026: return before.isLetter && after.isLetter ? 0 : 2
        case 0xDF...0xFF where v != 0xF7: return inWord || after.isLower ? 3 : 0
        case 0xC0...0xDE where v != 0xD7: return before.isLower ? -3 : (after.isLower ? 2 : 0)
        case 0x161, 0x17E, 0x153: return inWord ? 1 : 0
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

    private static let entities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "rsquo": "'", "lsquo": "'", "ldquo": "\"",
        "rdquo": "\"", "ndash": "-", "mdash": "-", "hellip": "...", "rarr": "->", "eacute": "é", "egrave": "è", "agrave": "à",
        "uuml": "ü", "ouml": "ö", "auml": "ä", "ntilde": "ñ", "oacute": "ó", "iacute": "í", "aacute": "á", "ccedil": "ç", "szlig": "ß",
        "aring": "å", "oslash": "ø", "ecirc": "ê", "ocirc": "ô", "uacute": "ú", "copy": "", "reg": ""]

    private static func html(_ s: String) -> String {
        let b = Bytes(s.utf8)
        var out = Bytes(), i = 0, hidden: String? = nil
        let hasBreaks = { let l = b.map(\.lower); return find("<pre", in: l) == nil && (find("<br", in: l) != nil || find("<p", in: l) != nil || find("<tr", in: l) != nil || find("<li", in: l) != nil) }()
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
                        if hidden == nil, name == "br" || !closing || out.last != 10 { out.append(10) }
                    case "td", "th": if !closing { out.append(9) }
                    default: break
                    }
                    i = j + 1; continue
                }
            }
            if hidden != nil { i += 1; continue }
            if c == 38 {
                var j = i + 1
                while j < b.count, j - i < 10, b[j].isWord || b[j] == 35 { j += 1 }
                if j < b.count, b[j] == 59 {
                    let name = string(b[(i + 1)..<j])
                    var text = entities[name]
                    if name.hasPrefix("#") {
                        let digits = String(name.dropFirst())
                        let v = digits.lowercased().hasPrefix("x") ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
                        if let v, let u = Unicode.Scalar(v) { text = String(u) }
                    }
                    if let text { out.append(contentsOf: Bytes(text.utf8)); i = j + 1; continue }
                }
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
