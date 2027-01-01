/// The reader says a folder holds several shows, and the files' own names say which is whose.
extension Lookup {
    /// The shows, sorted anew one by one; those that are still unsure can be looked up themselves. nil: one show, or nothing tells the files
    /// apart. The discs, sides and sets of one show never do. `files` is everything found under the chosen folder.
    public static func split(_ reply: LookupReply, _ show: SortedShow, request: LookupRequest, in files: [InputFile]) -> [SortedShow]? {
        guard reply.version == 1, reply.contains == .severalShows, show.duplicates.isEmpty, Set(request.files.map(\.path)) == Set(show.tracks.map(\.file)) else { return nil }
        let paths = request.files.map(\.path)
        let homes = Set(paths.map { Grouping.dirName($0).0 } + show.folders + [show.textFile].compactMap { $0 }.map { Grouping.dirName($0).0 })
        let beside = files.filter { $0.audio == nil && homes.contains(Grouping.dirName($0.path).0) }
        let pages = beside.compactMap { $0.text.map { TextFileDecoding.decode($0) } }
        guard paths.count > 1 else { return nil }
        let times = byNight(paths) == nil ? byTime(paths) : nil, artists = Dictionary(files.compactMap { f in f.audio?.tags.artist.map { (f.path, foldKey($0)) } }, uniquingKeysWith: { a, _ in a }), acts = byBand(paths, artists, folder: show.folders.first ?? "", pages)
        guard let parts = byNight(paths) ?? times?.parts ?? byRun(paths) ?? acts?.parts else { return nil }
        let nights = names(paths).map(night)
        var out: [SortedShow] = []
        for p in parts {
            let mine = Set(p), audio = files.filter { $0.audio != nil && mine.contains($0.path) }
            // A page named after one part's files isn't about the other's.
            let result = Sorter.sort(audio + beside.filter { page in !isOthers(page.path, mine: p, all: paths) })
            guard result.loose.isEmpty, result.shows.count == 1, var s = result.shows.first, Set(s.tracks.map(\.file)) == mine else { return nil }
            // The night that told them apart, whatever a page over both says
            let own = Set(paths.indices.filter { mine.contains(paths[$0]) }.map { nights[$0] })
            if own.count == 1, let d = own.first!, s.date.value != d { s.date = Finding(d, .likely, evidence: ["file names"]); s.questions.removeAll { $0.topic == .date } }
            out.append(s)
        }
        // Two bands on one night: each part's files carry their own band's name.
        let marks = parts.compactMap(SharedBill.mark)
        let bands = (marks.count == parts.count ? SharedBill.names(marks, lines: SharedBill.lines(show.folders.first ?? "", pages)) : nil) ?? (parts == acts?.parts ? acts?.bands : nil)
        if let bands {
            for i in out.indices {
                SharedBill.name(&out[i], bands[i], others: bands.filter { $0 != bands[i] })
                // "late show" in the note is about the night, and tells none of the two from the other.
                if times == nil { out[i].showOfDay = nil }
            }
        }
        carry(reply, request, times: times?.keys, isTold: bands != nil || times != nil, nights: parts.map { p in Set(p.map { nights[paths.firstIndex(of: $0)!] }) }, &out)
        for i in out.indices {
            out[i].questions.removeAll { $0.topic == .grouping }
            doubtShared(out, &out[i], i)
        }
        return Set(out.map(\.id)).count == out.count ? out : nil
    }

    /// What the reply says holds for every file, so each part gets it where it has no answer itself: the place, and the day when something else still tells the parts
    /// apart. Only what the text bears out; a guess would be the same guess twice.
    private static func carry(_ reply: LookupReply, _ request: LookupRequest, times: [String]?, isTold: Bool, nights: [Set<ShowDate?>], _ out: inout [SortedShow]) {
        let sent = SentText(request), told = reply.date.flatMap { f in f.value.flatMap(day).flatMap { $0.isComplete && isChecked(f, $0, sent) ? $0 : nil } }
        if let times {
            for i in out.indices {
                if times[i] == "early" || times[i] == "late" { out[i].showOfDay = times[i] }
                // "show 1" and "show 2" can be two nights, unless the day holds for both.
                else if told != nil, Set(times) == ["1", "2"] { out[i].showOfDay = times[i] == "1" ? "early" : "late" }
            }
        }
        let isTold = isTold && (times == nil || Set(out.map(\.showOfDay)).count == out.count && !out.contains { $0.showOfDay == nil })
        for i in out.indices {
            var rival = Rival(out[i], request)
            rival.isShaky = true
            if isTold, told != nil, nights[i] == [nil], out[i].date.certainty == .unsure { leadDate(reply.date, sent, rival, &out[i]) }
            if let p = reply.place, p.basis == .stated, sent.holds(p.quote), out[i].place.certainty == .unsure { leadPlace(p, sent, rival, &out[i]) }
        }
    }

    /// One page can't give two shows the same night or the same songs.
    private static func doubtShared(_ all: [SortedShow], _ s: inout SortedShow, _ i: Int) {
        let others = all.indices.filter { $0 != i }.map { all[$0] }, label = s.textFile.map { [$0] } ?? []
        // Two bands can play one night.
        func isOtherBand(_ o: SortedShow) -> Bool { o.band.certainty > .unsure && s.band.certainty > .unsure && o.band.value.map { a in s.band.value.map { !Facts.related(a, $0) } ?? false } ?? false }
        func isPaged<V>(_ f: Finding<V>) -> Bool { !label.isEmpty && f.evidence.allSatisfy { ["text file", "cue sheet"].contains($0) } }
        if s.date.certainty > .unsure, others.contains(where: { $0.date.value == s.date.value && !isOtherBand($0) && ($0.showOfDay == nil || $0.showOfDay == s.showOfDay) }) {
            s.date.certainty = .unsure
            ask(Question(.date, "Two shows were in this folder. Which of them was on this day?", choices: [s.date.value?.text].compactMap(\.self)), &s)
        }
        let titles = s.tracks.map(\.title.value)
        if titles.contains(where: { $0 != nil }), s.tracks.contains(where: { isPaged($0.title) }), others.contains(where: { o in o.tracks.map(\.title.value).starts(with: titles) || titles.starts(with: o.tracks.map(\.title.value)) }) {
            for k in s.tracks.indices where isPaged(s.tracks[k].title) { s.tracks[k].title.certainty = .unsure }
            ask(Question(.songs, "Two shows were in this folder. Are these this one's songs?"), &s)
        }
    }

    private static func isOthers(_ page: String, mine: [String], all: [String]) -> Bool {
        let name = stem(page), rest = all.filter { !mine.contains($0) }
        func fits(_ p: [String]) -> Bool { name.utf8.count > 2 && p.contains { stem($0).hasPrefix(name) } }
        if fits(rest), !fits(mine) { return true }
        func nights(_ p: [String]) -> Set<ShowDate> { Set(p.compactMap { night(Grouping.dirName($0).1) }) }
        guard let d = night(Grouping.dirName(page).1) else { return false }
        return nights(rest).contains(d) && !nights(mine).contains(d)
    }
    private static func stem(_ p: String) -> String {
        let name = Grouping.dirName(p).1
        return foldKey(name.utf8.lastIndex(of: 46).map { String(name[..<$0]) } ?? name)
    }

    // MARK: Telling them apart

    /// What each path has beyond the folder they share
    private static func names(_ paths: [String]) -> [String] {
        let split = paths.map(splitPath)
        var n = 0
        while let c = split[0].dropLast().dropFirst(n).first, split.allSatisfy({ $0.count > n + 1 && $0[n] == c }) { n += 1 }
        return split.map { $0.dropFirst(n).joined(separator: " / ") }
    }

    private static func night(_ s: String) -> ShowDate? {
        let h = DateScanner.scan(tidy(s)).filter { $0.isComplete && !$0.isRange }
        return h.count == 1 && h[0].dates.count == 1 ? h[0].dates[0] : nil
    }

    private static func group(_ paths: [String], _ key: (String) -> String?) -> [[String]]? { keyed(paths, key)?.parts }
    private static func keyed(_ paths: [String], _ key: (String) -> String?) -> (parts: [[String]], keys: [String])? {
        var order: [String] = [], by: [String: [String]] = [:]
        for (p, n) in zip(paths, names(paths)) {
            guard let k = key(n) else { return nil }
            if by[k] == nil { order.append(k) }
            by[k, default: []].append(p)
        }
        return (2...12).contains(order.count) ? (order.map { by[$0]! }, order) : nil
    }

    /// Every file, or the folder it lies in, has its night.
    private static func byNight(_ paths: [String]) -> [[String]]? { group(paths) { night($0)?.text } }

    /// "early/01", "late_show_03", "show2-04": every file says which of the day's shows it is from.
    private static func byTime(_ paths: [String]) -> (parts: [[String]], keys: [String])? {
        let marks = Dictionary(zip(paths, names(paths).map(mark)), uniquingKeysWith: { a, _ in a })
        let g = keyed(paths) { n in
            // "01 Early Morning Rain"
            if marks.values.contains("") { return nil }
            let w = words(n), isEarly = w.contains { ["early", "matinee", "afternoon"].contains($0) }, isLate = w.contains { ["late", "evening"].contains($0) }
            if isEarly != isLate { return isEarly ? "early" : "late" }
            if isEarly { return nil }
            let counts = Set(w.indices.compactMap { i -> Int? in
                if w[i].hasPrefix("show"), let n = Int(w[i].dropFirst(4)) { return n }
                guard w[i] == "show" else { return nil }
                return i > 0 ? count[w[i - 1]] ?? (i + 1 < w.count ? count[w[i + 1]] : nil) : i + 1 < w.count ? count[w[i + 1]] : nil
            })
            return counts.count == 1 ? "\(counts.first!)" : nil
        }
        // "Late in the Evening" is a song: what tells the shows apart is written the same way on all of its files.
        return g?.parts.allSatisfy { Set($0.map { marks[$0]! }).count == 1 } == true ? g : nil
    }
    private static let count = ["1st": 1, "first": 1, "one": 1, "1": 1, "2nd": 2, "second": 2, "two": 2, "2": 2, "3rd": 3, "third": 3, "three": 3, "3": 3]

    /// "river01" … "river08" beside "lake01" … "lake07": two ways of naming files, and each counts from one.
    private static func byRun(_ paths: [String]) -> [[String]]? {
        guard let g = group(paths, { n in let m = mark(n); return m.isEmpty || isPart(m) ? nil : m }), g.allSatisfy({ $0.count > 2 }) else { return nil }
        for part in g {
            let counts = part.compactMap { p -> Int? in
                let b = Bytes(Grouping.dirName(p).1.utf8), digits = b.drop { !$0.isDigit }.prefix(while: \.isDigit)
                return digits.count < 4 ? Int(string(Bytes(digits))) : nil
            }
            guard counts.sorted() == Array(1...part.count) else { return nil }
        }
        return g
    }

    /// The folder names two bands, and every file says whose it is: in its artist tag, or its name ("a01 Wilco - Long Road"). First all of one's, then all of the other's.
    static func byBand(_ paths: [String], _ artist: [String: String], folder: String, _ pages: [String]) -> (parts: [[String]], bands: [String])? {
        for l in SharedBill.lines(folder, []) + pages.flatMap({ splitLines($0).filter { $0.utf8.contains(where: \.isLetter) }.prefix(4) }) {
            let bands = SharedBill.acts(l)
            guard (2...6).contains(bands.count), Set(bands.map(foldKey)).count == bands.count else { continue }
            var owner: [Int] = []
            for p in paths {
                let name = " " + foldKey(string(Bytes(Grouping.dirName(p).1.utf8))) + " "
                let hits = bands.indices.filter { b in
                    let k = words(bands[b]).filter { $0 != "the" }.joined(separator: " ")
                    return k.utf8.count > 1 && (artist[p].map { words($0).filter { $0 != "the" }.joined(separator: " ") == k } ?? (find(" " + k + " ", in: Bytes(name.utf8)) != nil))
                }
                guard hits.count == 1 else { break }
                owner.append(hits[0])
            }
            let runs = owner.indices.filter { $0 == 0 || owner[$0] != owner[$0 - 1] }.map { owner[$0] }
            guard owner.count == paths.count, runs.count > 1, Set(runs).count == runs.count, runs.allSatisfy({ r in owner.count { $0 == r } > 1 }) else { continue }
            return (runs.map { r in paths.indices.filter { owner[$0] == r }.map { paths[$0] } }, runs.map { Gazetteer.band(bands[$0])?.name ?? presentable(bands[$0]) })
        }
        return nil
    }

    /// The words in front of a file's number, its folder's among them
    private static func mark(_ n: String) -> String {
        let (dir, name) = Grouping.dirName(n)
        return trim(foldKey(dir + " " + string(Bytes(name.utf8).prefix { !$0.isDigit })))
    }

    /// "d1", "Side B", "set 2", "cd one": a part of one show. So is a single letter, and two marks that differ only by a count.
    private static func isPart(_ m: String) -> Bool {
        m.split(separator: " ").contains { w in
            w.utf8.count == 1 || w.utf8.contains(where: \.isDigit) || partWords.contains(String(w)) || ["disc", "disk", "side", "tape", "set", "part", "reel"].contains { w.hasPrefix($0) && w.utf8.count < $0.utf8.count + 3 }
        }
    }
    private static let partWords: Set<String> = ["cd", "disc", "disk", "side", "tape", "set", "sets", "part", "pt", "reel", "encore", "encores", "enc", "filler", "bonus", "soundcheck", "track", "trk", "volume", "vol", "first", "second", "third", "one", "two", "three", "four", "i", "ii", "iii", "acoustic", "electric", "intro", "left", "right", "front", "back", "dat", "cassette", "md"]
}
