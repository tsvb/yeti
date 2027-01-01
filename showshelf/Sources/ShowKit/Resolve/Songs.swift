/// Gives every file its song.
enum Songs {
    /// 0…1 for two folded titles. Knows about cut-off tags and short forms.
    static func similar(_ a: String, _ b: String) -> Double {
        if a == b { return a.isEmpty ? 0 : 1 }
        let (s, l) = a.utf8.count <= b.utf8.count ? (a, b) : (b, a)
        if s.isEmpty { return 0 }
        if l.hasPrefix(s), s.utf8.count >= 4 { return s.utf8.count >= 20 || Bytes(l.utf8)[s.utf8.count] == 32 ? 0.9 : 0.75 }
        let u = s.split(separator: " "), v = l.split(separator: " ")
        let p = u.filter { $0 != "and" }.joined(), q = v.filter { $0 != "and" }.joined()
        if p == q, !p.isEmpty { return 0.97 }
        // "dontlook" for "Don't Look Down"
        if u.count == 1 || v.count == 1, min(p.utf8.count, q.utf8.count) >= 6, p.hasPrefix(q) || q.hasPrefix(p) { return 0.8 }
        // "longway" for "Long Way Down"
        if u.count == 1, v.count > 1, s.utf8.count >= 4, v.joined().hasPrefix(s) { return 0.8 }
        if s.utf8.count >= 5, Facts.editDistance(s, l, limit: 3) <= max(1, s.utf8.count / 6) { return 0.9 }
        // "nfa" for "Not Fade Away"
        if u.count == 1, (2...8).contains(s.utf8.count), v.count >= 2, s.utf8.elementsEqual(v.map { $0.utf8.first! }) || v.count > 2 && s.utf8.elementsEqual(v.filter { !["the", "of", "and", "a", "in", "to"].contains($0) }.map { $0.utf8.first! }) { return 0.7 }
        let small: Set<Substring> = ["the", "a", "of", "and", "in", "on", "to", "jam"]
        let x = u.filter { !small.contains($0) }, y = v.filter { !small.contains($0) }
        guard !x.isEmpty, !y.isEmpty else { return 0 }
        let common = x.filter { w in y.contains { $0 == w || (w.utf8.count >= 4 && $0.hasPrefix(w)) || (w.utf8.count >= 5 && Facts.editDistance(String(w), String($0), limit: 1) <= 1) } }.count
        if common == x.count { return x.count >= 2 || y.count <= 2 ? 0.85 : 0.6 }
        return Double(common) / Double(max(x.count, y.count))
    }

    /// Best in-order pairing of two lists; gaps cost nothing. pairs[i] = matched index in `b`.
    static func align(_ n: Int, _ m: Int, _ score: (Int, Int) -> Double) -> [Int?] {
        guard n > 0, m > 0, n * m <= 250_000 else { return [Int?](repeating: nil, count: n) }
        var t = [Double](repeating: 0, count: (n + 1) * (m + 1)), s = [Double](repeating: 0, count: n * m)
        for i in 0..<n { for j in 0..<m {
            let v = score(i, j); s[i * m + j] = v
            t[(i + 1) * (m + 1) + j + 1] = max(t[i * (m + 1) + j + 1], t[(i + 1) * (m + 1) + j], v > 0 ? t[i * (m + 1) + j] + v : 0)
        } }
        var pairs = [Int?](repeating: nil, count: n), i = n, j = m
        while i > 0, j > 0 {
            let here = t[i * (m + 1) + j], v = s[(i - 1) * m + j - 1]
            if v > 0, abs(here - (t[(i - 1) * (m + 1) + j - 1] + v)) < 1e-9 { pairs[i - 1] = j - 1; i -= 1; j -= 1 }
            else if abs(here - t[(i - 1) * (m + 1) + j]) < 1e-9 { i -= 1 } else { j -= 1 }
        }
        return pairs
    }

    /// Titles from tags, once numbers and repeated words are gone.
    /// Files whose title an old disk or an old tag cut short: "How Mountain Girls C#73F7", or long ones that all end at one length.
    private static func cutOff(_ files: [AudioFile]) -> Set<Int> {
        var out: Set<Int> = []
        for (i, f) in files.enumerated() {
            let b = Bytes(f.stem.utf8)
            if b.count > 8, b[b.count - 5] == 35, b.suffix(4).allSatisfy({ $0.isDigit || $0 >= 65 && $0 <= 70 }) || f.info.tags.title?.hasSuffix("..") == true && f.info.tags.title?.hasSuffix("...") == false { out.insert(i) }
        }
        let long = files.map(\.stem.count), most = long.max() ?? 0, full = long.indices.filter { long[$0] == most }
        // Even lengths by chance are rare, and digits or a bracket end a name that is whole.
        if most > 24, full.count >= 3, full.count * 10 >= files.count * 4, full.allSatisfy({ files[$0].stem.last!.isLetter || files[$0].stem.last!.isPunctuation && files[$0].stem.last != ")" }), Set(full.map { String(files[$0].stem.suffix(5)) }).count == full.count { out.formUnion(full) }
        return out
    }

    /// "Live at Liquid Room", "Warehouse Party": the name of the whole recording, not of a song
    static func isNight(_ title: String) -> Bool {
        let w = words(title)
        guard w.count > 1 else { return false }
        return w[0] == "live" && ["at", "in", "from", "im", "au", "en"].contains(w[1]) || ["party", "festival", "fest", "concert", "broadcast", "show", "set", "gig", "mix"].contains(w[w.count - 1])
    }

    static func tagTitles(_ files: [AudioFile]) -> [CleanTitle?] {
        let raw = files.map { f in f.info.tags.title.map { tidy($0) } }
        let present = raw.compactMap { $0 }.count
        guard present > 0 else { return raw.map { _ in nil } }
        // Every title the same means the tagger pasted the album in.
        if present >= 3, Set(raw.compactMap { $0.map(foldKey) }).count == 1 { return raw.map { _ in nil } }
        var numbered = 0
        for (f, r) in zip(files, raw) {
            guard let r, let c = TrackCode.parse(Bytes(r.utf8)[...]), c.end < r.utf8.count else { continue }
            let t = f.info.tags.track ?? f.name.code?.track
            if c.explicit || t == nil || c.track == t || c.track % 100 == t! % 100 { numbered += 1 }
        }
        let strip = numbered * 10 >= present * 7 && (present >= 3 || numbered == present)
        var titles = raw.map { r -> String? in
            guard let r, strip, let c = TrackCode.parse(Bytes(r.utf8)[...]), c.end < r.utf8.count else { return r }
            return string(Bytes(r.utf8)[c.end...])
        }
        // "Band - Song" or "Song - 1977-05-08" on every file
        for _ in 0..<2 {
            let split = titles.map { $0.map { splitOn(" - ", $0) } }, some = split.compactMap { $0 }
            guard some.count >= 3 else { break }
            if let f = some[0].first, some.allSatisfy({ $0.count > 1 && $0[0] == f }) { titles = split.map { $0.map { $0.dropFirst().joined(separator: " - ") } } }
            else if let l = some[0].last, some.allSatisfy({ $0.count > 1 && $0.last == l }) { titles = split.map { $0.map { $0.dropLast().joined(separator: " - ") } } }
            else { break }
        }
        titles = Siblings.strip(titles)
        // "Copper Kettle (Live at The Earl)" on every file
        func tail(_ s: String?) -> String? { s.flatMap { s in guard s.hasSuffix(")") || s.hasSuffix("]"), let o = s.lastIndex(where: { $0 == "(" || $0 == "[" }), o > s.startIndex else { return nil }; return String(s[o...]) } }
        if present >= 3, let t = tail(titles.compactMap { $0 }.first), words(t).count > 1, titles.compactMap({ $0 }).filter({ $0.hasSuffix(t) && $0.count > t.count + 1 }).count * 10 >= present * 7 { titles = titles.map { $0.map { $0.hasSuffix(t) ? trim(String($0.dropLast(t.count))) : $0 } } }
        if FileNames.onlyCounts(titles) { return raw.map { _ in nil } }
        // "I", "O": one capital is a song when the rest of the files have theirs.
        let real = titles.filter { $0.map { !TitleCleaner.isGeneric(TitleCleaner.clean($0).title) } ?? false }.count
        var clean = titles.map { $0.map { TitleCleaner.clean($0) } }
        for k in TitleCleaner.clocks(clean.map { $0?.clock }) { clean[k]!.putBack() }
        return clean.enumerated().map { i, c in
            guard let c else { return nil }
            if i + 1 < files.count, real >= 3, isEncoreCall(c.title, files[i].seconds) { return c }
            if c.title.utf8.count == 1, c.title.utf8.first!.isUpper, real >= 3, real * 10 >= present * 6 { return c }
            return c.title.isEmpty || TitleCleaner.isGeneric(c.title) || !c.title.utf8.contains(where: \.isWord) ? nil : c
        }
    }

    /// The names a playlist gives its files: "#EXTINF:311,Harbor Lights - Copper Kettle".
    static func playlist(_ p: PlayList) -> TrackList? {
        guard p.entries.count > 1 else { return nil }
        var titles = p.entries.map { e in e.title.map { $0.utf8.contains(95) ? tidy(splitOn("_", $0).joined(separator: " ")) : $0 } ?? "" }
        let split = titles.map { splitOn(" - ", $0) }
        if split.allSatisfy({ $0.count > 1 && $0[0] == split[0][0] }) { titles = split.map { $0.dropFirst().joined(separator: " - ") } }
        titles = Siblings.strip(titles).map { $0 ?? "" }
        let clean = titles.map { TitleCleaner.clean(TitleCleaner.dropOwnNumber($0, track: nil)) }
        guard !FileNames.onlyCounts(titles), !zip(clean, p.entries).contains(where: { c, e in !c.title.utf8.contains(where: \.isWord) || TitleCleaner.isGeneric(c.title) || foldKey(c.title) == foldKey(stem(e.name).0) }) else { return nil }
        return TrackList(tracks: zip(clean, p.entries).map { TextTrack(title: $0.title, segue: $0.segue, note: $0.note, fileName: $1.name) }, numbered: true)
    }

    private static func isShouting(_ s: String) -> Bool { !s.utf8.contains(where: \.isLower) && s.utf8.filter(\.isUpper).count > 3 }
    private static func isWhisper(_ s: String) -> Bool { !s.utf8.contains(where: \.isUpper) }

    private static func isShortOneLetter(_ a: Bytes, _ b: Bytes) -> Bool {
        var i = 0
        while i < a.count, a[i] == b[i] { i += 1 }
        return a[i...].elementsEqual(b[(i + 1)...]) && b[i].isLower && !(i > 0 && b[i - 1] == b[i]) && !(i + 1 < b.count && b[i + 1] == b[i])
    }

    /// Of two spellings of one title, the one to show.
    static func better(_ text: String, _ tag: String) -> String {
        let a = foldKey(text), b = foldKey(tag)
        if a != b {
            // A cut-off or shortened title loses to the full one.
            if a.hasPrefix(b), !b.isEmpty { return text }
            if b.hasPrefix(a), !a.isEmpty { return b.utf8.count - a.utf8.count > 2 ? tag : text }
            let x = a.split(separator: " ").count, y = b.split(separator: " ").count
            if x != y { return x > y ? text : tag }
        }
        // "Lanern Jaw" beside "Lantern Jaw": a letter is dropped more easily than made up, unless it only doubles its neighbor.
        if a != b, b.utf8.count == a.utf8.count + 1, isShortOneLetter(Bytes(a.utf8), Bytes(b.utf8)) { return tag }
        if (isShouting(text) && !isShouting(tag)) || (isWhisper(text) && !isWhisper(tag)) { return tag }
        return text
    }

    /// The text's songs laid against the files in running order. `agreed` is false when the text seems to be about another show.
    static func titles(_ files: [AudioFile], lists: [TrackList], textTrusted: Bool, tagsTrusted: Bool, pages: [[String]] = [], facts: Set<String> = [], band: String? = nil) -> (tracks: [SortedTrack], question: Question?, agreed: Bool?, list: TrackList?) {
        let n = files.count
        let tags = tagTitles(files)
        // A folder of many shows hides what one show's own names share.
        let bare = Siblings.strip(files.map(\.name.title?.title))
        let names = zip(files, bare).map { f, t -> CleanTitle? in var c = f.name.title; if let t, !t.isEmpty { c?.title = t }; return c }
        let tagCount = tags.compactMap { $0 }.count, nameCount = names.compactMap { $0 }.count
        var own: [CleanTitle?] = [], ownLabel = "tags", backed = 0
        // Files whose tag and name mean different songs, and those where the two spell it alike.
        var split = Set<Int>(), alike = Set<Int>()
        for (i, (a, b)) in zip(tags, names).enumerated() {
            guard let a, let b else { continue }
            let s = similar(foldKey(a.title), foldKey(b.title))
            if s >= 0.75 { backed += 1 }
            if s >= 0.99 { alike.insert(i) } else if s < 0.34 { split.insert(i) }
        }
        if tagCount == 0 { own = names; ownLabel = "file names" }
        else if nameCount == 0 { own = tags }
        else if backed * 2 >= min(tagCount, nameCount) {
            own = zip(tags, names).map { a, b in
                guard let a else { return b }; guard let b else { return a }
                var c = a; c.title = better(a.title, b.title); c.segue = a.segue || b.segue; c.note = a.note ?? b.note; return c
            }
        } else if (nameCount == n && !tagsTrusted) || nameCount > tagCount { own = names; ownLabel = "file names" }
        else { own = tags }
        var conflict = tagCount > 0 && nameCount * 2 > n && backed * 2 < min(tagCount, nameCount)
        if conflict { split = [] }
        // Tags pasted one file too late, or from another show: the text sides with one of the two, song by song.
        if conflict {
            func fit(_ t: [CleanTitle?]) -> Int {
                lists.filter { $0.tracks.count == n }.map { l in zip(t, l.tracks).filter { a, b in a.map { similar(foldKey($0.title), foldKey(b.title)) >= 0.75 } ?? false }.count }.max() ?? 0
            }
            let a = fit(tags), b = fit(names)
            if max(a, b) * 10 >= n * 6, max(a, b) > min(a, b) + max(1, n / 4) { own = a > b ? tags : names; ownLabel = a > b ? "tags" : "file names"; conflict = false }
        }

        // The list that fits best: files named in it, then likeness to what the files say, then counts and lengths.
        var best: (list: TrackList, pairs: [Int?], share: Double, how: Int)?
        let ownKeys = own.map { $0.map { foldKey($0.title) } }
        let ownCount = ownKeys.compactMap { $0 }.count
        // "Stay, Little Fox" on a file or in a cleaner list tells that the comma is part of the name.
        let whole = Set((own.compactMap { $0?.title } + lists.flatMap { $0.tracks.map(\.title) }).filter { $0.utf8.contains(44) }.map(foldKey))
        let stems = files.map { string($0.stem.utf8.prefix { $0.isLetter }.map(\.lower)) }, front = Set(stems).count == 1 ? stems[0] : ""
        for list in lists + lists.compactMap({ joined($0, files) }) + (whole.isEmpty ? [] : lists.compactMap { mended($0, whole) }) {
            let m = list.tracks.count
            let keys = list.tracks.map { foldKey($0.title) }
            var pairs = [Int?](repeating: nil, count: n), share = 0.0, how = 0
            if list.tracks.filter({ $0.fileName != nil }).count * 2 > min(m, n) {
                var at: [String: Int] = [:]
                for (k, t) in list.tracks.enumerated() { if let f = t.fileName { at[stem(f).0.lowercased()] = k } }
                for i in 0..<n { pairs[i] = at[files[i].stem.lowercased()] ?? at[files[i].name.label] }
                // "t01" written before a title is only its place in the list; a list longer than the files has slipped.
                let hits = Set(pairs.compactMap { $0 }).count, real = files.contains { f in list.tracks.contains { $0.fileName.map { stem($0).0.lowercased() == f.stem.lowercased() } ?? false } }
                if hits * 2 > n, real || pairs.contains(m - 1) || n > m { how = 5 } else { pairs = [Int?](repeating: nil, count: n) }
            }
            if how == 0, ownCount * 2 >= n {
                var p = align(n, m) { i, j in ownKeys[i].map { let s = similar($0, keys[j]); return s >= 0.6 ? s : 0 } ?? 0 }
                share = Double(p.compactMap { $0 }.count) / Double(max(1, min(ownCount, m)))
                if share >= 0.5 { bridge(&p, m); pairs = p; how = 4 } else if m == n { how = 1 }
            } else if how == 0 {
                (pairs, how) = blind(files, list)
                // Files that say they are talk or a soundcheck stand outside the text's count.
                let sung = (0..<n).filter { i in !(own[i].map { isBetweenSongs($0.title) || foldKey($0.title) == "soundcheck" } ?? false) }
                if how == 0, sung.count == m, m > 2 { for (k, i) in sung.enumerated() { pairs[i] = k }; how = 3 }
            }
            if m == n { share += 0.01 }
            // "JD = the band" over the songs that belong to JD1, JD2, …
            if front.utf8.count > 1, let h = list.tracks[0].heading, words(h).first == front { share += 0.02 }
            guard how > 0 else { continue }
            if best == nil || how > best!.how || (how == best!.how && share > best!.share) { best = (list, pairs, share, how) }
        }

        // Layout rules only propose where nothing but the count speaks for them.
        var doubt = false, used: TrackList?
        if ownCount * 2 < n, best.map({ $0.how < 4 }) ?? true, let c = Readings.pick(files, pages: pages, facts: facts, known: lists, band: band.map(Gazetteer.bandKey)), best.map({ $0.list.tracks.count == n || $0.list.tracks.count * 2 < n }) ?? true || c.worth >= 2.6 {
            if best.map({ $0.list.tracks.map(\.title) != c.list.tracks.map(\.title) }) ?? true { best = (c.list, (0..<n).map { $0 }, 0, c.timesFit ? 3 : 2); used = c.list }
            doubt = !c.isClear
        }

        func result(_ make: (Int) -> (Finding<String>, TextTrack?, CleanTitle?)) -> [SortedTrack] {
            (0..<n).map { i in
                var (title, t, o) = make(i)
                // "When It Rains It P.."
                if let v = title.value, v.hasSuffix(".."), !v.hasSuffix("...") { title.certainty = .unsure }
                return SortedTrack(number: i + 1, set: t?.set ?? files[i].name.code?.set ?? files[i].part?.set, title: title, segue: t?.segue ?? o?.segue ?? false,
                                   file: files[i].path, seconds: files[i].seconds, note: t?.note ?? o?.note)
            }
        }
        func plain(_ certainty: Certainty) -> [SortedTrack] {
            var out = result { i in own[i].map { (Finding($0.title, certainty, evidence: [ownLabel]), nil, $0) } ?? (.unknown, nil, nil) }
            for i in out.indices.dropLast() where own[i + 1]?.segueBefore == true { out[i].segue = true }
            for i in split { out[i].title.certainty = .unsure }
            for i in cutOff(files) where out[i].title.value != nil { out[i].title.certainty = .unsure }
            return out
        }
        func disagreement(_ i: Int) -> Question {
            Question(.songs, split.count == 1 ? "One file's tag and its name give different songs. Which is right?" : "The tags and the names of \(split.count) files give different songs. Which are right?", choices: split.count == 1 ? [tags[i]!.title, names[i]!.title] : ["Tags", "File names"])
        }

        guard let b = best else {
            if ownCount == n, let i = split.first { return (plain(.likely), disagreement(i), nil, used) }
            if ownCount == n { return (plain(conflict ? .unsure : .likely), conflict ? Question(.songs, "The tags and the file names give different songs. Which are right?", choices: ["Tags", "File names"]) : nil, nil, used) }
            if ownCount > 0 { return (plain(.likely), Question(.songs, "\(n - ownCount) of these \(n) files have no song name. What are they?"), nil, used) }
            let q = lists.first.map { "The text file lists \($0.tracks.count) songs but there are \(n) files. Which songs go where?" } ?? "What songs are these?"
            return (plain(.unsure), Question(.songs, q), nil, used)
        }
        if b.how == 1 {
            // Same number of songs, different songs. Believe the one that belongs to this show.
            if textTrusted, !tagsTrusted || (conflict && ownLabel == "tags") {
                return (result { i in let t = b.list.tracks[i]; return (Finding(t.title, .likely, evidence: ["text file"]), t, nil) }, nil, true, used)
            }
            if tagsTrusted, !textTrusted { return (plain(.likely), nil, false, used) }
            return (plain(.unsure), Question(.songs, "The text file and the \(ownLabel) list different songs. Which are right?", choices: ["Text file", ownLabel == "tags" ? "Tags" : "File names"]), false, used)
        }
        let certainty: Certainty = doubt ? .unsure : b.how >= 3 ? .sure : .likely
        func m(_ l: TrackList) -> Int { l.tracks.count }
        // The text names this very file, whose tag only says the file's name over again.
        if b.how == 5 { for i in own.indices where b.pairs[i] != nil { if let o = own[i], case let k = foldKey(o.title), k == foldKey(files[i].stem) || foldKey(files[i].stem).hasPrefix(k) && ownKeys.filter({ $0 == k }).count > 1 { own[i] = nil } } }
        var missing = 0, unnamed = 0
        // The text sides with the tag or with the name; where it backs neither, nobody knows.
        for i in split { if let j = b.pairs[i] {
            let k = foldKey(b.list.tracks[j].title), a = similar(foldKey(tags[i]!.title), k), z = similar(foldKey(names[i]!.title), k)
            if max(a, z) >= 0.75 { own[i] = a >= z ? tags[i] : names[i]; split.remove(i) }
        } }
        // The same songs in another order: with one source on each side, the files that trade places are in doubt.
        var traded = Set<Int>()
        if m(b.list) == n, ownCount == n {
            let keys = b.list.tracks.map { foldKey($0.title) }
            let off = (0..<n).filter { similar(ownKeys[$0]!, keys[$0]) < 0.34 && !alike.contains($0) }
            if off.count > 1, off.count * 2 <= n, off.allSatisfy({ i in off.contains { similar(ownKeys[i]!, keys[$0]) >= 0.9 } }) { traded = Set(off) }
        }
        let odd = Readings.oddOnes(b.list.tracks.map(\.title))
        var loose: [String] = []
        let tracks = result { i in
            if let o = own[i], split.contains(i) || traded.contains(i) { return (Finding(o.title, .unsure, evidence: [ownLabel]), nil, o) }
            guard let j = b.pairs[i] else {
                if let o = own[i] { return (Finding(o.title, .likely, evidence: [ownLabel]), nil, o) }
                missing += 1
                return (.unknown, nil, nil)
            }
            let t = b.list.tracks[j]
            if isUnnamed(t.title) { if let o = own[i], !NamelessTitles.isNone(o.title, beside: t.title) { return (Finding(o.title, .likely, evidence: [ownLabel]), t, o) }; unnamed += 1; return (.unknown, t, nil) }
            // "lil wing" stands where the text has "Little Wing": one word shared and the same place in line.
            let near = own[i].map { similar(foldKey($0.title), foldKey(t.title)) } ?? 1
            if let o = own[i], near < 0.6, near < 0.34 || m(b.list) != n { return (Finding(o.title, .likely, evidence: [ownLabel]), t, o) }
            let isLoose = own[i] == nil && (odd.contains(j) || Readings.hasResidue(t.title)) && NameTables.title(key: foldKey(t.title), band: band.map(Gazetteer.bandKey)) == .unknown
            if isLoose { loose.append(t.title) }
            if doubt || isLoose { return (Finding(t.title, .unsure, evidence: ["text file"]), t, own[i]) }
            return (Finding(own[i].map { alike.contains(i) && near >= 0.75 && near < 0.99 && foldKey($0.title).utf8.count >= foldKey(t.title).utf8.count - 1 ? $0.title : better(t.title, $0.title) } ?? t.title, certainty, evidence: own[i] == nil ? ["text file"] : ["text file", ownLabel]), t, own[i])
        }
        if let i = split.first { return (tracks, disagreement(i), true, used) }
        if !traded.isEmpty { return (tracks, Question(.songs, "The text file and the \(ownLabel) have \(traded.count) songs in a different order. Which is right?", choices: ["Text file", ownLabel == "tags" ? "Tags" : "File names"]), true, used) }
        let q = missing == 0 && unnamed > 0 ? Question(.songs, unnamed == 1 ? "The text file has no name for one of these songs. What is it?" : "The text file has no names for \(unnamed) of these songs. What are they?") : missing > 0 ? Question(.songs, missing == 1 ? "One file here isn't in the text file's list of songs. What is it?" : "\(missing) files here aren't in the text file's list of songs. What are they?") : nil
        if doubt, q == nil { return (tracks, Question(.songs, "The song list can be read in more than one way. Are these songs right?"), true, used) }
        if let l = loose.first, q == nil { return (tracks, Question(.songs, loose.count == 1 ? "Is “\(l)” the right name for that song?" : "Something extra may stand beside some song names, as in “\(l)”. Are they right?"), true, used) }
        return (tracks, q, true, used)
    }

    /// A file between two matched neighbors takes the one song left between them.
    private static func bridge(_ pairs: inout [Int?], _ m: Int) {
        var i = 0
        while i < pairs.count {
            guard pairs[i] == nil else { i += 1; continue }
            var e = i
            while e < pairs.count, pairs[e] == nil { e += 1 }
            let lo = i > 0 ? pairs[i - 1]! + 1 : 0, hi = e < pairs.count ? pairs[e]! : m
            if hi - lo == e - i { for k in 0..<(e - i) { pairs[i + k] = lo + k } }
            i = e
        }
    }

    /// "?", "Unknown": the writer didn't know either.
    static func isUnnamed(_ s: String) -> Bool {
        let k = foldKey(s)
        return ["unknown", "unknown song", "unknown title", "unidentified", "unidentified song", "unknown tune", "unknown track", "unknown instrumental", "untitled", "title unknown", "song unknown", "id", "tba", "tbd", "unk", "no title", "dont know", "not sure", "no idea", "unbekannt", "inconnu", "desconocido", "sconosciuto", "onbekend", "okand"].contains(k)
            || isNameless(s) || NamelessTitles.read(s) == .nameless || ["new song", "new", "new one", "new tune", "instrumental", "jam", "song", "title", "cover"].contains(k) && (s.utf8.contains(63) || s.utf8.first == 40 || s.utf8.first == 91)
    }

    /// "Unknown (new song?)", "Unidentified #2", "Unknown instrumental jam": the word, and only what kind of thing it was. Not "Unknown Legend".
    private static func isNameless(_ s: String) -> Bool {
        let w = foldKey(s).split(separator: " ").map(String.init)
        guard let first = w.first, ["unknown", "unidentified", "unnamed"].contains(first) else { return false }
        return w.dropFirst().allSatisfy { kinds.contains($0) || $0.utf8.allSatisfy(\.isDigit) }
    }
    private static let kinds: Set<String> = ["song", "songs", "title", "titles", "tune", "track", "instrumental", "jam", "new", "original", "cover", "number", "piece", "one", "maybe", "possibly", "a", "or", "no"]

    /// "Thanks to the crew for letting us tape": what somebody wrote under the list.
    static func isRemark(_ s: String) -> Bool {
        let w = foldKey(s).split(separator: " ").map(String.init)
        guard w.count > 3, NameTables.title(key: w.joined(separator: " "), band: nil) == .unknown else { return false }
        return w.contains { ["thanks", "thank", "enjoy", "recorded", "taped", "tape", "tapes", "taper", "recording", "transferred", "transfer", "seeded", "uploaded", "upload", "trade", "source", "mics", "missing", "cuts", "cut", "circulates", "crew"].contains($0) }
    }

    private static let onStage: Set<String> = ["intro", "introduction", "introductions", "tuning", "crowd", "banter", "talk", "talking", "speech", "applause", "encore", "jam", "drums", "announcement", "announcements", "soundcheck", "instrumental", "noodling", "story"]
    /// What stands under the last song and is no song: "enjoy!", "please don't sell this", "see you at the next one".
    @discardableResult
    static func dropClosing(_ t: inout [TextTrack]) -> Bool {
        let n = t.count
        while t.count > 3, let last = t.last, last.number == nil, isClosing(last.title, after: t.dropLast().map(\.title), isOdd: t.dropLast().allSatisfy { $0.number != nil }) { t.removeLast() }
        return t.count < n
    }
    /// What stands above the first song and is none: "(from memory)". Left in, it would stand on the first file and move every title by one.
    static func isOpening(_ t: [TextTrack]) -> Bool {
        guard t.count > 3, let s = t.first, s.number == nil, s.title.hasPrefix("("), s.title.hasSuffix(")"), s.title.dropFirst().first?.isLowercase == true else { return false }
        return words(s.title).count > 1 && Set(words(s.title)).isDisjoint(with: onStage) && t.dropFirst().allSatisfy { $0.title.contains(where: \.isUppercase) }
    }
    /// `isOdd`: every line but this one has a number.
    static func isClosing(_ s: String, after others: [String], isOdd: Bool = false) -> Bool {
        let w = foldKey(s).split(separator: " ").map(String.init), k = " " + w.joined(separator: " ") + " "
        let isSmall = s.first?.isLowercase == true && others.count(where: { $0.first?.isLowercase != true }) * 5 >= others.count * 4
        guard !w.isEmpty, isOdd || isSmall || s.hasSuffix("!") || NameTables.title(key: w.joined(separator: " "), band: nil) == .unknown else { return false }
        if w.allSatisfy({ ["enjoy", "enjoyed", "the", "show", "music", "it", "this", "all", "everyone", "everybody", "folks", "and", "share", "peace", "please", "one", "have", "fun", "cheers"].contains($0) }), w.contains("enjoy") { return true }
        func says(_ m: String...) -> Bool { m.contains { k.contains(" " + $0 + " ") } }
        // Nobody sings about what may be done with a tape.
        if says("not for sale", "never sell", "never sold", "do not sell", "don t sell", "dont sell", "no selling", "not sell", "do not trade", "don t trade", "dont trade", "trade freely", "share freely", "do not encode", "don t convert", "support the band", "support the artist", "support the artists", "buy the album", "hope you enjoy", "hope u enjoy", "hope you like", "hope ya enjoy",
                "thanks for listening", "thanks for downloading", "thank you for listening", "sorry about the", "sorry for the") { return true }
        if w.count > 3, says("thanks to", "thank you to", "many thanks", "big thanks", "special thanks", "thanks go", "thanks again") || (says("thanks for", "enjoy") && w.count > 4) { return true }
        // A sentence in small letters under names in capitals
        return isSmall && w.count > 4 && NameTables.title(key: w.joined(separator: " "), band: nil) == .unknown
    }

    /// "Track 04" in fourth place, "XXX", "N/A", "Song Title", "null": something had to stand there, and it names nothing.
    /// `place`: every number the song goes by. A song of that name by this very band stays.
    static func isStandIn(_ s: String, place: [Int], band: String?) -> Bool {
        let k = foldKey(s), w = k.split(separator: " ")
        guard let first = w.first, NameTables.title(key: k, band: band.map(Gazetteer.bandKey)) != .theirs else { return false }
        if chatter.contains(k) { return s.split(separator: " ").last?.first?.isLowercase ?? false }
        if isUnnamed(s) && !["untitled", "id"].contains(k) || standIns.contains(k) || k.utf8.count > 2 && k.utf8.allSatisfy({ $0 == 120 }) { return true }
        if w.count > 1, w.allSatisfy({ $0 == "id" }) { return true }
        // "Untitled Track 4", "New Recording 4", "Track04.cda", but not "Track 29" in fifth place
        // "Song Four" in fourth place
        if w.count == 2, ["song", "track", "title"].contains(first), let n = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"].firstIndex(of: w[1]) { return place.contains(n + 1) }
        let digits = k.utf8.filter(\.isDigit), letters = string(k.utf8.filter { !$0.isDigit && $0 != 32 })
        if letters.isEmpty, digits.count > 1, digits[0] == 48, w.count == 1 { return Int(string(digits)).map(place.contains) ?? false }
        guard counted.contains(letters), w.count < 5 else { return false }
        if digits.isEmpty { return !["take", "voice", "song", "untitled", "track", "titel", "t", "no", "recording"].contains(letters) && first != "take" }
        return Int(string(digits)).map(place.contains) ?? false
    }
    /// "no idea" is a remark, "No Idea" a song.
    private static let chatter: Set<String> = ["no idea", "not sure", "dont know", "dont know this one", "don t know", "don t know this one", "who knows", "any ideas", "anyone know this", "anybody know this", "can t read this", "cant read this"]
    private static let standIns: Set<String> = ["n a", "null", "nil", "undefined", "nan", "none", "blank", "blank track", "empty", "empty track", "unnamed", "noname", "no name", "name", "song name", "song title", "track title", "track name", "title here", "song name here", "need title", "title needed", "name needed", "need name", "dunno", "mystery song", "mystery tune", "unidentified instrumental", "unidentified tune", "unidentified track", "lorem ipsum", "asdf", "asdfasdf", "missing title", "title missing", "ref", "曲", "歌曲"]
    private static let counted: Set<String> = ["track", "trackcda", "song", "title", "titel", "piste", "pista", "traccia", "spår", "spar", "spur", "faixa", "utwor", "utwór", "trk", "audiotrack", "untitled", "untitledtrack", "untitledsong", "unknown", "unknowntrack", "unknownsong", "recording", "newrecording", "voice", "voicememo", "take", "t", "no"]

    /// "Bertha??", "blues in G?", "some slow one", "new one": the writer's best guess.
    static func isDoubted(_ s: String) -> Bool {
        let k = foldKey(s), w = k.split(separator: " ").map(String.init)
        if NamelessTitles.read(s) == .doubted { return true }
        if ["something", "new one", "newer one", "old one", "slow one", "cover tune", "cover song", "a cover", "some cover", "new tune", "another new one", "some instrumental", "help me with this one"].contains(k) || w.count > 2 && w[0] == "some" && w[w.count - 1] == "one" { return true }
        guard s.hasSuffix("?") || s.hasSuffix("?)") else { return false }
        if s.hasSuffix("??") || s.hasSuffix("(?)") { return true }
        // "Who Are You?", "Is It Like Today?": songs do ask. "Bertha?" doesn't.
        if !w.contains(where: asking.contains) { return true }
        return w.count < 5 && NameTables.title(key: k, band: nil) == .unknown && (["jam", "instrumental", "blues", "reel", "medley", "drums", "song", "tune", "cover"].contains { w.contains($0) })
    }

    private static let asking: Set<String> = ["who", "whos", "what", "whats", "when", "where", "wheres", "why", "which", "whose", "how", "hows", "is", "isn", "are", "aren", "am", "was", "were", "do", "don", "does", "doesn", "did", "didn", "have", "haven", "has", "had", "can", "could", "will", "won", "would", "wouldn", "should", "shall", "may", "ain", "aint", "isnt", "dont", "didnt", "cant", "wont", "you", "ya", "remember", "anybody", "anyone", "ready", "got", "want", "est", "que", "qui", "quoi", "wer", "wo", "warum", "quien", "donde", "por", "right", "really", "ok", "huh", "eh", "if",
        "whod", "whatd", "whered", "howd", "me", "my", "we", "she", "he", "they", "tu", "te", "toi", "moi", "vous", "quand", "comment", "pourquoi", "combien", "ou", "mi", "ti", "chi", "cosa", "come", "quando", "perche", "como", "cuando", "quiere", "du", "sie", "ich", "wie", "wann", "ist", "bist", "hast", "sind"]

    /// "Bis - Paper Lantern", "EC Paper Lantern" at the end of the night, and no title before them so: the song without the word.
    static func encores(_ titles: [String?]) -> [(Int, String)] {
        func plain(_ s: String) -> String? {
            let w = s.split(separator: " ", maxSplits: 1).map(String.init)
            guard w.count == 2 else { return nil }
            let k = foldKey(w[0]), word = String(k.prefix { !("0"..."9").contains($0) }), rest = trim(w[1], " -–:")
            guard !rest.isEmpty, ["ec", "enc", "encore", "bis", "zugabe", "rappel", "toegift", "앵콜", "앙코르", "アンコール"].contains(word) else { return nil }
            let isMarked = word != k || w[0].hasSuffix(":") || w[1].hasPrefix("- ") || w[1].hasPrefix("– ") || w[1].hasPrefix(": ") || w[0] == "EC" || word.utf8.first! > 0x7F
            return isMarked ? rest : nil
        }
        let read = titles.map { $0.flatMap(plain) }
        guard titles.count > 2, let first = read.firstIndex(where: { $0 != nil }), first > 0, first * 2 >= titles.count, read[first...].count(where: { $0 == nil }) < 3 else { return [] }
        return read.enumerated().compactMap { i, t in t.map { (i, $0) } }
    }

    /// The crowd calling the band back: a short track that is called "Encore" and nothing else. A longer one is the encore itself, whose song has no name.
    static func isEncoreCall(_ s: String, _ seconds: Double?) -> Bool { ["encore", "encores", "encore call"].contains(foldKey(s)) && (seconds.map { $0 < 150 } ?? false) }

    private static let betweenSongs: Set<String> = ["tuning", "banter", "crowd", "intro", "introduction", "introductions", "band introductions", "band intros", "stage banter", "applause", "encore break", "crowd noise", "talk", "talking", "stage announcements", "announcements", "announcer", "tape flip", "noise", "dead air", "band intro"]
    static func isBetweenSongs(_ s: String) -> Bool {
        let k = foldKey(s)
        return betweenSongs.contains(k) || k.hasSuffix(" banter") || k.hasSuffix(" tuning") || (k.hasPrefix("crowd") && k.utf8.count < 20) || k.hasPrefix("tuning")
    }

    /// Puts back titles that were cut at their own comma.
    private static func mended(_ list: TrackList, _ whole: Set<String>) -> TrackList? {
        var out: [TextTrack] = [], i = 0
        while i < list.tracks.count {
            var t = list.tracks[i], used = 1
            for k in stride(from: min(4, list.tracks.count - i), to: 1, by: -1) where whole.contains(foldKey(list.tracks[i..<(i + k)].map(\.title).joined(separator: " "))) {
                t.title = list.tracks[i..<(i + k)].map(\.title).joined(separator: ", "); t.segue = list.tracks[i + k - 1].segue; used = k; break
            }
            out.append(t); i += used
        }
        return out.count < list.tracks.count ? TrackList(tracks: out, numbered: false) : nil
    }

    /// Songs that run together in one file: the list's own times add up to the file's, or its ">" marks account for every song too many.
    private static func joined(_ list: TrackList, _ files: [AudioFile]) -> TrackList? {
        let n = files.count, m = list.tracks.count
        guard m > n, n > 1, m <= n * 3 else { return nil }
        let lengths = files.compactMap(\.seconds), times = list.tracks.map(\.seconds)
        var runs: [Range<Int>] = []
        if lengths.count == n, !times.contains(where: { $0 == nil }), !list.timesAreOffsets {
            var j = 0
            for s in lengths {
                var e = j, sum = 0.0
                while e < m, e - j < 6 { sum += times[e]!; e += 1; if abs(sum - s) <= max(4, s * 0.02) { break }; if sum > s { return nil } }
                guard e > j, abs(sum - s) <= max(4, s * 0.02) else { return nil }
                runs.append(j..<e); j = e
            }
            guard j == m else { return nil }
        } else if lengths.count == n, n > 3 {
            var j = 0
            while j < m { var e = j + 1; while e < m, list.tracks[e - 1].segue { e += 1 }; runs.append(j..<e); j = e }
            guard runs.count == n else { return nil }
            // The joined files should be the long ones.
            let one = runs.indices.filter { runs[$0].count == 1 }.map { lengths[$0] }.sorted()
            guard one.count > 1, runs.indices.allSatisfy({ runs[$0].count == 1 || lengths[$0] > one[one.count / 2] * 1.3 }) else { return nil }
        } else { return nil }
        let tracks = runs.map { r in
            var t = list.tracks[r.lowerBound]
            t.title = list.tracks[r].map(\.title).joined(separator: " > "); t.segue = list.tracks[r.upperBound - 1].segue
            t.seconds = nil; t.number = nil; t.fileName = nil
            return t
        }
        return TrackList(tracks: tracks, numbered: list.numbered || !times.contains { $0 == nil })
    }

    /// Files that say nothing about their songs: only counts, positions and lengths can place them.
    private static func blind(_ files: [AudioFile], _ list: TrackList) -> ([Int?], Int) {
        let n = files.count, m = list.tracks.count
        let times = list.tracks.map(\.seconds), timed = times.compactMap { $0 }.count
        let lengths = files.map(\.seconds), allLengths = !lengths.contains { $0 == nil }
        let useTimes = timed * 10 >= m * 7 && !list.timesAreOffsets && allLengths
        func close(_ i: Int, _ j: Int) -> Bool { if let a = lengths[i], let b = times[j] { return abs(a - b) <= max(4, a * 0.02) }; return false }

        if n == m {
            let same: [Int?] = (0..<n).map { $0 }
            if useTimes { return (same, (0..<n).filter { close($0, $0) }.count * 10 >= n * 7 ? 3 : 2) }
            return (same, discsAgree(files, list) ? 3 : 2)
        }
        if useTimes {
            var p = align(n, m) { i, j in close(i, j) ? 1 : 0 }
            if p.compactMap({ $0 }).count * 10 >= min(n, m) * 7 { bridge(&p, m); return (p, 3) }
        }
        // Same positions written in both places: "d2t03" and "Disc 2 … 3."
        if list.numbered, let p = byPosition(files, list) { return (p, 3) }
        // One disc is written out and has as many songs as files; the other was left blank.
        if n > m, m > 1 {
            let at = files.map { $0.name.code?.disc ?? $0.part?.disc ?? $0.info.tags.disc ?? 0 }
            var p = [Int?](repeating: nil, count: n), hits = 0
            for d in Set(at) where d > 0 {
                let mine = at.indices.filter { at[$0] == d }, theirs = list.tracks.indices.filter { list.tracks[$0].disc == d }
                if mine.count == theirs.count { for (i, j) in zip(mine, theirs) { p[i] = j }; hits += mine.count }
            }
            if hits == m { return (p, 3) }
        }
        // Files 1, 2, 4 … 11 beside eleven songs: number 3 isn't here.
        let codes = files.compactMap { $0.name.code.map { $0.disc == nil && $0.set == nil && $0.sub == 0 ? $0.track : 0 } }
        if n < m, n > 2, codes.count == n, Set(codes).count == n, codes.min()! > 0, codes.max()! == m, !list.tracks.contains(where: { $0.disc != nil && $0.number != nil && $0.disc != list.tracks[0].disc }) { return (codes.map { $0 - 1 }, 3) }
        // Entries for talk and tuning that nobody made a file of
        let songs = list.tracks.indices.filter { !isBetweenSongs(list.tracks[$0].title) }
        if songs.count == n { return (songs.map { $0 }, 2) }
        if n == m + 1, allLengths {
            // One very short file at either end is the crowd, not a song.
            let l = lengths.map { $0! }, others = l.dropFirst().dropLast().min() ?? 0
            if l[0] < 75, l[0] * 2 < others, l[n - 1] > 75 { return ([nil] + (0..<m).map { $0 }, 2) }
            if l[n - 1] < 75, l[n - 1] * 2 < others, l[0] > 75 { return ((0..<m).map { $0 } + [nil], 2) }
        }
        return ([Int?](repeating: nil, count: n), 0)
    }

    private static func discsAgree(_ files: [AudioFile], _ list: TrackList) -> Bool {
        func runs(_ v: [Int]) -> [Int] { var out: [Int] = [], last: Int?; for x in v { if x == last { out[out.count - 1] += 1 } else { out.append(1); last = x } }; return out }
        let a = files.map { $0.name.code?.disc ?? $0.part?.disc ?? $0.info.tags.disc ?? 0 }, b = list.tracks.map { $0.disc ?? 0 }
        guard Set(a).count > 1 else { return list.numbered }
        return runs(a) == runs(b)
    }

    private static func byPosition(_ files: [AudioFile], _ list: TrackList) -> [Int?]? {
        var at: [String: Int] = [:]
        for (k, t) in list.tracks.enumerated() {
            guard let num = t.number else { return nil }
            let key = "\(t.disc ?? 0).\(num)"
            if at[key] != nil { return nil }
            at[key] = k
        }
        let hasDiscs = list.tracks.contains { $0.disc != nil }
        var out: [Int?] = [], hits = 0
        for f in files {
            guard let c = f.name.code else { return nil }
            let d = c.disc ?? f.part?.disc ?? 0
            if !hasDiscs, d > 1 { return nil }
            let k = at["\(hasDiscs ? d : 0).\(c.track)"]
            out.append(k); if k != nil { hits += 1 }
        }
        // Only a list the files run past, by one file at most a disc, proves its positions.
        return hits == list.tracks.count && hits * 10 >= files.count * 9 ? out : nil
    }

    // MARK: Whole shows in one file

    /// Songs inside a few long files, from a cue sheet or times in the text. nil when the files are per song.
    static func longFiles(_ files: [AudioFile], cues: [CueSheet], lists: [TrackList]) -> (tracks: [SortedTrack], question: Question?)? {
        guard files.count <= 8, !files.isEmpty else { return nil }
        let seconds = files.map { $0.seconds ?? 0 }
        var fromCue: [SortedTrack] = [], covered = 0
        for f in files {
            var sheets = cues
            if let c = f.info.tags.cueSheet { sheets.insert(CueSheet.parse(c), at: 0) }
            var picked: [CueTrack] = []
            for c in sheets where c.tracks.count > 1 {
                if let i = c.files.firstIndex(where: { stem($0).0.lowercased() == f.stem.lowercased() }) { picked = c.tracks.filter { $0.file == i } }
                else if files.count == 1, c.files.count <= 1 { picked = c.tracks }
                if picked.count > 1 { break }
            }
            guard picked.count > 1, zip(picked, picked.dropFirst()).allSatisfy({ $0.start < $1.start }) else { continue }
            covered += 1
            for (k, t) in picked.enumerated() {
                let end = k + 1 < picked.count ? picked[k + 1].start : f.seconds
                let c = t.title.map { TitleCleaner.clean($0) }
                let known = c.map { !$0.title.isEmpty && !TitleCleaner.isGeneric($0.title) } ?? false
                fromCue.append(SortedTrack(number: fromCue.count + 1, title: known ? Finding(c!.title, .sure, evidence: ["cue sheet"]) : .unknown, segue: c?.segue ?? false,
                                           file: f.path, startSeconds: t.start, seconds: end.map { max(0, $0 - t.start) }, note: c?.note))
            }
        }
        if covered == files.count {
            // The text may know titles the cue sheet doesn't.
            if let l = lists.first(where: { $0.tracks.count == fromCue.count }) {
                for i in fromCue.indices {
                    fromCue[i].set = l.tracks[i].set; fromCue[i].segue = fromCue[i].segue || l.tracks[i].segue
                    if fromCue[i].title.value == nil { fromCue[i].title = Finding(l.tracks[i].title, .likely, evidence: ["text file"]) }
                }
            }
            let nameless = fromCue.contains { $0.title.value == nil }
            return (fromCue, nameless ? Question(.songs, "The cue sheet marks \(fromCue.count) songs but doesn't name them all. What are they?") : nil)
        }
        // A file for each side of the tapes, and the songs written side by side by side
        func sides(_ l: TrackList) -> [[TextTrack]]? {
            var g: [[TextTrack]] = []
            for t in l.tracks { if t.side == nil { return nil }; if t.side == g.last?.first?.side { g[g.count - 1].append(t) } else { g.append([t]) } }
            return g.count == files.count && l.tracks.count >= files.count + 2 ? g : nil
        }
        // Names or numbers may have been taken for tape sides already; the text's order is the tapes' order.
        let taped = files.count > 1 && files.allSatisfy { $0.name.title == nil && ($0.seconds ?? 900) > 420 } ? lists.lazy.compactMap(sides).first : nil
        func rank(_ l: TrackList) -> Int { l.tracks.compactMap(\.seconds).count * 4 + (l.numbered ? 1 : 0) }
        let list: TrackList
        if let taped { list = TrackList(tracks: taped.flatMap { $0 }, numbered: false) }
        else if let l = lists.filter({ $0.tracks.count >= files.count * 3 }).max(by: { rank($0) < rank($1) }), seconds.reduce(0, +) / Double(files.count) > 900 { list = l }
        else { return nil }
        // Which songs are in which file: one per disc, or one per set with the encore on the last.
        var share: [[TextTrack]] = files.count == 1 ? [list.tracks] : taped ?? []
        if files.count > 1, share.isEmpty {
            func disc(_ t: TextTrack) -> String { t.disc.map { "\($0)" } ?? "" }
            func set(_ t: TextTrack) -> String { if case .set(let n)? = t.set { "\(n)" } else { "" } }
            for key in [disc, set] {
                var groups: [[TextTrack]] = [], last: String?
                for t in list.tracks { let k = key(t); if groups.isEmpty || (k != last && !k.isEmpty) { groups.append([t]); last = k } else { groups[groups.count - 1].append(t) } }
                if groups.count == files.count { share = groups; break }
            }
        }
        guard !share.isEmpty || files.count <= 4 else { return nil }
        guard !share.isEmpty else {
            let tracks = files.enumerated().map { SortedTrack(number: $0 + 1, set: $1.part?.set, title: .unknown, file: $1.path, seconds: $1.seconds) }
            return (tracks, Question(.songs, "The text file lists \(list.tracks.count) songs for \(files.count) long files. Which songs are on which file?"))
        }
        var out: [SortedTrack] = []
        for (f, songs) in zip(files, share) {
            let t = songs.map(\.seconds), total = f.seconds
            var starts = [Double?](repeating: nil, count: songs.count)
            if !t.contains(where: { $0 == nil }) {
                if TrackList(tracks: songs, numbered: false).timesAreOffsets, total == nil || t.last!! < total! { starts = t }
                else if let total, abs(t.map { $0! }.reduce(0, +) - total) <= max(20, total * 0.03) { var at = 0.0; for i in songs.indices { starts[i] = at; at += t[i]! } }
            }
            let known = !starts.contains { $0 == nil }
            for (i, s) in songs.enumerated() {
                let end = i + 1 < songs.count ? starts[i + 1] : total
                // Without times only the first song has a known start; the rest are listed, not guessed at.
                let start = known ? starts[i] : (i == 0 ? 0 : nil)
                out.append(SortedTrack(number: out.count + 1, set: s.set, title: isUnnamed(s.title) ? .unknown : Finding(s.title, known ? .sure : .likely, evidence: ["text file"]), segue: s.segue, file: f.path,
                                       startSeconds: start, seconds: known ? end.map { max(0, $0 - start!) } : (i == 0 ? total : nil), note: s.note))
            }
        }
        return (out, nil)
    }
}
