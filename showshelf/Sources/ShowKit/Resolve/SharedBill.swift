/// One folder, one night, two bands: "wilco01 …" beside "hottuna01 …", and a note or the folder that names both.
enum SharedBill {
    /// Whose each part is. `marks`: what the files of each part have in front of their numbers. nil unless every mark is a different name on one line of `lines`.
    static func names(_ marks: [String], lines: [String]) -> [String]? {
        if marks.contains(where: Piles.isSide) { return nil }
        let marks = marks.map { string(Bytes(foldKey($0).utf8.filter(\.isLetter))) }
        guard (2...6).contains(marks.count), Set(marks).count == marks.count, marks.allSatisfy({ $0.utf8.count > 1 }) else { return nil }
        func read(_ pieces: [String]) -> [String]? {
            // "Ebbets Field" and "Denver" are where, not who.
            let all = pieces.filter(isAct), hits = marks.map { m in all.filter { fits(m, $0) } }
            guard hits.allSatisfy({ h in Set(h.map(foldKey)).count == 1 }), Set(hits.map { foldKey($0[0]) }).count == marks.count else { return nil }
            // "River / Lake / Two Trains" is a list of songs.
            let isWhole = all.allSatisfy { p in hits.contains { $0.contains(p) } }
            guard isWhole || hits.allSatisfy({ Gazetteer.band($0[0]) != nil }) else { return nil }
            return hits.map { Gazetteer.band($0[0])?.name ?? presentable($0[0]) }
        }
        for l in lines { if let r = read(pieces(l)) { return r } }
        // "Wilco:" and "Hot Tuna:" over their own songs
        return read(lines.map { trim($0) }.filter { $0.hasSuffix(":") && $0.utf8.count < 40 }.map { String($0.dropLast()) }.filter { ShowTextParser.heading($0).set == nil })
    }

    private static func isAct(_ s: String) -> Bool { Gazetteer.band(s) != nil || !Gazetteer.isRoom(s) && !isTown(s) }
    /// The bands a line may name
    static func acts(_ line: String) -> [String] { pieces(line).filter(isAct) }

    private static func isTown(_ s: String) -> Bool {
        let w = words(s)
        return Gazetteer.isCity(s) || w.count > 1 && Gazetteer.region(w[w.count - 1]) != nil && Gazetteer.isCity(w.dropLast().joined(separator: " ")) || Gazetteer.region(s) != nil
    }

    /// The names on a line, without the night beside them
    private static func pieces(_ l: String) -> [String] {
        guard l.utf8.count < 200 else { return [] }
        var b = Bytes(tidy(l).utf8)
        for h in DateScanner.scan(b).reversed() where h.isComplete { b.replaceSubrange(h.range, with: Bytes(" / ".utf8)) }
        var out = [string(b)]
        for cut in [" / ", "/", " + ", " & ", " and ", ", ", "; ", " with ", " w/ ", " vs ", " vs. ", " opening for ", " opens for ", " opened for ", " supporting ", " - ", ": "] { out = out.flatMap { splitOn(cut, $0) } }
        return out.map { trim($0, " -_.,()[]") }.filter { (1...5).contains(words($0).count) }
    }

    /// "hottuna", "tuna", "hot" and "ht" for Hot Tuna
    private static func fits(_ mark: String, _ name: String) -> Bool {
        let w = words(name).filter { $0 != "the" }.map { string(Bytes($0.utf8.filter(\.isLetter))) }.filter { !$0.isEmpty }
        guard !w.isEmpty else { return false }
        if w.count > 1, mark == string(Bytes(w.map { $0.utf8.first! })) { return true }
        return mark.utf8.count > 2 && w.indices.contains { w[$0...].joined().hasPrefix(mark) }
    }

    /// What the files of one part have in common in front of their numbers, or the folder they lie in
    static func mark(_ files: [String]) -> String? {
        let split = files.map(Grouping.dirName), heads = Set(split.map { foldKey(string(Bytes($0.1.utf8).prefix { !$0.isDigit })) })
        if heads.count == 1, heads.first!.utf8.contains(where: \.isLetter) { return heads.first! }
        let dirs = Set(split.map(\.0))
        return dirs.count == 1 && heads == [""] ? splitPath(dirs.first!).last : nil
    }

    static func lines(_ folder: String, _ pages: [String]) -> [String] {
        splitPath(folder).suffix(2).reversed() + pages.flatMap { Array(splitLines(String(decoding: Bytes($0.utf8.prefix(8000)), as: UTF8.self)).filter { $0.utf8.contains(where: \.isLetter) }.prefix(80)) }.enumerated().filter { $0.offset < 8 || trim($0.element).hasSuffix(":") }.map(\.element)
    }

    /// The folder names two bands, and every file says whose it is: in its artist tag, or its name ("a01 Wilco - Long Road"). First all of one's, then all of the other's.
    static func byBand(_ paths: [String], _ artist: [String: String], folder: String, _ pages: [String]) -> (parts: [[String]], bands: [String])? {
        for l in lines(folder, []) + pages.flatMap({ splitLines($0).filter { $0.utf8.contains(where: \.isLetter) }.prefix(4) }) {
            let bands = acts(l)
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

    /// Gives a part its own band. A room that is really the other band's name is no room.
    static func name(_ s: inout SortedShow, _ band: String, others: [String]) {
        if s.band.value.map({ Facts.related($0, band) && !others.contains(where: { o in Facts.related(s.band.value!, o) }) }) != true || s.band.certainty == .unsure {
            s.band = Finding(band, .likely, evidence: ["file names"])
        }
        s.questions.removeAll { $0.topic == .band }
        if let v = s.place.value?.venue, others.contains(where: { foldKey($0) == foldKey(v) }) || foldKey(v) == foldKey(band) {
            s.place.value!.venue = nil; s.place.certainty = .unsure
            s.questions.removeAll { $0.topic == .venue }
            s.questions.append(Question(.venue, s.place.value?.city.map { "Which venue in \($0) was this?" } ?? "Where was this show?"))
        }
    }
}

extension Draft {
    /// "krd96-02-11" says nothing by itself, but two folders beside it that begin the same way name their band, and the same one: worth offering, never more.
    static func suggestBands(_ drafts: [Draft]) {
        var named: [String: [String]] = [:]
        for d in drafts where d.show.band.certainty > .unsure { if let m = d.shelfLetters, let b = d.show.band.value, foldKey(b) != m { named[m, default: []].append(b) } }
        for d in drafts where d.show.band.certainty == .unsure {
            guard let m = d.shelfLetters, let all = named[m], all.count > 1, all.allSatisfy({ foldKey($0) == foldKey(all[0]) }) else { continue }
            let band = all[0]
            guard !(d.show.questions.filter { $0.topic == .band }.flatMap(\.choices) + [d.show.band.value].compactMap { $0 }).contains(where: { Facts.related($0, band) }) else { continue }
            let others = d.show.questions.first { $0.topic == .band }?.choices ?? []
            d.show.questions.removeAll { $0.topic == .band }
            d.show.questions.append(Question(.band, "Other folders here that begin with “\(m)” are by \(band). Is this one?", choices: [band] + others))
        }
    }
    /// "krd" of "krd1996-02-11.sbd": the short word in front of the date, when it is no band's whole name
    private var shelfLetters: String? {
        guard let last = splitPath(unit.folder).last else { return nil }
        let b = Bytes(last.utf8), front = b.prefix { $0.isLetter }
        guard (2...6).contains(front.count), front.count < b.count, case let rest = b[front.count...].drop(while: { [32, 45, 95, 46].contains($0) }), rest.first?.isDigit == true, DateScanner.scan(last).contains(where: { $0.isComplete || $0.isYearOnly || !$0.monthDay.isEmpty }) else { return nil }
        let m = string(front.map(\.lower))
        return Gazetteer.band(m) == nil ? m : nil
    }

    /// "Wilco & Hot Tuna 1994-07-20" with a01 … and b01 …, and the tags or the names give each run to one of the two
    var twoBands: [String]? { filesByBand?.bands }
    var filesByBand: (parts: [[String]], bands: [String])? {
        guard !unit.isSlice, unit.files.count > 3 else { return nil }
        let artists = Dictionary(unit.files.compactMap { f in f.info.tags.artist.map { (f.path, foldKey($0)) } }, uniquingKeysWith: { a, _ in a })
        return SharedBill.byBand(unit.files.map(\.path), artists, folder: unit.folder, [])
    }

    /// The parts of one folder on one night, each with its own band's name on its files
    static func bills(_ drafts: [Draft]) {
        for (folder, g) in Dictionary(grouping: drafts.filter { $0.unit.bill == nil }, by: { $0.unit.isSlice ? $0.unit.folder : Grouping.dirName($0.unit.folder).0 }) where (2...6).contains(g.count) {
            guard g[0].show.date.value?.isComplete == true, Set(g.map { $0.show.date.value }).count == 1, case let marks = g.compactMap({ SharedBill.mark($0.unit.files.map(\.path)) }), marks.count == g.count else { continue }
            var seen = Set<String>()
            let pages = g.flatMap(\.unit.texts).filter { !$0.isSidecar && seen.insert($0.path).inserted }.map(\.string)
            guard let names = SharedBill.names(marks, lines: SharedBill.lines(folder, pages)) else { continue }
            for (d, n) in zip(g, names) {
                SharedBill.name(&d.show, n, others: names.filter { $0 != n })
                // "late show" on the page over both tells neither from the other.
                if d.unit.showOfDay == nil, NameParser.parse(splitPath(folder).last ?? "").showOfDay == nil { d.show.showOfDay = nil }
            }
        }
    }
}
