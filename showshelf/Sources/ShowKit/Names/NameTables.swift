/// Names from a public list: MusicBrainz core data and Wikidata, both CC0 (scripts/names.py makes the tables). Thousands of bands, rooms, towns and songs, where the
/// hand-written `Gazetteer` has hundreds. Many are everyday words, so a hit is evidence beside other evidence, never proof, and a miss says nothing.
///
/// Bands, rooms and songs are kept as hashes: a name can be checked, not listed. The tables sit in the program's own constants and are read
/// where they lie, so they cost no time at the start and no memory until a page of them is touched.
enum NameTables {
    // MARK: Lookups
    // Never inlined: the web build would carry a copy of the table at every caller.

    struct Band { /// 0 to 3: how much of theirs is listed
        var fame: Int
        /// The name is also a word, a first name, a town or a room.
        var isPlain: Bool }

    /// `key` as `Gazetteer.bandKey` gives it.
    @inline(never) static func band(key: String) -> Band? {
        var out: Band?
        find(hash(key), bandRecords, bandIndex, width: 5) { r in out = Band(fame: Int(r[4] & 3), isPlain: r[4] & 4 != 0) }
        return out
    }

    struct Town: Equatable { var name: String, region: String?, country: String?; let id: Int
        /// 0 to 3: how much goes on there
        var size: Int }

    /// Every town of that name in any of its languages, the biggest first. `key` as `foldKey` gives it.
    static func towns(key: String) -> [Town] { townIDs(key: key).map(town) }
    @inline(never) static func townIDs(key: String) -> [Int] {
        var out: [Int] = []
        find(hash(key), townRecords, townIndex, width: 7) { r in out.append(number(r[4], r[5], r[6])) }
        return out
    }

    struct Room { /// The town, for `town(_:)`
        var town: Int
        /// The words mean something else too, or it is named by one everyday word.
        var isPlain: Bool
        /// Shows are known to have been played there.
        var hasShows: Bool }

    /// Every room of that name. `key` as `Gazetteer.venueKey` gives it.
    @inline(never) static func rooms(key: String) -> [Room] {
        var out: [Room] = []
        find(hash(key), roomRecords, roomIndex, width: 8) { r in out.append(Room(town: number(r[4], r[5], r[6]), isPlain: r[7] & 1 != 0, hasShows: r[7] & 2 != 0)) }
        return out
    }

    enum Title { case unknown, someones, theirs }

    /// Whether a song of that name is known, and as this band's. Both keys as `foldKey` and `Gazetteer.bandKey` give them.
    /// About one unknown title in a million is taken for a known one.
    @inline(never) static func title(key: String, band: String?) -> Title {
        if let band {
            var hit = false
            find(hash(key, seed: hash(band)), songRecords, songIndex, width: 4) { _ in hit = true }
            if hit { return .theirs }
        }
        var hit = false
        find(hash(key), titleRecords, titleIndex, width: 4) { _ in hit = true }
        return hit ? .someones : .unknown
    }

    @inline(never) static func town(_ id: Int) -> Town {
        townRows.withUTF8Buffer { rows in townOffsets.withUTF8Buffer { at in
            let i = id * 4
            guard i + 4 <= at.count else { return Town(name: "", region: nil, country: nil, id: id, size: 0) }
            let from = number(value(at[i]), value(at[i + 1]), value(at[i + 2])) * 64 + Int(value(at[i + 3]))
            var end = from
            while end < rows.count, rows[end] != 10 { end += 1 }
            // Two letters for the state and country, one for the size, then the name
            let land = lands[Int(value(rows[from])) * 64 + Int(value(rows[from + 1]))]
            return Town(name: String(decoding: rows[(from + 3)..<end], as: UTF8.self), region: land.region, country: land.country, id: id, size: Int(value(rows[from + 2])))
        } }
    }

    private static let lands: [(region: String?, country: String?)] = landRows.split(separator: "\n", omittingEmptySubsequences: false).map { l in
        let p = l.split(separator: "|", omittingEmptySubsequences: false).map(String.init), c = p.count > 1 ? p[1] : ""
        return (p[0].isEmpty ? nil : p[0], c.isEmpty ? nil : Gazetteer.country(c) ?? c)
    }

    // MARK: Reading

    /// FNV-1a with a last stir, so that the top bits are as good as the bottom ones. scripts/names.py does the same.
    static func hash(_ key: String, seed: UInt64 = 0xCBF2_9CE4_8422_2325) -> UInt64 {
        var h = seed
        for c in key.utf8 { h = (h ^ UInt64(c)) &* 0x100_0000_01B3 }
        h = (h ^ (h >> 33)) &* 0xFF51_AFD7_ED55_8CCD
        h = (h ^ (h >> 33)) &* 0xC4CE_B9FE_1A85_EC53
        return h ^ (h >> 33)
    }

    /// Six bits a letter, from "#" on, leaving out the backslash.
    private static func value(_ c: UInt8) -> UInt8 { c > 92 ? c &- 36 : c &- 35 }
    private static func number(_ a: UInt8, _ b: UInt8, _ c: UInt8) -> Int { Int(a) << 12 | Int(b) << 6 | Int(c) }

    /// The hash's top bits pick a shelf, the next 24 are written out at the front of each record on it.
    private static func find(_ h: UInt64, _ records: StaticString, _ index: StaticString, width: Int, _ hit: ([UInt8]) -> Void) {
        index.withUTF8Buffer { index in records.withUTF8Buffer { records in
            let shelves = index.count / 4 - 1
            guard shelves > 0 else { return }
            let bits = shelves.trailingZeroBitCount, s = Int(h >> UInt64(64 - bits)), mark = (h >> UInt64(40 - bits)) & 0xFF_FFFF
            func start(_ i: Int) -> Int { number(value(index[i * 4]), value(index[i * 4 + 1]), value(index[i * 4 + 2])) * 64 + Int(value(index[i * 4 + 3])) }
            var i = start(s) * width
            let end = start(s + 1) * width
            while i < end {
                if value(records[i + 3]) == UInt8(mark & 63), value(records[i]) == UInt8(mark >> 18), value(records[i + 1]) == UInt8((mark >> 12) & 63), value(records[i + 2]) == UInt8((mark >> 6) & 63) {
                    hit((i..<(i + width)).map { value(records[$0]) })
                }
                i += width
            }
        } }
    }
}

/// The same folding for scripts/names.py as for the reader.
package enum NameLookup {
    /// "pairs": what stands before the tab stays as it is.
    package static func key(_ s: String, _ kind: String) -> String {
        if kind == "pairs", let t = s.utf8.firstIndex(of: 9) { return String(s[...t]) + foldKey(String(s[s.index(after: t)...])) }
        return kind == "band" ? Gazetteer.bandKey(s) : kind == "room" ? Gazetteer.venueKey(s) : foldKey(s)
    }

    /// What the tables see in a line, for looking into a surprise
    package static func rooms(_ line: String) -> String {
        RoomFinder(towns: [], band: nil).hits(line).map { "\($0.room) | \($0.town.name), \($0.town.region ?? $0.town.country ?? "") | \($0.backing)\($0.isPlain ? ", everyday words" : "")\($0.hasShows ? ", shows" : "")" }.joined(separator: "\n")
    }
    package static func isKnown(band: String, listed: Bool) -> Bool { listed ? NameTables.band(key: Gazetteer.bandKey(band)) != nil : Gazetteer.band(band) != nil }
    /// With a town, by the tables, there ("" is any town); with nil, by the hand-written list.
    package static func isKnown(room: String, city: String?) -> Bool {
        guard let city else { return Gazetteer.isRoom(room) }
        let there = Set(NameTables.townIDs(key: foldKey(city)) + NameTables.townIDs(key: foldKey(Gazetteer.cityName(city))))
        return ([room] + splitOn(",", room)).contains { NameTables.rooms(key: Gazetteer.venueKey($0)).contains { city.isEmpty || there.contains($0.town) } }
    }
    package static func isKnown(song: String, band: String) -> Bool { NameTables.title(key: foldKey(song), band: Gazetteer.bandKey(band)) == .theirs }
}
