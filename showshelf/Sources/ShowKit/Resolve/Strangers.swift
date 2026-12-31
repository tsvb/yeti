/// A note that may belong to another show. What only it says is asked about, not stated.
extension Draft {
    /// The names, tags or lengths of these files speak against the page, or its songs are too many or too few for them.
    func isStranger(_ t: ShowText) -> Bool {
        // Pages dealt out by their own dates and counts have been compared already.
        if t.isGeneral || t.overrulesNames || t.corrected != nil || unit.section != nil || isOurs(t) { return false }
        if let d = t.date, d.isComplete {
            for h in [unit.sliceDate, own?.date, unit.files.first?.name.date, album?.date] { if let h, h.isComplete, Set(h.dates).isDisjoint(with: t.allDates), Set(h.dates).isDisjoint(with: d.dates) {
                // The same day in another year is a slip of the pen.
                if h.dates.contains(where: { a in d.dates.contains { $0.month == a.month && $0.day == a.day } }) { continue }
                return true
            } }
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
        if lengthsClash(t) { return true }
        let n = unit.files.count, counts = t.lists.map(\.tracks.count).filter { $0 > 2 }
        if n > 3, !counts.isEmpty, !counts.contains(where: { abs($0 - n) <= 1 }) { return true }
        return false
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
    var isMixed: Bool {
        guard !unit.isSlice, unit.files.count > 5, Set(unit.files.map(\.dir)).count == 1 else { return false }
        var by: [String: [Int]] = [:]
        for f in unit.files {
            guard let c = f.name.code, c.disc == nil, c.set == nil else { return false }
            by[(f.name.title != nil ? "+" : "") + string(Bytes(f.stem.utf8).prefix { !$0.isDigit }.map(\.lower)), default: []].append(c.track)
        }
        return by.count == 2 && by.values.allSatisfy { $0.count > 2 && Set($0).count == $0.count && $0.contains(1) && $0.max()! == $0.count }
    }

    /// The page gives each song's length, and hardly any file has one of them.
    private func lengthsClash(_ t: ShowText) -> Bool {
        let files = unit.files.compactMap(\.seconds)
        guard files.count == unit.files.count, files.count > 2 else { return false }
        let lists = t.lists.map { $0.tracks.compactMap(\.seconds) }.filter { $0.count > 2 }
        return !lists.isEmpty && !lists.contains { l in l.count { s in files.contains { abs($0 - s) <= 5 } } * 2 > min(l.count, files.count) }
    }

    /// Marks each fact that rests on nothing but the strange pages.
    func doubt(_ strange: [ShowText]) {
        guard !strange.isEmpty else { return }
        let paths = Set(strange.map(\.path)), labels = Set(strange.map(\.label)).subtracting(texts.filter { !paths.contains($0.path) }.map(\.label))
        // Custom tells how a date is read, not whose it is.
        func only(_ all: [String]) -> Bool { let e = all.filter { !Rival.isCustom($0) }; return !e.isEmpty && e.allSatisfy(labels.contains) }
        func mark(_ t: Question.Topic) { if signals[t]?.isEmpty == false, !signals[t]!.contains(where: { $0.name == "stray" }) { signals[t]!.append(("stray", "y")) } }
        if only(show.band.evidence) { mark(.band) }
        if only(show.date.evidence) { mark(.date) }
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
