/// Every way a page could be a list of these songs, and what speaks for each. The ways only propose; counts, lengths and tidiness decide.
enum Readings {
    struct Reading {
        var tracks: [TextTrack]
        /// Share of the entries whose own numbers count up
        var counted = 0.0
        /// Lines in the middle that had to be left out
        var skipped = 0
        /// Lines elsewhere on the page that look as much like songs
        var others = 0
        var isKnown = false
        /// The entries stand between marks inside lines, so a title may be only half of one.
        var isSplit = false
        var titles: [String] { tracks.map { foldKey($0.title) } }
    }
    struct Choice { var list: TrackList; var isClear: Bool; var timesFit: Bool; var worth: Double }

    // MARK: Judging

    /// The best reading for these files, against the one the layout rules found. nil when no reading fits.
    static func pick(_ files: [AudioFile], pages: [[String]], facts: Set<String>, known: [TrackList], band: String? = nil) -> Choice? {
        let ranked = ranked(files, pages: pages, facts: facts, known: known, band: band)
        guard let top = ranked.first else { return nil }
        let mine = top.reading.titles, fit = timeFit(top.reading, files.map(\.seconds)) ?? 0
        // The same entries, cleaned more or less, are one reading; two pages that differ are weighed elsewhere.
        let rival = ranked.first { r in
            if r.reading.isKnown, top.reading.isKnown, !Set(r.reading.titles).isDisjoint(with: mine) { return false }
            return !zip(r.reading.titles, mine).allSatisfy { !$0.isEmpty && !$1.isEmpty && ($0.contains($1) || $1.contains($0)) || Songs.isUnnamed($1) } }
        return Choice(list: TrackList(tracks: top.reading.tracks, numbered: fit > 0.7), isClear: top.worth >= 1.4 && (rival.map { top.worth - $0.worth >= 0.4 } ?? true), timesFit: fit > 0.7, worth: top.worth)
    }

    static func ranked(_ files: [AudioFile], pages: [[String]], facts: Set<String>, known: [TrackList], band: String? = nil) -> [(reading: Reading, worth: Double)] {
        let n = files.count, lengths = files.map(\.seconds)
        guard n > 2, n <= 80, !pages.contains(where: { $0.contains(where: saysNone) }) else { return [] }
        var all = known.filter { $0.tracks.count == n }.map { Reading(tracks: $0.tracks, counted: $0.numbered ? 1 : 0, isKnown: true) }
        // A longer list on the page holds these songs and more: they belong to several shows.
        if let longest = known.max(by: { $0.tracks.count < $1.tracks.count }), longest.tracks.count > n + 3 {
            let more = longest.tracks.map { foldKey($0.title) }
            for i in all.indices { let mine = " " + all[i].titles.joined(separator: " ") + " "; all[i].others = more.count { !mine.contains(" " + $0 + " ") } }
        }
        // A clean list with a number for every file leaves nothing to try, and most shows have one.
        if all.contains(where: { r in r.counted == 1 && r.others == 0 && r.tracks.allSatisfy { tidiness($0.title) > 0.9 && $0.title.utf8.allSatisfy { $0.isWord || $0 == 32 || $0 == 39 } } }) { return all.map { (reading: $0, worth: worth($0, lengths, band)) }.sorted { $0.worth > $1.worth } }
        for p in pages.prefix(3) { all += proposals(Array(p.prefix(400)), n, facts) }
        // A count that only comes out with the writer's goodbye in it doesn't come out.
        all.removeAll { var t = $0.tracks; return Songs.dropClosing(&t) || !$0.isKnown && Songs.isOpening($0.tracks) }
        return all.map { (reading: $0, worth: worth($0, lengths, band)) }.sorted { $0.worth > $1.worth }
    }

    /// "All improvised, no titles"
    private static func saysNone(_ l: String) -> Bool { let k = " " + foldKey(l) + " "; return [" no titles ", " no song titles ", " untitled "].contains { k.contains($0) } }

    private static func timeFit(_ r: Reading, _ lengths: [Double?]) -> Double? {
        let t = r.tracks.map(\.seconds), timed = t.count { $0 != nil }
        guard timed * 10 >= t.count * 7, !lengths.contains(where: { $0 == nil }), !TrackList(tracks: r.tracks, numbered: false).timesAreOffsets else { return nil }
        return Double(zip(t, lengths).count { a, b in a.map { abs($0 - b!) <= max(4, b! * 0.02) } ?? false }) / Double(timed)
    }

    private static func worth(_ r: Reading, _ lengths: [Double?], _ band: String?) -> Double {
        let n = Double(r.tracks.count)
        var w = 2 * r.tracks.reduce(0) { $0 + tidiness($1.title) } / n
        w += r.counted
        if let f = timeFit(r, lengths) { w += f > 0.7 ? 2 : f < 0.3 ? -0.7 : 0 }
        w -= min(1.5, Double(r.skipped) * 0.3) + min(1.5, Double(r.others) * 0.25)
        if r.isKnown { w += 0.3 }
        // Titles that are songs somewhere, above all this band's, were cut in the right places.
        w += r.titles.reduce(0) { let t = NameTables.title(key: $1, band: band); return $0 + (t == .theirs ? 1 : t == .someones ? 0.6 : 0) } / n
        if r.isSplit { w -= 0.5 }
        if r.titles.count(where: { $0.utf8.last?.isDigit ?? false }) * 3 > r.tracks.count * 2 { w -= 1 }
        // The same few words over and over are a label.
        if Set(r.titles).count * 2 < r.tracks.count { w -= 1 }
        for pick in [{ $0.first }, { $0.last }] as [([Substring]) -> Substring?] {
            var seen: [Substring: Int] = [:]
            for t in r.titles { let p = t.split(separator: " "); if p.count > 1, let k = pick(p), k != "the", k != "blues" { seen[k, default: 0] += 1 } }
            if let c = seen.values.max(), c > 2, c * 3 > r.tracks.count * 2 { w -= 1 }
        }
        return w
    }

    /// 1 for something that reads as a title and nothing else, below zero for what surely isn't one.
    static func tidiness(_ s: String) -> Double {
        let b = Bytes(s.utf8), w = words(s)
        guard !w.isEmpty, b.contains(where: { $0.isLetter || $0 >= 0x80 }) else { return Songs.isUnnamed(s) ? 0.8 : -1 }
        var v = 1.0
        if w.count > 6 { v -= 0.25 * Double(min(5, w.count - 6)) }
        if !ShowTextParser.couldBeSung(s) { v -= 0.8 }
        // What's left of a count, a time or a mark
        if b[0].isDigit, !(w[0].utf8.allSatisfy(\.isDigit) && w.count > 1 && b[w[0].utf8.count] == 32) { v -= 0.6 } else if b[0].isDigit { v -= 0.3 }
        for i in b.indices.dropFirst() where b[i] == 58 && i + 2 < b.count && b[i - 1].isDigit && b[i + 1].isDigit && b[i + 2].isDigit { v -= 0.8; break }
        if b.contains(where: { [44, 47, 43, 124, 42, 59, 62, 61, 45].contains($0) }) { for m in [", ", " / ", " + ", " | ", " * ", "; ", " > ", " = ", " -- "] where find(m, in: b) != nil { v -= m == ", " ? 0.12 : m == " > " ? 0.25 : 0.5 } }
        return max(-1, v - residue(b))
    }

    /// Marks a title wouldn't begin, end or hold by itself
    private static func residue(_ b: Bytes) -> Double {
        var v = 0.0
        if !(b[0].isWord || b[0] >= 0x80 || [39, 40, 34, 46, 191].contains(b[0])) { v += 0.6 }
        if let l = b.last, !(l.isWord || l >= 0x80 || [33, 63, 39, 41, 46, 34].contains(l)) { v += 0.6 }
        if b.contains(where: { [95, 60, 62, 64, 126, 123, 125, 124, 61].contains($0) }) { v += 0.4 }
        if b.filter({ $0 == 40 }).count != b.filter({ $0 == 41 }).count { v += 0.5 }
        return v
    }
    /// Half a bracket or a mark for typing, not for titles: the reading left something on.
    static func hasResidue(_ s: String) -> Bool {
        let b = Bytes(s.utf8)
        guard !b.isEmpty, find(" > ", in: b) == nil else { return false }
        return b.contains { [95, 60, 62, 123, 125, 124].contains($0) } || b.count { $0 == 40 } != b.count { $0 == 41 } || [44, 47, 59, 45].contains(b.last!)
    }

    /// Entries with a mark inside that most of their neighbors do without: two songs, or a remark. Only the writer knows which.
    static func oddOnes(_ titles: [String]) -> Set<Int> {
        guard titles.count > 3 else { return [] }
        var out: Set<Int> = []
        for m in [" / ", " ... ", " // ", " :: ", " | "] {
            let has = titles.indices.filter { k in
                let b = Bytes(titles[k].utf8)
                // "White Summer / Black Mountain Side" are two songs in one file.
                return find(m, in: b).map { m != " / " || !b[0].isUpper || b[$0 + 3].isLower } ?? false && !Songs.isBetweenSongs(titles[k])
            }
            if has.count * 5 <= titles.count * 2 { out.formUnion(has) }
        }
        return out
    }

    // MARK: Proposing

    private struct Row { var text: String; var set: SetName?; var disc: Int?; var isBreak: Bool }
    private struct Item { var text: String; var row: Int; var set: SetName?; var disc: Int? }

    private static func proposals(_ page: [String], _ n: Int, _ facts: Set<String>) -> [Reading] {
        // Headings and what's known about the show are no songs, whatever way the rest is read.
        var rows: [Row?] = [], set: SetName?, disc: Int?
        for l in page {
            let t = trim(l)
            guard t.utf8.contains(where: { $0.isWord || $0 >= 0x80 }) else { if let r = rows.last, r != nil { rows.append(nil) }; continue }
            var h = ShowTextParser.heading(t)
            // "2: Copper Kettle > Bramble, Magpie": a set by its number alone
            if case let b = Bytes(h.rest.utf8), b.count > 8, b[0].isDigit, !b[1].isDigit, b[1] == 58 || b[1] == 41 || b[1] == 46, b[2] == 32, case let r = string(b[3...]), ShowTextParser.splitSongs(r).count > 2 { h = (.set(Int(b[0] - 48)), nil, r) }
            if let s = h.set { set = s }; if let d = h.disc { disc = d }
            let w = words(h.rest)
            rows.append(Row(text: h.rest, set: set, disc: disc, isBreak: h.rest.isEmpty || !h.rest.utf8.contains(where: { $0.isLetter || $0 >= 0x80 }) && words(h.rest).joined().utf8.count < 3 || !w.isEmpty && w.allSatisfy(facts.contains) || DateScanner.scan(t).contains(where: \.isComplete) && t.utf8.count < 90))
        }
        var blocks: [Range<Int>] = [], from = 0
        for i in 0...rows.count where i == rows.count || rows[i] == nil { if i > from { blocks.append(from..<i) }; from = i + 1 }
        // Blank lines between all songs: a block each. Too many blocks to try every stretch: only those that begin or end the page.
        guard !blocks.isEmpty else { return [] }
        let count = min(blocks.count, 60)
        var out: [Reading] = [], seen: Set<[String]> = []
        for a in 0..<count { for z in a..<count {
            if count > 12, a > 6, z < count - 6 { continue }
            let span = (blocks[a].lowerBound..<blocks[z].upperBound).filter { rows[$0] != nil }
            guard span.count <= n * 3 + 12 else { break }
            for (items, isSplit) in splits(span, rows, n) {
                for var r in entries(items, n) {
                    guard r.tracks.count == n, !r.tracks.contains(where: { $0.title.isEmpty }), seen.insert(r.tracks.map(\.title)).inserted else { continue }
                    r.isSplit = isSplit
                    r.others = blocks[..<a].reduce(0) { $0 + like(rows, $1) } + blocks[(z + 1)...].reduce(0) { $0 + like(rows, $1) }
                    out.append(r)
                    if out.count > 200 { return out }
                }
            }
        } }
        return out
    }

    private static func like(_ rows: [Row?], _ block: Range<Int>) -> Int {
        block.reduce(0) { sum, i in
            guard let r = rows[i], !r.isBreak else { return sum }
            let p = between(r.text).contains(where: { $0.utf8.contains(44) || $0.utf8.contains(62) || $0.utf8.contains(47) }) ? ShowTextParser.splitSongs(r.text) : []
            func isTitle(_ s: String) -> Bool { words(s).count < 6 && tidiness(s) > 0.9 && s.utf8.first!.isUpper }
            return sum + (p.count > 2 ? p.count(where: isTitle) : isTitle(r.text) ? 1 : 0)
        }
    }

    /// One song a line, one between each two marks of a kind, or one after each number of a count.
    private static func splits(_ span: [Int], _ rows: [Row?], _ n: Int) -> [([Item], Bool)] {
        let open = span.filter { !rows[$0]!.isBreak }
        func item(_ t: String, _ r: Int) -> Item { Item(text: trim(t), row: r, set: rows[r]!.set, disc: rows[r]!.disc) }
        var out: [([Item], Bool)] = []
        if open.count >= n { out.append((open.map { item(rows[$0]!.text, $0) }, false)) }
        guard open.count <= n else { return out }
        // Lines of one paragraph run on until something breaks them off.
        var runs: [(text: String, row: Int)] = []
        for i in open {
            if let l = runs.last, i == l.row + 1, rows[i]!.set == rows[l.row]!.set, rows[i]!.disc == rows[l.row]!.disc { runs[runs.count - 1] = (l.text + " " + rows[i]!.text, i) } else { runs.append((rows[i]!.text, i)) }
        }
        let single = open.map { (text: rows[$0]!.text, row: $0) }
        for source in runs.count == single.count ? [single] : [single, runs] {
            var marks: [String: Int] = [:]
            for s in source { for m in between(s.text) { marks[m, default: 0] += 1 } }
            for (m, c) in marks.sorted(by: { ($0.value, $0.key) > ($1.value, $1.key) }).prefix(6) where c >= 2 && c + source.count >= n {
                let p = source.flatMap { s in splitOn(m, s.text).map { item($0, s.row) } }.filter { $0.text.utf8.contains { $0.isWord || $0 >= 0x80 } }
                if p.count >= n { out.append((p, true)) }
                if m != " > ", marks[" > "] != nil { let q = p.flatMap { i in splitOn(" > ", i.text).map { item($0, i.row) } }; if q.count >= n { out.append((q, true)) } }
            }
            let p = source.flatMap { s in counts(s.text).map { item($0, s.row) } }
            if p.count >= n, p.count > source.count { out.append((p, true)) }
        }
        return out
    }

    /// What stands between words and holds a mark: ", ", " / ", " + "
    private static func between(_ s: String) -> [String] {
        let b = Bytes(s.utf8)
        var out: [String] = [], i = 0
        while i < b.count {
            guard b[i] < 0x80, !b[i].isWord, b[i] != 39 else { i += 1; continue }
            var j = i
            while j < b.count, b[j] < 0x80, !b[j].isWord, ![39, 40, 41, 91, 93, 123, 125, 60, 34, 35].contains(b[j]) { j += 1 }
            if j == i { i += 1; continue }
            if i > 0, j < b.count, b[i..<j].contains(where: { $0 > 32 }), b[j - 1] == 32 || b[i] == 32 { out.append(string(b[i..<j])) } else if b[i..<j].allSatisfy({ $0 <= 32 }), j - i > 1 || b[i] == 9 { out.append(string(b[i..<j])) }
            i = j
        }
        return out
    }

    /// "1. A 2. B 3. C" cut before each number of the count
    private static func counts(_ s: String) -> [String] {
        let b = Bytes(s.utf8)
        var cuts: [Int] = [], want: Int?, i = 0
        while i < b.count {
            guard b[i].isDigit, i == 0 || !b[i - 1].isDigit else { i += 1; continue }
            var j = i, v = 0
            while j < b.count, b[j].isDigit, j - i < 4 { v = v * 10 + Int(b[j] - 48); j += 1 }
            let isTime = j < b.count && b[j] == 58 && j + 1 < b.count && b[j + 1].isDigit || i > 0 && b[i - 1] == 58
            if !isTime, want == nil && v < 40 || v == want {
                // The mark's own beginning: "[3", "#3", "Track 3"
                var a = i
                while a > 0, b[a - 1] != 32 { a -= 1 }
                if a == i || !b[a].isWord || cuts.isEmpty || i - a < 6 { cuts.append(a); want = v + 1 }
            }
            i = max(j, i + 1)
        }
        guard cuts.count > 1, cuts[0] < 12 else { return [s] }
        // "Track 1: A, Track 2: B": the word before every number goes with the number.
        func before(_ at: Int) -> Int { var a = at; while a > 0, b[a - 1] == 32 { a -= 1 }; while a > 0, b[a - 1] != 32 { a -= 1 }; return a }
        let heads = cuts.map { string(b[before($0)..<$0]) }
        if !heads[0].isEmpty, heads.allSatisfy({ $0 == heads[0] }) { cuts = cuts.map(before) }
        return cuts.indices.map { k in trim(string(b[(k == 0 ? 0 : cuts[k])..<(k + 1 < cuts.count ? cuts[k + 1] : b.count)]), ",/;|+*-") }
    }

    /// Takes off what the entries share: a count in front, times, one mark or word on every one.
    private static func entries(_ items: [Item], _ n: Int) -> [Reading] {
        guard items.count >= n, items.count <= n * 2 + 6 else { return [] }
        var out: [Reading] = []
        let (ends, share) = lead(items.map(\.text))
        if share >= 0.6 {
            var kept = items.indices.filter { ends[$0] != nil }
            // The odd entry whose number was forgotten or misread, unless it is a heading or talk
            if kept.count < n {
                kept = items.indices.filter { i in ends[i] != nil || i > kept[0] && i < kept.last! && tidiness(items[i].text) > 0.9 }
            }
            if kept.count == n { out.append(finish(kept.map { var i = items[$0]; if let e = ends[$0] { i.text = string(Bytes(i.text.utf8)[e...]) }; return i }, share, kept.last! - kept[0] + 1 - n)) }
        }
        if items.count == n { out.append(finish(items.indices.map { var i = items[$0]; if share >= 0.6, let e = ends[$0] { i.text = string(Bytes(i.text.utf8)[e...]) }; return i }, share >= 0.6 ? share - 0.3 : 0, 0)) }
        if share < 0.6 {
            // Remarks among songs
            let sung = items.filter { ShowTextParser.couldBeSung($0.text) }
            if sung.count == n, sung.count < items.count { out.append(finish(sung, 0, items.count - n)) }
        }
        return out
    }

    /// Where each entry's own number ends, and how many of them count up
    private static func lead(_ t: [String]) -> ([Int?], Double) {
        // Up to three words or numbers from the front, each with the counts it could stand for
        let heads = t.map { s -> [(kind: Int, value: Int, end: Int)] in
            let b = Bytes(s.utf8)
            var out: [(kind: Int, value: Int, end: Int)] = [], i = 0, seen = 0
            while i < b.count, i < 12, seen < 3 {
                if b[i].isDigit {
                    var j = i, v = 0
                    while j < b.count, b[j].isDigit, j - i < 5 { v = v * 10 + Int(b[j] - 48); j += 1 }
                    if !(j + 1 < b.count && b[j] == 58 && b[j + 1].isDigit) { out.append((seen * 4, v, j)) }
                    i = j; seen += 1
                } else if b[i].isLetter {
                    var j = i
                    while j < b.count, b[j].isLetter { j += 1 }
                    let w = string(b[i..<j].map(\.lower)), next = b[j...].first { $0 != 32 }, closed = j < b.count && !b[j].isWord && next.map { $0 < 0x80 && !$0.isWord && $0 != 39 } ?? false
                    if let v = spelled.firstIndex(of: w), closed || v > 0 { out.append((seen * 4 + 1, v + 1, j)) }
                    if closed, let v = roman(w) { out.append((seen * 4 + 2, v, j)) }
                    if closed, j == i + 1 { out.append((seen * 4 + 3, Int(b[i].lower) - 96, j)) }
                    i = j; seen += 1
                } else { i += 1 }
            }
            return out
        }
        var best: ([Int?], Double) = (t.map { _ in nil }, 0)
        for kind in 0..<12 {
            var ends = t.map { _ in Int?.none }, last: Int?, good = 0
            for (i, h) in heads.enumerated() {
                guard let x = h.first(where: { $0.kind == kind }), last.map({ x.value == $0 + 1 || x.value % 100 == 1 }) ?? (x.value % 100 < 2),
                      // A number alone is a heading.
                      t[i].utf8.dropFirst(x.end).contains(where: { $0.isWord || $0 >= 0x80 }) else { continue }
                ends[i] = x.end; last = x.value; good += 1
            }
            guard good > 2 else { continue }
            let share = Double(good) / Double(t.count)
            if share > best.1 {
                // "(3/8) ": whatever follows every number belongs to it.
                for i in ends.indices { if let e = ends[i] { ends[i] = skip(Bytes(t[i].utf8), e) } }
                best = (ends, share)
            }
        }
        return best
    }
    private static func skip(_ b: Bytes, _ from: Int) -> Int {
        var i = from
        // "/8)" and "a" of "3a"
        if i + 1 < b.count, b[i] == 47, b[i + 1].isDigit { i += 1; while i < b.count, b[i].isDigit { i += 1 } }
        while i < b.count, b[i] < 0x80, !b[i].isWord, b[i] != 39, b[i] != 34 { if b[i] == 40 || b[i] == 91 { break }; i += 1 }
        // "3° ", "3 • "
        while i + 2 < b.count, b[i] == 0xC2 && b[i + 1] < 0xC0 || b[i] == 0xE2 { i += b[i] == 0xC2 ? 2 : 3; while i < b.count, b[i] == 32 { i += 1 } }
        return i
    }
    private static let spelled = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
    private static func roman(_ w: String) -> Int? {
        let v: [UInt8: Int] = [105: 1, 118: 5, 120: 10]
        var sum = 0, last = 0
        for c in w.utf8.reversed() { guard let x = v[c] else { return nil }; if x < last { sum -= x } else { sum += x; last = x } }
        return sum > 0 && sum < 40 ? sum : nil
    }

    private static func finish(_ items: [Item], _ counted: Double, _ skipped: Int) -> Reading {
        var t = items.map(\.text)
        // Times, at whichever end most entries have them
        var times = [Double?](repeating: nil, count: t.count)
        let back = t.map(timeAtEnd), front = t.map { s in TitleCleaner.time(Bytes(s.utf8), 0) }
        if back.count(where: { $0 != nil }) * 10 >= t.count * 6 { for i in t.indices { if let (s, at) = back[i] { times[i] = s; t[i] = string(Bytes(t[i].utf8)[..<at]) } } }
        else if front.count(where: { $0 != nil }) * 10 >= t.count * 6 { for i in t.indices { if let (s, e) = front[i] { times[i] = s; t[i] = string(Bytes(t[i].utf8)[skip(Bytes(t[i].utf8), e)...]) } } }
        // One mark before every title: "- ", "o  ", "Track: "
        for _ in 0..<2 {
            guard let f = t.first, case let b = Bytes(f.utf8), var e = b.firstIndex(where: { $0 == 32 }) else { break }
            guard !b[..<e].contains(where: \.isWord) || e == 1 || !b[e - 1].isWord && b[e - 1] < 0x80 else { break }
            while e < b.count, b[e] == 32 { e += 1 }
            let p = string(b[..<e])
            guard t.count > 2, t.allSatisfy({ $0.hasPrefix(p) && $0.utf8.count > e }) else { break }
            t = t.map { string($0.utf8.dropFirst(e)) }
        }
        // "Copper Kettle / Track": the next entry's label
        let last = t.map { $0.split(separator: " ").last.map(String.init) ?? "" }
        if let l = last.first(where: { w in w.utf8.contains(where: \.isLetter) && last.count { $0 == w } * 10 >= t.count * 6 }), t.count > 3 {
            for i in t.indices where last[i] == l { t[i] = trim(string(t[i].utf8.dropLast(l.utf8.count)), ",/;|+*-") }
        }
        // A remark after a mark that only some titles have
        let cut = t.map(remark), few = cut.count { $0 != nil }
        if few * 2 <= t.count || few == t.count { for i in t.indices { if let c = cut[i] { t[i] = string(Bytes(t[i].utf8)[..<c]) } } }
        let bare = Siblings.strip(t.map { trim($0) })
        var clean = items.indices.map { TitleCleaner.clean(bare[$0] ?? t[$0]) }
        for k in TitleCleaner.clocks(clean.map(\.clock)) { clean[k].putBack() }
        return Reading(tracks: items.indices.map { i in
            let c = clean[i]
            return TextTrack(title: trim(c.title, "*~=|<>_+-:;,"), segue: c.segue, note: c.note, set: items[i].set, disc: items[i].disc, seconds: times[i] ?? c.seconds)
        }, counted: counted, skipped: skipped)
    }

    /// "Title ....... 4:20", "Title = 4:20", "Title ~4:20 min"
    private static func timeAtEnd(_ s: String) -> (Double, Int)? {
        let b = Bytes(s.utf8)
        guard let c = b.lastIndex(of: 58), c > 2, c + 2 < b.count, b[c + 1].isDigit, b[c + 2].isDigit else { return nil }
        var a = c
        while a > 0, b[a - 1].isDigit || b[a - 1] == 58 { a -= 1 }
        guard a > 0, let (v, e) = TitleCleaner.time(b, a), b.count - e < 8, b[e...].count(where: \.isLetter) < 5 else { return nil }
        while a > 0, b[a - 1] < 0x80, !b[a - 1].isWord, ![39, 41, 33, 63, 93].contains(b[a - 1]) { a -= 1 }
        return a > 0 ? (v, a) : nil
    }

    private static func remark(_ s: String) -> Int? {
        let b = Bytes(s.utf8)
        return [" <", " -- ", " {", " //", " ("].compactMap { m in find(m, in: b).flatMap { i in m != " (" || i + 2 < b.count && !b[i + 2].isWord && b[i + 2] < 0x80 && b[i + 2] != 39 ? i : nil } }.filter { $0 > 1 }.min()
    }
}
