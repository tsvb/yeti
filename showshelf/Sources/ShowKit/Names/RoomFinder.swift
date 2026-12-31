/// Finds rooms the tables know in any words: "Hara Arena 84 dayton", "the house of blues cambridge MA june". What speaks for a room is its own town close by.
struct RoomFinder {
    /// How sure the words are of it: the room stands right beside its town, its town is named elsewhere, or no town is named and there is one such room.
    enum Backing: Int { case alone, elsewhere, beside }
    struct Hit { var room: String, town: NameTables.Town, townAsWritten: String?, backing: Backing, isPlain: Bool, hasShows: Bool, length: Int }

    private struct Token { var from: Int, to: Int, key: String }

    /// Towns that other parts of the show name, with their state or country when that was said.
    private var near: [NameTables.Town] = []
    private var nearIDs: Set<Int> = []
    /// Whole names that are somebody or somewhere, not a room
    private var taken: Set<String> = [], bandWords: Set<String> = []

    init(towns: [Place], band: String?) {
        for p in towns {
            guard let c = p.city else { continue }
            taken.insert(Gazetteer.venueKey(c))
            for t in Self.fitting(NameTables.towns(key: foldKey(c)) + (Gazetteer.cityName(c) == c ? [] : NameTables.towns(key: foldKey(Gazetteer.cityName(c)))), p.region, p.country) where nearIDs.insert(t.id).inserted { near.append(t) }
        }
        if let band { taken.insert(Gazetteer.venueKey(band)); bandWords = Set(words(band)) }
    }

    /// Those that lie where the page says. With nothing said, any of them.
    private static func fitting(_ t: [NameTables.Town], _ region: String?, _ country: String?) -> [NameTables.Town] {
        guard region != nil || country != nil else { return t }
        let r = region.flatMap(Gazetteer.region)?.code, c = country.flatMap(Gazetteer.country) ?? country
        return t.filter { t in
            if let r, let mine = t.region { return r == mine }
            guard let c, let mine = t.country else { return r == nil }
            return c == mine || c == "UK" && ["England", "Scotland", "Wales", "Northern Ireland"].contains(mine)
        }
    }

    /// Towns in a line, by where they stand
    private static func towns(_ b: Bytes, _ t: [Token]) -> [(from: Int, to: Int, towns: [NameTables.Town])] {
        var towns: [(from: Int, to: Int, towns: [NameTables.Town])] = [], i = 0
        while i < t.count {
            var found: (Int, [NameTables.Town])?
            for n in stride(from: min(4, t.count - i), through: 1, by: -1) {
                let k = t[i..<(i + n)].map(\.key).joined(separator: " ")
                guard k.utf8.count > 2 || Gazetteer.isShortCity(k) else { continue }
                var hit = NameTables.towns(key: k)
                // "Manhattan" is New York's, and Kansas has one too.
                if Gazetteer.isShortCity(k) || hit.isEmpty && Gazetteer.isCity(k) { hit += NameTables.towns(key: foldKey(Gazetteer.cityName(Gazetteer.cityAsShown(k)))) }
                // A state after it settles which: "Portland, ME"
                if i + n < t.count, let r = Gazetteer.region(t[i + n].key), t[i + n].key.utf8.count > 2 || Gazetteer.isRegionCode(string(b[t[i + n].from..<t[i + n].to])) {
                    let there = hit.filter { $0.region == r.code }; if !there.isEmpty { hit = there }
                }
                if !hit.isEmpty { found = (n, hit); break }
            }
            if let (n, hit) = found { towns.append((i, i + n, hit)) }
            i += 1
        }
        return towns
    }

    /// Towns the page names anywhere: only bigger ones, as small ones are often words. They count as named elsewhere.
    mutating func hear(_ line: String) {
        let b = Bytes(line.utf8.prefix(500)), t = Self.tokens(b)
        guard t.count < 90 else { return }
        for hit in Self.towns(b, t) { if let big = hit.towns.first, big.size > 1, nearIDs.insert(big.id).inserted { near.append(big) } }
    }

    func hits(_ line: String) -> [Hit] {
        let b = Bytes(line.utf8.prefix(500)), t = Self.tokens(b)
        guard !t.isEmpty, t.count < 90 else { return [] }
        let towns = Self.towns(b, t)
        var out: [(Int, Hit)] = [], i = 0
        while i < t.count {
            var step = 1
            // "the" may lead a name but is no part of its key.
            let skip = t[i].key == "the" ? 1 : 0
            var found: (Hit, Int)?
            for n in stride(from: min(7, t.count - i - skip), through: 1, by: -1) {
                let z = i + skip + n, k = Gazetteer.venueKey(t[(i + skip)..<z].map(\.key).joined(separator: " "))
                guard k.utf8.count > 2, !taken.contains(k) else { continue }
                let rooms = NameTables.rooms(key: k)
                guard !rooms.isEmpty else { continue }
                // "l'Oratoire Saint-Joseph": one word out of a longer name
                if n == 1 || rooms.allSatisfy(\.isPlain), i > 0, t[i].from - t[i - 1].to == 1, [32, 45].contains(b[t[i].from - 1]), b[t[i - 1].from..<t[i - 1].to].contains(where: \.isUpper), b[..<(t[i].from)].contains(where: \.isLower), !["the", "at", "live"].contains(t[i - 1].key), !bandWords.contains(t[i - 1].key),
                   DateScanner.monthNumber(t[i - 1].key) == nil, !towns.contains(where: { $0.to == i }) { continue }
                let shown = string(b[t[i].from..<t[z - 1].to])
                var best: Hit?
                func offer(_ r: NameTables.Room, _ town: NameTables.Town, _ written: String?, _ how: Backing) {
                    if best.map({ how.rawValue > $0.backing.rawValue || how == $0.backing && r.hasShows && !$0.hasShows }) ?? true {
                        best = Hit(room: shown, town: town, townAsWritten: written, backing: how, isPlain: r.isPlain, hasShows: r.hasShows, length: n)
                    }
                }
                // "Louisville Palace"
                for w in towns where w.from >= i && w.to <= z && w.to - w.from < z - i - skip { for r in rooms { if let town = w.towns.first(where: { $0.id == r.town }) { offer(r, town, string(b[t[w.from].from..<t[w.to - 1].to]), .beside) } } }
                for w in towns where w.to <= i || w.from >= z {
                    let gap = w.from >= z ? w.from - z : i - w.to
                    for r in rooms { if let town = w.towns.first(where: { $0.id == r.town }) { offer(r, town, string(b[t[w.from].from..<t[w.to - 1].to]), gap < 2 ? .beside : .elsewhere) } }
                }
                for r in rooms where nearIDs.contains(r.town) { offer(r, near.first { $0.id == r.town }!, nil, .elsewhere) }
                // Rooms in a district are listed for the city too, so two towns may still be one room.
                if best == nil, rooms.count == 1 || rooms.count == 2 && rooms[0].isPlain == rooms[1].isPlain && Self.oneCountry(rooms) { offer(rooms[0], NameTables.town(rooms[0].town), nil, .alone) }
                // The longest name, unless a shorter one has more behind it; "Egyptian Theatre", not "Egyptian Theatre Park City", when both are listed.
                guard let h = best else { continue }
                if let f = found?.0, !(h.backing.rawValue > f.backing.rawValue || h.backing == f.backing && h.town == f.town && f.length - h.length == words(h.town.name).count && foldKey(f.room).hasSuffix(" " + foldKey(h.town.name))) { continue }
                found = (h, skip + n)
            }
            if let (h, n) = found { out.append((i, h)); step = n }
            i += step
        }
        return out.map(\.1)
    }

    private static func oneCountry(_ r: [NameTables.Room]) -> Bool { let a = NameTables.town(r[0].town), b = NameTables.town(r[1].town); return a.country == b.country && a.region == b.region }

    private static func tokens(_ b: Bytes) -> [Token] {
        var out: [Token] = [], i = 0
        while i < b.count {
            if b[i] == 38 { out.append(Token(from: i, to: i + 1, key: "and")); i += 1; continue }
            guard b[i].isWord else { i += 1; continue }
            var j = i + 1
            while j < b.count, b[j].isWord || b[j] == 39 && j + 1 < b.count && b[j + 1].isLetter || b[j] == 0x60 { j += 1 }
            let k = foldKey(string(b[i..<j]))
            // Fancy quotes and dashes inside a run of bytes above ASCII come apart in the key.
            if !k.isEmpty { out.append(Token(from: i, to: j, key: k)) }
            i = j
        }
        return out
    }
}
