/// Where a collector puts the band: "date - BAND - room" in every folder of a shelf, line 1 of every page, the artist tag.
/// Two other shows whose band is certain in the same place prove the place, and with it a name nobody has heard of.
struct Slots {
    struct Entry {
        var folder: String, page: [String], artist: String?, band: String?
        /// The name stands on its own feet: it is known, or two kinds of source agree on it.
        var isCertain: Bool
    }

    /// For each entry, whether the places its band stands in are proved by others.
    static func proved(_ all: [Entry]) -> [Bool] {
        let places = all.map(places)
        var certain: [String: Int] = [:]
        for (e, p) in zip(all, places) where e.isCertain { for k in p { certain[k, default: 0] += 1 } }
        return zip(all, places).map { e, p in p.contains { certain[$0, default: 0] - (e.isCertain ? 1 : 0) >= 2 } }
    }

    private static func places(_ e: Entry) -> Set<String> {
        guard let b = e.band.map(foldKey), !b.isEmpty else { return [] }
        let c = splitPath(e.folder), top = c.dropLast().first ?? ""
        var out: Set<String> = []
        for depth in 0..<min(3, c.count) {
            let i = c.count - 1 - depth
            if let shape = shape(c[i], around: b) { out.insert("\(c[..<i].joined(separator: "/"))|\(depth)|\(shape)") }
        }
        if let n = e.page.prefix(12).firstIndex(where: { foldKey($0) == b }) { out.insert("\(top)|page|\(n)") }
        if let a = e.artist, foldKey(a) == b { out.insert("\(top)|artist") }
        return out
    }

    /// "2009-07-08 - Marlow Pines - The Earl" → "9-9-9 - @ -": numbers as 9, words before the name as a.
    private static func shape(_ s: String, around band: String) -> String? {
        let b = Bytes(s.utf8), want = band.split(separator: " ").map(String.init)
        var words: [(word: String, range: Range<Int>)] = [], i = 0
        while i < b.count {
            let from = i
            while i < b.count, b[i].isWord || b[i] >= 0x80 || b[i] == 39 { i += 1 }
            if i > from { for w in foldKey(string(b[from..<i])).split(separator: " ") { words.append((String(w), from..<i)) } } else { i += 1 }
        }
        guard words.count >= want.count, let at = (0...(words.count - want.count)).first(where: { k in (0..<want.count).allSatisfy { words[k + $0].word == want[$0] } }) else { return nil }
        var out = Bytes()
        func put(_ c: UInt8) { if out.last != c || !(c == 57 || c == 97) { out.append(c) } }
        for c in b[..<words[at].range.lowerBound] { put(c.isDigit ? 57 : c.isLetter || c >= 0x80 ? 97 : c) }
        out.append(64)
        let end = words[at + want.count - 1].range.upperBound
        out += b[end...].prefix { !$0.isWord && $0 < 0x80 }
        if end < b.count, let n = b[end...].first(where: { $0.isWord || $0 >= 0x80 }) { out.append(n.isDigit ? 57 : 97) }
        return string(out)
    }
}
