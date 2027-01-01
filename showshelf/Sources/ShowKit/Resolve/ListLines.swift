/// "Tape 14 - Little Feat, Ebbets Field, 7/19/73" in a list kept somewhere else in the collection. The line that names a show's
/// folder or night is evidence for that show; the rest of the list is about others.
struct ListLines {
    struct Line { var path: String, text: String, rest: String, dates: [ShowDate], isByFolder: Bool }
    private struct Entry { var at: Int, text: String, key: String, words: [String], date: DateHit? }
    private struct List {
        var path: String, entries: [Entry], lines: [String]
        /// Where the part begins about what the writer is still looking for.
        var wishes: Set<Int>
    }
    private var lists: [List] = []

    /// Only pages with this many dated lines, or lines for as many folders, are lists.
    private static let least = 4
    private static let wanted: Set<String> = ["want", "wants", "wanted", "wish", "wishlist", "looking", "seeking", "iso", "need", "needed", "lost", "gone", "sold", "missing"]

    /// `isAll`: every page that looks like a list, wherever it lies. Else those in folders without songs, or called a list.
    init(_ files: [InputFile], isAll: Bool = false) {
        let texts = files.filter { $0.audio == nil && ($0.text?.count ?? 0) > 40 && $0.text!.count < 1_000_000 }
        guard !texts.isEmpty else { return }
        var playing = Set<String>()
        if !isAll { for f in files where f.audio != nil { playing.insert(Grouping.dirName(f.path).0) } }
        for f in texts {
            let (dir, name) = Grouping.dirName(f.path), dot = name.utf8.lastIndex(of: 46), stem = dot.map { String(name[..<$0]) } ?? name
            let ext = dot.map { string(name.utf8[name.utf8.index(after: $0)...].map(\.lower)) } ?? ""
            guard !Lookup.sidecars.contains(ext), !words(stem).contains(where: Self.wanted.contains) else { continue }
            let called = words(stem).contains { w in ["list", "catalog", "catalogue", "tapelist", "inventory", "index", "tapes", "shows"].contains(w) || w.hasSuffix("list") }
            guard isAll || called || !playing.contains(dir) else { continue }
            if let l = Self.read(TextFileDecoding.decode(f.text!, ext: ext), f.path) { lists.append(l) }
        }
    }

    var isEmpty: Bool { lists.isEmpty }

    private static func read(_ page: String, _ path: String) -> List? {
        var out: [Entry] = [], isWanted = false, wishes = Set<Int>()
        let lines = Array(splitLines(page).prefix(20_000))
        for (at, l) in lines.enumerated() {
            let text = trim(l)
            if text.isEmpty { continue }
            guard text.utf8.count > 5, text.utf8.count < 400 else { continue }
            let key = foldKey(text), w = key.split(separator: " ").map(String.init)
            let date = DateScanner.scan(text).filter { $0.isComplete && !$0.isRange }
            // "Still looking for:" holds until the next heading.
            if date.isEmpty, w.count < 6, w.contains(where: wanted.contains) { isWanted = true; wishes.insert(at); continue }
            if date.isEmpty, w.count < 6, text.utf8.last == 58 { isWanted = false }
            if isWanted || w.contains(where: wanted.contains) { continue }
            out.append(Entry(at: at, text: text, key: " " + key + " ", words: w, date: date.count == 1 ? date[0] : nil))
        }
        return out.count >= least ? List(path: path, entries: out, lines: lines, wishes: wishes) : nil
    }

    /// The page without what its writer is still looking for; nil when there is no such part.
    static func withoutWanted(_ page: String, stem: String) -> String? {
        if words(stem).contains(where: ["want", "wants", "wanted", "wishlist", "seeking"].contains) { return "" }
        guard page.utf8.count < 1_000_000 else { return nil }
        var out: [String] = [], isWanted = false, found = false
        for l in splitLines(page) {
            let w = words(l)
            if !w.isEmpty, w.count < 6, !l.utf8.contains(where: \.isDigit) {
                if w.starts(with: ["looking", "for"]) || w.starts(with: ["still", "looking", "for"]) || ["want", "wants", "wanted", "wishlist", "seeking"].contains(w[0]) || w.suffix(2) == ["want", "list"] || w.suffix(2) == ["wish", "list"] { isWanted = true; found = true }
                else if trim(l).utf8.last == 58 { isWanted = false }
            }
            if !isWanted { out.append(l) }
        }
        return found ? out.joined(separator: "\n") : nil
    }

    /// Whether the page is about many shows: dates of its own on many lines, or many of these folders.
    static func isList(_ page: String, folders: [String]) -> Bool {
        guard let l = read(page, "") else { return false }
        if Set(l.entries.compactMap { $0.date?.dates }).count >= least { return true }
        let keys = Set(folders.map { foldKey(splitPath($0).last ?? "") })
        return keys.count { k in !k.isEmpty && l.entries.contains { Self.rest($0.text, $0.key, k) != nil } } >= least
    }

    /// What the line says besides the folder's name; nil when it doesn't name that folder.
    private static func rest(_ text: String, _ line: String, _ name: String) -> String? {
        let b = Bytes(text.utf8)
        // "n1 = Pilot Light, Knoxville": at the start and set apart, a short name will do.
        for e in b.indices.prefix(80) where e > 0 && !b[e].isWord && foldKey(string(b[..<e])) == name {
            var k = e, gap = 0, isApart = false
            while k < b.count, !b[k].isWord, b[k] < 128 { if b[k] == 32 { gap += 1 }; if [9, 58, 61, 124, 45].contains(b[k]) { isApart = true }; k += 1 }
            if k < b.count, isApart || gap > 1 || isOwnName(name) { return string(b[k...]) }
            return nil
        }
        guard isOwnName(name), line.contains(" " + name + " ") else { return nil }
        for s in b.indices.reversed().prefix(80) where s > 0 && !b[s - 1].isWord && foldKey(string(b[s...])) == name {
            var k = s
            while k > 0, !b[k - 1].isWord, b[k - 1] < 128, b[k - 1] != 41 { k -= 1 }
            return string(b[..<k])
        }
        return text
    }

    /// Not a word that any line could hold by chance
    private static func isOwnName(_ key: String) -> Bool {
        let w = key.split(separator: " ").map(String.init)
        return key.utf8.count > 4 && key.utf8.contains(where: \.isLetter) && (w.count > 1 || key.utf8.contains(where: \.isDigit)) && !w.allSatisfy(Draft.shelfWords.contains) && DateScanner.scan(key).allSatisfy { !$0.isComplete }
    }

    /// The lines about each show. A folder's name or a night that two shows share says nothing about either.
    func about(_ shows: [(folder: String, date: ShowDate?)]) -> [Int: [Line]] {
        guard !lists.isEmpty else { return [:] }
        var byName: [String: [Int]] = [:], byDate: [ShowDate: [Int]] = [:], starts: [String: [String]] = [:]
        for (i, s) in shows.enumerated() {
            let k = foldKey(splitPath(s.folder).last { NameParser.part($0)?.stem.isEmpty != true } ?? "")
            if !k.isEmpty { byName[k, default: []].append(i) }
            if let d = s.date, d.isComplete { byDate[d, default: []].append(i) }
        }
        for k in byName.keys { starts[String(k.split(separator: " ")[0]), default: []].append(k) }
        var out: [Int: [Line]] = [:]
        for l in lists {
            var named: [Int: [Line]] = [:], dated: [Int: [Line]] = [:]
            for e in l.entries {
                let hits = Set(e.words.prefix(60)).flatMap { starts[$0] ?? [] }.compactMap { k in Self.rest(e.text, e.key, k).map { (k, $0) } }
                // "box 3" is not the folder of "box 3 side b".
                let best = hits.filter { h in !hits.contains { $0.0 != h.0 && (" " + $0.0 + " ").contains(" " + h.0 + " ") } }
                if best.count == 1, byName[best[0].0]!.count == 1 { named[byName[best[0].0]![0], default: []].append(Line(path: l.path, text: e.text, rest: best[0].1, dates: e.date?.dates ?? [], isByFolder: true)) }
                guard hits.isEmpty, let d = e.date?.dates else { continue }
                let there = d.flatMap { byDate[$0] ?? [] }
                if there.count == 1 { dated[there[0], default: []].append(Line(path: l.path, text: e.text, rest: e.text, dates: d, isByFolder: false)) }
            }
            for i in Set(named.keys).union(dated.keys) { if let one = named[i] ?? dated[i], one.count == 1 { out[i, default: []].append(one[0]) } }
        }
        return out
    }

    /// For the notes of a request: of each list its heading and the whole part about this show, from its line to the next show's. `others` are the other shows' folders.
    /// Where we can't tell that another show begins, the part goes on: too much is better than half a song list.
    func parts(about folders: [String], _ date: ShowDate?, others: [String]) -> [(path: String, text: String)] {
        func keys(_ f: [String]) -> Set<String> { Set(f.map { foldKey(splitPath($0).last { NameParser.part($0)?.stem.isEmpty != true } ?? "") }).filter { !$0.isEmpty } }
        let mine = keys(folders), theirs = keys(others).subtracting(mine)
        /// "T014" and "T022" are written alike.
        func shape(_ e: Entry) -> String? { e.words.first.flatMap { w in w.utf8.contains(where: \.isDigit) && w.utf8.contains(where: \.isLetter) ? string(Bytes(w.utf8.map { $0.isDigit ? 48 : 97 })) : nil } }
        func starts(_ e: Entry, _ k: String) -> Bool { e.key.hasPrefix(" " + k + " ") && Self.rest(e.text, e.key, k) != nil }
        return lists.compactMap { l in
            func isMine(_ e: Entry) -> Bool { mine.contains { Self.rest(e.text, e.key, $0) != nil } || date.map { d in e.date?.dates.contains(d) ?? false } ?? false }
            let hits = l.entries.filter(isMine).prefix(6)
            guard !hits.isEmpty else { return nil }
            let shapes = Set(hits.compactMap(shape)), own = Set(hits.map(\.at))
            let ends = l.wishes.union(l.entries.filter { e in !own.contains(e.at) && (isMine(e) || e.date != nil || shape(e).map(shapes.contains) ?? false || theirs.contains { starts(e, $0) }) }.map(\.at))
            var kept = Set(0..<min(12, ends.union(own).min()!))
            for at in own {
                // Its name or day can stand above the line, in the same paragraph.
                var top = at
                while top > 0, !trim(l.lines[top - 1]).isEmpty, !ends.contains(top - 1), !own.contains(top - 1) { top -= 1 }
                kept.formUnion((top == 0 || trim(l.lines[top - 1]).isEmpty ? top : at)...at)
                kept.formUnion(at..<(ends.union(own).filter { $0 > at }.min() ?? l.lines.count))
            }
            let all = kept.sorted()
            return (l.path, all.indices.map { (($0 > 0 && all[$0 - 1] != all[$0] - 1) ? "\n" : "") + l.lines[all[$0]] }.joined(separator: "\n"))
        }
    }
}

extension Draft {
    static let listLabel = "a list in the collection"

    /// After every fact is weighed: a line of the customer's own list settles a doubt it agrees with, fills a gap, and is asked about where it differs.
    static func consult(_ lists: ListLines, _ drafts: [Draft]) {
        guard !lists.isEmpty else { return }
        let about = lists.about(drafts.map { ($0.unit.folder, $0.show.date.value) })
        // A list whose row was already read as this show's note is no second witness.
        for (i, lines) in about { for l in lines where !(drafts[i].unit.isSlice && l.isByFolder) && !drafts[i].unit.texts.contains(where: { $0.path == l.path }) { drafts[i].hear(l) } }
    }

    private func hear(_ l: ListLines.Line) {
        // Columns become the parts of a name.
        var cells: [String] = [], cell = Bytes(), gap = 0
        for c in l.rest.utf8 {
            if c == 9 || c == 124 { gap += 2; continue }
            if c == 32 { gap += 1; continue }
            if gap > 1 { cells.append(string(cell)); cell = [] } else if gap == 1 { cell.append(32) }
            gap = 0; cell.append(c)
        }
        cells.append(string(cell))
        let f = NameParser.parse(cells.map { trim($0, " -=:,;") }.filter { !$0.isEmpty }.joined(separator: " - "), context: context)
        let name = f.bands.count == 1 && !f.fromInitials ? f.bands[0] : nil
        if !l.isByFolder {
            // Two bands played that night, and the list has the other one.
            if show.band.value == nil, let name {
                show.band = Finding(name, .unsure, evidence: [Self.listLabel])
                show.questions.removeAll { $0.topic == .band }
                show.questions.append(Question(.band, "Your list has “\(name)” for this night. Is that who played?", choices: [name]))
                return
            }
            guard let b = show.band.value, Facts.related(name ?? f.bandGuess ?? "", b) || show.band.certainty == .unsure && name != nil else { return }
        }
        // The list counts this folder as a tape of its own.
        if l.isByFolder, unit.mayBePart, l.dates.count == 1 { show.questions.removeAll { $0.topic == .grouping } }
        if let said = name ?? f.bandGuess {
            if let old = show.band.value {
                if Facts.related(old, said) { settle(\.band, .band) }
                // "DAT_011" is a label, and the list says whose tape it is.
                else if let name, l.isByFolder, show.band.certainty == .unsure, show.band.evidence.allSatisfy({ $0 == "folder name" }) { fill(\.band, .band, name) }
                else if let name, show.band.certainty < .sure { differ(\.band, .band, old, name, "who played") }
            } else if let name { fill(\.band, .band, name) }
        }
        if l.isByFolder ? l.dates.count == 1 : show.date.value != nil {
            let d = l.isByFolder ? l.dates[0] : show.date.value!
            if let old = show.date.value {
                if old == d { if l.dates.count == 1 || show.date.certainty == .unsure && l.isByFolder { settle(\.date, .date) } }
                else if Lookup.covers(old, d) || show.questions.contains(where: { $0.topic == .date && $0.choices.contains(d.text) }) { fill(\.date, .date, d) }
                else if show.date.certainty < .sure { differ(\.date, .date, old, d, "the night", { $0.text }) }
            } else { fill(\.date, .date, d) }
        }
        if let p = f.place, let v = p.place.venue, p.knownVenue || p.venueWord || p.place.city != nil {
            if let old = show.place.value, let ov = old.venue {
                if PlaceResolver.sameVenue(ov, v) {
                    // "Toronto Larrys" on the folder, "Larry's Hideaway, Toronto" in the list
                    if show.place.certainty == .unsure, p.place.city != nil, old.city == nil { fill(\.place, .venue, p.place) } else { settle(\.place, .venue) }
                }
                else if show.place.certainty < .sure { differ(\.place, .venue, old, p.place, "where it was", Lookup.written) }
            } else if p.knownVenue || p.place.city != nil && p.venueWord {
                var q = p.place
                if let old = show.place.value { q.city = q.city ?? old.city; q.region = q.region ?? old.region; q.country = q.country ?? old.country }
                fill(\.place, .venue, q)
            }
        }
    }

    private func settle<V>(_ p: WritableKeyPath<SortedShow, Finding<V>>, _ t: Question.Topic) {
        guard show[keyPath: p].certainty == .unsure else { return }
        show[keyPath: p].certainty = .likely
        show[keyPath: p].evidence.append(Self.listLabel)
        show.questions.removeAll { $0.topic == t }
    }
    private func fill<V>(_ p: WritableKeyPath<SortedShow, Finding<V>>, _ t: Question.Topic, _ v: V) {
        show[keyPath: p] = Finding(v, .likely, evidence: [Self.listLabel])
        show.questions.removeAll { $0.topic == t }
    }
    private func differ<V>(_ p: WritableKeyPath<SortedShow, Finding<V>>, _ t: Question.Topic, _ old: V, _ new: V, _ what: String, _ text: (V) -> String = { "\($0)" }) {
        show[keyPath: p].certainty = .unsure
        show.questions.removeAll { $0.topic == t }
        show.questions.append(Question(t, "Your list has something else for \(what). Which is right?", choices: [text(old), text(new)]))
    }
}
