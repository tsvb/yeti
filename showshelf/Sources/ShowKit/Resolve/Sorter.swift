/// The engine's front door.
public enum Sorter {
    public static func sort(_ files: [InputFile]) -> SortResult {
        let units = Grouping.units(files)
        let habits = learnHabits(units)
        var drafts: [Draft] = [], loose: [String] = []
        for u in units {
            let d = Draft(u)
            for d in d.partition().map({ $0.map { Draft($0) } }) ?? [d] {
                if d.isShow { d.decide(habits); drafts.append(d) } else { loose += d.unit.files.map(\.path) }
            }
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
    /// What the words shared by the file names say, when files lie loose in a folder about nothing.
    var lead: NameFacts?
    var cue: NameFacts?
    /// Songs the text lists by this unit's own file names.
    var named: [TextTrack] = []
    var show: SortedShow!
    var context: [String: String] = [:]
    var hashes: [String?] = []
    /// This folder's songs are one block of a text that covers its neighbors too.
    private var fromBlock = false
    private var repeated: [DuplicateCopy] = []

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
        // A folder above that is nothing but the band's name settles who played.
        let above = parts.dropFirst().first { p in Gazetteer.band(p).map { !$0.isCommonWord || comps.count > 2 } ?? false || tags.artist.map { Gazetteer.bandKey($0) == Gazetteer.bandKey(p) } ?? false }
        for (n, c) in parts.enumerated() { let f = NameParser.parse(c, context: context, settled: n == 0 && above != nil); if n == 0 || !f.bands.isEmpty { learn(f) } }
        if let a = tags.album { album = NameParser.parse(a, context: context) }

        // A label such as "e1" in "vv_e1" is how the text may call the file.
        let labels = u.files.map(\.name.label), handy = Set(labels).count == labels.count && labels.allSatisfy { $0.utf8.count <= 6 && $0.utf8.first?.isLetter == true && $0.utf8.contains(where: \.isDigit) }
        let stems = Set(u.files.map { $0.stem.lowercased() } + (handy ? labels : [])), known = handy ? stems.union(u.labels) : stems
        for t in u.texts where !t.isSidecar { for s in ShowTextParser.parseAll(t.string, path: t.path, context: context, stems: known) { if s.isShowInfo || !s.index.isEmpty { texts.append(s) } } }
        if let c = tags.comment, c.utf8.count > 24, DateScanner.scan(c).contains(where: \.isComplete) || c.utf8.count > 80 {
            for var s in ShowTextParser.parseAll(Self.asLines(c), path: "", context: context, stems: known) where s.isShowInfo { s.label = "comment tag"; texts.append(s) }
        }
        for t in u.shared { adopt(t, known, stems) }
        if let pick = u.section { texts = texts.filter { $0.path != pick.path || ($0.date?.dates.first) == pick.date } }
        if texts.count > 1 || texts.contains(where: { $0.lists.count > 1 }) {
            func mine(_ t: ShowText) -> [TextTrack] { t.lists.map { $0.tracks.filter { $0.fileName.map { stems.contains(stem($0).0.lowercased()) } ?? false } }.max { $0.count < $1.count } ?? [] }
            if fromBlock { return }
            let counts = texts.map { mine($0).count }
            if let top = counts.max(), top * 10 >= u.files.count * 8 { let t = texts[counts.firstIndex(of: top)!]; named = mine(t); texts = [t] }
        } else if let t = texts.first?.lists.first { named = t.tracks.filter { $0.fileName.map { stems.contains(stem($0).0.lowercased()) } ?? false } }
        for t in texts { for b in t.bands where t.bands.count == 1 { context[Gazetteer.bandKey(b)] = b }; if t.bands.isEmpty, let g = t.bandGuess { let k = Gazetteer.bandKey(g); if context[k] == nil, k.utf8.count > 1 { context[k] = g } } }

        let again = parts.enumerated().map { NameParser.parse($1, context: context, settled: $0 == 0 && above != nil) }
        own = again.first; parents = Array(again.dropFirst())
        if let l = u.files.first?.name.lead, u.files.count > 1 || !l.isEmpty {
            let shared = trim(l, "-_.,")
            if shared.utf8.count > 3 { let f = NameParser.parse(shared, context: context); lead = f }
        }
        if let c = u.texts.first(where: { $0.ext == "cue" })?.cue ?? u.files.first?.info.tags.cueSheet.map(CueSheet.parse) {
            if let t = c.title { cue = NameParser.parse(t, context: context) }
            if let p = c.performer, !["various", "various artists", "unknown artist"].contains(foldKey(p)) { var f = cue ?? NameFacts(); if let b = Gazetteer.band(p) { f.bands = [b.name]; f.bandGuess = nil } else { f.bands = []; f.bandGuess = p }; cue = f }
        }
        if let a = tags.album { album = NameParser.parse(a, context: context) }
    }

    /// A comment holds a whole info file on one line; give each part its own.
    private static func asLines(_ c: String) -> String {
        var out = splitOn(". ", c).joined(separator: ".\n")
        for m in ["\r", "; "] { out = splitOn(m, out).joined(separator: "\n") }
        // "1.\nBertha" belongs together
        var lines: [String] = []
        for l in splitLines(out) { if let p = lines.last, p.utf8.count <= 3, p.utf8.contains(where: \.isDigit) { lines[lines.count - 1] = p + " " + l } else { lines.append(l) } }
        return lines.joined(separator: "\n")
    }

    /// A text file above several folders: take the part about this one, else only what holds for all of them.
    private func adopt(_ file: TextFile, _ known: Set<String>, _ stems: Set<String>) {
        let all = ShowTextParser.parseAll(file.string, path: file.path, context: context, stems: known), n = unit.files.count
        let here = Set((unit.sliceDate ?? unit.files.first?.name.date ?? splitPath(unit.folder).reversed().lazy.compactMap { DateScanner.scan($0).first { $0.isComplete && !$0.isRange } }.first)?.dates ?? [])
        func mine(_ t: ShowText) -> Bool { t.lists.contains { l in l.tracks.filter { $0.fileName.map { stems.contains(stem($0).0.lowercased()) } ?? false }.count * 10 >= n * 8 } }
        if all.count > 1 {
            let day = foldKey(splitPath(unit.folder).last ?? "")
            let byDate = all.filter { t in t.date.map { !here.isDisjoint(with: $0.dates) } ?? false }
            let byFile = all.filter(mine)
            let byDay = DateScanner.isDayName(day) ? all.filter { t in t.date?.dates.first.flatMap(DateScanner.weekday) == DateScanner.dayNumber(day) } : []
            let byCount = all.filter { $0.lists.contains { $0.tracks.count == n } }
            for pick in [byFile, byDate, byDay, byCount] where pick.count == 1 { texts.append(pick[0]); return }
            return
        }
        guard var t = all.first else { return }
        if let d = t.date, d.isComplete, !d.isRange, !here.isEmpty, here.isDisjoint(with: d.dates) { return }
        if mine(t) { texts.append(t); return }
        // Blocks of songs under one another, one per folder below
        let blocks = ShowTextParser.blocks(t), fit = blocks.indices.filter { blocks[$0].count == n }
        let word = foldKey(splitPath(unit.folder).last ?? "")
        let pick = fit.count == 1 ? fit.first : blocks.indices.first { k in word.utf8.count > 2 && blocks[k].first?.heading.map { foldKey($0).contains(word) } ?? false && blocks[k].count == n }
        if blocks.count > 1, let k = pick {
            named = blocks[k]
            t.lists = [TrackList(tracks: blocks[k], numbered: true)] + [TrackList(tracks: blocks.flatMap { $0 }, numbered: false)]
            texts.append(t); fromBlock = true
            return
        }
        guard t.date != nil || t.place != nil else { return }
        t.isGeneral = true; t.lists = []; t.showOfDay = nil
        if t.date?.isRange == true || t.date?.isComplete != true { t.date = nil }
        texts.append(t)
    }

    /// One folder, several shows, told apart only by the text file's sections: "Filler:", or night after night.
    func partition() -> [Unit]? {
        guard unit.section == nil, unit.files.count > 3 else { return nil }
        for t in unit.texts where !t.isSidecar {
            let parts = texts.filter { $0.path == t.path }
            guard parts.count > 1, parts.count < 12 else { continue }
            let options = parts.map { p in p.lists.map(\.tracks.count) }
            // Some choice of lists must use up the files exactly.
            var counts: [Int] = []
            func fit(_ k: Int, _ left: Int) -> Bool {
                if k == options.count { return left == 0 }
                for c in Set(options[k]).sorted(by: >) where c > 0 && c <= left { counts.append(c); if fit(k + 1, left - c) { return true }; counts.removeLast() }
                return false
            }
            guard fit(0, unit.files.count) else { continue }
            let order = RunningOrder.find(unit.files, sidecars: [], lists: [], titles: unit.files.map(\.name.title))
            guard order.certainty > .unsure else { return nil }
            var at = 0, out: [Unit] = []
            for (p, c) in zip(parts, counts) {
                let u = Unit(folder: unit.folder)
                u.files = order.order[at..<(at + c)].map { unit.files[$0] }; at += c
                u.texts = unit.texts; u.images = unit.images; u.lists = unit.lists; u.isSlice = true; u.sliceDate = p.date; u.section = (t.path, p.date?.dates.first)
                out.append(u)
            }
            return out
        }
        return nil
    }

    /// Do the text's songs look like these files? nil when there is nothing to compare.
    private func songsFit(_ t: ShowText) -> Bool? {
        let own = zip(Songs.tagTitles(unit.files), unit.files).map { $0 ?? $1.name.title }.compactMap { $0.map { foldKey($0.title) } }
        guard !t.lists.isEmpty else { return nil }
        guard own.count * 2 >= unit.files.count, !own.isEmpty else {
            return t.lists.contains { abs($0.tracks.count - unit.files.count) <= 1 } ? true : (unit.files.count > 3 ? false : nil)
        }
        return t.lists.contains { l in
            let keys = l.tracks.map { foldKey($0.title) }
            return own.filter { o in keys.contains { Songs.similar($0, o) >= 0.7 } }.count * 2 >= own.count
        }
    }

    /// A studio album has a tidy artist and album and nothing that speaks of a night on stage.
    var isShow: Bool {
        let says = [own, album, lead, cue].compactMap { $0 } + parents.prefix(1)
        if texts.contains(where: { t in t.isGeneral ? false : t.date != nil || (t.lists.contains { $0.tracks.count > 2 } && (tags.album == nil || t.place.map { $0.knownVenue || $0.strength >= 4 } ?? false || t.saysLive || t.source.kind != .unknown)) }) { return true }
        if unit.files.contains(where: { $0.name.date != nil }) || unit.sliceDate != nil { return true }
        for f in says {
            if let d = f.date, d.isComplete || !d.monthDay.isEmpty { return true }
            if f.kind != .unknown || f.saysLive || f.shnid != nil || f.showOfDay != nil { return true }
            if let p = f.place, p.knownVenue || p.strength >= 4 { return true }
        }
        if tags.venue != nil { return true }
        let named = Songs.tagTitles(unit.files).compactMap { $0 }.count
        if tags.album != nil, named * 2 > unit.files.count { return false }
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
        for t in texts { add(t.date, 3, t.label) }
        for t in unit.texts where !t.isSidecar { if let d = t.nameDate { add(d, 1, "text file's name"); break } }
        if votes.isEmpty { for t in unit.texts where t.isSidecar { if let d = t.nameDate { add(d, 2, "checksum file's name"); break } } }
        add(album?.date, 2, "tags")
        add(cue?.date, 2.5, "cue sheet")
        for c in unit.texts where c.ext == "cue" { if let d = c.cue.date { add(DateScanner.scan(d).first, 1, "cue sheet"); break } }
        if let d = tags.date { let h = DateScanner.scan(d).first; if h?.isComplete == true { add(h, 1.5, "tags") } else { add(h, 1, "tags") } }
        return (votes, partial)
    }

    func decide(_ habits: [String: DateHabit]) {
        var questions: [Question] = []
        // Leave out a text file that is plainly about another night.
        let fromNames = Set((unit.sliceDate ?? own?.date).flatMap { $0.isComplete ? $0.dates : nil } ?? unit.files.first?.name.date?.dates ?? [])
        let fromAlbum = Set(album?.date.flatMap { $0.isComplete ? $0.dates : nil } ?? [])
        let twice = !fromNames.isEmpty && (unit.files.first?.name.date.map { !fromNames.isDisjoint(with: $0.dates) } ?? false) && own?.date?.isComplete == true
        func fits(_ t: ShowText) -> Int {
            guard let d = t.date, d.isComplete else { return 1 }
            if !fromNames.isEmpty, fromNames.isDisjoint(with: d.dates), fromNames.isDisjoint(with: t.allDates), songsFit(t) == false { return twice || !fromAlbum.isDisjoint(with: fromNames) ? -1 : 0 }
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
        let headings = Set(named.compactMap(\.heading))
        if headings.count == 1, let h = headings.first, let t = texts.first, Set(t.lists.flatMap { $0.tracks.map { $0.heading ?? "" } }).count > 1 {
            // Several bands on one bill: each block of songs has its own heading.
            let name = trim(splitOn(",", splitOn(": ", NameParser.afterCorrection(h)).last ?? h)[0], "\"-")
            if NameParser.showOfDay(foldKey(name)) == nil, PlaceParser.parse(name).strength < 2, !DateScanner.scan(name).contains(where: \.isComplete) { bandVotes.append(BandVote(name: Gazetteer.band(name)?.name ?? name, weight: 7, label: "text file")) }
        }
        func vote(_ f: NameFacts?, _ w: Double, _ label: String) {
            guard let f else { return }
            if f.bands.count == 1 { bandVotes.append(BandVote(name: f.bands[0], weight: f.fromInitials ? min(w, 1.8) : w, label: label, initials: f.fromInitials ? f.initials : nil)) }
            else if f.bands.count > 1 { shared = f.bands }
            else if let g = f.bandGuess { bandVotes.append(BandVote(name: g, weight: w * 0.6, label: label, isGuess: true)) }
        }
        // Songs from another night: the folder's own name is about the rest of it.
        let elsewhere = unit.section?.date.map { d in own?.date.map { $0.isComplete && !$0.dates.contains(d) } ?? false } ?? false
        if !elsewhere { vote(own, 3, "folder name") }
        if own?.bands.isEmpty != false, own?.bandGuess == nil { vote(lead, 2.5, "file names") }
        vote(cue, 2, "cue sheet")
        if let i = unit.files.first?.name.initials, own?.initials == nil {
            let known = Gazetteer.bands(initials: i)
            if let b = Gazetteer.band(i) { bandVotes.append(BandVote(name: b.name, weight: b.isCommonWord ? 1.5 : 2.5, label: "file names")) }
            else if known.count == 1 { bandVotes.append(BandVote(name: known[0], weight: 1.8, label: "file names", initials: i)) } else if known.count > 1 { shared = known }
        }
        for t in texts.prefix(2) where !t.isGeneral {
            if t.bands.count == 1 { bandVotes.append(BandVote(name: t.bands[0], weight: 3, label: t.label)) }
            else if let g = t.bandGuess { bandVotes.append(BandVote(name: g, weight: 2.5, label: t.label, isGuess: true)) }
        }
        if let a = tags.artist { bandVotes.append(BandVote(name: Gazetteer.band(a)?.name ?? a, weight: 3 * max(0.6, tags.artistShare), label: "tags")) }
        else { vote(album, 1.5, "tags") }
        if bandVotes.isEmpty || !bandVotes.contains(where: { !$0.isGuess }) { for p in parents { if p.bands.count == 1 { vote(p, 2, "folder name"); break } } }
        var (band, bandQ) = Facts.band(bandVotes, initials: shared)
        if let b = band.value, let known = Gazetteer.band(b) { band.value = known.name }
        questions += bandQ

        // Place
        var places: [PlaceVote] = []
        if own?.place == nil, let p = lead?.place, p.strength > 0 { places.append(PlaceVote(place: p, weight: 2.5, label: "file names")) }
        if let p = cue?.place { places.append(PlaceVote(place: p, weight: 2.5, label: "cue sheet")) }
        for t in texts.prefix(2) { if let p = t.place { places.append(PlaceVote(place: p, weight: t.isGeneral ? 2 : 3.2, label: t.label)) } }
        // "Old Quarter bootleg - 7.7.73 Houston TX" under the band's own folder: what's left names the room.
        if own?.bands.isEmpty == true, own?.bandGuess == nil, let u = own?.unplaced, u.count == 1, own?.date?.isComplete == true, own?.place?.place.venue == nil, let c = own?.place?.place.city, !places.contains(where: { $0.place.place.venue != nil }) {
            var w = u[0].split(separator: " ").map(String.init)
            while let l = w.last, ["bootleg", "boot", "tape", "live", "show", "gig", "master", "recording"].contains(foldKey(l)) { w.removeLast() }
            if !w.isEmpty { var p = own!.place!; p.place.venue = w.joined(separator: " "); p.place.city = c; places.append(PlaceVote(place: p, weight: 2, label: "folder name")) }
        }
        if !elsewhere, let p = own?.place { places.append(PlaceVote(place: p, weight: 3, label: "folder name")) }
        if tags.venue != nil || tags.location != nil { places.append(PlaceVote(place: PlaceParser.parse([tags.venue, tags.location].compactMap { $0 }.joined(separator: ", ")), weight: 2.5, label: "tags")) }
        if let p = album?.place { places.append(PlaceVote(place: tags.albumIsCut ? PlaceParser.dropCutWord(p) : p, weight: 2, label: "tags")) }
        if let c = tags.comment, c.utf8.count < 60 {
            // "live - denver" in every comment is worth a town.
            for bit in PlaceParser.split(c) where Gazetteer.isCity(bit) { var p = ParsedPlace(); p.place.city = presentable(Gazetteer.cityName(bit)); p.knownCity = true; places.append(PlaceVote(place: p, weight: 1, label: "tags")); break }
        }
        if own?.date?.isComplete != true { for p in parents { if p.date?.isComplete == true || p.date?.monthDay.isEmpty == false, let q = p.place { places.append(PlaceVote(place: q, weight: 2, label: "folder name")); break } } }
        // Date
        let (dv, partial) = dateVotes()
        if places.allSatisfy({ $0.place.place.venue == nil || $0.place.strength < 3 }) {
            let mine = Set(dv.flatMap(\.dates))
            for t in unit.lists + unit.texts.filter({ t in texts.contains { $0.path == t.path && !$0.index.isEmpty } }) {
                if let f = ShowTextParser.shelfList(t.string, context).first(where: { !mine.isDisjoint(with: $0.date?.dates ?? []) }), let p = f.place { places.append(PlaceVote(place: p, weight: 2.5, label: "your list “\(t.stem)”")); break }
            }
        }
        let (place, placeQ) = Facts.place(places)
        let parent = splitPath(unit.folder).dropLast().joined(separator: "/")
        let (date, dateQ) = Facts.date(dv, partial: partial, habit: habits[parent] ?? DateHabit(), place: place.value)
        questions += dateQ + placeQ

        // Songs
        let sidecars = unit.texts.filter(\.isSidecar).map { t -> [String] in
            switch t.ext { case "cue": t.cue.files; case "m3u", "m3u8": t.playlist.entries.map(\.name); case "log": []; default: t.hashList.order }
        } + texts.map(\.fileOrder)
        var lists = texts.flatMap(\.lists)
        if texts.contains(where: \.hasBothShows), let d = unit.showOfDay ?? own?.showOfDay { lists = lists.map { l in var k = l; k.tracks = l.tracks.filter { $0.showOfDay == nil || $0.showOfDay == d }; return k } }
        let cues = unit.texts.filter { $0.ext == "cue" }.sorted { RunningOrder.natural($0.path, $1.path) }.map(\.cue)
        if cues.count > 1, cues.map(\.tracks.count).reduce(0, +) == unit.files.count {
            // One cue sheet per disc
            let t = cues.enumerated().flatMap { n, c in c.tracks.map { (n + 1, $0) } }
            if t.allSatisfy({ $0.1.title.map { !TitleCleaner.isGeneric($0) } ?? false }) {
                lists.append(TrackList(tracks: t.map { d, t in let c = TitleCleaner.clean(t.title!); return TextTrack(title: c.title, segue: c.segue, note: c.note, disc: d, number: t.number) }, numbered: true))
            }
        }
        for c in cues where c.files.count > 1 || unit.files.count == c.tracks.count {
            let t = c.tracks.compactMap { t in t.title.map { TitleCleaner.clean($0) } }
            if t.count == c.tracks.count, !t.contains(where: { TitleCleaner.isGeneric($0.title) }) { lists.append(TrackList(tracks: t.map { TextTrack(title: $0.title, segue: $0.segue, note: $0.note) }, numbered: true)) }
        }
        if unit.showOfDay == nil, own?.showOfDay == nil, !named.isEmpty { let d = Set(named.compactMap(\.showOfDay)); if d.count == 1, named.allSatisfy({ $0.showOfDay != nil }) { unit.showOfDay = d.first } }
        let titles = zip(Songs.tagTitles(unit.files), unit.files).map { $0 ?? $1.name.title }
        let order = RunningOrder.find(unit.files, sidecars: sidecars, lists: lists, titles: titles)
        let files = order.order.map { unit.files[$0] }
        var tracks: [SortedTrack]
        if let long = Songs.longFiles(files, cues: cues, lists: lists) {
            tracks = long.tracks
            if let q = long.question { questions.append(q) }
        } else {
            // Tags that name neither the band nor the night came from somewhere else.
            let tagBand = tags.artist.map { a in band.value.map { Facts.related($0, a) } ?? true } ?? (tags.album == nil || album?.date?.isComplete == true)
            let tagDate = album?.date.map { h in !h.isComplete || date.value.map { h.dates.contains($0) } ?? true } ?? true
            let textDate = texts.first?.date.map { h in !h.isComplete || date.value.map { h.dates.contains($0) } ?? true } ?? true
            let r = Songs.titles(files, lists: lists, textTrusted: textDate && !texts.isEmpty, tagsTrusted: tagBand && tagDate)
            tracks = r.tracks
            if let q = r.question { questions.append(q) }
        }
        if let q = order.question { questions.append(q) }

        var source = texts.first?.source ?? SourceInfo()
        polish(&band, &tracks)
        if !unit.repeats.isEmpty {
            repeated = [DuplicateCopy(folder: unit.repeats[0].dir, files: unit.repeats.map(\.path), match: .partialCopy, reason: unit.repeats.count == 1 ? "One song is here twice." : "\(unit.repeats.count) songs are here twice.")]
        }
        for f in [own, album].compactMap({ $0 }) { if source.kind == .unknown { source.kind = f.kind }; if source.shnid == nil { source.shnid = f.shnid } }
        hashes = files.map(\.info.audioHash)
        let art = unit.images.first { let k = foldKey($0); return k.contains("cover") || k.contains("folder") || k.contains("front") } ?? unit.images.first
        show = SortedShow(id: identity(files), band: band, date: date, showOfDay: unit.showOfDay ?? own?.showOfDay ?? texts.first?.showOfDay ?? parents.first?.showOfDay,
                          place: tidyPlace(place), tracks: tracks, order: order.certainty, source: source, folders: unit.dirs, textFile: texts.first.flatMap { $0.path.isEmpty ? nil : $0.path }, artwork: art, questions: questions)
        show.duplicates = repeated
    }

    /// "SCARLET BEGONIAS" and "tell me why" read better with capitals where a title has them.
    private func polish(_ band: inout Finding<String>, _ tracks: inout [SortedTrack]) {
        if let b = band.value, Gazetteer.band(b) == nil { band.value = presentable(b) }
        let all = tracks.compactMap(\.title.value), up = all.filter { !$0.utf8.contains(where: \.isLower) }.count, low = all.filter { !$0.utf8.contains(where: \.isUpper) }.count
        guard all.count > 1, max(up, low) * 10 >= all.count * 7 else { return }
        for i in tracks.indices { if let t = tracks[i].title.value { tracks[i].title.value = presentable(t, short: true) } }
    }
    private func tidyPlace(_ p: Finding<Place>) -> Finding<Place> {
        var q = p
        if let v = p.value?.venue { q.value?.venue = presentable(v) }
        if let c = p.value?.city { q.value?.city = presentable(c) }
        return q
    }

    /// Same audio, same id, whatever the folder or the tags are called.
    private func identity(_ files: [AudioFile]) -> String {
        var h = Hasher64()
        for k in files.map({ f in f.info.audioHash ?? (f.info.frames.map { "\(f.stem)|\($0)" } ?? "\(f.stem)|\(f.size)") }).sorted() { h.add(k) }
        return h.hex
    }
}
