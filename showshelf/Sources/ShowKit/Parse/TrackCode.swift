/// The position written at the front of a file name or a set-list line: "d1t03", "1-03", "03.", "Track 3", "s2t04".
struct TrackCode: Hashable, Sendable {
    var disc: Int?
    var set: SetName?
    var track: Int
    /// "03a" / "03b"
    var sub = 0
    /// Bytes used, separators included.
    var end = 0
    /// Spelled out as a position ("d1t03", "track 3"), not just a number in front.
    var explicit = false
    /// Number followed by punctuation ("3." or "3)") rather than only a space.
    var firm = false

    static func parse(_ b: ArraySlice<UInt8>) -> TrackCode? {
        var i = b.startIndex
        let e = b.endIndex
        func skipSeps(_ from: Int, _ limit: Int = 4) -> Int {
            var j = from
            while j < e, j - from < limit, b[j] == 32 || b[j] == 45 || b[j] == 95 || b[j] == 46 || b[j] == 44 || b[j] == 58 || b[j] == 41 || b[j] == 93 || b[j] == 9 { j += 1 }
            return j
        }
        func number(_ from: Int) -> (Int, Int)? {
            var j = from, v = 0
            while j < e, b[j].isDigit, j - from < 4 { v = v * 10 + Int(b[j] - 48); j += 1 }
            return j > from && (j >= e || !b[j].isDigit) ? (v, j) : nil
        }
        func word(_ from: Int) -> (String, Int) {
            var j = from
            while j < e, b[j].isLetter, j - from < 8 { j += 1 }
            return (string(b[from..<j].map(\.lower)), j)
        }
        func subLetter(_ at: Int) -> (Int, Int) {
            guard at < e, b[at].lower >= 97, b[at].lower <= 101, at + 1 >= e || !b[at + 1].isWord else { return (0, at) }
            // "4 a" is a title; "4a" is half a track.
            return (Int(b[at].lower - 96), at + 1)
        }
        while i < e, b[i] == 32 || b[i] == 40 || b[i] == 91 || b[i] == 35 || b[i] == 9 { i += 1 }
        guard i < e else { return nil }

        if b[i].isLetter {
            let (w, j0) = word(i)
            let isTrackWord = w == "t" || w == "tr" || w == "trk" || w == "track" || w == "tk" || ["pista", "piste", "spur", "titel", "traccia", "faixa", "nummer", "numero", "stück"].contains(w)
            if isTrackWord {
                let j = w.utf8.count == 1 ? j0 : skipSeps(j0)
                guard let (n, k) = number(j), n < 400 else { return nil }
                let (s, m) = subLetter(k)
                guard m >= e || !b[m].isLetter else { return nil }
                return TrackCode(track: n, sub: s, end: skipSeps(m, 6), explicit: true, firm: true)
            }
            let isDisc = w == "d" || w == "cd" || w == "disc" || w == "disk" || w == "side" || w == "tape", isSet = w == "s" || w == "set"
            // "sc-1", "enc 2"
            if w == "sc" || w == "soundcheck" || w == "enc", let (n, k) = number(skipSeps(j0)), k >= e || !b[k].isWord {
                return TrackCode(set: w == "enc" ? .encore(1) : .soundcheck, track: n, end: skipSeps(k, 6), explicit: true, firm: true)
            }
            if w == "enc" || w == "encore", j0 >= e { return TrackCode(set: .encore(1), track: 1, end: e, explicit: true, firm: true) }
            // "E-01 Copper Kettle" beside "1-01" and "2-01"
            if w == "e", j0 + 3 < e, b[j0] == 45, b[j0 + 1].isDigit, b[j0 + 2].isDigit, !b[j0 + 3].isWord, let (n, k) = number(j0 + 1) { return TrackCode(set: .encore(1), track: n, end: skipSeps(k, 6), explicit: true, firm: true) }
            if w == "e" || w == "encore" {
                guard w == "encore" || (j0 < e && (b[j0].isDigit)) else { return nil }
                if let (n, k) = number(w == "e" ? j0 : skipSeps(j0)) {
                    let t = skipSeps(k)
                    let (tw, tj) = t < e && b[t].isLetter ? word(t) : ("", t)
                    if tw == "t" || tw == "track", let (m, q) = number(tj) { return TrackCode(set: .encore(max(n, 1)), track: m, end: skipSeps(q, 6), explicit: true, firm: true) }
                }
                return nil
            }
            // "n1t1": the first night's first song
            let isNight = w == "n" || w == "night"
            guard isDisc || isSet || isNight, let (d, k) = number(w.utf8.count == 1 ? j0 : skipSeps(j0)), d < 60 else { return nil }
            var t = skipSeps(k)
            if t < e, b[t].isLetter {
                let (tw, tj) = word(t)
                guard ["t", "tr", "trk", "track"].contains(tw) else { return nil }
                t = tw.utf8.count == 1 ? tj : skipSeps(tj)
            } else if t == k || isNight { return nil }
            guard let (n, q) = number(t), n < 400 else { return nil }
            // "Set 2: 46 Miles, Copper Lantern" is a set that starts with a number in a title.
            if b[k] == 58, t > k + 1, b[t] != 48, q < e, b[q] == 32 { return nil }
            let (s, m) = subLetter(q)
            guard m >= e || !b[m].isLetter else { return nil }
            var c = TrackCode(track: n, sub: s, end: skipSeps(m, 6), explicit: true, firm: true)
            if isDisc || isNight { c.disc = d } else { c.set = .set(max(d, 1)) }
            return c
        }

        guard b[i].isDigit, let (n, k) = number(i), k - i <= 3 else { return nil }
        // "1-03 Title", "1.03", "1x03"
        if k + 2 < e, n >= 1, n <= 40, b[k] == 45 || b[k] == 46 || b[k] == 120 || b[k] == 95, let (t, q) = number(k + 1), q - k == 3, t >= 1,
           q >= e || !(b[q].isLetter || b[q] == 58), k - i == 1 || b[k] != 95 {
            // "01-02-2003" and "12.31.95" are dates, not positions.
            if !(q + 1 < e && (b[q] == b[k]) && b[q + 1].isDigit) {
                return TrackCode(disc: n, track: t, end: skipSeps(q, 6), explicit: true, firm: true)
            }
            return nil
        }
        let (s, m) = subLetter(k)
        if m < e {
            if b[m] == 39 || b[m] == 58 && m + 1 < e && b[m + 1].isDigit { return nil } // 5:32, 5'32
            if b[m].isLetter {
                // "01Bertha" but not "3rd Stone" or "2nd"
                guard k - i == 2, b[m].isUpper else { return nil }
                return TrackCode(track: n, end: m)
            }
            if (b[m] == 47 || b[m] == 45 || b[m] == 46), m + 1 < e, b[m + 1].isDigit, b[m] == 47 || DateScanner.scan(Bytes(b[i...])).first?.range.lowerBound == 0 { return nil }
        }
        var c = TrackCode(track: n, sub: s, end: skipSeps(m, 6))
        c.firm = m < e && b[m] != 32
        return c
    }
}

struct ParsedFileName: Sendable {
    var code: TrackCode?
    var title: CleanTitle?
    var date: DateHit?
    var initials: String?
    var showOfDay: String?
    /// "… (1).flac", "… copy.flac"
    var isCopyName = false
    /// Words every name starts with, as written: often the band and the room.
    var lead = ""
    /// "e1", "f02": the short label in front, for text files that list songs by it.
    var label = ""
    /// The name with its position and title gone; files of one show share it.
    var family = ""
}

/// Reads all the names in one folder together: what they share is not a title.
enum FileNames {
    /// "20190614 211512": a phone names a recording after the moment it began, so the clock gives the order, and a night runs past midnight.
    private static func stamped(_ names: [String], withWords: Bool = false) -> [ParsedFileName]? {
        guard names.count > 1 else { return nil }
        var at: [(day: Int, clock: Int, date: DateHit)] = []
        for n in names {
            var b = Bytes(n.utf8)
            // "20190316_212018 avant gardener"
            if withWords { let k = b.prefix(16).prefix { !$0.isLetter && $0 != 32 }; b = Bytes(k) }
            let d = b.filter(\.isDigit)
            guard withWords ? d.count == 14 : d.count >= 14, b.count <= 26, b.count(where: \.isLetter) < 5, let date = DateScanner.scan(d[..<8].map { $0 }).first(where: { $0.readings.first?.style == .iso })?.dates.first, let y = date.month, let k = date.day,
                  case let v = d[8..<14].reduce(0, { $0 * 10 + Int($1 - 48) }), v < 240_000, v / 100 % 100 < 60 else { return nil }
            let days = date.year * 372 + y * 31 + k
            at.append((days, v / 10000 * 60 + v / 100 % 100, DateHit(range: 0..<8, readings: [.init(date: date, style: .iso)])))
        }
        let order = names.indices.sorted { (at[$0].day, at[$0].clock, names[$0]) < (at[$1].day, at[$1].clock, names[$1]) }
        var out = names.map { _ in ParsedFileName() }, track = 0, night = at[order[0]].date, last = at[order[0]]
        for i in order {
            // Past midnight and still the same evening
            if at[i].day != last.day, !(at[i].clock < 360 && last.clock > 1080 && at[i].day - last.day <= 344) { night = at[i].date; track = 0 }
            track += 1; last = at[i]
            out[i].code = TrackCode(track: track, explicit: true, firm: true); out[i].date = night
        }
        return out
    }

    static func isStamped(_ name: String) -> Bool { stamped([name, name], withWords: true) != nil }

    static func parse(_ names: [String], bandKeys: Set<String> = []) -> [ParsedFileName] {
        if let r = stamped(names) { return r }
        var out = parted(names, bandKeys: bandKeys)
        if let r = stamped(names, withWords: true) { for i in out.indices { out[i].code = r[i].code; out[i].date = r[i].date } }
        return out
    }

    /// "NYE 01" … "NYE 09": nine songs of one night, not one song each from nine New Year's Eves. nil: the dates are dates.
    /// So it is whenever files as short as a song would each be alone on their night and the nights just count up.
    static func withoutCounters(_ names: [String], _ read: [ParsedFileName], seconds: [Double?]) -> [ParsedFileName]? {
        guard names.count > 2, case let dates = read.compactMap({ $0.date?.dates.first }), dates.count == names.count, dates.allSatisfy(\.isComplete), Set(dates).count == names.count else { return nil }
        let known = seconds.compactMap { $0 }.sorted(), isShort = known.isEmpty ? nil : known[known.count / 2] < 1200
        func run(_ v: [Int]) -> Bool { Set(v).count == v.count && v.max()! - v.min()! < v.count + 2 }
        var count: [Int]
        if run(dates.map(\.year)), Set(dates.map(\.month)).count == 1, isShort != false { count = dates.map { $0.year % 100 } }
        else if Set(dates.map { $0.year * 12 + $0.month! }).count == 1, case let days = dates.map({ $0.day! }), run(days), days.min() == 1, isShort == true { count = days }
        else { return nil }
        // The number itself: the last one in the name that gives the count on every file. "1999" in full is a year.
        let runs = names.map { n -> [Range<Int>] in
            let b = Bytes(n.utf8); var out: [Range<Int>] = [], i = 0
            while i < b.count { if b[i].isDigit { let s = i; while i < b.count, b[i].isDigit { i += 1 }; out.append(s..<i) } else { i += 1 } }
            return out
        }
        func value(_ n: Int, _ r: Range<Int>) -> Int? { r.count > 2 ? nil : Int(string(Bytes(Bytes(names[n].utf8)[r]))) }
        guard let k = (0..<(runs.map(\.count).min() ?? 0)).last(where: { k in names.indices.allSatisfy { value($0, runs[$0][k]) == count[$0] } }) else { return nil }
        if count.min() == 0 { count = count.map { $0 + 1 } }
        return parted(names.indices.map { n in
            let b = Bytes(names[n].utf8), r = runs[n][k]
            return "\(count[n] < 10 ? "0" : "")\(count[n]) " + trim(string(Bytes(b[..<r.lowerBound])), " _-.#(") + " " + trim(string(Bytes(b[r.upperBound...])), " _-.)")
        }, bandKeys: [])
    }

    /// "A000 Long Road", "A126 Weather", "B000 Tin Roof": the side of a cassette, and where the deck's counter stood. And "트랙1", "дорожка 2": the word for a track in other scripts.
    private static func withoutCounts(_ names: [String]) -> [String]? {
        func numbered(_ n: Int, _ rest: String) -> String { (n < 10 ? "0" : "") + "\(n)" + (rest.isEmpty ? "" : " " + rest) }
        if names.count > 2, case let read = names.compactMap({ n -> (side: UInt8, count: Int, rest: String)? in
            let b = Bytes(n.utf8)
            guard b.count > 5, (65...72).contains(b[0]), b[1...3].allSatisfy(\.isDigit), [32, 95, 45, 46].contains(b[4]), b[5...].contains(where: { $0.isLetter || $0 >= 0x80 }) else { return nil }
            return (b[0], Int(string(Bytes(b[1...3])))!, trim(string(Bytes(b[4...])), " _-."))
        }), read.count == names.count {
            var sides: [UInt8: [Int]] = [:]
            for r in read { sides[r.side, default: []].append(r.count) }
            if sides[65] != nil, sides.values.allSatisfy({ Set($0).count == $0.count && $0.min()! < 10 }), sides.values.contains(where: { $0.max()! > $0.count + 9 }) {
                let order = read.indices.sorted { (read[$0].side, read[$0].count) < (read[$1].side, read[$1].count) }
                var out = names
                for (k, i) in order.enumerated() { out[i] = numbered(k + 1, read[i].rest) }
                return out
            }
        }
        // "lato A - 1", "Side B - 03 Weather": the side is no name of its own.
        if names.count > 2, case let sides = names.compactMap({ n -> String? in
            let p = n.split(separator: " ", maxSplits: 2).map(String.init)
            guard p.count == 3, ["side", "seite", "lato", "lado", "face", "cara", "kant", "sida", "strona", "strana", "oldal", "puoli"].contains(foldKey(p[0])), p[1].utf8.count == 1, let c = p[1].utf8.first?.lower, (97...104).contains(c) else { return nil }
            let b = Bytes(trim(p[2], " -_.").utf8), d = b.prefix { $0.isDigit }
            guard !d.isEmpty, d.count < 3, d.count == b.count || !b[d.count].isWord, let v = Int(string(Bytes(d))) else { return nil }
            return "d\(c - 96)t" + numbered(v, trim(string(Bytes(b[d.count...])), " _-."))
        }), sides.count == names.count, Set(sides).count == sides.count { return sides }
        var out: [String] = []
        for n in names {
            guard let w = ["트랙", "トラック", "трек", "дорожка", "κομμάτι", "曲目", "音轨", "音軌"].first(where: { n.lowercased().hasPrefix($0) }) else { return nil }
            let b = Bytes(trim(String(n.dropFirst(w.count)), " _-.").utf8), d = b.prefix { $0.isDigit }
            guard !d.isEmpty, d.count < 4, d.count == b.count || !b[d.count].isWord, let v = Int(string(Bytes(d))) else { return nil }
            out.append(numbered(v, trim(string(Bytes(b[d.count...])), " _-.")))
        }
        return names.isEmpty ? nil : out
    }

    private static func parted(_ names: [String], bandKeys: Set<String>) -> [ParsedFileName] {
        var names = withoutCounts(names) ?? names
        // "Fleetwood", "Fleetwood 2" … "Fleetwood 6": the first has no number.
        if names.count > 2, let one = names.min(by: { $0.utf8.count < $1.utf8.count }), one.utf8.last?.isDigit == false, let at = names.firstIndex(of: one),
           case let rest = names.compactMap({ n -> Int? in n.hasPrefix(one) && n != one ? Int(trim(String(n.dropFirst(one.count)), " _-()")) : nil }), rest.count == names.count - 1, Set(rest) == Set(2...names.count) || Set(rest) == Set(1..<names.count) {
            names[at] = one + (rest.contains(1) ? " 0" : " 1")
        }
        // "0201 Windshield", "0202 Burn Them": folder two of a stick, songs one and two; two different fronts are discs.
        if names.count > 1, case let four = names.map({ n -> (Int, Int, String)? in
            let b = Bytes(n.utf8), d = b.prefix { $0.isDigit }
            guard d.count == 4, b.count > 5, !b[4].isWord || b[4] == 95, let v = Int(string(Bytes(d))) else { return nil }
            return (v / 100, v % 100, string(Bytes(b[4...])))
        }), !four.contains(where: { $0 == nil }) {
            let f = four.map { $0! }, fronts = Set(f.map(\.0))
            if Set(f.map { "\($0.0).\($0.1)" }).count == f.count, fronts.max()! < 40, fronts.min()! > 0, fronts.allSatisfy({ d in let t = f.filter { $0.0 == d }.map(\.1); return t.min()! == 1 && t.max()! <= t.count + 2 }) {
                names = f.map { (d, t, rest) in (fronts.count > 1 ? "d\(d)t" : "") + (t < 10 ? "0\(t)" : "\(t)") + rest }
            }
        }
        var out = names.map { _ in ParsedFileName() }
        var body: [String] = [], heads = [String](repeating: "", count: names.count)
        // "03 December 1963" among "02 Blue Dog" and "04 Kite" is song three, not a day.
        let fronts = names.map { TrackCode.parse(Bytes(tidy($0).utf8)[...]).map { $0.explicit ? nil : $0.track } ?? nil }
        let counts = names.count >= 3 && Set(fronts.compactMap { $0 }).count == names.count && fronts.compactMap { $0 }.max()! <= names.count + 2
        // "vdgg-01-Lemmings" beside "vdgg-02-Still_Life": hyphens part the cells on every name or on none.
        let cells = names.map { $0.split(separator: "-", omittingEmptySubsequences: false) }
        let hyphenated = names.count >= 2 && !names.contains { $0.utf8.contains(32) } && cells.allSatisfy { $0.count >= 3 } && (0...1).contains { k in cells.allSatisfy { (1...3).contains($0[k].utf8.count) && $0[k].utf8.allSatisfy(\.isDigit) } && (k == 1 || Set(cells.map { $0[1].lowercased() }).count == 1) && cells.allSatisfy { $0[2].utf8.contains(where: \.isLetter) } }
        for (n, raw) in names.enumerated() {
            // "03%20Blue%20Dog", "03+Blue+Dog"
            let name = raw.utf8.contains(32) ? raw : unescaped(raw)
            var s = tidy(name)
            // "Harbor.Lights.Copper.Kettle.03"
            if !s.utf8.contains(32), !s.utf8.contains(95), s.utf8.filter({ $0 == 46 }).count >= 4 {
                let b = Bytes(s.utf8); var t = Bytes()
                for (i, c) in b.enumerated() { t.append(c == 46 && i > 0 && i + 1 < b.count && !(b[i - 1].isDigit && b[i + 1].isDigit) ? 32 : c) }
                s = string(t)
            }
            // "01-some_band-some_song-group"
            // "[A] 1. Copper Kettle"
            if s.utf8.count > 6, s.utf8.first == 91, case let b = Bytes(s.utf8), b[1].lower >= 97, b[1].lower <= 104, b[2] == 93, let d = b.dropFirst(3).first(where: { $0 != 32 }), d.isDigit { s = string([b[1]]) + string(Bytes(b[3...].drop { $0 == 32 })) }
            if hyphenated || !s.utf8.contains(32) && s.utf8.contains(95) && s.utf8.filter({ $0 == 45 }).count >= 2 { s = NameParser.partHyphens(s) }
            if !s.utf8.contains(32) || s.utf8.contains(95) { s = tidy(splitOn("_", s).joined(separator: " ")) }
            // "ANYDAY~1"
            if let t = s.utf8.lastIndex(of: 126), s.utf8.distance(from: t, to: s.utf8.endIndex) == 2, s.utf8.last!.isDigit { s = String(s[..<t]) }
            if s.hasSuffix(")(1)") || s.hasSuffix(")(2)") { s = String(s.dropLast(3)); out[n].isCopyName = true }
            for tail in [" copy", " - Copy", " (1)", " (2)"] where s.hasSuffix(tail) && s.utf8.count > tail.utf8.count + 2 { s = String(s.dropLast(tail.count)); out[n].isCopyName = true }
            if let d = NameParser.showOfDay(foldKey(s)), names.count > 1 || true { out[n].showOfDay = d }
            let b = Bytes(s.utf8)
            let hit = DateScanner.scan(b, ranges: false).first { $0.isComplete && !(counts && $0.range.lowerBound == 0 && b[$0.range].contains(where: \.isLetter)) }
            guard var hit else { body.append(s); continue }
            // "Band - Song (live 2001-02-03)": the brackets go with the date.
            if let o = b[..<hit.range.lowerBound].lastIndex(of: 40), !b[o..<hit.range.lowerBound].contains(41), o > 0, let c = b[hit.range.upperBound...].firstIndex(of: 41) { hit.range = o..<(c + 1) }
            out[n].date = hit
            var h = hit.range.lowerBound
            while h > 0, b[h - 1] == 45 || b[h - 1] == 46 || b[h - 1] == 32 { h -= 1 }
            var j = h
            while j > 0, b[j - 1].isLetter || b[j - 1] == 38 { j -= 1 }
            if j < h, j == 0 {
                out[n].initials = string(b[j..<h])
            } else { j = hit.range.lowerBound }
            out[n].lead = string(b[..<h])
            let head = trimmed(b[..<j], "-._([,"), tail = trimmed(b[hit.range.upperBound...], "-._)],")
            // "gd77-05-08 early d1t03", "gd77-05-08.sbd.d1t03"
            if let c = TrackCode.parse(head), !tail.isEmpty, TrackCode.parse(tail) == nil {
                out[n].code = c; body.append(string(tail))
            } else if tail.isEmpty { body.append(string(head)) }
            else if head.isEmpty { body.append(string(tail)) }
            else { body.append(string(tail)); out[n].family = foldKey(string(head)); if tail.allSatisfy(\.isDigit), tail.count < 4 { heads[n] = string(head) } }
            // "Copper Kettle (Harbor Lights live 2014-02-05) 01"
            if !heads[n].isEmpty, b[hit.range.lowerBound] == 40 { let i = NameParser.parse(string(trimmed(b[hit.range], "()"))); if let w = i.bands.first ?? i.bandGuess { out[n].lead = w } }
        }
        // "Band-Title-Place-2009-01-08-03": what changes from file to file in front of the date is the title.
        if names.count >= 3, !heads.contains(""), Set(heads).count * 10 >= names.count * 8, Set(body).count == names.count {
            var cells = heads.map { splitOn(" - ", $0).map { trim($0) }.filter { !$0.isEmpty } }, front: [String] = []
            if cells.allSatisfy({ $0.count == cells[0].count }), cells[0].count > 1 {
                let fixed = cells[0].indices.filter { k in Set(cells.map { $0[k] }).count == 1 }
                front = fixed.map { cells[0][$0] }
                cells = cells.map { c in c.indices.filter { !fixed.contains($0) }.map { c[$0] } }
            } else {
                let k = sharedPrefix(heads); front = [trim(string(Bytes(heads[0].utf8)[..<k]), "- ")]
                cells = heads.map { [string(Bytes($0.utf8)[k...])] }
            }
            let lead = front.filter { !$0.isEmpty }.joined(separator: " - ")
            for n in out.indices {
                out[n].code = TrackCode(track: Int(body[n])!, explicit: true, firm: true); out[n].family = foldKey(lead)
                if !lead.isEmpty { out[n].lead = lead }
                body[n] = cells[n].joined(separator: " - ")
            }
        }
        clocked(&out, &body)
        // "T01C01", "T02C03": a DVD's titles and chapters
        if names.count >= 2 {
            let p = body.map { s -> (Int, Int)? in
                let b = Bytes(s.utf8).map(\.lower)
                guard b.count == 6, b[0] == 116, b[3] == 99, let d = Int(string(b[1...2])), let t = Int(string(b[4...5])), d > 0, t > 0 else { return nil }
                return (d, t)
            }
            if !p.contains(where: { $0 == nil }) { for n in out.indices { out[n].code = TrackCode(disc: p[n]!.0, track: p[n]!.1, explicit: true, firm: true); out[n].label = foldKey(body[n]); body[n] = "" } }
        }
        // "g1_1" … "g1_4", "g2_1", "g2_2": disc and track behind the band's letter
        if names.count >= 4 {
            let p = body.map { s -> (Int, Int, String)? in
                let b = Bytes(s.utf8), a = b.prefix { $0.isLetter }, d = b.dropFirst(a.count).prefix { $0.isDigit }, j = a.count + d.count
                guard (1...4).contains(a.count), d.count == 1, j + 1 < b.count, b[j] == 95 || b[j] == 45 || b[j] == 32, b.count - j < 4, let v = Int(string(d)), let t = Int(string(b[(j + 1)...])) else { return nil }
                return (v, t, string(a.map(\.lower)))
            }.compactMap { $0 }
            let discs = Set(p.map(\.0))
            if p.count == names.count, Set(p.map(\.2)).count == 1, discs.count > 1, discs == Set(1...discs.count), discs.allSatisfy({ d in let t = p.filter { $0.0 == d }.map(\.1).sorted(); return t == Array(1...t.count) }) {
                for n in out.indices { out[n].code = TrackCode(disc: p[n].0, track: p[n].1, explicit: true, firm: true); out[n].label = foldKey(body[n]); body[n] = "" }
            }
        }
        // "Temperance Reel in G (tk6)"
        if names.count >= 3 {
            let p = body.map { s -> (Int, Int)? in
                let b = Bytes(s.utf8)
                guard b.last == 41, let o = b.lastIndex(of: 40), o > 2, case let w = words(string(b[(o + 1)...])), let l = w.last, let v = Int(string(l.utf8.reversed().prefix { $0.isDigit }.reversed())), ["tk", "take", "trk", "track", "no"].contains(w.joined().filter { !$0.isNumber }) else { return nil }
                return (v, o)
            }
            if !p.contains(where: { $0 == nil }), Set(p.map { $0!.0 }) == Set(1...names.count) { for n in out.indices { out[n].code = TrackCode(track: p[n]!.0, explicit: true, firm: true); body[n] = trim(string(Bytes(body[n].utf8)[..<p[n]!.1])) } }
        }
        // "hl_1" … "hl_9", "hl_e1", "hl_e2"
        if names.count >= 3, let run = encored(body) { for n in out.indices { out[n].code = TrackCode(set: run[n].1 ? .encore(1) : nil, track: run[n].0, explicit: true, firm: true); out[n].label = foldKey(body[n]); body[n] = "" } }
        // "pf_1_08", "pf_e_09": the set between the band's letters and a number that runs through
        if let run = setLettered(body) { for n in out.indices { out[n].code = TrackCode(set: run[n].0, track: run[n].1, explicit: true, firm: true); out[n].label = foldKey(body[n]); body[n] = "" } }
        // "1ROCKSTE", "2THINK": a counted name cut to eight letters tells the order and no title.
        if names.count >= 3, case let g = body.map({ s -> Int? in let b = Bytes(s.utf8), d = b.prefix(while: \.isDigit); return (1...2).contains(d.count) && b.count > d.count && b.count < 9 && b[d.count...].allSatisfy({ $0.isUpper }) ? Int(string(d)) : nil }), Set(g.compactMap { $0 }) == Set(1...names.count) {
            for n in out.indices { out[n].code = TrackCode(track: g[n]!, explicit: true, firm: true); body[n] = "" }
        }
        // "01dontlookdown", "02harvestsong"
        if names.count >= 3 {
            let g = body.map { s -> Int? in let b = Bytes(s.utf8); return b.count > 4 && b[0].isDigit && b[1].isDigit && b[2].isLower ? Int(string(b[..<2])) : nil }
            if Set(g.compactMap { $0 }) == Set(1...names.count) { for n in body.indices { let b = Bytes(body[n].utf8); body[n] = string(b[..<2]) + " " + string(b[2...]) } }
            // "1ROCKSTE", "2THINK", "04CHAINO"
            let caps = body.map { s -> Int? in let b = Bytes(s.utf8), d = b.prefix { $0.isDigit }.count; return (1...2).contains(d) && b.count > d + 2 && b.count <= 8 && !b.contains(where: \.isLower) && b[d].isLetter && b[d + 1].isLetter ? Int(string(b[..<d])) : nil }
            if !caps.contains(nil), Set(caps.compactMap { $0 }) == Set(1...names.count) { for n in body.indices { let b = Bytes(body[n].utf8), d = b.prefix { $0.isDigit }.count; body[n] = string(b[..<d]) + " " + string(b[d...]) } }
        }
        // "010707t01 cole's law", "marlowpines 02 Slow Boat": the same letters or figures, the count, then the title
        if names.count >= 3, case let k = body.dropFirst().reduce(Bytes(body[0].utf8)[...], { a, s in a.prefix(zip(a, s.utf8).prefix { $0 == $1 }.count) }).count, k >= 2 {
            let cut = body.map { s -> (Int, Int)? in
                let b = Bytes(s.utf8); var i = min(k, b.count)
                while i > 0, b[i - 1].isDigit { i -= 1 }
                guard i >= 2 else { return nil }
                let d = b[i...].prefix { $0.isDigit }.count
                guard (1...2).contains(d), i + d + 2 < b.count, !b[i + d].isWord, b[(i + d)...].contains(where: \.isLetter) else { return nil }
                return (Int(string(b[i..<(i + d)]))!, i + d)
            }
            let lead = trimmed(Bytes(body[0].utf8.prefix(k))[...]).split(separator: 32).last.map { string($0.prefix { $0.isLetter }.map(\.lower)) } ?? ""
            // Whole words in front may name the band or the room; "t" and "010707t" don't.
            let words = Bytes(body[0].utf8.prefix(k)).reversed().drop { $0.isDigit }.reversed() as Bytes
            let front = trim(string(words.reversed().prefix { $0.isLetter }.count > 3 ? words : Bytes(words[..<(words.lastIndex(of: 32) ?? 0)])), "-_. ")
            if !cut.contains(where: { $0 == nil }), Set(cut.map { $0!.0 }) == Set(1...names.count), !["cd", "disc", "disk", "set", "side", "tape", "reel", "dvd", "part"].contains(lead) {
                for n in out.indices { let b = Bytes(body[n].utf8); out[n].code = TrackCode(track: cut[n]!.0, explicit: true, firm: true); out[n].label = foldKey(string(b[..<cut[n]!.1])); body[n] = string(trimmed(b[cut[n]!.1...], "-._:)")); out[n].family += " " + front; out[n].lead += " - " + front }
            }
        }
        // "wz01 - Johnny Strikes Up the Band": the band's letters stuck to the number
        if let run = labelled(body) {
            for n in out.indices { out[n].code = TrackCode(track: run[n].0, explicit: true, firm: true); out[n].label = foldKey(string(Bytes(body[n].utf8)[..<run[n].1])); body[n] = string(trimmed(Bytes(body[n].utf8)[run[n].1...], "-._:)")) }
        }
        // "JGB Side A", "tape1a", "tape1b": nothing but a letter that counts
        if names.count >= 2, let run = lettered(body) { for n in out.indices { out[n].code = TrackCode(track: run[n], explicit: true, firm: true); out[n].label = foldKey(body[n]); body[n] = "" } }
        // "side_01", "side_02", "STE-000": one word and a count, whatever the word is
        if names.count >= 3, let run = counted(body), Set(run).count == run.count, !body.contains(where: { TrackCode.parse(Bytes($0.utf8)[...]) != nil }) {
            for n in out.indices { out[n].code = TrackCode(track: run[n], explicit: true, firm: true); out[n].label = foldKey(body[n]); body[n] = "" }
        }
        // "Copper Kettle 01", "Long Way Down 02": numbered at the back
        if names.count >= 3, let run = trailed(body), Set(run) == Set(1...names.count), !body.contains(where: { TrackCode.parse(Bytes($0.utf8)[...]) != nil }) {
            for n in out.indices { out[n].code = TrackCode(track: run[n], explicit: true, firm: true); body[n] = trim(string(Bytes(body[n].utf8)[..<(Bytes(body[n].utf8).lastIndex { !$0.isDigit }! + 1)]), "-_.(# ") }
        }
        // "01EveningStar", "02BlueDog": no blanks anywhere, but capitals show where words begin
        func humps(_ s: String) -> Bool { let b = Bytes(s.utf8); return !b.contains(32) && zip(b, b.dropFirst()).contains { $0.isLower && $1.isUpper } }
        if names.count >= 3, !body.contains(where: { $0.utf8.contains(32) }), body.filter(humps).count * 10 >= names.count * 5 {
            for n in body.indices {
                let b = Bytes(body[n].utf8); var s = Bytes()
                for (i, c) in b.enumerated() { if i > 0, c.isUpper, b[i - 1].isLower || b[i - 1].isUpper && i + 1 < b.count && b[i + 1].isLower { s.append(32) }; s.append(c) }
                body[n] = string(s)
            }
        }
        // Names from different shows share nothing; read each night's names together.
        var nights: [String: [Int]] = [:]
        for n in body.indices { nights[out[n].date.map { "\($0.dates[0].text)|\((out[n].initials ?? "").lowercased())" } ?? "", default: []].append(n) }
        var strips = [Int](repeating: 0, count: body.count), sides = Set<Int>()
        for (_, g) in nights { let s = sharedPrefix(g.map { body[$0] }); for n in g { strips[n] = s }; if isSides(g.map { Bytes(body[$0].utf8.dropFirst(s)) }) { sides.formUnion(g) } }
        // "46 Days" in a folder nobody numbered is a title, not track 46.
        let bare = body.enumerated().map { n, s -> TrackCode? in let b = Bytes(s.utf8); return TrackCode.parse(b[min(strips[n], b.count)...].map { $0 }[...]) }
        let coded = zip(bare, out).filter { $0 != nil || $1.code != nil }.count
        let trustBare = coded * 10 >= names.count * 6
        // "01-16 Days" among "02-Route", "03-Drown": a title that starts with a number, not disc 1.
        func pairs(_ n: Int) -> Bool { bare[n]?.disc != nil && Bytes(body[n].utf8).dropFirst(strips[n]).first { $0 != 32 && $0 != 40 && $0 != 91 }?.isDigit == true }
        let paired = bare.indices.filter(pairs), odd = paired.count * 2 < coded && coded >= 3
        for n in body.indices {
            var b = Bytes(body[n].utf8)
            let shared = min(strips[n], b.count)
            if shared > 0 { out[n].family += " " + foldKey(string(b[..<shared])); out[n].lead += " - " + string(b[..<shared]); b = Bytes(b[shared...]) }
            out[n].label = string(b.prefix { $0.isWord }.map(\.lower))
            if sides.contains(n), out[n].code == nil {
                // Cassette sides: A1, A2 … B1
                let side = Int(b[0].lower - 96); var k = 1, v = 0
                while k < b.count, b[k].isDigit { v = v * 10 + Int(b[k] - 48); k += 1 }
                out[n].code = TrackCode(disc: side, track: v, end: k, explicit: true, firm: true)
                b = Bytes(trimmed(b[k...], "-_.,:)"))
            }
            if out[n].code == nil {
                if odd, pairs(n), let c = bare[n], let cut = b.firstIndex(where: { !$0.isDigit && $0 != 32 && $0 != 40 && $0 != 91 }) {
                    out[n].code = TrackCode(track: c.disc!, end: cut + 1, firm: true); b = Bytes(b[(cut + 1)...])
                } else if let (d, t) = shortPair(b) {
                    out[n].code = TrackCode(disc: d, track: t, end: b.count, explicit: true, firm: true); b = []
                } else if let c = TrackCode.parse(b[...]), trustBare || c.explicit || (c.firm && c.end >= b.count) { out[n].code = c; b = c.end <= b.count ? Bytes(b[c.end...]) : [] }
                else if let (at, c) = buriedCode(b) {
                    out[n].code = c
                    let before = trimmed(b[..<at], "-._[("), after = c.end <= b.count ? trimmed(b[c.end...], "-._])") : []
                    b = Bytes(after.isEmpty ? before : after)
                    if !after.isEmpty { out[n].family += " " + foldKey(string(before)) }
                } else if let k = b.lastIndex(where: { !$0.isDigit }), k + 1 < b.count, b.count - k <= 4, b[k].isLetter, k < 12, b[...k].allSatisfy(\.isLetter), let v = Int(string(b[(k + 1)...])) {
                    // "slip03": a short label and a number
                    out[n].code = TrackCode(track: v, end: b.count, firm: true); out[n].family += " " + foldKey(string(b[...k])); b = []
                }
            }
            body[n] = string(b)
        }
        // "03 abc dontlookdown": the band's letters in front of every title
        let firsts = body.map { trim($0, "-_. ").split(separator: " ") }
        if names.count >= 4, let f = firsts[0].first, f.utf8.count <= 5, f.utf8.allSatisfy(\.isLower), !["the", "a", "an", "my", "i", "in", "on", "jam", "le", "la"].contains(String(f)), firsts.allSatisfy({ $0.count > 1 && $0[0] == f }) {
            for n in body.indices { body[n] = firsts[n].dropFirst().joined(separator: " ") }
        }
        // "01 Harbor Lights Live Copper Kettle", "01 harbor lights-copper kettle"
        if names.count >= 4, let one = firsts.first {
            var k = 0
            while k + 1 < one.count, firsts.allSatisfy({ $0.count > k + 1 && $0[k].lowercased() == one[k].lowercased() }) { k += 1 }
            if k >= 2 { for n in body.indices { body[n] = firsts[n].dropFirst(k).joined(separator: " ") } }
            else if let h = body[0].utf8.firstIndex(of: 45), case let lead = String(body[0][..<h]) + "-", lead.utf8.count > 3, body.allSatisfy({ $0.hasPrefix(lead) && $0.utf8.count > lead.utf8.count }) { for n in body.indices { body[n] = String(body[n].dropFirst(lead.count)) } }
        }
        // "01 - Band - Title": once positions are gone, drop pieces every name repeats.
        var pieces = body.map { splitOn(" - ", $0).map { trim($0, "-.") }.filter { !$0.isEmpty } }
        for _ in 0..<3 {
            let some = pieces.filter { !$0.isEmpty }
            guard some.count > 0 else { break }
            if let f = some.first?.first, some.allSatisfy({ $0.count > 1 && $0[0] == f }), some.count >= 3 || bandKeys.contains(Gazetteer.bandKey(f)) || Gazetteer.band(f) != nil {
                for n in pieces.indices where !pieces[n].isEmpty { pieces[n].removeFirst() }
            } else if let l = some.first?.last, some.count >= 3, some.allSatisfy({ $0.count > 1 && $0.last == l }) {
                for n in pieces.indices where !pieces[n].isEmpty { pieces[n].removeLast() }
            } else { break }
        }
        let own = Siblings.strip(pieces.map { $0.isEmpty ? nil : $0.joined(separator: " - ") })
        for n in pieces.indices {
            var text = own[n] ?? ""
            if out[n].code == nil, pieces[n].count > 1, let c = TrackCode.parse(Bytes(pieces[n][0].utf8)[...]), c.end >= pieces[n][0].utf8.count {
                out[n].code = c; text = pieces[n].dropFirst().joined(separator: " - ")
            }
            if out[n].showOfDay != nil, foldKey(text).split(separator: " ").count <= 2, NameParser.showOfDay(foldKey(text)) != nil { text = "" }
            // "R05 0031 set 1": one file per set
            if out[n].code == nil, let p = NameParser.part(text), let s = p.set { out[n].code = TrackCode(set: s, track: 1, explicit: true, firm: true); text = p.stem.isEmpty && s == .soundcheck ? "Soundcheck" : p.stem }
            let t = TitleCleaner.clean(text)
            if !t.title.isEmpty, !TitleCleaner.isGeneric(t.title) { out[n].title = t }
        }
        // "1 Audio Track 2.aiff": the first number is the disc.
        let raw = zip(out, body).map { f, s in f.code.map { $0.disc == nil && $0.set == nil && f.title == nil } ?? false ? trailing(s) : nil }
        if names.count > 2, !raw.contains(where: { $0 == nil }), Set(out.map { $0.code!.track }).count < names.count, Set(zip(out, raw).map { $0.code!.track * 1000 + $1! }).count == names.count {
            for n in out.indices { out[n].code!.disc = out[n].code!.track; out[n].code!.track = raw[n]! }
        }
        // "fugazi 01", "Part 1", "Part 2": nothing but a count
        if onlyCounts(out.map { $0.title?.title }) { for n in out.indices { out[n].title = nil } }
        // What most names repeat is not a song.
        var same: [String: Int] = [:]
        for f in out { if let t = f.title { same[foldKey(t.title), default: 0] += 1 } }
        if out.count >= 3 { for n in out.indices { if let t = out[n].title, same[foldKey(t.title)]! * 10 >= out.count * 6 { out[n].title = nil } } }
        fixHundreds(&out)
        return out
    }

    /// "204555 Magnolia", "211507": a phone writes down when it began, which is the order they were made in.
    private static func clocked(_ out: inout [ParsedFileName], _ body: inout [String]) {
        guard body.count >= 2 else { return }
        var at: [Int] = []
        for s in body {
            let b = Bytes(s.utf8), d = b.prefix { $0.isDigit }
            guard d.count == 6, b.count == 6 || !b[6].isWord, let v = Int(string(d)), v / 10000 < 24, v / 100 % 100 < 60, v % 100 < 60 else { return }
            at.append(v / 10000 * 3600 + v / 100 % 100 * 60 + v % 100)
        }
        // An evening, not a row of dates or counters
        guard at.max()! >= 43_200, at.max()! - at.min()! >= 60 * (body.count - 1) else { return }
        var nights: [String: [Int]] = [:]
        for n in body.indices { nights[out[n].date?.dates.first?.text ?? "", default: []].append(n) }
        for (_, g) in nights {
            let late = g.contains { at[$0] >= 64_800 }
            func when(_ n: Int) -> Int { at[n] + (late && at[n] < 21_600 ? 86_400 : 0) }
            for (k, n) in g.sorted(by: { when($0) < when($1) }).enumerated() {
                out[n].code = TrackCode(track: k + 1, explicit: true, firm: true)
                var rest = trim(string(Bytes(body[n].utf8)[6...]), "-_. ")
                // "courtney barnett factory theatre (city looks pretty)": the first one says who and where.
                if k == 0, g.count > 2, words(rest).count > 2 {
                    let b = Bytes(rest.utf8)
                    if b.last == 41, let o = b.lastIndex(of: 40), o > 5 { out[n].lead += " - " + trim(string(b[..<o])); rest = string(b[(o + 1)...].dropLast()) }
                    else if PlaceParser.parse(rest).strength >= 3 || Gazetteer.band(rest) != nil || g.dropFirst().contains(where: { body[$0].utf8.count == 6 }) { out[n].lead += " - " + rest; rest = "" }
                }
                body[n] = rest
            }
        }
    }

    /// Titles that differ only by the number behind them.
    static func onlyCounts(_ titles: [String?]) -> Bool {
        var front: String?, seen = Set<Int>()
        for t in titles {
            guard let t else { return false }
            var w = t.split(separator: " ").map { $0.lowercased() }
            guard w.count > 1, let l = w.popLast(), let n = Int(l) ?? smallNumber(l), seen.insert(n).inserted, front == nil || front! == w.joined(separator: " ") else { return false }
            front = w.joined(separator: " ")
        }
        return seen.count > 1 && seen.min()! < 2 && seen.max()! <= seen.count + 2
    }

    /// The same letters, a number of its own and a title on every name: (number, where the title starts).
    private static func labelled(_ names: [String]) -> [(Int, Int)]? {
        guard names.count >= 2 else { return nil }
        var front: Bytes?, seen: Set<Int> = [], out: [(Int, Int)] = []
        for s in names {
            let b = Bytes(s.utf8), a = b.prefix { $0.isLetter }.map(\.lower)
            var j = a.count
            while j < b.count, b[j].isDigit { j += 1 }
            // "goldrush1 - Cluck Old Hen" may be long; its dash says so.
            guard (2...9).contains(a.count) || (10...16).contains(a.count) && b[j...].starts(with: [32, 45, 32]), front == nil || front! == a, (1...3).contains(j - a.count), j + 2 < b.count, !b[j].isWord || b[j].isUpper && j - a.count == 2 && b[0].isUpper, b[j...].contains(where: \.isLetter), let n = Int(string(b[a.count..<j])), seen.insert(n).inserted else { return nil }
            front = a; out.append((n, j))
        }
        return ["cd", "disc", "disk", "set", "side", "tape", "reel", "dvd", "part", "track", "trk"].contains(string(front!)) ? nil : out
    }

    /// Names that end in "side a", "side b" or "1a", "1b", "2a", as places in a row.
    private static func lettered(_ names: [String]) -> [Int]? {
        var out: [Int] = [], front: Bytes?
        for s in names {
            let b = Bytes(s.utf8).map(\.lower), n = b.count
            guard n > 2, (97...104).contains(b[n - 1]), !b[n - 2].isLetter else { return nil }
            var k = n - 1
            while k > 0, !b[k - 1].isLetter, !b[k - 1].isDigit { k -= 1 }
            let digits = b[..<k].lastIndex { !$0.isDigit }.map { $0 + 1 } ?? 0, tape = Int(string(b[digits..<k])) ?? 0
            let head = Bytes(b[..<digits])
            guard tape < 50, front == nil || front! == head, ["side", "tape", "cassette", "reel", "cass", "seite", "face"].contains(where: { trim(string(head), "-_.").hasSuffix($0) }) else { return nil }
            front = head; out.append(tape * 10 + Int(b[n - 1] - 96))
        }
        guard Set(out).count == out.count else { return nil }
        let sorted = out.sorted()
        return out.map { sorted.firstIndex(of: $0)! + 1 }
    }

    private static func unescaped(_ s: String) -> String {
        let b = Bytes(s.utf8)
        if b.contains(37) {
            func hex(_ c: UInt8) -> UInt8? { c.isDigit ? c - 48 : (97...102).contains(c.lower) ? c.lower - 87 : nil }
            var out = Bytes(), i = 0, hits = 0
            while i < b.count {
                if b[i] == 37, i + 2 < b.count, let x = hex(b[i + 1]), let y = hex(b[i + 2]) { out.append(x * 16 + y); i += 3; hits += 1 } else { out.append(b[i]); i += 1 }
            }
            return hits > 0 ? string(out) : s
        }
        return b.filter { $0 == 43 }.count >= 2 ? string(b.map { $0 == 43 ? 32 : $0 }) : s
    }

    /// The main set by number, the encore as "e1", "enc2".
    private static func encored(_ names: [String]) -> [(Int, Bool)]? {
        var out: [(Int, Bool)] = [], front: String?
        for s in names {
            var w = s.split(whereSeparator: { " _-.".contains($0) }).map { $0.lowercased() }
            guard w.count >= 2, let last = w.popLast(), front == nil || front! == w.joined(separator: " ") else { return nil }
            front = w.joined(separator: " ")
            let e = ["encore", "enc", "e"].first { last.hasPrefix($0) } ?? ""
            guard let n = Int(last.dropFirst(e.count)), n < 100 else { return nil }
            out.append((n, !e.isEmpty))
        }
        let main = out.filter { !$0.1 }.map(\.0), more = out.filter(\.1).map(\.0)
        return !more.isEmpty && Set(main) == Set(1...max(1, main.count)) && Set(more) == Set(1...more.count) ? out : nil
    }

    /// "pf 1 08", "pf z 10", "hl set2 t05": (set, track) when the tracks run on through the sets.
    private static func setLettered(_ names: [String]) -> [(SetName, Int)]? {
        guard names.count >= 3 else { return nil }
        var front: String?, out: [(token: String, track: Int)] = []
        for s in names {
            var w = s.split(whereSeparator: { " _-.".contains($0) }).map { $0.lowercased() }
            guard w.count >= 2, var last = w.popLast(), let token = w.popLast() else { return nil }
            if last.first == "t" { last.removeFirst() }
            guard let n = Int(last), last.utf8.count < 4, front == nil || front! == w.joined(separator: " ") else { return nil }
            front = w.joined(separator: " "); out.append((token.hasPrefix("set") && token.utf8.count > 3 ? String(token.dropFirst(3)) : token, n))
        }
        let sorted = out.sorted { $0.track < $1.track }
        guard zip(sorted, sorted.dropFirst()).allSatisfy({ $1.track == $0.track + 1 }), sorted[0].track <= 1 else { return nil }
        var order: [String] = []
        for t in sorted where order.last != t.token { if order.contains(t.token) { return nil }; order.append(t.token) }
        guard (2...5).contains(order.count), order.allSatisfy({ $0.utf8.count <= 3 && ($0.utf8.count == 1 || ["enc", "ii", "iii", "iv", "sc"].contains($0) || $0.first == "s" || $0.first == "e") }), order.contains(where: { $0.utf8.contains(where: \.isLetter) }) else { return nil }
        var names: [String: SetName] = [:], n = 0
        for t in order {
            if t == "sc" { names[t] = .soundcheck; continue }
            if ["e", "enc", "e1", "z", "x"].contains(t), n > 0 { names[t] = .encore(1) } else if t == "e2" { names[t] = .encore(2) } else { n += 1; names[t] = .set(n) }
        }
        return out.map { (names[$0.token]!, $0.track) }
    }

    /// The number behind each title, set off by a blank or a mark.
    private static func trailed(_ names: [String]) -> [Int]? {
        var out: [Int] = []
        for s in names {
            let b = Bytes(s.utf8), at = (b.lastIndex { !$0.isDigit }).map { $0 + 1 } ?? 0
            guard at > 3, at < b.count, b.count - at <= 3, !b[at - 1].isWord, b[..<at].contains(where: \.isLetter), let n = Int(string(b[at...])) else { return nil }
            out.append(n)
        }
        return out
    }

    /// The numbers these names end in, if that is all that sets them apart.
    private static func counted(_ names: [String]) -> [Int]? {
        var front: Bytes?, out: [Int] = []
        for s in names {
            let b = Bytes(s.utf8), at = (b.lastIndex { !$0.isDigit }).map { $0 + 1 } ?? 0
            guard at > 0, at < b.count, b.count - at <= 4, b[..<at].contains(where: \.isLetter), front == nil || front! == Bytes(b[..<at]) else { return nil }
            front = Bytes(b[..<at]); out.append(Int(string(b[at...]))!)
        }
        return out
    }

    /// "Audio Track 2" → 2; no number at all is the first one.
    private static func trailing(_ s: String) -> Int? {
        let w = words(s)
        guard let l = w.last, w.count > 1 || Int(l) == nil || l.utf8.count == 2 else { return nil }
        return Int(l).map { $0 < 100 ? $0 : nil } ?? (w.contains { $0.utf8.contains(where: \.isDigit) } ? nil : 1)
    }

    /// "1-3" and nothing else: tape or disc one, song three
    private static func shortPair(_ b: Bytes) -> (Int, Int)? {
        let p = string(b).split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 2, p[0].utf8.count == 1, (1...2).contains(p[1].utf8.count), let d = Int(p[0]), let t = Int(p[1]), d > 0, t > 0 else { return nil }
        return (d, t)
    }

    private static func isSides(_ names: [Bytes]) -> Bool {
        guard names.count >= 3 else { return false }
        var letters = Set<UInt8>()
        for b in names {
            guard b.count >= 2, b[0].lower >= 97, b[0].lower <= 104, b[1].isDigit, let e = b.firstIndex(where: { !$0.isDigit && $0 != b[0] }) ?? Optional(b.count), e <= 3, e >= b.count || !b[e].isWord else { return false }
            letters.insert(b[0].lower)
        }
        return letters.min() == 97 && Int(letters.max()! - 96) == letters.count
    }

    /// 101, 102, 201: disc and track in one number, but only if the whole folder counts that way.
    private static func fixHundreds(_ f: inout [ParsedFileName]) {
        let plain = f.compactMap(\.code).filter { $0.disc == nil && $0.set == nil }
        guard plain.count >= 1, plain.allSatisfy({ $0.track > 100 && $0.track < 1000 && $0.track % 100 > 0 }) else { return }
        guard Set(plain.map { $0.track / 100 }).count > 1 || plain.contains(where: { $0.track % 100 <= 2 }) || plain.count == 1 else { return }
        for n in f.indices { if var c = f[n].code, c.disc == nil, c.set == nil { c.disc = c.track / 100; c.track %= 100; f[n].code = c } }
    }

    private static func sharedPrefix(_ names: [String]) -> Int {
        guard names.count >= 2, let first = names.first else { return 0 }
        let a = Bytes(first.utf8)
        var n = a.count
        for s in names.dropFirst() {
            var k = 0
            for c in s.utf8 { if k >= n || a[k] != c { break }; k += 1 }
            n = k
            if n == 0 { return 0 }
        }
        // Back to a word break that isn't inside a position such as "Disc 1 - 0".
        while n > 0, a[n - 1].isWord || a[n - 1] == 39 || a[n - 1] == 40 { n -= 1 }
        guard n > 0 else { return 0 }
        var i = 0
        while i < n {
            if i == 0 || !a[i - 1].isWord, let c = TrackCode.parse(a[i...]), a[i].isDigit ? c.end > n || c.disc != nil : c.explicit { return names.count >= 3 || i == 0 ? i : 0 }
            if (i == 0 || !a[i - 1].isWord), let p = discWordAt(a, i), p { return i }
            i += 1
        }
        // Two songs may honestly start alike; a separator says otherwise.
        let tail = string(a[..<n])
        return names.count >= 3 || tail.hasSuffix("- ") || tail.hasSuffix(".") ? n : 0
    }

    private static func discWordAt(_ a: Bytes, _ i: Int) -> Bool? {
        for w in ["disc", "disk", "side", "tape", "cd", "set", "track", "d", "s", "t"] {
            let u = Bytes(w.utf8)
            guard i + u.count < a.count, a[i..<(i + u.count)].map(\.lower) == u else { continue }
            var j = i + u.count
            if u.count > 1, a[j] == 32 { j += 1 }
            if j < a.count, a[j].isDigit { return true }
        }
        return false
    }

    /// "msg_d1t03_title", "Band - Album - 03 - Title"
    private static func buriedCode(_ b: Bytes) -> (Int, TrackCode)? {
        var i = 1
        while i < b.count {
            if !b[i - 1].isWord, b[i].isLetter, let c = TrackCode.parse(b[i...]), c.explicit, c.disc != nil || c.set != nil || b[i].lower == 116 { return (i, c) }
            if i >= 3, b[i].isDigit, b[i - 1] == 32, b[i - 2] == 45, b[i - 3] == 32, let c = TrackCode.parse(b[i...]), c.end >= b.count || (c.end >= 3 && b[c.end - 2] == 45) { return (i, c) }
            i += 1
        }
        // Everything ran together: gd770508d1t03 has lost its date already; "xyzd1t03" has not.
        i = 1
        while i + 3 < b.count {
            if b[i].lower == 100, b[i + 1].isDigit, let c = TrackCode.parse(b[i...]), c.explicit { return (i, c) }
            i += 1
        }
        return nil
    }
}
