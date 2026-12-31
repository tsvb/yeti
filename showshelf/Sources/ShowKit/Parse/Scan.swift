// Byte-level text helpers. ShowKit has no Foundation; scanning UTF-8 bytes keeps it fast and small.

typealias Bytes = [UInt8]

extension UInt8 {
    var isDigit: Bool { self >= 48 && self <= 57 }
    var isUpper: Bool { self >= 65 && self <= 90 }
    var isLower: Bool { self >= 97 && self <= 122 }
    /// Any byte of a non-ASCII character counts as a letter; `tidy` has already turned fancy punctuation into ASCII.
    var isLetter: Bool { isUpper || isLower || self >= 0x80 }
    var isWord: Bool { isDigit || isLetter }
    var isBlank: Bool { self == 32 || self == 9 }
    var isHex: Bool { isDigit || (self >= 97 && self <= 102) || (self >= 65 && self <= 70) }
    var lower: UInt8 { isUpper ? self + 32 : self }
    static func ch(_ c: Unicode.Scalar) -> UInt8 { UInt8(truncatingIfNeeded: c.value) }
}

func string(_ b: some Sequence<UInt8>) -> String { String(decoding: Array(b), as: UTF8.self) }

func trimmed(_ b: ArraySlice<UInt8>, _ extra: StaticString = "") -> ArraySlice<UInt8> {
    var lo = b.startIndex, hi = b.endIndex
    func drop(_ c: UInt8) -> Bool {
        if c <= 32 { return true }
        return extra.withUTF8Buffer { $0.contains(c) }
    }
    while lo < hi, drop(b[lo]) { lo += 1 }
    while hi > lo, drop(b[hi - 1]) { hi -= 1 }
    return b[lo..<hi]
}

func trim(_ s: String, _ extra: StaticString = "") -> String {
    let b = Bytes(s.utf8)
    let t = trimmed(b[...], extra)
    return t.count == b.count ? s : string(t)
}

func splitLines(_ s: String) -> [String] {
    var out: [String] = [], cur = Bytes(), cr = false
    for c in s.utf8 {
        if c == 13 || (c == 10 && !cr) || c == 12 {
            out.append(string(cur)); cur.removeAll(keepingCapacity: true)
        } else if c != 10 { cur.append(c) }
        cr = c == 13
    }
    if !cur.isEmpty { out.append(string(cur)) }
    return out
}

extension StringProtocol {
    /// The library's own search goes letter by letter and took a sixth of all the time; bytes will do.
    func contains(_ needle: String) -> Bool {
        var n = needle
        return n.withUTF8 { n in
            guard let first = n.first else { return true }
            func look(_ h: UnsafeBufferPointer<UInt8>) -> Bool {
                guard h.count >= n.count else { return false }
                var i = 0
                while i <= h.count - n.count {
                    if h[i] == first {
                        var k = 1
                        while k < n.count, h[i + k] == n[k] { k += 1 }
                        if k == n.count { return true }
                    }
                    i += 1
                }
                return false
            }
            return utf8.withContiguousStorageIfAvailable(look) ?? Bytes(utf8).withUnsafeBufferPointer(look)
        }
    }
}

/// The library's `split` goes letter by letter too, and took a fifth of all the time.
extension String {
    func split(separator: Character, omittingEmptySubsequences: Bool = true) -> [Substring] { splitBytes(self[...], separator, omittingEmptySubsequences) }
}
extension Substring {
    func split(separator: Character, omittingEmptySubsequences: Bool = true) -> [Substring] { splitBytes(self, separator, omittingEmptySubsequences) }
}
private func splitBytes(_ s: Substring, _ separator: Character, _ omit: Bool) -> [Substring] {
    // A mark beside the separator may belong to the same letter; the library knows.
    let cuts: [Int]?? = separator.asciiValue.flatMap { c in
        c < 32 ? nil : s.utf8.withContiguousStorageIfAvailable { b in
            var out: [Int] = []
            for i in b.indices where b[i] == c {
                if i > 0 && b[i - 1] >= 0x80 || i + 1 < b.count && b[i + 1] >= 0x80 { return nil }
                out.append(i)
            }
            return out
        }
    }
    guard case let cuts?? = cuts else { return s.split(maxSplits: .max, omittingEmptySubsequences: omit) { $0 == separator } }
    var out: [Substring] = [], from = 0, at = s.startIndex
    out.reserveCapacity(cuts.count + 1)
    for c in cuts {
        let end = s.utf8.index(at, offsetBy: c - from)
        if c > from || !omit { out.append(s[at..<end]) }
        at = s.utf8.index(after: end); from = c + 1
    }
    if at < s.endIndex || !omit { out.append(s[at...]) }
    return out
}

/// First index of `needle` in `hay` at or after `from`.
func find(_ needle: String, in hay: Bytes, from: Int = 0) -> Int? {
    let n = Bytes(needle.utf8)
    guard !n.isEmpty, hay.count >= n.count, from >= 0 else { return nil }
    var i = from
    let last = hay.count - n.count
    while i <= last {
        if hay[i] == n[0] {
            var k = 1
            while k < n.count, hay[i + k] == n[k] { k += 1 }
            if k == n.count { return i }
        }
        i += 1
    }
    return nil
}

func splitOn(_ sep: String, _ s: String) -> [String] {
    let b = Bytes(s.utf8), n = sep.utf8.count
    var out: [String] = [], at = 0
    while let hit = find(sep, in: b, from: at) { out.append(string(b[at..<hit])); at = hit + n }
    out.append(string(b[at...]))
    return out
}

private let latin1Fold = Bytes("AAAAAAACEEEEIIIIDNOOOOO OUUUUYTsaaaaaaaceeeeiiiidnooooo ouuuuyty".utf8)
private let extendedFold = Bytes((
    "aaaaaaccccccccddddeeeeeeeeeegggggggghhhhiiiiiiiiiiiijjkkkllllllllllnnnnnnnnnoooooooorrrrrrsssssssstttttt"
        + "uuuuuuuuuuuuwwyyyzzzzzzs").utf8)

/// The plain letter under an accent, or nil when the scalar isn't an accented Latin letter.
func plainLetter(_ v: UInt32) -> UInt8? {
    if v >= 0xC0, v <= 0xFF { let c = latin1Fold[Int(v) - 0xC0]; return c == 32 ? nil : c }
    if v >= 0x100, Int(v) - 0x100 < extendedFold.count { return extendedFold[Int(v) - 0x100] }
    return nil
}

/// Comparison form: lowercase words with accents, punctuation and apostrophes gone. "Slim's & Co." → "slims and co".
func foldKey(_ s: String) -> String {
    var out = Bytes(); out.reserveCapacity(s.utf8.count)
    var gap = false
    func put(_ c: UInt8) {
        if gap, !out.isEmpty { out.append(32) }
        gap = false; out.append(c)
    }
    for u in s.unicodeScalars {
        let v = u.value
        if v < 0x80 {
            let c = UInt8(v)
            if c.isWord { put(c.lower) }
            else if c == 39 || c == 96 { continue }
            else if c == 38 { gap = true; put(97); put(110); put(100); gap = true }
            else { gap = true }
        } else if v >= 0x300, v < 0x370 { continue }
        else if v == 0x2019 || v == 0x2018 || v == 0xB4 { continue }
        else if let c = plainLetter(v) { put(c.lower) }
        else if v < 0xC0 || (v >= 0x2000 && v < 0x2C00) || v == 0x3000 { gap = true }
        else { if gap, !out.isEmpty { out.append(32) }; gap = false; out.append(contentsOf: Bytes(String(smallLetter(u)).utf8)) }
    }
    return string(out)
}

/// Greek and Cyrillic capitals, and Greek accents, made plain.
private func smallLetter(_ u: Unicode.Scalar) -> Unicode.Scalar {
    let v = u.value
    guard v >= 0x386, v < 0x430 else { return u }
    let plain: UInt32 = switch v {
    case 0x386, 0x3AC: 0x3B1
    case 0x388, 0x3AD: 0x3B5
    case 0x389, 0x3AE: 0x3B7
    case 0x38A, 0x3AF, 0x3AA, 0x3CA: 0x3B9
    case 0x38C, 0x3CC: 0x3BF
    case 0x38E, 0x3CD, 0x3AB, 0x3CB: 0x3C5
    case 0x38F, 0x3CE: 0x3C9
    case 0x3C2: 0x3C3
    case 0x391...0x3A9, 0x410...0x42F: v + 32
    case 0x400...0x40F: v + 80
    default: v
    }
    return Unicode.Scalar(plain) ?? u
}

func words(_ s: String) -> [String] { foldKey(s).split(separator: " ").map(String.init) }

/// Straight quotes, plain dashes, one space at a time, "→" as "->". Keeps letters and case.
func tidy(_ raw: String) -> String {
    let s = TextFileDecoding.repairAlphabet(Repair.letters(TextFileDecoding.withoutMarkup(raw)))
    var out = Bytes(); out.reserveCapacity(s.utf8.count)
    var gap = false
    for u in s.unicodeScalars {
        let v = u.value
        if v <= 32 || v == 0x7F || v == 0xA0 || v == 0x3000 || (v >= 0x2000 && v <= 0x200A) || v == 0x2028 || v == 0x202F {
            gap = true; continue
        }
        if v >= 0x2500, v < 0x25A0 { gap = true; continue }
        if (v >= 0x200B && v <= 0x200F) || v == 0xFEFF || v == 0xAD || (v >= 0x80 && v < 0xA0) { continue }
        // A lost letter inside a word stays to be seen, or "S\u{FFFD}ng" would read "Sng".
        if v == 0xFFFD, gap || !(out.last.map { $0.isLetter || $0 > 127 } ?? false) { continue }
        if gap { if !out.isEmpty { out.append(32) }; gap = false }
        switch v {
        case 0x2010...0x2015, 0x2212, 0xFE58, 0xFF0D: out.append(45)
        case 0x2018, 0x2019, 0x201B, 0x2032, 0xB4, 0x60, 0x2BC: out.append(39)
        case 0x201C, 0x201D, 0x201F, 0x2033, 0xAB, 0xBB: out.append(v == 0xBB && out.last == 32 ? 62 : 34)
        case 0x2026: out.append(contentsOf: [46, 46, 46])
        case 0x2192, 0x21D2, 0x2794, 0x279C, 0x27A1: out.append(contentsOf: [45, 62])
        case 0x203A: out.append(62)
        case 0x2022, 0xB7, 0x25CF: out.append(42)
        // Stand-ins people type for characters a file name can't hold.
        case 0xFF1A, 0xA789: out.append(58)
        case 0xFF0F, 0x2044, 0x2215, 0x29F8: out.append(47)
        case 0xFF1F: out.append(63)
        case 0xFF1E: out.append(62)
        case 0xFF0A: out.append(42)
        case 0..<0x80: out.append(UInt8(v))
        default: out.append(contentsOf: Bytes(String(u).utf8))
        }
    }
    return string(out)
}

/// "CafÃ©" → "Café": UTF-8 that was once read as Windows-1252.
func repairDoubleEncoding(_ s: String) -> String {
    guard s.unicodeScalars.contains(where: { $0.value >= 0xC2 && $0.value < 0xF5 }) else { return s }
    let u = Array(s.unicodeScalars)
    func byte(_ i: Int) -> UInt8? {
        let v = u[i].value
        if v < 0x100 { return UInt8(v) }
        return v < 0x10000 ? cp1252High.firstIndex(of: UInt16(v)).map { UInt8(0x80 + $0) } : nil
    }
    // Piece by piece, since a sound "ó" may stand next to a broken one.
    var out = String.UnicodeScalarView(), i = 0
    while i < u.count {
        if u[i].value >= 0x80, let a = byte(i), a >= 0xC2, a < 0xF5 {
            let n = a < 0xE0 ? 2 : a < 0xF0 ? 3 : 4
            if i + n <= u.count {
                let rest = (1..<n).compactMap { byte(i + $0) }
                if rest.count == n - 1, rest.allSatisfy({ $0 >= 0x80 && $0 < 0xC0 }), let t = validUTF8([a] + rest) { out.append(contentsOf: t.unicodeScalars); i += n; continue }
            }
        }
        out.append(u[i]); i += 1
    }
    return String(out)
}

func validUTF8(_ b: Bytes) -> String? {
    guard #available(macOS 15, iOS 18, *) else {
        let s = String(decoding: b, as: UTF8.self)
        return s.unicodeScalars.contains { $0.value == 0xFFFD } ? nil : s
    }
    return String(validating: b, as: UTF8.self)
}

private let romanNumbers = ["i": 1, "ii": 2, "iii": 3, "iv": 4, "v": 5, "vi": 6]
private let wordNumbers = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
    "first": 1, "second": 2, "third": 3, "fourth": 4, "1st": 1, "2nd": 2, "3rd": 3, "4th": 4, "a": 1, "b": 2]

/// A small number however it is written: "2", "02", "II", "two", "2nd".
func smallNumber(_ w: String, letters: Bool = false) -> Int? {
    if let n = Int(w), n >= 0, n < 100, w.utf8.first?.isDigit == true { return n }
    if let n = romanNumbers[w] { return n }
    if !letters, w == "a" || w == "b" { return nil }
    return wordNumbers[w]
}

func splitPath(_ p: String) -> [String] { p.split(separator: "/", omittingEmptySubsequences: true).map(String.init) }

/// "ChicagoTheatreIL" → "Chicago Theatre IL"; left alone when the name already has spaces.
func splitCamel(_ s: String) -> String {
    let b = Bytes(s.utf8)
    guard !b.contains(32), !b.contains(95), zip(b, b.dropFirst()).filter({ $0.isLower && $1.isUpper }).count >= 2 else { return s }
    var out = Bytes()
    for i in b.indices {
        if i > 0, b[i].isUpper, b[i - 1].isLower || (b[i - 1].isUpper && i + 1 < b.count && b[i + 1].isLower) { out.append(32) }
        out.append(b[i])
    }
    return string(out)
}

private let smallWords: Set<String> = ["a", "an", "and", "the", "of", "in", "on", "at", "to", "for", "or", "by", "with", "from"]
/// "SCARLET BEGONIAS" and "scarlet begonias" → "Scarlet Begonias". Mixed case is somebody's choice and stays.
func presentable(_ s: String, short: Bool = false) -> String {
    let b = Bytes(s.utf8)
    let upper = b.contains(where: \.isUpper), lower = b.contains(where: \.isLower)
    guard upper != lower, !b.contains(where: { $0 >= 0x80 }) || lower else { return s }
    if upper, !short, b.filter(\.isUpper).count <= 4 { return s }
    var out: [String] = []
    for (n, w) in s.lowercased().split(separator: " ", omittingEmptySubsequences: false).enumerated() {
        if n > 0, smallWords.contains(String(w)) { out.append(String(w)); continue }
        var u = Bytes(w.utf8)
        if let i = u.firstIndex(where: \.isLetter), i == 0 || !u[i - 1].isDigit { if u[i].isLower { u[i] -= 32 } }
        for i in u.indices.dropFirst() where u[i - 1] == 45 || u[i - 1] == 47 || u[i - 1] == 46 { if u[i].isLower { u[i] -= 32 } }
        out.append(string(u))
    }
    return out.joined(separator: " ")
}

func stem(_ name: String) -> (String, String) {
    let b = Bytes(name.utf8)
    guard let dot = b.lastIndex(of: 46), dot > 0, b.count - dot <= 6, b.count - dot > 1,
          b[(dot + 1)...].allSatisfy(\.isWord) else { return (name, "") }
    return (string(b[..<dot]), string(b[(dot + 1)...].map(\.lower)))
}

struct Hasher64 {
    private(set) var value: UInt64 = 0xcbf2_9ce4_8422_2325
    mutating func add(_ s: String) {
        for c in s.utf8 { value = (value ^ UInt64(c)) &* 0x100_0000_01b3 }
        value = (value ^ 0xFF) &* 0x100_0000_01b3
    }
    var hex: String {
        let s = String(value, radix: 16)
        return String(repeating: "0", count: 16 - s.count) + s
    }
}
