/// The engine's front door.
public enum Sorter {
    public static func sort(_ files: [InputFile]) -> SortResult {
        let units = Grouping.units(files)
        let habits = learnHabits(units)
        var drafts: [Draft] = [], loose: [String] = []
        for u in units {
            let d = Draft(u)
            if d.isShow { d.decide(habits); drafts.append(d) } else { loose += u.files.map(\.path) }
        }
        return Duplicates.settle(drafts, loose: loose)
    }

    /// How each collection writes its numeric dates, by parent folder and overall.
    private static func learnHabits(_ units: [Unit]) -> [String: DateHabit] {
        var out: [String: DateHabit] = [:]
        for u in units {
            let c = splitPath(u.folder)
            guard let last = c.last, let h = DateScanner.scan(tidy(last)).first(where: \.isComplete), h.dates.count == 1, let s = h.readings.first?.style, s == .monthFirst || s == .dayFirst else { continue }
            let parent = c.dropLast().joined(separator: "/")
            if s == .monthFirst { out[parent, default: DateHabit()].monthFirst += 1 } else { out[parent, default: DateHabit()].dayFirst += 1 }
        }
        return out
    }
}

/// One copy of one show while its facts are being settled.
final class Draft {
    let unit: Unit
    let tags: TagSummary
    var own: NameFacts?
    var parents: [NameFacts] = []
    var texts: [ShowText] = []
    var album: NameFacts?
    var show: SortedShow!
    var context: [String: String] = [:]
    var hashes: [String?] = []

    init(_ u: Unit) {
        unit = u
        tags = TagSummary(u.files)
        if let a = tags.artist { context[Gazetteer.bandKey(a)] = Gazetteer.band(a)?.name ?? a }
        for t in unit.files.prefix(200) { if let a = t.info.tags.artist, context.count < 4 { let k = Gazetteer.bandKey(a); if context[k] == nil, Gazetteer.band(a) != nil { context[k] = Gazetteer.band(a)!.name } } }
        let comps = splitPath(u.folder)
        func learn(_ f: NameFacts) {
            for b in f.bands where f.bands.count == 1 { context[Gazetteer.bandKey(b)] = b }
            if let g = f.bandGuess, f.bands.isEmpty, Gazetteer.bandKey(g).utf8.count > 1 { let k = Gazetteer.bandKey(g); if context[k] == nil { context[k] = g } }
        }
        let parts = comps.reversed().prefix(5).map { NameParser.part($0).flatMap { $0.stem.isEmpty ? nil : $0.stem } ?? $0 }
        for (n, c) in parts.enumerated() { let f = NameParser.parse(c, context: context); if n == 0 || !f.bands.isEmpty { learn(f) } }
        if let a = tags.album { album = NameParser.parse(a, context: context) }

        let stems = Set(u.files.map { $0.stem.lowercased() })
        for t in u.texts where !t.isSidecar { let s = ShowTextParser.parse(t.string, path: t.path, context: context, stems: stems); if s.isShowInfo { texts.append(s) } }
        for t in texts { for b in t.bands where t.bands.count == 1 { context[Gazetteer.bandKey(b)] = b }; if t.bands.isEmpty, let g = t.bandGuess { let k = Gazetteer.bandKey(g); if context[k] == nil, k.utf8.count > 1 { context[k] = g } } }

        let again = parts.map { NameParser.parse($0, context: context) }
        own = again.first; parents = Array(again.dropFirst())
        if let a = tags.album { album = NameParser.parse(a, context: context) }
    }

    /// A studio album has a tidy artist and album and nothing that speaks of a night on stage.
    var isShow: Bool {
        if texts.contains(where: { $0.date != nil || $0.lists.contains { $0.tracks.count > 2 } }) { return true }
        if unit.files.contains(where: { $0.name.date != nil }) || unit.sliceDate != nil { return true }
        for f in [own, album].compactMap({ $0 }) + parents.prefix(1) {
            if let d = f.date, d.isComplete || !d.monthDay.isEmpty { return true }
            if f.kind != .unknown || f.saysLive || f.shnid != nil || f.showOfDay != nil { return true }
            if let p = f.place, p.knownVenue || p.strength >= 4 { return true }
        }
        if tags.venue != nil { return true }
        let named = Songs.tagTitles(unit.files).compactMap { $0 }.count
        if tags.album != nil, tags.artist != nil, named * 2 > unit.files.count { return false }
        // One or two stray songs are not a show.
        return unit.files.count > 2 || unit.files.contains { ($0.seconds ?? 0) > 1500 }
    }

    // MARK: Votes

    private func dateVotes() -> ([DateVote], [(ShowDate, String)]) {
        var votes: [DateVote] = [], partial: [(ShowDate, String)] = []
        func add(_ h: DateHit?, _ w: Double, _ label: String) {
            guard let h, !h.readings.isEmpty else { return }
            if h.isComplete {
                var styles: [DateStyle] = []
                for d in h.dates { styles.append(h.readings.first { $0.date == d }!.style) }
                votes.append(DateVote(dates: h.dates, styles: styles, weight: h.isRange ? 1 : h.weekdayConflict ? w * 0.6 : w + (h.weekdayAgreed ? 1 : 0), label: label))
            } else { partial.append((h.readings[0].date, label)) }
        }
        let years = ([own].compactMap { $0 } + parents).flatMap { f in ([f.date].compactMap { $0 } + f.otherDates).filter { !$0.readings.isEmpty }.map { $0.readings[0].date.year } }
        func monthDay(_ f: NameFacts?, _ label: String) -> Bool {
            guard let md = f?.date?.monthDay, !md.isEmpty, let y = years.first else { return false }
            let d = md.compactMap { DateScanner.make(y, $0.0, $0.1) }
            guard !d.isEmpty else { return false }
            votes.append(DateVote(dates: d, styles: d.indices.map { $0 == 0 ? .monthFirst : .dayFirst }, weight: 2.5, label: label))
            return true
        }
        // "1977/05/08"
        let comps = splitPath(unit.folder).suffix(3)
        if own?.date?.isComplete != true, comps.count == 3, comps.last!.utf8.count <= 2, let h = DateScanner.scan(comps.joined(separator: "-")).first, h.isComplete { add(h, 3, "folder names") }
        else if let s = unit.sliceDate { add(s, 3, "file names") }
        else if own?.date?.isComplete == true { add(own?.date, 3, "folder name") }
        else if !monthDay(own, "folder name") { add(own?.date, 1, "folder name"); if votes.isEmpty { for p in parents { if p.date?.isComplete == true { add(p.date, 2, "folder name"); break }; if monthDay(p, "folder name") { break }; add(p.date, 1, "folder name") } } }

        var names: [String: (DateHit, Int)] = [:]
        for f in unit.files { if let d = f.name.date { names[d.dates[0].text, default: (d, 0)].1 += 1 } }
        if unit.sliceDate == nil, let best = names.values.max(by: { $0.1 < $1.1 }), best.1 * 2 >= unit.files.count { add(best.0, 2.5, "file names") }
        for t in texts { add(t.date, 3, "text file") }
        for t in unit.texts where !t.isSidecar { if let d = t.nameDate { add(d, 1, "text file's name"); break } }
        add(album?.date, 2, "tags")
        if let d = tags.date { let h = DateScanner.scan(d).first; if h?.isComplete == true { add(h, 1.5, "tags") } else { add(h, 1, "tags") } }
        return (votes, partial)
    }

    func decide(_ habits: [String: DateHabit]) {
        var questions: [Question] = []
        // Leave out a text file that is plainly about another night.
        let fromNames = Set((unit.sliceDate ?? own?.date).flatMap { $0.isComplete ? $0.dates : nil } ?? unit.files.first?.name.date?.dates ?? [])
        let fromAlbum = Set(album?.date.flatMap { $0.isComplete ? $0.dates : nil } ?? [])
        func fits(_ t: ShowText) -> Int {
            guard let d = t.date, d.isComplete else { return 1 }
            if !fromNames.isEmpty { if !fromNames.isDisjoint(with: d.dates) || !fromNames.isDisjoint(with: t.allDates) { return 3 } }
            if !fromAlbum.isEmpty { if !fromAlbum.isDisjoint(with: d.dates) { return 2 } }
            if fromNames.isEmpty && fromAlbum.isEmpty { return 2 }
            return !fromNames.isEmpty && !fromAlbum.isEmpty && !fromNames.isDisjoint(with: fromAlbum) ? -1 : 0
        }
        if texts.contains(where: { fits($0) >= 2 }) { texts.removeAll { fits($0) < 1 } } else { texts.removeAll { fits($0) < 0 } }
        for i in texts.indices { if let d = texts[i].date, !fromNames.isEmpty, fromNames.isDisjoint(with: d.dates), !fromNames.isDisjoint(with: texts[i].allDates) { texts[i].date = nil } }
        if texts.count > 1 {
            let n = unit.files.count
            func worth(_ t: ShowText) -> Int { fits(t) * 4 + (t.lists.contains { $0.tracks.count == n } ? 3 : 0) + (t.lists.isEmpty ? 0 : 2) + (t.place != nil ? 1 : 0) + (t.bands.isEmpty ? 0 : 1) }
            texts = texts.enumerated().sorted { (worth($0.element), $1.offset) > (worth($1.element), $0.offset) }.map(\.element)
        }

        // Band
        var bandVotes: [BandVote] = [], shared: [String] = []
        func vote(_ f: NameFacts?, _ w: Double, _ label: String) {
            guard let f else { return }
            if f.bands.count == 1 { bandVotes.append(BandVote(name: f.bands[0], weight: f.fromInitials ? min(w, 2.5) : w, label: label)) }
            else if f.bands.count > 1 { shared = f.bands }
            else if let g = f.bandGuess { bandVotes.append(BandVote(name: g, weight: w * 0.6, label: label, isGuess: true)) }
        }
        vote(own, 3, "folder name")
        if let i = unit.files.first?.name.initials, own?.initials == nil {
            let known = Gazetteer.bands(initials: i)
            if known.count == 1 { bandVotes.append(BandVote(name: known[0], weight: 2, label: "file names")) } else if known.count > 1 { shared = known }
        }
        for t in texts.prefix(2) {
            if t.bands.count == 1 { bandVotes.append(BandVote(name: t.bands[0], weight: 3, label: "text file")) }
            else if let g = t.bandGuess { bandVotes.append(BandVote(name: g, weight: 2.5, label: "text file", isGuess: true)) }
        }
        if let a = tags.artist { bandVotes.append(BandVote(name: Gazetteer.band(a)?.name ?? a, weight: 3 * max(0.6, tags.artistShare), label: "tags")) }
        else { vote(album, 1.5, "tags") }
        if bandVotes.isEmpty || !bandVotes.contains(where: { !$0.isGuess }) { for p in parents { if p.bands.count == 1 { vote(p, 2, "folder name"); break } } }
        var (band, bandQ) = Facts.band(bandVotes, initials: shared)
        if let b = band.value, let known = Gazetteer.band(b) { band.value = known.name }
        questions += bandQ

        // Place
        var places: [PlaceVote] = []
        for t in texts.prefix(2) { if let p = t.place { places.append(PlaceVote(place: p, weight: 3.2, label: "text file")) } }
        if let p = own?.place { places.append(PlaceVote(place: p, weight: 3, label: "folder name")) }
        if tags.venue != nil || tags.location != nil { places.append(PlaceVote(place: PlaceParser.parse([tags.venue, tags.location].compactMap { $0 }.joined(separator: ", ")), weight: 2.5, label: "tags")) }
        if let p = album?.place { places.append(PlaceVote(place: p, weight: 2, label: "tags")) }
        if own?.date?.isComplete != true { for p in parents { if p.date?.isComplete == true || p.date?.monthDay.isEmpty == false, let q = p.place { places.append(PlaceVote(place: q, weight: 2, label: "folder name")); break } } }
        let (place, placeQ) = Facts.place(places)

        // Date
        let (dv, partial) = dateVotes()
        let parent = splitPath(unit.folder).dropLast().joined(separator: "/")
        let (date, dateQ) = Facts.date(dv, partial: partial, habit: habits[parent] ?? DateHabit(), place: place.value)
        questions += dateQ + placeQ

        // Songs
        let sidecars = unit.texts.filter(\.isSidecar).map { t -> [String] in
            switch t.ext { case "cue": t.cue.files; case "m3u", "m3u8": t.playlist.entries.map(\.name); case "log": []; default: t.hashList.order }
        } + texts.map(\.fileOrder)
        var lists = texts.flatMap(\.lists)
        if texts.contains(where: \.hasBothShows), let d = unit.showOfDay ?? own?.showOfDay { lists = lists.map { l in var k = l; k.tracks = l.tracks.filter { $0.showOfDay == nil || $0.showOfDay == d }; return k } }
        let cues = unit.texts.filter { $0.ext == "cue" }.map(\.cue)
        for c in cues where c.files.count > 1 || unit.files.count == c.tracks.count {
            let t = c.tracks.compactMap { t in t.title.map { TitleCleaner.clean($0) } }
            if t.count == c.tracks.count, !t.contains(where: { TitleCleaner.isGeneric($0.title) }) { lists.append(TrackList(tracks: t.map { TextTrack(title: $0.title, segue: $0.segue, note: $0.note) }, numbered: true)) }
        }
        let titles = zip(Songs.tagTitles(unit.files), unit.files).map { $0 ?? $1.name.title }
        let order = RunningOrder.find(unit.files, sidecars: sidecars, lists: lists, titles: titles)
        let files = order.order.map { unit.files[$0] }
        var tracks: [SortedTrack]
        if let long = Songs.longFiles(files, cues: cues, lists: lists) {
            tracks = long.tracks
            if let q = long.question { questions.append(q) }
        } else {
            let tagBand = tags.artist.map { a in band.value.map { Facts.related($0, a) } ?? true } ?? true
            let tagDate = album?.date.map { h in !h.isComplete || date.value.map { h.dates.contains($0) } ?? true } ?? true
            let textDate = texts.first?.date.map { h in !h.isComplete || date.value.map { h.dates.contains($0) } ?? true } ?? true
            let r = Songs.titles(files, lists: lists, textTrusted: textDate && !texts.isEmpty, tagsTrusted: tagBand && tagDate)
            tracks = r.tracks
            if let q = r.question { questions.append(q) }
        }
        if let q = order.question { questions.append(q) }

        var source = texts.first?.source ?? SourceInfo()
        for f in [own, album].compactMap({ $0 }) { if source.kind == .unknown { source.kind = f.kind }; if source.shnid == nil { source.shnid = f.shnid } }
        hashes = files.map(\.info.audioHash)
        let art = unit.images.first { let k = foldKey($0); return k.contains("cover") || k.contains("folder") || k.contains("front") } ?? unit.images.first
        show = SortedShow(id: identity(files), band: band, date: date, showOfDay: unit.showOfDay ?? own?.showOfDay ?? texts.first?.showOfDay ?? parents.first?.showOfDay,
                          place: place, tracks: tracks, order: order.certainty, source: source, folders: unit.dirs, textFile: texts.first?.path, artwork: art, questions: questions)
    }

    /// Same audio, same id, whatever the folder or the tags are called.
    private func identity(_ files: [AudioFile]) -> String {
        var h = Hasher64()
        for k in files.map({ f in f.info.audioHash ?? (f.info.frames.map { "\(f.stem)|\($0)" } ?? "\(f.stem)|\(f.size)") }).sorted() { h.add(k) }
        return h.hex
    }
}
