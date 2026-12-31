/// What the titles of one folder have in common is not part of any of them.
enum Siblings {
    /// Titles without the shared "(Live Athens GA October 96)", "Band - ", "(Composer)" or "in G".
    static func strip(_ titles: [String?]) -> [String?] {
        var out = titles.map { $0.map { trim($0) } }
        let some = out.indices.filter { out[$0] != nil && !out[$0]!.isEmpty }, n = some.count
        guard n >= 3 else { return titles }
        let whole = some.map { out[$0]! }
        if Set(whole).count == 1 { return titles }
        if whole.contains(where: isMisreadPolish) { for i in some { out[i] = fromCentral(out[i]!) } }
        // "Bananas and Blow (Chicago 7-31-99)(1)": the second copy of one download
        for i in some {
            let b = Bytes(out[i]!.utf8)
            if b.count > 5, b[b.count - 1] == 41, b[b.count - 2].isDigit, b[b.count - 3] == 40, b[b.count - 4] == 41 { out[i] = string(b.dropLast(3)) }
        }
        // "Harbor Lights-Copper Kettle-(live …)": a name glued on with a hyphen
        if let h = whole[0].utf8.firstIndex(of: 45), case let lead = String(whole[0][...h]), lead.utf8.count > 4, some.allSatisfy({ out[$0]!.hasPrefix(lead) && out[$0]!.utf8.count > lead.utf8.count + 1 }), whole[0].utf8.count > lead.utf8.count, whole[0].utf8[whole[0].utf8.index(after: h)] != 32 { for i in some { out[i] = String(out[i]!.dropFirst(lead.count)) } }
        // The same words in brackets behind most of them, in whatever order
        var tails: [String: [Int]] = [:]
        for i in some { if let (_, inner) = bracket(out[i]!), case let w = words(inner), w.count > 1 { tails[w.sorted().joined(separator: " "), default: []].append(i) } }
        if let t = tails.values.max(by: { $0.count < $1.count }), t.count >= 3, t.count * 10 >= n * 6 { for i in t { out[i] = bracket(out[i]!)!.0 } }
        // "DMB - Satellite", "Dave Matthews Band - Two Step"
        let split = some.map { splitOn(" - ", out[$0]!) }
        if split.allSatisfy({ $0.count > 1 && !$0[1].isEmpty }), Set(split.map { foldKey($0[0]) }).count * 3 <= n { for (k, i) in some.enumerated() { out[i] = split[k].dropFirst().joined(separator: " - ") } }
        // "Ween Voodoo Lady", "WEEN - The Grobe"
        let dashed = some.compactMap { i -> String? in let p = splitOn(" - ", out[i]!); return p.count > 1 && !p[1].isEmpty ? foldKey(p[0]) : nil }
        if let lead = dashed.first, lead.utf8.count > 2, Set(dashed).count == 1, dashed.count < n, some.allSatisfy({ foldKey(out[$0]!).hasPrefix(lead + " ") }) {
            let k = lead.split(separator: " ").count
            for i in some { let p = splitOn(" - ", out[i]!); out[i] = p.count > 1 && foldKey(p[0]) == lead ? p.dropFirst().joined(separator: " - ") : out[i]!.split(separator: " ").dropFirst(k).joined(separator: " ") }
        }
        // "Caravan (Ellington-Tizol)", "Footprints (Shorter)": who wrote each of them
        let credits = some.filter { i in bracket(out[i]!).map { isName($0.1) } ?? false }
        if credits.count >= 4, credits.count * 10 >= n * 7 { for i in credits { out[i] = bracket(out[i]!)!.0 } }
        // "Big Sciota in G"
        let keyed = some.filter { key(out[$0]!) != nil }
        if keyed.count >= 4, keyed.count * 10 >= n * 7 { for i in keyed { out[i] = key(out[i]!)! } }
        return out
    }

    /// "Song (inner)" → ("Song", "inner")
    private static func bracket(_ s: String) -> (String, String)? {
        let b = Bytes(s.utf8)
        guard let e = b.last, e == 41 || e == 93, let o = b.lastIndex(of: e == 41 ? 40 : 91), o > 1 else { return nil }
        let front = trim(string(b[..<o]), "-_ ")
        return front.isEmpty ? nil : (front, string(b[(o + 1)...].dropLast()))
    }

    private static let notNames: Set<String> = ["part", "pt", "reprise", "to", "the", "in", "of", "on", "a", "i", "my", "for", "and", "jam", "intro", "outro", "acoustic", "electric", "live", "slow", "fast", "medley", "encore", "instrumental", "when", "you", "it", "is", "don't", "dont"]
    private static func isName(_ s: String) -> Bool {
        let w = s.split { $0 == " " || $0 == "-" || $0 == "/" || $0 == "," || $0 == "&" }
        guard (1...6).contains(w.count), !s.utf8.contains(where: \.isDigit) else { return false }
        return !w.contains { notNames.contains(foldKey(String($0))) && foldKey(String($0)) != "and" } && !w.contains { $0.utf8.first?.isLower == true && !["arr", "and", "de", "van", "von", "da", "di", "trad", "traditional"].contains(foldKey(String($0))) }
    }

    private static func key(_ s: String) -> String? {
        guard let i = find(" in ", in: Bytes(s.utf8)), i > 1 else { return nil }
        let rest = s.utf8.dropFirst(i + 4), w = String(rest)?.split(separator: " ") ?? []
        guard let k = w.first, w.count < 3, let c = k.utf8.first, c >= 65, c <= 71, k.utf8.count < 4, k.utf8.dropFirst().allSatisfy({ $0 == 35 || $0 == 98 || $0 == 109 }), w.count == 1 || ["minor", "major", "min", "maj", "flat", "sharp", "modal"].contains(foldKey(String(w[1]))) else { return nil }
        return trim(string(Bytes(s.utf8)[..<i]))
    }

    /// "Bia³a flaga": Polish letters shown with a Western table. No language puts a small raised figure inside a word.
    private static func isMisreadPolish(_ s: String) -> Bool {
        let u = Array(s.unicodeScalars)
        return u.indices.contains { i in i > 0 && [0xB3, 0xB9, 0xBF].contains(u[i].value) && (97...122).contains(u[i - 1].value) && i + 1 < u.count && (97...122).contains(u[i + 1].value) }
    }
    private static func fromCentral(_ s: String) -> String {
        // Windows-1250 where it differs from 1252 and a Polish, Czech, Slovak or Hungarian word needs it
        let map: [UInt32: Unicode.Scalar] = [0xB3: "ł", 0xA3: "Ł", 0xB9: "ą", 0xA5: "Ą", 0xBF: "ż", 0xAF: "Ż", 0x178: "ź", 0x8F: "Ź", 0xEA: "ę", 0xCA: "Ę", 0xE6: "ć", 0xC6: "Ć", 0xF1: "ń", 0xD1: "Ń", 0x153: "ś", 0x152: "Ś", 0xE8: "č", 0xF8: "ř", 0xEC: "ě"]
        var out = String.UnicodeScalarView()
        for c in s.unicodeScalars { out.append(map[c.value] ?? c) }
        return String(out)
    }
}
