enum TextDecoding {
    /// Windows-1252 for 0x80...0x9F; the rest of the page equals Unicode.
    private static let cp1252: [UInt32] = [
        0x20AC, 0x81, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x8D, 0x017D, 0x8F,
        0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x9D, 0x017E, 0x0178]

    static func isUTF8(_ bytes: [UInt8]) -> Bool {
        var i = 0
        while i < bytes.count {
            let b = bytes[i]
            let extra: Int
            switch b {
            case 0..<0x80: extra = 0
            case 0xC2...0xDF: extra = 1
            case 0xE0...0xEF: extra = 2
            case 0xF0...0xF4: extra = 3
            default: return false
            }
            guard i + extra < bytes.count else { return false }
            for k in 0..<extra where bytes[i + 1 + k] & 0xC0 != 0x80 { return false }
            if extra == 2, (b == 0xE0 && bytes[i + 1] < 0xA0) || (b == 0xED && bytes[i + 1] > 0x9F) { return false }
            if extra == 3, (b == 0xF0 && bytes[i + 1] < 0x90) || (b == 0xF4 && bytes[i + 1] > 0x8F) { return false }
            i += extra + 1
        }
        return true
    }

    /// Text of doubtful encoding. Many taggers wrote UTF-8 into Latin-1 fields and the reverse, so the bytes decide.
    static func eightBit(_ bytes: [UInt8]) -> String {
        if isUTF8(bytes) { return clean(String(decoding: bytes, as: UTF8.self)) }
        var out = String.UnicodeScalarView()
        for b in bytes {
            let v = (0x80...0x9F).contains(b) ? cp1252[Int(b) - 0x80] : UInt32(b)
            if let s = Unicode.Scalar(v) { out.append(s) }
        }
        return clean(String(out))
    }

    static func utf16(_ bytes: [UInt8], bigEndian: Bool?) -> String {
        var b = bytes[...]
        var big = bigEndian
        if b.starts(with: [0xFE, 0xFF]) { big = true; b = b.dropFirst(2) } else if b.starts(with: [0xFF, 0xFE]) { big = false; b = b.dropFirst(2) }
        let raw = Array(b)
        // No BOM: Western text has its zero bytes on the high side.
        let isBig = big ?? (raw.count > 1 && raw[0] == 0 && raw[1] != 0)
        var units: [UInt16] = []
        units.reserveCapacity(raw.count / 2)
        var i = 0
        while i + 1 < raw.count {
            units.append(isBig ? UInt16(raw[i]) << 8 | UInt16(raw[i + 1]) : UInt16(raw[i + 1]) << 8 | UInt16(raw[i]))
            i += 2
        }
        return clean(String(decoding: units, as: UTF16.self))
    }

    /// Drops NULs and a leading BOM, trims white space at both ends.
    static func clean(_ text: String) -> String {
        var s = Substring(text)
        if text.unicodeScalars.contains(where: { $0.value == 0 || $0.value == 0xFEFF }) {
            var view = String.UnicodeScalarView()
            for u in text.unicodeScalars where u.value != 0 && u.value != 0xFEFF { view.append(u) }
            s = Substring(String(view))
        }
        while let c = s.first, c.isWhitespace { s.removeFirst() }
        while let c = s.last, c.isWhitespace { s.removeLast() }
        return String(s)
    }
}
