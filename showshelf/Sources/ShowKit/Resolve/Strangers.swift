/// A note that may belong to another show. What only it says is asked about, not stated.
extension Draft {
    /// The names, tags or lengths of these files speak against the page, or its songs are too many or too few for them.
    func isStranger(_ t: ShowText) -> Bool {
        // Pages dealt out by their own dates and counts have been compared already.
        if t.isGeneral || t.overrulesNames || t.corrected != nil || unit.section != nil || isOurs(t) { return false }
        if let d = t.date, d.isComplete {
            for h in [unit.sliceDate, own?.date, unit.files.first?.name.date, album?.date] { if let h, h.isComplete, Set(h.dates).isDisjoint(with: t.allDates.union(t.aired.flatMap(\.dates))), Set(h.dates).isDisjoint(with: d.dates) {
                // The same day in another year is a slip of the pen.
                if h.dates.contains(where: { a in d.dates.contains { $0.month == a.month && $0.day == a.day } }) { continue }
                return true
            } }
        }
        // Nobody tags a tape with a year before it was made.
        if let d = t.date, d.isComplete, let y = d.dates.map(\.year).min() {
            let years = Set(unit.files.map { $0.info.tags.date.flatMap { Int($0.prefix(4)) } ?? 0 })
            if years.count == 1, let tagged = years.first, DateScanner.years.contains(tagged), tagged < y { return true }
        }
        // "kreator_live_84" beside a page about 1997
        if let d = t.date, d.isComplete, let h = own?.date ?? parents.first?.date, !h.isComplete, !h.isRange, h.monthDay.isEmpty, let mine = h.readings.first?.date, !d.dates.contains(where: { $0.year == mine.year && (mine.month == nil || $0.month == mine.month) }) { return true }
        let isNear = namesPlace(t)
        if !isNear, t.bands.count == 1, let g = own?.bandGuess, own?.bands.isEmpty == true, words(g).count < 5, !Facts.related(g, t.bands[0]), !Facts.related(t.bands[0], g), Trust.leftover(g, [t.bands[0], t.place?.place.venue, t.place?.place.city]) > 0 { return true }
        if !isNear, t.bands.count == 1 {
            let mine = [own, lead, album].compactMap { $0 }.filter { !$0.fromInitials }.flatMap { $0.bands.count == 1 ? $0.bands : [] }
            if !mine.isEmpty, !mine.contains(where: { Facts.related($0, t.bands[0]) || Facts.related(t.bands[0], $0) }) { return true }
        }
        if !isNear, clashes(t) { return true }
        if lengthsClash(t) || discsClash(t) { return true }
        let n = unit.files.count, counts = t.lists.map(\.tracks.count).filter { $0 > 2 }
        if n > 3, !counts.isEmpty, !counts.contains(where: { abs($0 - n) <= 1 }) { return true }
        if counts.isEmpty, n > 3 {
            // Lengths in a layout nothing here can read, and not one is these files'. Times that only rise count from the start of the tape.
            let said = t.page.flatMap(Self.clock).filter { $0 > 59 }, files = unit.files.compactMap(\.seconds)
            if said.count > 3, files.count == n, zip(said, said.dropFirst()).contains(where: { $0 > $1 }), !said.contains(where: { s in files.contains { abs($0 - s) <= 5 } }) { return true }
        }
        if n > 3, counts.isEmpty, isNameless, let c = Self.looseCount(t.page), abs(c - n) > 1 { return true }
        return false
    }

    /// Neither folder, file names nor tags say who, when or where: only the page does.
    private var isNameless: Bool {
        [own, lead, album, cue].allSatisfy { f in f.map { $0.bands.isEmpty && $0.bandGuess == nil && $0.date == nil && $0.place == nil } ?? true }
            && tags.artist == nil && !unit.files.contains { $0.name.date != nil } && parents.allSatisfy { $0.bands.isEmpty && $0.date == nil && $0.place == nil }
    }

    /// Every "6:09" on the line, in seconds. No time of day: "8:30 pm".
    private static func clock(_ l: String) -> [Double] {
        let b = Bytes(l.utf8)
        return b.indices.compactMap { i in
            guard b[i] == 58, i > 0, i + 2 < b.count, b[i - 1].isDigit, b[i + 1].isDigit, b[i + 2].isDigit, i + 3 >= b.count || !(b[i + 3].isDigit || b[i + 3] == 58) else { return nil }
            var k = i - 1, m = Int(b[k] - 48)
            if k > 0, b[k - 1].isDigit { k -= 1; m += Int(b[k] - 48) * 10 }
            if k > 0, b[k - 1].isDigit || b[k - 1] == 58 { return nil }
            let after = trim(string(b[(i + 3)...])).lowercased()
            if after.hasPrefix("am") || after.hasPrefix("pm") || after.hasPrefix("a.m") || after.hasPrefix("p.m") { return nil }
            return Double(m * 60 + Int(b[i + 1] - 48) * 10 + Int(b[i + 2] - 48))
        }
    }

    /// How many songs a page seems to name in a layout nothing here can read: "one ~ two ~ three", or lines that begin with a mark.
    private static func looseCount(_ page: [String]) -> Int? {
        var best = 0
        for mark in [" ~ ", " // ", " / ", " | ", " > ", "; ", " * ", " -- ", " + "] {
            let runs = page.map { splitOn(mark, $0).count { $0.utf8.contains(where: \.isLetter) } }.filter { $0 > 2 }
            best = max(best, runs.reduce(0, +))
        }
        var marked: [UInt8: Int] = [:]
        for l in page { if let c = l.utf8.first, [42, 45, 126, 61, 62, 35, 43].contains(c), l.utf8.count < 80, l.utf8.contains(where: \.isLetter) { marked[c, default: 0] += 1 } }
        best = max(best, marked.values.max() ?? 0)
        // "Bramble [3:46]", "a) Copper Kettle = 10:03", "iv. long way down 8:27 mins"
        best = max(best, page.count { l in l.utf8.count < 100 && l.utf8.contains(where: \.isLetter) && clock(l).count == 1 })
        return best > 3 ? best : nil
    }

    /// The folder's own name has a word of the page's room or town: "SCI Hornings" and "Horning's Hideout".
    private func namesPlace(_ t: ShowText) -> Bool {
        guard let p = t.place?.place, let last = splitPath(unit.folder).last else { return false }
        let mine = Set(words(last))
        return ([p.venue, p.city].compactMap { $0 }.flatMap(words) + (p.venue.map { v in splitOn(",", v).map { words($0).joined() } } ?? [])).contains { $0.utf8.count > 4 && !Self.plainRoom.contains($0) && (mine.contains($0) || mine.contains($0 + "s")) }
    }
    private static let plainRoom: Set<String> = ["theatre", "theater", "music", "center", "centre", "arena", "festival", "ballroom", "grand", "house", "north", "south", "state", "university", "college", "tavern", "saloon", "stage", "street", "civic", "memorial", "coliseum", "amphitheatre", "amphitheater"]

    /// The page and these files name the same night, the same files or the same songs.
    private func isOurs(_ t: ShowText) -> Bool {
        // "its actually BIKINI KILL", "tags say lounge ax. nope": whoever wrote it had these files in hand.
        let page = t.page.joined(separator: "\n")
        if Asides.distrustsTags(page) || page.utf8.count < 3000 && foldKey(page).contains("s actually ") { return true }
        let days = [unit.sliceDate, own?.date, lead?.date, unit.files.first?.name.date, album?.date].compactMap { $0 }.filter(\.isComplete) + parents.prefix(1).compactMap(\.date)
        if days.contains(where: { !Set($0.dates).isDisjoint(with: t.allDates) || !Set($0.dates).isDisjoint(with: t.date?.dates ?? []) }) { return true }
        let stems = Set(unit.files.map { $0.stem.lowercased() })
        if t.lists.contains(where: { $0.tracks.contains { $0.fileName.map { stems.contains(stem($0).0.lowercased()) } ?? false } }) { return true }
        let mine = Set(zip(Songs.tagTitles(unit.files), unit.files).compactMap { ($0 ?? $1.name.title).map { foldKey($0.title) } }), said = Set(t.lists.flatMap { $0.tracks.map { foldKey($0.title) } })
        return mine.intersection(said).count * 2 > min(mine.count, said.count)
    }

    /// "01 River Bend" … "08 Old Mill Road" beside "t01" … "t07": two ways of naming files, each counting from one.
    var isMixed: Bool { filesByStyle != nil }
    var filesByStyle: [[String]]? {
        guard !unit.isSlice, unit.files.count > 5, Set(unit.files.map(\.dir)).count == 1 else { return nil }
        var by: [String: [Int]] = [:], named: [(path: String, name: String)] = []
        for f in unit.files {
            guard let c = f.name.code, c.disc == nil, c.set == nil else { return nil }
            let k = (f.name.title != nil ? "+" : "") + string(Bytes(f.stem.utf8).prefix { !$0.isDigit }.map(\.lower))
            by[k, default: []].append(c.track); named.append((f.path, k))
        }
        return by.count == 2 && by.values.allSatisfy { $0.count > 2 && Set($0).count == $0.count && $0.contains(1) && $0.max()! == $0.count } ? Choices.inOrder(named) : nil
    }

    /// The page gives each song's length, and hardly any file has one of them.
    private func lengthsClash(_ t: ShowText) -> Bool {
        let files = unit.files.compactMap(\.seconds)
        guard files.count == unit.files.count, files.count > 2 else { return false }
        let lists = t.lists.map { $0.tracks.compactMap(\.seconds) }.filter { $0.count > 2 }
        return !lists.isEmpty && !lists.contains { l in l.count { s in files.contains { abs($0 - s) <= 5 } } * 2 > min(l.count, files.count) }
    }

    /// "d1t01" … "d2t09" beside a page whose discs hold other numbers of songs.
    private func discsClash(_ t: ShowText) -> Bool {
        func sizes(_ discs: [Int?]) -> [Int: Int]? { discs.contains(nil) ? nil : discs.reduce(into: [:]) { $0[$1!, default: 0] += 1 } }
        guard let mine = sizes(unit.files.map { $0.name.code?.disc ?? $0.part?.disc }), mine.count > 1 else { return false }
        let said = t.lists.compactMap { l in sizes(l.tracks.map(\.disc)) }.filter { $0.count > 1 }
        return !said.isEmpty && !said.contains { d in d.count == mine.count && d.allSatisfy { abs((mine[$0.key] ?? 0) - $0.value) <= 1 } }
    }

    /// A folder whose name says nothing holds the page of a show that lies elsewhere in the collection, and its files don't run as long as that show.
    /// Another source or copy of one night does; two parts of it add up to the page's list.
    static func neighbors(_ drafts: [Draft]) {
        let blank = drafts.indices.filter { i in let d = drafts[i]; return d.isNameless && d.texts.contains { !$0.isGeneral && !$0.page.isEmpty } }
        if blank.isEmpty { return }
        var byPage: [[String]: [Int]] = [:], byNight: [ShowDate: [Int]] = [:]
        for (i, d) in drafts.enumerated() {
            for t in d.texts where !t.isGeneral && t.page.count > 2 { byPage[t.page, default: []].append(i) }
            if let day = d.show.date.value, day.isComplete { byNight[day, default: []].append(i) }
        }
        func length(_ d: Draft) -> Double? {
            let l = d.unit.files.compactMap(\.seconds).filter { $0 > 0 && $0 < 1e6 }
            return l.count == d.unit.files.count ? l.reduce(0, +) : nil
        }
        for i in blank {
            let d = drafts[i]
            guard let mine = length(d) else { continue }
            for t in d.texts where !t.isGeneral {
                let same = (byPage[t.page] ?? []).filter { drafts[$0].unit.folder != d.unit.folder }
                // The night in the other folder's own name, not only in a page there
                let named = (d.show.date.value.flatMap { byNight[$0] } ?? []).filter { j in
                    let o = drafts[j]
                    guard o.unit.folder != d.unit.folder, let h = o.own?.date, h.isComplete, let p = d.show.band.value, let q = o.show.band.value else { return false }
                    return h.dates.contains(d.show.date.value!) && Facts.related(p, q)
                }
                let isElsewhere = Set(same + named).contains { j in
                    let o = drafts[j], n = d.unit.files.count + o.unit.files.count
                    guard let theirs = length(o), abs(mine - theirs) > 0.15 * max(mine, theirs) else { return false }
                    return !t.lists.contains { abs($0.tracks.count - n) <= 1 }
                }
                if isElsewhere { d.doubt([t]) }
            }
        }
    }

    /// Marks each fact that rests on nothing but the strange pages.
    func doubt(_ strange: [ShowText]) {
        guard !strange.isEmpty else { return }
        let paths = Set(strange.map(\.path)), labels = Set(strange.map(\.label)).subtracting(texts.filter { !paths.contains($0.path) }.map(\.label))
        // Custom tells how a date is read, not whose it is.
        func isCustom(_ e: String) -> Bool { ["how the other folders write dates", "an American venue", "the country it was played in"].contains(e) }
        func only(_ all: [String]) -> Bool { let e = all.filter { !isCustom($0) }; return !e.isEmpty && e.allSatisfy(labels.contains) }
        func mark(_ t: Question.Topic) { if signals[t]?.isEmpty == false, !signals[t]!.contains(where: { $0.name == "stray" }) { signals[t]!.append(("stray", "y")) } }
        if only(show.band.evidence) { mark(.band) }
        // A weekday or a slip of the pen that helped to read the page's date came from the page too.
        if only(show.date.evidence) || signals[.date]?.contains(where: { $0.name == "alone" && $0.value == "y" }) == true && show.date.evidence.contains(where: labels.contains) { mark(.date) }
        if only(show.place.evidence) { mark(.venue) }
        if show.tracks.contains(where: { $0.title.value != nil && only($0.title.evidence) }) { mark(.songs) }
    }

    /// One page over two shows that nothing divides: neither can be sure of it, unless only one has its date.
    static func shared(_ drafts: [Draft]) {
        var by: [String: [Draft]] = [:]
        for d in drafts where d.unit.section == nil && d.unit.bill == nil { for t in d.texts where !t.isGeneral && !t.path.isEmpty { by[t.path, default: []].append(d) } }
        for (path, g) in by where g.count > 1 {
            for d in g {
                guard let t = d.texts.first(where: { $0.path == path }) else { continue }
                let mine = Set((d.unit.sliceDate ?? d.own?.date ?? d.unit.files.first?.name.date).flatMap { $0.isComplete ? $0.dates : nil } ?? [])
                let others = g.filter { o in o !== d && o.texts.contains { $0.path == path && $0.page == t.page } && !(o.unit.files.count == d.unit.files.count && o.show.date.value == d.show.date.value && o.show.band.value == d.show.band.value && o.unit.files.map(\.stem) == d.unit.files.map(\.stem)) }
                if others.isEmpty || t.date.map({ !mine.isDisjoint(with: $0.dates) }) ?? false { continue }
                d.doubt([t])
            }
        }
    }
}
