/// What the Mac shows and the phone reads. Two forms of one invitation:
///
/// - The QR code carries the Mac's id and a random 256-bit key.
/// - The typed code is 24 characters in six groups. The Mac's id is not in it: the phone tries each Mac it sees.
///
/// Why 24 characters is enough. Someone recording the network can test guesses offline against the recorded
/// handshake, as fast as their hardware goes, so the code itself must be out of reach. 22 of the characters are
/// random, 5 bits each: 2^110, about 1.3 × 10^33 codes. At 10^13 guesses a second (a large room of graphics cards)
/// half of them take about 2 × 10^12 years. A six-digit code would fall in far less than a millisecond. The last two
/// characters are a checksum for typing slips; they are computed from the others and add no strength.
public enum PairingCode: Sendable, Equatable {
    case scanned(macID: String, key: [UInt8])
    /// The 22 random characters, canonical form. The app stretches them to a key with HKDF.
    case typed(String)

    static let typedLength = 22
    /// What a text field should expect, not counting dashes and spaces. Show the field's Connect button as enabled
    /// once `characterCount(of:)` reaches this; `parse` then says whether the code is right.
    public static let typedCharacters = 24
    public static func characterCount(of typing: String) -> Int { typing.unicodeScalars.count { !isGap($0) } }
    private static func isGap(_ s: Unicode.Scalar) -> Bool { s.properties.isWhitespace || s.properties.generalCategory == .dashPunctuation }
    static let prefix = "SHELFPAIR", version = "1"
    // Crockford's base 32: no I, L, O or U. All upper case, so the QR code can use its compact alphabet.
    static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ".utf8)

    public static func payload(macID: String, key: [UInt8]) -> String {
        let body = [prefix, version, macID, base32(key)].joined(separator: ":")
        return body + ":" + check(body, 4)
    }

    /// "AB12-…", ready to show. Uses the system's cryptographic random numbers.
    public static func randomTypedCode() -> String {
        typedCode(random: (0..<typedLength).map { _ in UInt8.random(in: .min ... .max) }) ?? ""
    }

    /// The low 5 bits of each of 22 random bytes, so every character is equally likely.
    static func typedCode(random: [UInt8]) -> String? {
        guard random.count == typedLength else { return nil }
        let body = String(decoding: random.map { alphabet[Int($0 & 31)] }, as: UTF8.self)
        let all = Array(body + check(body, 2))
        return stride(from: 0, to: all.count, by: 4).map { String(all[$0..<$0 + 4]) }.joined(separator: "-")
    }

    /// Reads either form, from the camera or the keyboard: case, dashes, spaces and O/0, I/L/1 mix-ups don't matter. nil for anything else, including codes from a newer version.
    public static func parse(_ text: String) -> PairingCode? {
        guard text.utf8.count <= 400 else { return nil }
        let text = text.uppercased()
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        if parts.count == 5, parts[0].filter({ !$0.isWhitespace }) == prefix {
            guard parts[1] == version, !parts[2].isEmpty, parts[2].utf8.allSatisfy(alphabet.contains),
                  let key = bytes(parts[3]), key.count == 32,
                  check(parts.dropLast().joined(separator: ":"), 4) == parts[4].filter({ !$0.isWhitespace }) else { return nil }
            return .scanned(macID: parts[2], key: key)
        }
        var typed: [UInt8] = []
        for scalar in text.unicodeScalars {
            switch scalar {
            case _ where isGap(scalar): continue
            case "O": typed.append(UInt8(ascii: "0"))
            case "I", "L": typed.append(UInt8(ascii: "1"))
            default:
                guard scalar.isASCII, alphabet.contains(UInt8(scalar.value)) else { return nil }
                typed.append(UInt8(scalar.value))
            }
        }
        guard typed.count == typedLength + 2 else { return nil }
        let body = String(decoding: typed.prefix(typedLength), as: UTF8.self)
        guard check(body, 2).utf8.elementsEqual(typed.suffix(2)) else { return nil }
        return .typed(body)
    }

    /// 16 random bytes make a device id.
    public static func deviceID(random: [UInt8]) -> String { base32(random) }

    static func base32(_ bytes: [UInt8]) -> String {
        var out: [UInt8] = [], held: UInt32 = 0, bits = 0
        for byte in bytes {
            held = (held << 8 | UInt32(byte)) & 0xFFFF; bits += 8
            while bits >= 5 { bits -= 5; out.append(alphabet[Int(held >> UInt32(bits)) & 31]) }
        }
        if bits > 0 { out.append(alphabet[Int(held << UInt32(5 - bits)) & 31]) }
        return String(decoding: out, as: UTF8.self)
    }

    static func bytes(_ text: String) -> [UInt8]? {
        var out: [UInt8] = [], held: UInt32 = 0, bits = 0
        for c in text.utf8 {
            guard let value = alphabet.firstIndex(of: c) else { return nil }
            held = (held << 5 | UInt32(value)) & 0xFFFF; bits += 5
            if bits >= 8 { bits -= 8; out.append(UInt8(truncatingIfNeeded: held >> UInt32(bits))) }
        }
        return base32(out) == text ? out : nil
    }

    /// CRC-32, cut to `count` base-32 characters.
    static func check(_ text: String, _ count: Int) -> String {
        var crc: UInt32 = .max
        for byte in text.utf8 {
            crc ^= UInt32(byte)
            for _ in 0..<8 { crc = crc & 1 == 1 ? crc >> 1 ^ 0xEDB8_8320 : crc >> 1 }
        }
        crc = ~crc
        return String(decoding: (0..<count).map { alphabet[Int(crc >> UInt32(5 * $0)) & 31] }, as: UTF8.self)
    }
}
