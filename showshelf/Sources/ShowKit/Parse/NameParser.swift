/// What one line (a folder name, an album tag, a header line) says about a show.
struct NameFacts: Sendable {
    var date: DateHit?
    var otherDates: [DateHit] = []
    /// Bands we know. More than one only when initials are shared.
    var bands: [String] = []
    /// Bands known from initials rather than spelled out.
    var fromInitials = false
    /// Words where a band name would stand, not in the gazetteer.
    var bandGuess: String?
    /// Words that could be a band or a room; other evidence has to say which.
    var unplaced: [String] = []
    var place: ParsedPlace?
    var kind: SourceKind = .unknown
    var shnid: String?
    var showOfDay: String?
    var saysLive = false
    var initials: String?
    /// "Wilco & Son Volt": two bands we know, joined; `bandGuess` holds both.
    var isBill = false
}

/// "CD1", "Disc Two", "Set II", "gd77-05-08d1": a folder that is only part of a show.
struct PartName: Sendable {
    /// What's left of the name without the part; empty when the name was only a part.
    var stem: String
    var disc: Int?
    var set: SetName?
    /// "bonus" beside the show itself: after everything else.
    static let bonus = 99
}

enum NameParser {
    static let discWords: Set<String> = ["cd", "disc", "disk", "d", "cdr", "dvd", "disque", "volume", "tape", "reel", "part"]

    static func part(_ name: String) -> PartName? {
        let b = Bytes(tidy(name).utf8)
        var toks: [(key: String, range: Range<Int>)] = []
        var i = 0
        while i < b.count {
            if !b[i].isWord { i += 1; continue }
            var j = i
            let digit = b[i].isDigit
            while j < b.count, b[j].isWord || b[j] == 39, b[j].isDigit == digit || (digit && isOrdinalTail(b, j)) { j += 1 }
            toks.append((foldKey(string(b[i..<j])), i..<j)); i = j
        }
        guard !toks.isEmpty else { return nil }
        // "…_1of2"; "Night 1 of 3" is no disc
        if toks.count >= 3, toks[toks.count - 2].key == "of", let m = Int(toks[toks.count - 1].key), let n = Int(toks[toks.count - 3].key), n > 0, n <= m, (2...12).contains(m) {
            let before = toks.count > 3 ? toks[toks.count - 4].key : ""
            if !discWords.contains(before), !["night", "show", "day", "set", "volume", "vol", "n"].contains(before) {
                return PartName(stem: trim(string(b[..<toks[toks.count - 3].range.lowerBound]), "-_.,([{"), disc: n)
            }
        }
        // "Disc 1 of 2" says the same as "Disc 1".
        if toks.count > 3, toks[toks.count - 2].key == "of", Int(toks[toks.count - 1].key) != nil { toks.removeLast(2) }
        let all = toks.map(\.key).joined(separator: " ")
        if ["bonus", "bonus tracks", "bonus track", "bonus disc", "bonus cd", "bonus songs"].contains(all) { return PartName(stem: "", disc: PartName.bonus) }
        // "… 2015-05-13 The Earl vol. 2": a dated show in two parts
        if toks.count > 4, let n = smallNumber(toks[toks.count - 1].key), n > 0, n < 10, ["vol", "volume", "part", "pt"].contains(toks[toks.count - 2].key), DateScanner.scan(b).contains(where: \.isComplete) {
            let stem = trim(string(b[..<toks[toks.count - 2].range.lowerBound]), "-_.,([{ ")
            if DateScanner.scan(stem).contains(where: \.isComplete) { return PartName(stem: stem, disc: n) }
        }
        func partAt(_ k: Int) -> (PartName, Int)? {
            let t = toks[k].key, next = k + 1 < toks.count ? toks[k + 1].key : ""
            if discWords.contains(t), let n = smallNumber(next), n > 0, n < 40 { return (PartName(stem: "", disc: n), 2) }
            if ["part", "disc", "disk", "cd", "side", "seite", "lato", "lado", "face", "cara", "kant", "sida", "strana", "strona", "puoli"].contains(t), next.utf8.count == 1, let c = next.utf8.first, (97...100).contains(c) { return (PartName(stem: "", disc: Int(c - 96)), 2) }
            if t == "set", let n = smallNumber(next), n > 0, n < 9 { return (PartName(stem: "", set: .set(n)), 2) }
            if next == "set" || next == "half", let n = smallNumber(t), n > 0, n < (next == "half" ? 3 : 9) { return (PartName(stem: "", set: .set(n)), 2) }
            if t == "encore" || t == "encores" { return (PartName(stem: "", set: .encore(1)), 1) }
            if t == "soundcheck" { return (PartName(stem: "", set: .soundcheck), 1) }
            return nil
        }
        // The whole name is the part, perhaps with a remark: "Disc 1 - First Set", "CD2 [Set II]"
        if var (p, used) = partAt(0) {
            let isLetterD = toks[0].key == "d" || toks[0].key == "part" || toks[0].key == "volume" || toks[0].key == "tape"
            if used < toks.count, let (q, more) = partAt(used) { p.disc = p.disc ?? q.disc; p.set = p.set ?? q.set; used += more }
            if used >= toks.count || (!isLetterD && DateScanner.scan(b).allSatisfy { !$0.isComplete }) { return p }
        }
        guard toks.count >= 3 || (toks.count == 2 && false) else { return nil }
        // "… 21-12-85 - lato A (ottima)"
        if b.last == 41, let open = b.lastIndex(of: 40), open > 3, !b[open...].contains(where: \.isDigit), case let front = trim(string(b[..<open])), let side = words(front).dropLast().last, Draft.sideWords.contains(side), let p = part(front), !p.stem.isEmpty, p.disc != nil { return p }
        for back in [2, 1] where toks.count > back {
            let at = toks.count - back
            guard case (var p, let used)? = partAt(at), used == back, toks[at].key != "volume", toks[at].key != "part" else { continue }
            if p.set == .encore(1), back == 1, at > 0, !(b[toks[at].range.lowerBound - 1] == 32) { continue }
            var end = toks[at].range.lowerBound
            if toks[at].key == "d", back == 2, end > 0, b[end - 1].isLetter { continue }
            // "… Disc 1 (Set 1)": two parts at the end.
            if at >= 2, let (q, n) = partAt(at - 2), n == 2 { p.disc = p.disc ?? q.disc; p.set = p.set ?? q.set; end = toks[at - 2].range.lowerBound }
            let stem = trim(string(b[..<end]), "-_.,([{")
            guard !stem.isEmpty else { continue }
            p.stem = stem
            return p
        }
        return nil
    }

    private static func isOrdinalTail(_ b: Bytes, _ j: Int) -> Bool {
        guard j > 0, b[j - 1].isDigit, j + 1 < b.count, j + 2 >= b.count || !b[j + 2].isWord else {
            return j > 1 && b[j - 1].isLetter && b[j - 2].isDigit && ["st", "nd", "rd", "th"].contains(string([b[j - 1].lower, b[j].lower]))
        }
        return ["st", "nd", "rd", "th"].contains(string([b[j].lower, b[j + 1].lower]))
    }

    private static let formatWords: Set<String> = [
        "flac", "flac16", "flac24", "flacf", "flac16f", "flac24f", "shn", "shnf", "shnid", "mp3", "mp3f", "vbr", "v0", "v2", "320", "256", "192", "128", "cbr", "kbps",
        "16bit", "24bit", "bit", "1644", "2496", "2448", "2444", "2488", "16", "24", "44", "48", "88", "96", "192khz", "khz", "hz", "44khz", "48khz", "96khz", "wav", "alac", "m4a",
        "aac", "ogg", "web", "cd", "cds", "2cd", "3cd", "4cd", "dvd", "dat", "cdr", "sbeok", "sbefail", "remaster", "remastered", "lossless", "unc", "complete", "eac", "log", "cue",
        "tracked", "untracked", "retracked", "eq", "fixed", "vinyl", "silver", "bootleg", "boot", "wma", "lame", "320kbps", "24b", "16b", "48k", "96k", "44k", "torrent", "t16", "t24", "seed", "reseed"]
    static func sourceKind(_ w: String) -> SourceKind? {
        switch w {
        case "sbd", "soundboard", "dsbd", "ssbd", "sdb", "board", "ultramatrix", "sbds": return w == "ultramatrix" ? .matrix : .soundboard
        case "aud", "audience", "schoeps", "neumann", "akg", "fob", "nak", "naks", "nakamichi", "senn", "sennheiser", "akg414", "akg480", "mk4", "mk41", "mk4v", "mk5", "dpa", "dpa4061", "km140", "km184", "ck61", "ck63", "beyer", "caud", "mbho", "ccm4", "ccm41", "dfc", "iem": return w == "iem" ? .unknown : .audience
        case "matrix", "mtx", "mx": return .matrix
        case "fm", "prefm", "broadcast", "webcast", "radio", "kfog", "simulcast", "wbcn", "wnew", "ksan", "satellite", "stream", "tv", "bbc": return .broadcast
        case "official", "dicks", "livephish", "retail": return .official
        default: return nil
        }
    }

    /// Words about the copy, not the night: "(3rd gen)", "[2CD master]", "(w. opener)".
    private static let copyWords: Set<String> = ["gen", "generation", "master", "masters", "remaster", "remastered", "upgrade", "upgraded", "dub", "tape", "tapes", "cassette", "analog", "analogue", "digital", "disc", "discs", "disk", "cd", "cds", "2cd", "3cd", "4cd", "lp", "2lp", "3lp",
        "complete", "incomplete", "partial", "fixed", "corrected", "patched", "pitch", "speed", "source", "copy", "version", "filler", "fillers", "bonus", "opener", "openers", "dupe", "duplicate", "new", "better", "best", "rip", "silver", "bootleg", "boot", "transfer", "raw", "edit", "unedited"]
    static func isAboutCopy(_ w: [String]) -> Bool {
        guard !w.isEmpty, w.count < 7 else { return false }
        if w[0] == "w" || w[0] == "with" { return true }
        return w.contains { copyWords.contains($0) || isTechnical($0) }
    }
    /// "DAT Master", "Maxell XLII 90", "Kiss the Stone Records": the tape, its maker or the label, where a band or a room should stand. Never a name we know.
    static func isNoName(_ s: String) -> Bool {
        let w = words(s)
        guard !w.isEmpty, w.count < 7, Gazetteer.band(s) == nil, Gazetteer.venue(s) == nil else { return false }
        if w.count > 1, ["records", "productions", "discs", "bootlegs"].contains(w[w.count - 1]) { return true }
        let isPlain = { (t: String) in t.utf8.allSatisfy(\.isDigit) || ["the", "a", "of", "from", "and", "my", "unknown", "live", "recording", "recordings", "recorded", "taper", "tapers", "collection", "trade", "trader", "set", "sets", "1st", "2nd", "3rd", "first", "low", "high", "great", "good", "quality", "sound", "hz", "khz", "bit", "x"].contains(t) }
        let real = w.filter { !isPlain($0) }
        // Alone, "Master" and "Silver" are words anybody may use for a name.
        return !real.isEmpty && real.allSatisfy { copyWords.contains($0) || isTechnical($0) || isGear($0) } && (real.count > 1 || isTechnical(real[0]) && !["silver", "gold", "pro", "radio"].contains(real[0]) || isGear(real[0]) || ["cassette", "soundboard", "bootleg"].contains(real[0]))
            || ["unknown taper", "the taper", "unknown trader", "my tapes", "audience recording", "live recording"].contains(foldKey(s))
    }
    static func isGear(_ w: String) -> Bool {
        if ["maxell", "tdk", "sony", "basf", "memorex", "fuji", "denon", "nakamichi", "schoeps", "neumann", "akg", "sennheiser", "zoom", "tascam", "edirol", "marantz", "nagra", "xlii", "xl2", "uxs", "uxpro", "dat", "dats", "adat", "minidisc", "cdr", "cdrs", "audience", "soundboard", "matrix", "broadcast", "fm", "mics", "etree"].contains(w) { return true }
        // "SA90", "MK4", "24bit", "96khz", "C60", "flac16"
        let digits = w.utf8.filter(\.isDigit).count, letters = string(Bytes(w.utf8.filter { !$0.isDigit }))
        return digits > 0 && ["sa", "sax", "ma", "mk", "km", "c", "bit", "khz", "k", "flac", "flacf", "mp", "d", "xl", "dr", "pcm", "r", "h"].contains(letters) && w.utf8.count < 8
    }
    static func isTechnical(_ w: String) -> Bool { formatWords.contains(w) || sourceKind(w) != nil }

    static func showOfDay(_ key: String) -> String? {
        let w = key.split(separator: " ")
        for (i, t) in w.enumerated() where i + 1 < w.count && w[i + 1] == "show" {
            if t == "1st" || t == "first" || t == "afternoon" { return "early" }
            if t == "2nd" || t == "second" || t == "evening" { return "late" }
        }
        for (i, t) in w.enumerated() where t == "early" || t == "late" || t == "matinee" {
            let next = i + 1 < w.count ? w[i + 1] : ""
            // "an early show of what they became", "too late show or no show", "a late set list change"
            if i + 2 < w.count, ["of", "or", "list", "lists", "closer", "opener", "times", "crowd", "business"].contains(w[i + 2]) || i > 0 && ["an", "a", "very", "too", "how", "that"].contains(w[i - 1]) && w.count > 6 { continue }
            if next == "show" || next == "set" || next == "performance" || w.count == 1 { return t == "late" ? "late" : "early" }
            if t == "matinee", i == 0 || w[i - 1] != "a" { return "early" }
        }
        return nil
    }

    /// `context`: folded band names other evidence already offered, with how they were written.
    /// `settled`: other names already say who played, so leftover words are not a band.
    /// "VOIVOD Mtl Spectrum 86-11-28": the band in capitals, the rest not.
    private static func partCapitals(_ s: String) -> String {
        let w = splitOn(" ", s)
        guard w.count > 1, find(" - ", in: Bytes(s.utf8)) == nil else { return s }
        func isShout(_ x: String) -> Bool { x.utf8.contains(where: \.isUpper) && !x.utf8.contains { $0.isLower || $0.isDigit || $0 >= 0x80 || $0 == 44 } }
        let n = w.prefix { isShout($0) || $0 == "&" }.count
        guard n > 0, n < w.count, w[..<n].contains(where: { $0.utf8.count > 3 }), w[n - 1] != "&", !["WITH", "LIVE"].contains(w[n - 1]) else { return s }
        let next = Bytes(w[n].utf8)
        guard next.count > 2, next[0].isUpper, next[1].isLower, next.allSatisfy(\.isLetter), !groupWords.contains(foldKey(w[n])), !isAboutCopy(w[..<n].map(foldKey)), !Gazetteer.isCity(w[..<n].joined(separator: " ")), !Gazetteer.isRoom(w[..<n].joined(separator: " ")) else { return s }
        return w[..<n].joined(separator: " ") + " - " + w[n...].joined(separator: " ")
    }

    /// "7_19_96 Newport Folk", "10:19:02 The Ark": a disk that takes no slash in a name wrote something else there.
    private static func slashed(_ s: String) -> String {
        guard s.utf8.contains(32) else { return s }
        var b = Bytes(s.utf8), i = 0
        while i < b.count {
            guard b[i].isDigit, i == 0 || !b[i - 1].isDigit && b[i - 1] != 95 && b[i - 1] != 58 else { i += 1; continue }
            var ends: [Int] = [], k = i
            while ends.count < 3 { let from = k; while k < b.count, b[k].isDigit { k += 1 }; guard k > from, k - from < 5 else { break }; ends.append(k); if ends.count < 3 { guard k < b.count, b[k] == 95 || b[k] == 58 && i == 0 else { break }; k += 1 } }
            if ends.count == 3, b[ends[0]] == b[ends[1]], ends[0] - i < 3, ends[1] - ends[0] < 4, [3, 5].contains(ends[2] - ends[1]), ends[2] == b.count || !b[ends[2]].isWord && b[ends[2]] != 95 { b[ends[0]] = 47; b[ends[1]] = 47; i = ends[2] } else { i = max(k, i + 1) }
        }
        return string(b)
    }

    static func parse(_ raw: String, context: [String: String] = [:], settled: Bool = false) -> NameFacts {
        var f = NameFacts()
        var s = dropGroupTag(dropCatalog(slashed(tidy(splitCamel(raw)))))
        s = dropLeadIn(afterCorrection(s))
        for m in ["an evening with ", "a night with ", "an acoustic evening with ", "the return of ", "peel session ", "peel sessions ", "bbc session ", "radio session "] where string(s.utf8.prefix(m.utf8.count).map(\.lower)) == m { s = string(s.utf8.dropFirst(m.utf8.count)) }
        // "Wire@Bottom Line"
        if case let at = splitOn("@", s), at.count == 2, at[0].utf8.last.map({ $0.isLetter }) ?? false, at[1].utf8.first.map({ $0.isLetter }) ?? false, s.utf8.contains(32) || s.utf8.contains(95), !at[1].utf8.contains(46) { s = at[0] + " @ " + at[1] }
        for m in [" -- ", " --- ", " ~ ", " • ", " · ", " // ", " ** "] { s = splitOn(m, s).joined(separator: " - ") }
        if !s.utf8.contains(32) {
            // "Some_Band-Live_At_Some_Hall-FM": underscores are blanks and hyphens part the fields.
            let flat = splitOn("_", s).joined(separator: " ")
            if s.utf8.filter({ $0 == 95 }).count >= 2, s.utf8.contains(45), find("_-_", in: Bytes(s.utf8)) == nil, leadingBand(flat, [:]).map({ !$0.name.utf8.contains(45) }) ?? true { s = partHyphens(s) }
            s = splitOn("_", s).joined(separator: " ")
        } else if s.utf8.contains(95) {
            // "Some Band_Some Hall 2006-04-18": the only marks between words that have blanks already
            let few = s.utf8.filter { $0 == 95 }.count <= 3 && find(" - ", in: Bytes(s.utf8)) == nil
            s = trim(splitOn("_", s).map { trim($0) }.filter { !$0.isEmpty }.joined(separator: few ? " - " : " "))
        }
        s = whoPlays(dropBrackets(s, &f))
        s = partCapitals(s)
        // "The 1975", "blink-182": the number is no date.
        var numbered: String?
        if let (name, used) = numberName(s) { numbered = name; s = trim(string(s.utf8.dropFirst(used)), "-_,") }
        let b = Bytes(s.utf8)
        var hits = DateScanner.scan(b)
        // "71-03 Paris Olympia": no month and no day is a 71.
        if hits.isEmpty, b.count > 7, b[0] >= 54, b[0].isDigit, b[1].isDigit, b[2] == 45, b[3].isDigit, b[4].isDigit, b[5] == 32, b[6].isUpper, case let m = Int(b[3] - 48) * 10 + Int(b[4] - 48), (1...12).contains(m) {
            hits = [DateHit(range: 0..<5, readings: [DateReading(date: ShowDate(1900 + Int(b[0] - 48) * 10 + Int(b[1] - 48), m), style: .named)])]
        }
        let best = hits.filter(\.isComplete).first ?? hits.filter { ($0.readings.first?.date.month) != nil }.first ?? hits.first { !$0.monthDay.isEmpty } ?? hits.first
        f.date = best
        f.otherDates = hits.filter { $0.range != best?.range }

        var pieces: [String] = []
        if let d = best {
            var head = Bytes(b[..<d.range.lowerBound]), tail = Bytes(b[d.range.upperBound...])
            // "(1972) 04-14 Tivoli": the year is part of the date, not of a name.
            for y in hits where y.isYearOnly && y.range != d.range {
                if y.range.upperBound <= head.count { for i in y.range { head[i] = 32 } }
                else if y.range.lowerBound >= d.range.upperBound { for i in y.range { tail[i - d.range.upperBound] = 32 } }
            }
            // Initials glued to the date: gd77-05-08, gd_1977-05-08
            var k = head.count
            while k > 0, head[k - 1] == 95 || head[k - 1] == 46 || head[k - 1] == 45 || head[k - 1] == 32 { k -= 1 }
            let glued = k == head.count
            var j = k
            while j > 0, head[j - 1].isLetter || head[j - 1].isDigit && glued || head[j - 1] == 38 { j -= 1 }
            let word = string(head[j..<k])
            if j < k, j == 0 || !head[j - 1].isWord {
                let known = Gazetteer.bands(initials: word)
                let lower = word.utf8.allSatisfy { $0.isLower || $0 == 38 || $0.isDigit }
                if glued || (j == 0 && !known.isEmpty && (lower || Gazetteer.band(word) == nil)), known.count > 0 || (lower && k - j <= 8 && j == 0) {
                    f.initials = word
                    if known.isEmpty, let c = context.first(where: { initialsMatch(word, $0.key) }) { f.bands = [c.value] }
                    else { f.bands = known; f.fromInitials = true }
                    head = Bytes(head[..<j])
                    if !tail.contains(32) { etree(tail, &f); tail = [] }
                    else if let sp = tail.firstIndex(of: 32), tail.first == 46 { etree(Bytes(tail[..<sp]), &f); tail = Bytes(tail[sp...]) }
                }
            }
            pieces = headSegments(dropDay(string(head), front: false, names: d.weekdayConflict)) + ["\u{1}"] + segments(dropDay(string(tail), front: true))
        } else { pieces = segments(s) }
        if let numbered { pieces.insert(numbered, at: 0) }
        classify(pieces, context, settled, &f)
        return f
    }

    private static func numberName(_ s: String) -> (String, Int)? {
        let b = Bytes(s.utf8)
        // Up to three words can make such a name.
        var end = 0, best: (String, Int)?
        for _ in 0..<4 {
            while end < b.count, b[end] == 32 { end += 1 }
            while end < b.count, b[end] != 32 { end += 1 }
            let k = foldKey(string(b[..<end]))
            if let n = Gazetteer.numberNames[k] { best = (n, end) }
            if end == b.count { break }
        }
        return best
    }

    /// "Marlow Pines plays the music of Pink Floyd": the first is on stage, the second is not.
    static func whoPlays(_ s: String) -> String {
        guard Gazetteer.band(s) == nil else { return s }
        let b = Bytes(s.utf8), l = b.map(\.lower)
        for m in [" presents: ", " presents ", " proudly present ", " performed by ", " as played by "] { if let i = find(m, in: l), b.count - i - m.utf8.count > 2 {
            let tail = words(string(b[(i + m.utf8.count)...]))
            // "Warren Haynes Presents: The 16th Annual Christmas Jam"
            if m.hasPrefix(" pre"), Gazetteer.band(string(b[..<i])) != nil || tail.contains(where: { ["annual", "festival", "fest", "benefit", "weekend"].contains($0) }) { return string(b[..<i]) }
            return string(b[(i + m.utf8.count)...])
        } }
        for m in [" plays the ", " play the ", " playing the ", " performs ", " performing ", " perform ", " plays ", " play ", " playing ", " covers ", " covering ", " does ", " a tribute to ", " tribute to ", " - tribute to ", " the music of "] {
            guard let i = find(m, in: l), i > 2 else { continue }
            // "Zappa Plays Zappa" is a name.
            if let (_, n) = Gazetteer.bandPrefix(words(s)), n > words(string(b[..<i])).count { return s }
            let head = trim(string(b[..<i]), " -:,("), rest = trim(string(b[(i + m.utf8.count)...]))
            let w = words(rest)
            // Ordinary words need a band, or its music, behind them.
            let plain = [" plays ", " play ", " playing ", " covers ", " does ", " perform ", " plays the ", " play the ", " playing the ", " performs ", " performing ", " covering "].contains(m)
            if plain, Gazetteer.bandPrefix(w) == nil, !w.prefix(3).contains(where: { ["music", "songs", "album", "tribute"].contains($0) }) { continue }
            guard !head.isEmpty, DateScanner.scan(head).isEmpty || head.utf8.count > 12 else { continue }
            // The night and the room come after the music: keep them.
            var tail = Bytes(rest.utf8)
            if let d = DateScanner.scan(tail).first { tail = Bytes(tail[d.range.lowerBound...]) }
            else if let c = find(" - ", in: tail) { tail = Bytes(tail[c...]) } else { tail = [] }
            return head + (tail.isEmpty ? "" : " " + string(tail))
        }
        return s
    }

    /// Hyphens become separators except inside numbers.
    static func partHyphens(_ s: String) -> String {
        let b = Bytes(s.utf8)
        var out = Bytes()
        for (i, c) in b.enumerated() {
            if c == 45, !(i > 0 && b[i - 1].isDigit && i + 1 < b.count && b[i + 1].isDigit) { out += [32, 45, 32] } else { out.append(c) }
        }
        return string(out)
    }

    /// "#047 Minutemen", "015 Et Cetera - …": the number on the box
    private static func dropCatalog(_ s: String) -> String {
        let b = Bytes(s.utf8), hash = b.first == 35
        var i = hash ? 1 : 0
        while i < b.count, b[i].isDigit { i += 1 }
        let n = i - (hash ? 1 : 0)
        guard hash ? n > 0 && n < 5 : n == 3 && b[0] == 48, i < b.count, [32, 46, 45, 95, 41].contains(b[i]) else { return s }
        while i < b.count, [32, 46, 45, 95, 41].contains(b[i]) { i += 1 }
        guard i < b.count, b[i].isLetter || b[i] >= 0x80 else { return s }
        return string(b[i...])
    }

    /// "Band-Live_In_Town-FM-2003-GROUP": the last bit signs the copy.
    private static func dropGroupTag(_ s: String) -> String {
        let p = s.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        guard p.count >= 3, !s.utf8.contains(32) || s.utf8.contains(95), let last = p.last, last.utf8.count >= 2, last.utf8.count <= 14, last.utf8.contains(where: \.isLetter) else { return s }
        let before = foldKey(p[p.count - 2]).split(separator: " ").last.map(String.init) ?? ""
        guard !last.utf8.contains(where: { $0 == 32 || $0 == 95 || $0 == 46 }), before.utf8.allSatisfy(\.isDigit) ? s.utf8.contains(95) && !last.utf8.contains(where: \.isLower) : isTechnical(before),
              Gazetteer.region(last) == nil, !Gazetteer.isCity(last), !isTechnical(foldKey(last)), part(last) == nil else { return s }
        return p.dropLast().joined(separator: "-")
    }

    /// "This is a recording of Some Band at …"
    private static func dropLeadIn(_ s: String) -> String {
        var b = Bytes(s.utf8)
        for m in ["this is ", "here is ", "here's ", "a ", "an ", "my ", "the ", "live ", "audience ", "soundboard ", "aud ", "sbd "] {
            let l = b.map(\.lower)
            // Small words only count on the way to "recording of".
            guard l.starts(with: Bytes(m.utf8)), m.hasPrefix("this") || m.hasPrefix("here") || (find("recording of ", in: l) ?? 99) < 40 else { continue }
            b = Bytes(b[m.utf8.count...])
        }
        let l = b.map(\.lower)
        for m in ["recording of ", "tape of ", "bootleg of ", "set by "] { if let i = find(m, in: l), i < 24, b.count - i - m.utf8.count > 3 { return string(b[(i + m.utf8.count)...]) } }
        return string(b)
    }

    /// People think aloud: "Wilco... just kidding: Mike Watt", "Garaj Mahal? no, New Monsoon? -- it's LITTLE WOMEN".
    static func afterCorrection(_ s: String) -> String {
        let l = Bytes(s.utf8).map(\.lower)
        var cut = 0
        for m in ["just kidding", "i mean ", "scratch that", "correction:", "-- it's ", "- it's ", "? no - ", "? no, ", "? no -- ", "? -- no: ", "? nope, ", "? no: ", "no wait", "oops, "] {
            var from = 0
            while let i = find(m, in: Bytes(l[from...])) { from += i + m.utf8.count; cut = max(cut, from) }
        }
        guard cut > 0, cut < l.count else { return s }
        if let i = find("this is ", in: Bytes(l[cut...])) { cut += i + 8 }
        let rest = trim(string(Bytes(s.utf8)[cut...]), " ,:-.")
        return rest.utf8.contains(where: \.isWord) ? rest : s
    }

    /// Takes the weekday and words like "night" away from beside a date.
    private static func dropDay(_ s: String, front: Bool, names: Bool = false) -> String {
        var w = s.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        while let e = front ? w.first : w.last {
            let k = foldKey(e)
            let hour = k.utf8.contains(where: \.isDigit) && (k.hasSuffix("pm") || k.hasSuffix("am") || e.contains(":") && !(front && w.count > 1 && foldKey(w[1]) == "club"))
            guard DateScanner.isDayName(k) || ["night", "nite", "evening", "afternoon", "on"].contains(k) || hour || (k.isEmpty && w.count > 1) else { break }
            // "Black Friday 2004-05-06", and that was a Thursday: a name.
            if names, w.count > 1, DateScanner.isDayName(k), Gazetteer.band(w.dropLast().joined(separator: " ")) == nil { break }
            // "1987-10-17 night heron"
            if front, w.count > 1, ["night", "nite", "evening", "afternoon"].contains(k), case let rest = w.dropFirst().joined(separator: " "), PlaceParser.parse(rest).strength == 0, !["of", "one", "two", "three", "show", "set"].contains(foldKey(w[1])), w[1].utf8.first?.isLetter == true { break }
            if front { w.removeFirst() } else { w.removeLast() }
        }
        return w.joined(separator: " ")
    }

    /// Do these initials fit a band name? "umph" / "Umphrey's McGee", "gsb" / "Greensky Bluegrass".
    static func initialsMatch(_ word: String, _ key: String) -> Bool {
        let w = Bytes(foldKey(word).utf8)
        guard w.count >= 2 else { return false }
        let all = key.split(separator: " ")
        let main = all.filter { $0 != "the" && $0 != "and" && $0 != "of" }
        let run = Bytes(main.joined().utf8)
        if run.starts(with: w), w.count >= 3 || main.count == 1 { return true }
        // "SCI" for the Silver Creek Inn Band
        if let l = main.last, main.count > 2, ["band", "trio", "quartet", "group", "orchestra", "ensemble", "project"].contains(l), w == main.dropLast().compactMap(\.utf8.first) { return true }
        return w == main.compactMap(\.utf8.first) || w == all.compactMap(\.utf8.first)
    }

    /// The dotted fields after an old-style name: .sbd.hicks.4982.sbeok.shnf
    private static func etree(_ tail: Bytes, _ f: inout NameFacts) {
        for t in tail.split(whereSeparator: { !$0.isWord }).map({ foldKey(string($0)) }) {
            if t.utf8.allSatisfy(\.isDigit) { if t.utf8.count >= 3, t.utf8.count <= 6, f.shnid == nil, !formatWords.contains(t) { f.shnid = t } }
            else if t.hasPrefix("shnid"), Int(t.dropFirst(5)) != nil { f.shnid = String(t.dropFirst(5)) }
            else if let k = sourceKind(t), f.kind == .unknown { f.kind = k }
            else if t == "early" || t == "late" { f.showOfDay = t }
        }
    }

    private static func dropBrackets(_ s: String, _ f: inout NameFacts) -> String {
        let b = Bytes(s.utf8)
        var out = Bytes(), i = 0
        while i < b.count {
            let c = b[i]
            if c == 40 || c == 91 || c == 123 {
                let close: UInt8 = c == 40 ? 41 : c == 91 ? 93 : 125
                if let e = b[i...].firstIndex(of: close) {
                    let inner = string(b[(i + 1)..<e]), k = foldKey(inner), w = k.split(separator: " ").map(String.init)
                    if let d = showOfDay(k) { f.showOfDay = d; if w.count < 5 { out.append(32); i = e + 1; continue } }
                    let hasDate = DateScanner.scan(inner).contains { $0.isComplete || $0.isYearOnly }
                    // "(no audience)", "(3rd gen)", "(w/ opener)", "(ottima)": a remark in small letters about anything but the place
                    let sure = PlaceParser.parse(inner)
                    if !hasDate, !sure.knownVenue, !sure.knownCity, Gazetteer.band(inner) == nil, isAboutCopy(w) || ((w.count > 1 || w.count == 1 && e == b.count - 1 && b[..<i].allSatisfy { $0 != 40 }) && !inner.utf8.contains(where: \.isUpper) && s.utf8.contains(where: \.isUpper) && sure.strength < 2) {
                        for t in w { if let k = sourceKind(t), f.kind == .unknown { f.kind = k } }
                        out.append(32); i = e + 1; continue
                    }
                    if w.first == "shnid", w.count > 1 { f.shnid = w[1]; i = e + 1; continue }
                    if !hasDate, w.allSatisfy({ isTechnical($0) || $0.utf8.allSatisfy(\.isDigit) }) || (c != 40 && !hasDate && PlaceParser.parse(inner).strength < 2 && Gazetteer.band(inner) == nil) {
                        for t in w { if let k = sourceKind(t), f.kind == .unknown { f.kind = k }; if t.utf8.count >= 4, t.utf8.count <= 6, t.utf8.allSatisfy(\.isDigit), !formatWords.contains(t) { f.shnid = f.shnid ?? t } }
                        out.append(32); i = e + 1; continue
                    }
                    if hasDate || c != 40 {
                        let edge = Bytes(w.count > 1 && !DateScanner.scan(inner).contains(where: { $0.range.lowerBound == 0 && $0.range.upperBound == inner.utf8.count }) ? " - ".utf8 : " ".utf8)
                        out += edge; out.append(contentsOf: b[(i + 1)..<e]); out += edge; i = e + 1; continue
                    }
                }
            }
            out.append(c); i += 1
        }
        return tidy(string(out))
    }

    /// Before a date: "AC-DC" and "Marlow-Pines" are one name, "Wilco-Metro" is two.
    private static func headSegments(_ s: String) -> [String] {
        let p = segments(s)
        guard !s.utf8.contains(32), s.utf8.contains(45), p.count > 1, p.count < 6 else { return p }
        if let b = Gazetteer.band(s) { return [b.name] }
        guard s.utf8.contains(where: \.isUpper), Gazetteer.band(p[0]) == nil, p.allSatisfy({ PlaceParser.parse($0).strength == 0 && !isTechnical(foldKey($0)) && !$0.utf8.contains(where: \.isDigit) }) else { return p }
        return [p.contains { $0.utf8.count <= 3 } && p.count == 2 ? p.joined(separator: "-") : p.joined(separator: " ")]
    }

    static func segments(_ s: String) -> [String] {
        var b = Bytes(s.utf8)
        if !b.contains(32) {
            b = b.map { $0 == 46 ? 32 : $0 }
            // "some-band-late-night": a name typed without blanks
            if b.filter({ $0 == 45 }).count >= 3, !b.contains(where: { $0.isDigit || $0.isUpper || $0 == 32 }) { return [string(b.map { $0 == 45 ? 32 : $0 })] }
            if b.filter({ $0 == 45 }).count > 0 { return string(b).split(separator: "-").map { trim(String($0), ",_.:") }.filter { !$0.isEmpty } }
        }
        var out: [String] = [], cur = Bytes(), i = 0
        func flush() { let t = trim(string(cur), ",-_.:~"); if !t.isEmpty { out.append(t) }; cur.removeAll() }
        var depth = 0
        while i < b.count {
            if b[i] == 40 { depth += 1 } else if b[i] == 41 { depth = max(0, depth - 1) }
            if depth > 0, b[i...].contains(41) { cur.append(b[i]); i += 1; continue }
            if b[i] == 32, i + 2 < b.count, b[i + 2] == 32 || b[i + 1] == 64, [45, 124, 126, 58, 42, 47].contains(b[i + 1]) || b[i + 1] == 64 {
                flush()
                if b[i + 1] == 64 { cur = Bytes("@ ".utf8) }
                i += b[i + 2] == 32 ? 3 : 2; continue
            }
            if b[i] == 124 { flush(); i += 1; continue }
            if b[i] == 58, i + 1 < b.count, b[i + 1] == 32 { flush(); i += 2; continue }
            cur.append(b[i]); i += 1
        }
        flush()
        return out
    }

    private static func dropTechnicalTail(_ seg: String, _ f: inout NameFacts) -> String {
        var w = seg.split(separator: " ").map(String.init)
        while let last = w.last {
            let k = foldKey(last)
            let parts = k.split(separator: " ").map(String.init)
            // "Pier 48", "Studio 44"
            if w.count == 2 || w.count == 3 && foldKey(w[0]) == "the", ["pier", "studio", "club", "room", "route", "bar", "cafe"].contains(foldKey(w[w.count - 2])), k.utf8.allSatisfy(\.isDigit) { break }
            guard k.isEmpty || (isTechnical(k) && !(k == "board" || k == "radio" || k == "bbc" || k == "stream" || k == "complete" || k == "official" || k == "silver" || k == "seed")) || (parts.count > 1 && parts.allSatisfy(isTechnical)) else { break }
            for p in parts { if let s = sourceKind(p), f.kind == .unknown { f.kind = s } }
            w.removeLast()
        }
        if w.count >= 2, foldKey(w[w.count - 2]) == "shnid", Int(w[w.count - 1]) != nil { f.shnid = w[w.count - 1]; w.removeLast(2) }
        return w.joined(separator: " ")
    }

    private static let ensembleWords: Set<String> = ["band", "trio", "quartet", "quintet", "sextet", "septet", "octet", "orchestra", "ensemble", "duo"]
    /// "Iron Lark (opening for Wilco)", "Tess Calloway, solo acoustic": who, without how or with whom.
    static func whoOnly(_ s: String) -> String {
        guard Gazetteer.band(s) == nil else { return s }
        // Группа "Кино", "Gruppe Rabenholz": the word for a band, then its name
        for m in ["группа ", "Группа ", "ГРУППА ", "группа: ", "Gruppe ", "Groupe ", "Gruppo ", "Grupo ", "Zespół ", "Skupina "] where s.hasPrefix(m) && s.utf8.count > m.utf8.count + 2 {
            let r = string(s.utf8.dropFirst(m.utf8.count)), bare = trim(r, "\"“”«»„")
            // A Spanish "Grupo Niche" keeps its first word; quotes say the name starts after it.
            if bare != r || !m.hasPrefix("Grup") || m == "Gruppe " { return whoOnly(bare) }
        }
        var b = Bytes((firstPlayer(s) ?? s).utf8)
        let l = b.map(\.lower)
        for m in [" (", " [", " plays ", " performs ", " spielt ", " opening for ", " opens for ", " supporting ", " w/ ", " with special guest", " with guest", " featuring ", " feat. ", " feat ", " ft. ", ", from ", ", solo", ", acoustic", ", live", " - solo", " - acoustic", " - live"] {
            if let i = find(m, in: l), i > 1, i < b.count { b = Bytes(b[..<i]) }
        }
        var w = string(b).split(separator: " ").map(String.init)
        while w.count > 2, let e = w.last, ["solo", "acoustic", "unplugged", "live"].contains(foldKey(e)) { w.removeLast() }
        // "AVAIL hometown show"
        while w.count > 1, let e = w.last.map(foldKey), ["show", "gig", "hometown", "homecoming"].contains(e), e != "show" || ["hometown", "homecoming", "reunion", "farewell", "last", "first", "secret", "entire", "whole", "full"].contains(foldKey(w[w.count - 2])) { w.removeLast() }
        return trim(w.joined(separator: " "), " ,-:")
    }

    /// "Sonny Rollins" of "Sonny Rollins, ts" and "Dexter Gordon, tenor; Cedar Walton, piano": the leader comes first.
    static func firstPlayer(_ s: String) -> String? {
        guard let first = s.split(separator: ";").first.map(String.init), let c = splitOn(", ", first).first, c != first else { return nil }
        let w = words(string(first.utf8.dropFirst(c.utf8.count + 2))), more: Set<String> = ["ts", "as", "bs", "ss", "tp", "tb", "p", "pno", "pn", "fl", "cl", "bcl", "bcl", "dr", "tenor", "alto", "soprano", "baritone", "leader"]
        guard c.utf8.contains(32), !w.isEmpty, w.count < 6, w.allSatisfy({ instruments.contains($0) || playing.contains($0) || more.contains($0) }) else { return nil }
        return trim(c)
    }

    /// "wednesday (the band, not the day)"
    static func sworn(_ s: String) -> String? {
        let b = Bytes(s.utf8)
        guard let o = b.firstIndex(of: 40), o > 1, let c = b[o...].firstIndex(of: 41) else { return nil }
        let w = words(string(b[(o + 1)..<c]))
        guard w.count <= 8, let i = w.firstIndex(of: "band"), i <= 1, w[0] == "the" || i == 0, !w.contains(where: { ["from", "with", "minus", "intro", "intros", "member", "members"].contains($0) }) else { return nil }
        return trim(string(b[..<o]))
    }

    /// "Side Doors, The", "Dylan, Bob": names filed under their last part. Unknown people stay as written.
    static func unturned(_ s: String) -> String {
        let p = splitOn(", ", s)
        guard p.count == 2, !p[0].isEmpty, !p[1].isEmpty else { return s }
        let turned = p[1] + " " + p[0]
        // "Tips, NOLA"
        if !p[1].utf8.contains(where: \.isLower), p[0].utf8.contains(where: \.isLower) { return s }
        if ["the", "los", "las", "les", "die"].contains(foldKey(p[1])) { return turned }
        if let b = Gazetteer.band(turned), !b.isCommonWord { return b.name }
        return p.allSatisfy { !$0.utf8.contains(where: { $0 == 32 || $0 == 46 || $0.isDigit }) && $0.utf8.first?.isUpper == true } && Gazetteer.region(p[1]) == nil && !Gazetteer.isCity(p[1]) && !Gazetteer.isCity(p[0]) ? turned : s
    }

    private static let instruments: Set<String> = ["guitar", "guitars", "bass", "drums", "drum", "percussion", "keys", "keyboard", "keyboards", "piano", "organ", "hammond", "b3", "vocals", "vocal", "vox", "voice", "sax", "saxophone", "saxophones", "trumpet", "trombone", "horns", "flute", "fiddle", "violin", "viola", "cello", "banjo", "mandolin", "dobro", "harmonica", "harp", "pedal", "steel", "slide", "synth", "synthesizer",
        "turntables", "congas", "vibes", "vibraphone", "clarinet", "accordion", "washboard", "ukulele", "tuba", "gtr", "gtrs", "vcls", "perc", "voc", "dr", "bs", "kb", "g", "b", "d", "k", "v"]
    private static let playing: Set<String> = ["lead", "rhythm", "acoustic", "electric", "upright", "double", "backing", "and", "tenor", "alto", "baritone", "soprano", "12", "string", "lap", "pedal", "background", "harmony", "other", "tenor"]
    /// "Mike Gordon - bass, vocals", "John Medeski: keys", "Jon Fishman (drums)": one of the players.
    static func isPlayer(_ s: String) -> Bool {
        let b = Bytes(s.utf8)
        for m in [" - ", ": ", " (", " -- ", " on ", ", ", "-"] {
            guard let i = find(m, in: b), i > 1 else { continue }
            let w = words(string(b[(i + m.utf8.count)...]))
            if w.contains(where: { instruments.contains($0) }), w.allSatisfy({ instruments.contains($0) || playing.contains($0) }) { return true }
        }
        // "Ada Marsh cello, Bo Lind drums", "Ada Marsh ... cello"
        let t = s.split(whereSeparator: { " ,/=.;&".contains($0) }).map(String.init)
        guard let first = t.firstIndex(where: { instruments.contains(foldKey($0)) && $0.utf8.count > 2 && $0.utf8.first?.isLower == true }), first >= 2 else { return false }
        let rest = t[first...].filter { $0.utf8.first?.isLower == true }
        return t[..<first].allSatisfy { $0.utf8.first?.isLower == false } && rest.allSatisfy { instruments.contains($0) || playing.contains($0) }
    }

    /// "Grateful Dead cover band", "The Ultimate Led Zeppelin Experience": what an act does, under its name.
    static func isAboutAct(_ s: String) -> Bool {
        let w = words(s)
        guard w.count > 2, w.count < 12, w.contains(where: { ["tribute", "cover", "covers", "experience", "music", "covering"].contains($0) }) else { return false }
        return w.indices.contains { Gazetteer.bandPrefix(Array(w[$0...])).map { !$0.0.isCommonWord } ?? false }
    }

    static func dropDoctor(_ s: String) -> String { let w = s.split(separator: " "); return w.count > 2 && (w[0] == "Dr." || w[0] == "Dr") ? w.dropFirst().joined(separator: " ") : s }

    private static let eventWords: Set<String> = ["new", "years", "year", "eve", "nye", "halloween", "christmas", "xmas", "birthday", "thanksgiving", "spring", "summer", "fall", "winter", "tour", "run", "show", "shows", "weekend", "opener", "finale", "bash", "reunion", "taping", "bootleg", "live", "set", "s", "late", "early", "night", "nite", "evening", "afternoon", "complete", "full", "entire"]
    private static let namesTribute: Set<String> = ["tribute", "experience", "project", "revival", "legacy", "allstars", "celebration", "family"]
    static let groupWords: Set<String> = ["tribute", "project", "experience", "revival", "family", "band", "brothers", "trio", "quartet", "quintet", "orchestra", "ensemble", "group", "all", "allstars", "and", "with", "feat", "friends", "sisters", "duo", "revue", "jr", "ii"]

    /// "Free Trade Hall", "Boston Garden", "High Sierra Music Festival": the room's name begins like a band's.
    private static func isRoomName(_ seg: String, _ rest: String) -> Bool {
        let p = PlaceParser.parse(seg)
        if p.knownVenue, let v = p.place.venue, foldKey(v).hasPrefix(foldKey(String(seg.split(separator: " ")[0]))) || Gazetteer.venue(splitOn(",", seg)[0]) != nil { return true }
        let w = splitOn(",", rest)[0].split(separator: " ").map { foldKey(String($0)) }
        guard let a = w.first, w.count <= 4 else { return false }
        return Gazetteer.hasVenueWord([a]) && !["house", "music", "station", "town", "union", "green", "session", "sessions", "shop"].contains(a) && (w.count == 1 || Gazetteer.hasVenueWord([w[w.count - 1]]) || Gazetteer.isCity(w.dropFirst().joined(separator: " ")))
            || (["music", "bluegrass", "folk", "jazz", "blues"].contains(a) && w.count > 1 && ["festival", "fest", "hall"].contains(w[1]))
    }

    private static func beforeOnly(_ pieces: [String]) -> String? { pieces.firstIndex(of: "\u{1}") == 1 ? pieces[0] : nil }

    private static func classify(_ pieces: [String], _ context: [String: String], _ settled: Bool, _ f: inout NameFacts) {
        let hasDateMark = pieces.contains("\u{1}")
        // "2007-05-19 Dana & Pat, Caffe Lena": with the date in front, the rest reads like a name of its own.
        let dateFirst = pieces.first == "\u{1}"
        var beforeDate = hasDateMark
        var placeParts: [String] = [], unknown: [(text: String, before: Bool)] = []
        func takeBand(_ s: String) -> Bool {
            // "Marley, Bob"
            let ends = splitOn(", ", s)
            if ends.count == 2, let b = Gazetteer.band(ends[1] + " " + ends[0]), !b.isCommonWord { f.bands = [b.name]; f.fromInitials = false; return true }
            let k = Gazetteer.bandKey(s)
            // "Mano Negra, Caracas" where the folder said "Mano Negra Caracas": the comma knows better.
            if ends.count == 2, let c = context[k], !c.utf8.contains(44), Gazetteer.band(c) == nil, !["the", "and", "his", "los", "las"].contains(words(ends[1]).first ?? ""), !words(ends[1]).contains("and") {
                if let b = Gazetteer.band(ends[0]) { f.bands = [b.name]; f.fromInitials = false } else { f.bandGuess = ends[0] }
                placeParts.append(ends[1]); return true
            }
            if let c = context[k] { f.bands = [c]; f.fromInitials = false; return true }
            // "dead 5-8-77" could be the Dead of any year.
            if foldKey(s) == "dead" { f.bands = ["Grateful Dead", "The Dead"]; f.fromInitials = false; return true }
            guard let b = Gazetteer.band(s) ?? Gazetteer.band(unturned(s)) ?? Gazetteer.misspelled(s) else { return false }
            // "Live", "Cake", "Yes": a plain word in front of something else is only that word.
            f.bands = [b.name]; f.fromInitials = false
            if Gazetteer.isLetters(s, for: b.name) { f.fromInitials = true; f.initials = f.initials ?? foldKey(s) }
            return true
        }
        for p in pieces {
            if p == "\u{1}" { beforeDate = false; continue }
            let p0 = p
            var seg = p
            let k0 = foldKey(seg)
            if let d = showOfDay(k0) {
                f.showOfDay = d
                let w = k0.split(separator: " ")
                if w.count <= 2 { continue }
                seg = removeWords(seg, ["early show", "late show", "early performance", "late performance", "early set", "late set"])
            }
            seg = trim(dropTechnicalTail(seg, &f), ",-_.:~")
            // "The Bottom Line 11-2-79 w Hank Marlin"
            if f.bands.isEmpty, unknown.isEmpty, !settled, hasDateMark, !beforeDate, !dateFirst { for m in ["w ", "w/ ", "with "] where seg.hasPrefix(m) && seg.utf8.count > m.utf8.count + 3 && !isAboutCopy(Array(words(seg).dropFirst())) { seg = string(seg.utf8.dropFirst(m.utf8.count)) } }
            if seg.isEmpty { continue }
            if let q = part(seg), q.stem.isEmpty { continue }
            if seg.hasPrefix("@ ") { placeParts.append(String(seg.dropFirst(2))); f.saysLive = true; continue }
            seg = dropLiveWords(seg, &f)
            if seg.isEmpty { continue }
            // "… w filler": extra songs, not a room
            for m in [" w filler", " w/ filler", " with filler", " plus filler", " + filler", " and filler", " w/filler"] where string(seg.utf8.map(\.lower)).hasSuffix(m) { seg = string(seg.utf8.dropLast(m.utf8.count)) }
            if ["w filler", "w/ filler", "w/filler", "with filler", "+ filler", "plus filler", "filler"].contains(string(seg.utf8.map(\.lower))) { continue }
            // Words wholly in brackets add to a name; they aren't one.
            if seg.hasPrefix("("), seg.hasSuffix(")"), PlaceParser.parse(seg).strength < 2 { continue }
            let k = foldKey(seg)
            if k.isEmpty || DateScanner.isFullDayName(k) || pieces.count > 1 && f.date == nil && DateScanner.isDayName(k) && k.utf8.count > 2 { continue }
            for m in ["best of ", "the best of ", "very best of "] where k.hasPrefix(m) && !Bytes(seg.utf8).contains(46) { seg = seg.split(separator: " ").dropFirst(m.split(separator: " ").count).joined(separator: " ") }
            if k == "live" || k == "unknown" || k == "unknown artist" || k == "various" || k == "bootlegs" || k == "live shows" || k == "shows" { if k == "live" { f.saysLive = true }; continue }
            if k.hasPrefix("shnid"), let id = k.split(whereSeparator: { !$0.isNumber }).first { f.shnid = String(id); continue }
            if k.utf8.allSatisfy({ $0.isDigit || $0 == 32 }) {
                if k.utf8.count >= 4, k.utf8.count <= 6, !beforeDate, f.shnid == nil { f.shnid = k }
                // "311 - 3-11-2004 New Orleans Arena"
                if k.utf8.count == 3, k.utf8.first != 48, unknown.isEmpty, placeParts.isEmpty, f.bands.isEmpty, beforeDate, !settled { unknown.append((seg, true)) }
                continue
            }
            // "2004-05-06 Boston": behind the date it is the town, unless the town is given too.
            if !beforeDate, dateFirst, Gazetteer.isCity(seg), context[Gazetteer.bandKey(seg)] == nil, !pieces.contains(where: { $0 != p && $0 != "\u{1}" && PlaceParser.parse($0).place.city != nil }) { placeParts.append(seg); continue }
            if f.bands.isEmpty, placeParts.isEmpty, takeBand(seg) { continue }
            // "… Live at the Fillmore"
            if let (left, right) = splitLive(seg) {
                f.saysLive = true
                if !left.isEmpty, f.bands.isEmpty, !takeBand(left) { f.bandGuess = f.bandGuess ?? left }
                placeParts.append(right); continue
            }
            // "Grateful Dead Barton Hall": a known name with the room right behind it
            if f.bands.isEmpty, placeParts.isEmpty, let (rest, name, common) = leadingBand(seg, context), !isRoomName(seg, rest) {
                var rest = rest, name = name
                // "The Beatles tribute band Yesterday's Gone": who it is comes last.
                if let t = words(rest).first, t == "tribute" || t == "cover", let w = Optional(rest.split(separator: " ").map(String.init)), w.count > 2, ["band", "act", "group"].contains(foldKey(w[1])) { f.bandGuess = w[2...].joined(separator: " "); continue }
                // "Love and Rockets" is one band, "Wilco & Son Volt" two.
                // "Doc & Merle Watson" where the folder only said "doc and merle"
                if pieces.count == 1, f.date == nil, Gazetteer.band(name) == nil, !seg.utf8.contains(44), PlaceParser.parse(rest).strength == 0, rest.split(separator: " ").count < 4, rest.split(separator: " ").allSatisfy({ $0.utf8.first?.isUpper == true && $0.utf8.contains(where: \.isLower) && !$0.utf8.contains(where: \.isDigit) }), !words(rest).contains(where: { eventWords.contains($0) || isTechnical($0) }) { f.bands = [seg]; f.fromInitials = false; continue }
                let joined = splitOn(" ", seg).firstIndex { ["&", "+", "and", "And", "AND"].contains($0) }
                if let joined, joined == seg.split(separator: " ").count - rest.split(separator: " ").count, let tail = Optional(splitOn(" ", seg)[(joined + 1)...].joined(separator: " ")) {
                    // "John Prine and Steve Goodman, Caffe Lena"
                    if let c = splitOn(", ", tail).first, c != tail, PlaceParser.parse(c).strength == 0, c.utf8.first?.isUpper == true {
                        let who = string(seg.utf8.dropLast(tail.utf8.count - c.utf8.count))
                        if let b = Gazetteer.band(who) { f.bands = [b.name] } else { f.bandGuess = who }
                        placeParts.append(string(tail.utf8.dropFirst(c.utf8.count + 2))); continue
                    }
                    if let o = Gazetteer.band(tail), !o.isCommonWord, !Facts.related(o.name, name) { f.bandGuess = seg; f.isBill = true; continue }
                    if common, Gazetteer.band(name)?.isCommonWord == true, PlaceParser.parse(tail).strength == 0 { unknown.append((seg, true)); continue }
                    // "Bob Weir & Rob Wasserman": a pair is not the one of them we know.
                    if tail.utf8.first?.isUpper == true, PlaceParser.parse(tail).strength == 0 { f.bands = [seg]; f.fromInitials = false; continue }
                }
                // "Some Trio", "X & the Ys": the known name goes on
                let more = rest.split(separator: " ").map(String.init), k = more.map(foldKey)
                if k[0] == "and", k.count > 2, ["the", "his", "her"].contains(k[1]) || k.count > 3 && false, PlaceParser.parse(more[1...].joined(separator: " ")).strength == 0 {
                    f.bands = [dropDoctor(name + " " + rest)]; f.fromInitials = false; continue
                }
                if ["and", "with", "w", "feat", "featuring", "ft", "plus"].contains(k[0]), PlaceParser.parse(rest).strength < 3 { f.bands = [name]; f.fromInitials = false; continue }
                if let g = k.prefix(3).firstIndex(where: { ensembleWords.contains($0) }), !k[..<g].contains(where: { $0.isEmpty || Gazetteer.isCity($0) }), g + 1 >= k.count || !Gazetteer.hasVenueWord([k[g + 1]]) {
                    name = seg.split(separator: " ").prefix(seg.split(separator: " ").count - more.count + g + 1).joined(separator: " ")
                    rest = more[(g + 1)...].joined(separator: " ")
                    if rest.isEmpty || rest.utf8.first == 34 || rest.utf8.first == 40 { f.bands = [name]; f.fromInitials = false; continue }
                }
                let p = PlaceParser.parse(rest), extra = words(rest)
                // "Goose Creek Symphony", "Pink Floyd Experience": more name, not a room, when the room stands elsewhere or nothing asks for one.
                if context[Gazetteer.bandKey(name)] == nil || !settled, p.strength == 0, !extra.isEmpty, !extra.contains(where: { eventWords.contains($0) || isTechnical($0) || $0.utf8.allSatisfy(\.isDigit) }), rest.utf8.contains(where: \.isUpper) || !seg.utf8.contains(where: \.isUpper), rest.utf8.first.map({ $0.isLetter }) ?? false,
                   extra.contains(where: { namesTribute.contains($0) }) || common && (f.date == nil && pieces.count == 1 || pieces.contains { $0 != "\u{1}" && $0 != p0 && PlaceParser.parse($0).strength >= 2 }) { unknown.append((seg, true)); continue }
                if extra.allSatisfy({ eventWords.contains($0) || DateScanner.isFullDayName($0) }) { f.bands = [name]; f.fromInitials = false; continue }
                if common, p.strength < 3, extra.count <= 2, let b = Gazetteer.band(name), !b.isCommonWord, name.utf8.count >= 5, !extra.contains(where: { groupWords.contains($0) }), rest.utf8.first?.isDigit != true {
                    f.bands = [name]; f.fromInitials = false
                    if p.strength > 0 { placeParts.append(rest) } else { f.unplaced.append(rest) }
                    continue
                }
                if !common || p.strength >= 3 {
                    f.bands = [name]; f.fromInitials = false
                    if p.strength > 0 || !f.bands.isEmpty { placeParts.append(rest) }
                    continue
                }
            }
            // "Bill Evans Trio Village Vanguard": a room or town we know at the end of a name we don't
            if !settled, f.bands.isEmpty, placeParts.isEmpty, unknown.isEmpty, let (name, room) = peelPlace(seg, towns: f.date != nil && pieces.filter { $0 != "\u{1}" }.count == 1) {
                // "calexico pete ruskin's tucson": a band we know, a room we don't and its town
                if let (more, who, common) = leadingBand(name, context), !common || who.utf8.count > 6 && Gazetteer.band(who)?.isCommonWord != true, let m = words(more).first, words(more).count > 1, !["and", "with", "w", "feat", "plus", "band", "trio", "quartet", "orchestra", "tribute", "experience", "at", "in", "live"].contains(m), !words(more).contains(where: { groupWords.contains($0) || isTechnical($0) || ensembleWords.contains($0) }), PlaceParser.parse(room).place.venue == nil, !PlaceParser.isTalk(more), !isEventTalk(more) {
                    f.bands = [who]; f.fromInitials = false; placeParts += [more, room]; continue
                }
                unknown.append((name, true)); placeParts.append(room); continue
            }
            if !settled, f.date != nil, seg.utf8.contains(44), f.bands.isEmpty, unknown.isEmpty, placeParts.isEmpty, beforeDate || !hasDateMark || dateFirst {
                // "john hartford, solo w/ plywood. mccabe's guitar shop santa monica ca"
                let bits = splitOn(", ", seg).flatMap { p -> [String] in
                    // "St. Louis" and "J. Smith" hold together.
                    let h = splitOn(". ", p)
                    return h.count == 2 && (h[0].split(separator: " ").last?.utf8.count ?? 0) > 3 ? h : [p]
                }.map { trim($0, ",.") }.filter { !$0.isEmpty }
                // Behind a date the first of these is the band only if a room follows; else it is the room.
                let rest = PlaceParser.parse(bits.dropFirst().joined(separator: ", "))
                if bits.count > 1, PlaceParser.parse(bits[0]).strength == 0, bits.dropFirst().contains(where: { PlaceParser.parse($0).strength > 0 }), !dateFirst || rest.place.venue != nil {
                    if !takeBand(bits[0]) { unknown.append((bits[0], true)) }
                    // With a band we know in front, the unknown name before the town is the room.
                    let named = !f.bands.isEmpty && bits.count == 3 && PlaceParser.parse(bits[2]).place.city != nil && !PlaceParser.isTalk(bits[1]) && !isEventTalk(bits[1])
                    placeParts += bits.dropFirst().drop { !named && PlaceParser.parse($0).strength == 0 }
                    continue
                }
            }
            // "1975-02-19 Harbor Lights Trio Horning's Hideout, North Plains, OR"
            if !settled, dateFirst, f.bands.isEmpty, placeParts.isEmpty, unknown.isEmpty, let comma = seg.utf8.firstIndex(of: 44), let (name, room) = peelPlace(String(decoding: seg.utf8[..<comma], as: UTF8.self), towns: false) {
                unknown.append((name, true)); placeParts.append(room + String(decoding: seg.utf8[comma...], as: UTF8.self)); continue
            }
            let strength = PlaceParser.parse(seg).strength
            // "The Fillmore - 2004-05-06 - Marlow Pines": the room first, then who.
            if strength == 0, beforeDate, !settled, f.bands.isEmpty, unknown.isEmpty, placeParts.isEmpty, Gazetteer.isRoom(seg), pieces.count == 3, pieces[1] == "\u{1}", PlaceParser.parse(pieces[2]).strength == 0, !isEventTalk(pieces[2]), !isTechnical(foldKey(pieces[2])), pieces[2].utf8.contains(where: \.isLetter) {
                placeParts.append(seg); if !takeBand(pieces[2]) { f.bandGuess = pieces[2] }
                break
            }
            // "Berlin 2004-05-06 The Fillmore, San Francisco": a town cannot be in another.
            if strength > 0, !settled, beforeDate, f.bands.isEmpty, unknown.isEmpty, placeParts.isEmpty, Gazetteer.isCity(seg), pieces.contains(where: { q in q != p0 && q != "\u{1}" && PlaceParser.parse(q).place.city.map { foldKey($0) != foldKey(seg) } ?? false && PlaceParser.parse(q).place.venue != nil }) { unknown.append((seg, true)); continue }
            // "09-18-98 - Tractor Tavern - Seattle - Some Band"
            if strength == 0, dateFirst, !settled, f.bands.isEmpty, f.bandGuess == nil, unknown.isEmpty, placeParts.count > 1 || placeParts.count == 1 && PlaceParser.parse(placeParts[0]).strength >= 4 && PlaceParser.parse(placeParts[0]).place.city != nil, pieces.last == p, !isEventTalk(seg), !isAboutCopy(words(seg)), !seg.utf8.contains(44) { unknown.append((seg, true)); continue }
            if strength > 0 || !placeParts.isEmpty { placeParts.append(seg); continue }
            if isEventTalk(seg) || !seg.utf8.contains(32) && seg.utf8.filter(\.isDigit).count >= 4 || ["le", "am", "den", "il", "el", "on", "der", "vom", "the", "at", "in", "from", "by", "and"].contains(foldKey(seg)) { continue }
            // "1974.08.05 四人囃子 日比谷野音": who, then where
            if dateFirst, !settled, f.bands.isEmpty, unknown.isEmpty, !seg.utf8.contains(where: { $0.isLetter }), case let two = seg.split(separator: " ").map(String.init), two.count > 1 {
                if !takeBand(two[0]) { f.bandGuess = two[0] }
                placeParts.append(two[1...].joined(separator: " ")); continue
            }
            // "daryll-ann, ekko utrecht, 03-05-1996"
            if beforeDate, !settled, f.bands.isEmpty, unknown.isEmpty, case let two = splitOn(", ", seg), two.count == 2, unturned(seg) == seg, !words(seg).contains("and"), words(two[1]).count < 5, !words(two[1]).isEmpty {
                if !takeBand(two[0]) { unknown.append((two[0], true)) }
                placeParts.append(two[1]); continue
            }
            unknown.append((seg, beforeDate))
        }
        // What stands before the date is the band; what stands after it is where they played.
        for (n, u) in unknown.enumerated() {
            if settled { if !f.unplaced.contains(u.text) { f.unplaced.append(u.text) }; continue }
            if f.bands.isEmpty, f.bandGuess == nil, u.before || (n == 0 && (unknown.count > 1 || !placeParts.isEmpty) && (hasDateMark || !placeParts.isEmpty)) { f.bandGuess = u.text }
            else if placeParts.isEmpty, hasDateMark, !f.bands.isEmpty || f.bandGuess != nil, !u.before { placeParts.append(u.text) }
            else if !placeParts.isEmpty, hasDateMark, n > 0 || f.bandGuess != nil || !f.bands.isEmpty, f.unplaced.isEmpty, !u.before, unknown.count == 1 { placeParts.insert(u.text, at: 0) }
            else { f.unplaced.append(u.text) }
        }
        // "Café Tacvba - Metropólitan": the first of two halves is who, though it sounds like a room.
        if !settled, f.bands.isEmpty, f.bandGuess == nil, placeParts.count > 1, f.date != nil, let one = placeParts.first {
            let p = PlaceParser.parse(one)
            // "The Fillmore - 2004-05-06 - Marlow Pines": the room first, then who.
            if p.knownVenue || Gazetteer.isRoom(one), placeParts.count == 2, hasDateMark, beforeOnly(pieces) == one, let last = pieces.last, last == placeParts[1], PlaceParser.parse(last).strength == 0 { f.bandGuess = last; placeParts.removeLast() }
            else if p.strength <= 2, !p.knownVenue, !p.knownCity, p.place.region == nil, pieces.first.map({ $0.hasPrefix(one) }) ?? false { f.bandGuess = one; placeParts.removeFirst() }
        }
        if let g = f.bandGuess, g.hasSuffix(")"), let o = g.utf8.firstIndex(of: 40), o > g.utf8.startIndex {
            // "Further (Phil & Bob)"
            let short = trim(String(decoding: g.utf8[..<o], as: UTF8.self))
            if !short.isEmpty { if let b = Gazetteer.band(short) { f.bands = [b.name]; f.bandGuess = nil } else { f.bandGuess = short } }
        }
        // The band is settled and only the town is known, so the words left over name the room.
        if settled || !f.bands.isEmpty || f.bandGuess != nil, f.date != nil, f.unplaced.count == 1, !placeParts.isEmpty, !isEventTalk(f.unplaced[0]), !isAboutCopy(words(f.unplaced[0])), PlaceParser.parse(placeParts.joined(separator: ", ")).place.venue == nil { placeParts.insert(f.unplaced.removeLast(), at: 0) }
        if !placeParts.isEmpty {
            let p = PlaceParser.parse(placeParts.joined(separator: ", "))
            if p.place != Place() { f.place = p }
        }
    }

    private static func dropLiveWords(_ s: String, _ f: inout NameFacts) -> String {
        let l = string(s.utf8.map(\.lower))
        for t in [" ao vivo", " en vivo", " dal vivo", " in concert", " en concert", " live", " complete show", " full show", " full concert", "/live to air", " live to air", " live on air", " in session", " radio session", " live session", " live set", " full set", " dj set", " late set", " early set", " late nite set", " late night set", " acoustic set", " in the studio", " on the radio", " live broadcast", " webcast", " & party", " and party"] where l.hasSuffix(t) && l.utf8.count > t.utf8.count + 1 {
            f.saysLive = true; return dropLiveWords(trim(string(s.utf8.dropLast(t.utf8.count)), ",-./"), &f)
        }
        if ["ao vivo", "in concert", "dal vivo", "en vivo", "concert", "gig"].contains(l) { f.saysLive = true; return "" }
        return ["show", "night", "tour"].contains(l) ? "" : s
    }

    private static let kindWords: Set<String> = ["blues", "jazz", "bluegrass", "folk", "rock", "music", "jam", "jams", "session", "sessions", "open", "mic", "mike", "night", "various", "artists", "artist", "unknown", "live", "concert", "concerts", "recording", "recordings", "tape", "tapes", "mix", "compilation", "practice", "rehearsal", "misc", "stuff", "picking", "party", "house", "show", "shows", "bootleg", "bootlegs", "new", "old", "folder", "audio", "songs", "tracks", "the", "a", "my", "our", "from", "at", "and", "local", "band", "bands", "disc", "cd", "cdr", "backup", "untitled", "transfer", "transfers"]
    /// "blues jam", "open mic night": what kind of evening, not who.
    static func isKindOfNight(_ s: String) -> Bool { let w = words(s); return !w.isEmpty && w.allSatisfy { kindWords.contains($0) || $0.utf8.allSatisfy(\.isDigit) } }

    /// "Summer Tour 1995", "Night 2 of 3": about the run, never who or where.
    static func isEventTalk(_ s: String) -> Bool {
        let w = words(s)
        guard let l = w.last else { return false }
        if w.count > 1, ["set", "sets", "show", "shows", "night", "nite"].contains(l), w.dropLast().allSatisfy({ ["last", "first", "second", "third", "final", "one", "both", "opening", "closing", "only", "the", "1st", "2nd", "3rd"].contains($0) }) { return true }
        return w.allSatisfy { eventWords.contains($0) || $0 == "of" || $0 == "the" || $0.utf8.allSatisfy(\.isDigit) } || w.count > 1 && (l == "tour" || l == "residency") || w[0] == "night" && w.count > 1 && w[1].utf8.allSatisfy(\.isDigit)
    }

    private static func peelPlace(_ s: String, towns: Bool = true) -> (String, String)? {
        let w = s.split(separator: " ").map(String.init)
        guard w.count >= 2, w.count < 14, !s.utf8.contains(44) else { return nil }
        let first = foldKey(w[0])
        // "New York" is not a band called New.
        if Gazetteer.isCity(s) || Gazetteer.isCity(w.prefix(2).joined(separator: " ")) { return nil }
        for i in (["the", "le", "la", "el", "die", "der", "das", "de", "at", "live", "club"].contains(first) ? 2 : 1)..<max(2, w.count) where i < w.count {
            for e in stride(from: min(w.count, i + 6), to: i, by: -1) {
                let bit = w[i..<e].joined(separator: " "), rest = w[e...].joined(separator: " ")
                // One common word ("Paradiso", "Olympia") needs a town behind it or the end of the name.
                let room = Gazetteer.venue(bit) != nil && (e - i > 1 || e == w.count || Gazetteer.region(w[e]) != nil || Gazetteer.isCity(rest))
                let town = (towns || e < w.count && Gazetteer.isRegionCode(w[e])) && Gazetteer.isCity(bit) && bit.utf8.count > 3 && w[i].utf8.first?.isLower == w[0].utf8.first?.isLower
                    && (e == w.count || Gazetteer.isRegionCode(w[e]) || Gazetteer.foreignCountry(bit) != nil || Gazetteer.hasVenueWord(words(rest)))
                if room || town, Gazetteer.isCity(w[..<i].joined(separator: " ")) { return nil }
                // "Arlene Schnitzer Concert Hall" is as well known as "Schnitzer Concert Hall".
                if room, Gazetteer.venue(w[..<e].joined(separator: " ")) != nil { return nil }
                if room || town { return (trim(w[..<i].joined(separator: " "), ",-@"), town && e < w.count && !Gazetteer.isRegionCode(w[e]) ? rest + ", " + bit : w[i...].joined(separator: " ")) }
            }
        }
        return nil
    }

    /// "Gal Costa ao vivo no Canecão", "Magma en concert à l'Olympia"
    private static let liveElsewhere: [String] = [("en vivo", "en el,en la,en los,en,desde el,desde la,desde"), ("en directo", "en el,en la,en,desde el,desde la,desde"), ("en concierto", "en el,en la,en"), ("ao vivo", "no,na,em,nos,nas"), ("dal vivo", "al,alla,allo,a,ad,in,nel,nella"), ("in concerto", "al,alla,a,ad,in"),
        ("en concert", "à la,à l',à,au,aux,en,a"), ("en public", "à la,à,au"), ("live", "im,aus dem,aus der,aus,auf,på,op,w,v,en,au,à"), ("konzert", "im,in"), ("koncert", "w,i")].flatMap { a in a.1.split(separator: ",").map { " \(a.0) \($0) " } } + [" en concert à l'", " live à l'", " en el ", " no teatro ", " en la sala "]

    private static func splitLive(_ s: String) -> (String, String)? {
        let l = Bytes(s.utf8).map(\.lower), b = Bytes(s.utf8)
        let opens = ["livestream from ", "live stream from ", "webcast from ", "broadcast from ", "live at ", "live in ", "live from ", "live on ", "live @ ", "at "]
        for m in opens where l.starts(with: Bytes(m.utf8)) { return ("", string(b[m.utf8.count...])) }
        for m in liveElsewhere {
            if l.starts(with: Bytes(m.utf8.dropFirst())) { return ("", string(b[(m.utf8.count - 1)...])) }
            if let i = find(m, in: l), i > 1 { return (string(b[..<i]), string(b[(i + m.utf8.count)...])) }
        }
        for m in [" livestream from ", " live stream from ", " streamed from ", " webcast from ", " broadcast from ", " live at ", " live in ", " live from ", " live on ", " on \"", " live @ ", " recorded live at ", " at the ", " at "] {
            guard let i = find(m, in: l) else { continue }
            let end = m == " at the " ? i + 4 : i + m.utf8.count
            return (string(b[..<i]), string(b[end...]))
        }
        return nil
    }

    /// "Turf Club, St Paul MN - mk4 > r44, rain": what follows the place is the recording chain.
    static func withoutGear(_ s: String) -> String {
        let b = Bytes(s.utf8)
        guard let arrow = b.firstIndex(of: 62) else { return s }
        for m in [" - ", " | ", " -- ", ", ", " / "] {
            var at: Int?, from = 0
            while let i = find(m, in: Bytes(b[from..<arrow])) { at = from + i; from += i + m.utf8.count }
            if let at, at > 3 { return trim(string(b[..<at]), " -|,/") }
        }
        return s
    }

    private static func removeWords(_ s: String, _ phrases: [String]) -> String {
        var b = Bytes(s.utf8)
        for p in phrases { if let i = find(p, in: b.map(\.lower)) { b.removeSubrange(i..<(i + p.utf8.count)) } }
        return trim(string(b), "-,()")
    }

    private static func leadingBand(_ s: String, _ context: [String: String]) -> (rest: String, name: String, common: Bool)? {
        let raw = s.split(separator: " ").map(String.init)
        guard raw.count > 1 else { return nil }
        var n = min(raw.count - 1, 9)
        while n > 0 {
            let head = raw[..<n].joined(separator: " "), k = Gazetteer.bandKey(head)
            let rest = trim(raw[n...].joined(separator: " "), ",-:")
            if !k.isEmpty, let c = context[k] { return (rest, c, false) }
            // "Smith's Olde Bar" is not the Smiths.
            if let b = Gazetteer.band(head), !(head.utf8.contains(39) && !b.name.utf8.contains(39)) { return (rest, b.name, b.isCommonWord || n == 1) }
            n -= 1
        }
        return nil
    }
}
