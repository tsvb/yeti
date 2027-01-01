/// The engine's front door.
public enum Sorter {
    /// `keepTogether`, `keepApart`: what the listener decided, each as its parts in audio paths. One show is made of all the parts, or one of each.
    public static func sort(_ files: [InputFile], keepTogether: [[[String]]] = [], keepApart: [[[String]]] = []) -> SortResult {
        examine(files, signals: false, keepTogether, keepApart).result
    }

    /// The result with the signals behind every fact, by show and topic: "agree=2 known=y …". For measuring which of them can be believed.
    package static func examine(_ files: [InputFile]) -> (result: SortResult, signals: [String: [Question.Topic: String]]) {
        examine(files, signals: true)
    }

    private static func examine(_ files: [InputFile], signals: Bool, _ together: [[[String]]] = [], _ apart: [[[String]]] = []) -> (result: SortResult, signals: [String: [Question.Topic: String]]) {
        let flat = Flattened.undo(files)
        let cut = CutTitles.undo(flat?.files ?? files)
        // The paths as the rules see them
        let real = cut?.files ?? flat?.files ?? files
        var now: [String: String] = [:]
        if !together.isEmpty || !apart.isEmpty { for (old, new) in zip(files, real) where old.path != new.path { now[old.path] = new.path } }
        func renamed(_ list: [[[String]]]) -> [[[String]]] { list.map { $0.map { $0.map { now[$0] ?? $0 } } } }
        let choices = Choices(keepTogether: renamed(together), keepApart: renamed(apart), files: real)
        let (drafts, loose) = draft(real, choices)
        var out: [String: [Question.Topic: String]] = [:]
        if signals { for d in drafts { out[d.show.id] = d.signals.mapValues { $0.map { "\($0.name)=\($0.value)" }.joined(separator: " ") } } }
        var result = Duplicates.settle(drafts, loose: loose, choices)
        if let cut { Flattened.restore(&result, cut.back, hasFolders: true) }
        if let flat { Flattened.restore(&result, flat.back) }
        return (result, out)
    }

    private static func draft(_ files: [InputFile], _ choices: Choices) -> ([Draft], [String]) {
        let units = choices.applied(to: Grouping.units(files), files)
        let habits = learnHabits(units), neighbors = Set(units.lazy.flatMap { BandResolver.spelledOut($0) })
        var beside: [String: Set<String>] = [:]
        for u in units { if let a = TagSummary(u.files).artist, let m = BandResolver.shelfMark(u.folder) { beside[m, default: []].insert(a) } }
        // One name in the tags of many bands' folders, and in none of their names: whoever burned the discs.
        var tagged: [String: (names: Set<String>, isNamed: Bool)] = [:]
        for u in units {
            guard let a = TagSummary(u.files).artist, Gazetteer.band(a) == nil, let last = splitPath(u.folder).last(where: { NameParser.part($0)?.stem.isEmpty != true }) else { continue }
            let k = Gazetteer.bandKey(a), f = NameParser.parse(last)
            tagged[k, default: ([], false)].isNamed = tagged[k]?.isNamed == true || (" " + foldKey(u.folder) + " ").contains(" " + k + " ") || u.texts.contains { (" " + foldKey(string(Bytes($0.string.utf8.prefix(600)))) + " ").contains(" " + k + " ") }
            if let n = f.bands.count == 1 && !f.fromInitials ? f.bands[0] : f.bandGuess, !Facts.related(n, a) { tagged[k]!.names.insert(Gazetteer.bandKey(n)) }
        }
        let signers = Set(tagged.filter { !$0.value.isNamed && $0.value.names.count > 1 }.keys)
        var drafts: [Draft] = [], loose: [String] = []
        let known = Draft.nights(units)
        func festival(_ folder: String) -> Set<ShowDate> {
            if known.isEmpty { return [] }
            let up = Grouping.dirName(folder).0
            return known[up] ?? known[Grouping.dirName(up).0] ?? []
        }
        for u in units {
            let d = Draft(u)
            for d in d.partition().map({ $0.map { Draft($0) } }) ?? [d] {
                if d.isShow || d.unit.choice != nil || d.isLeftFolder(beside: units) { if let a = d.tags.artist, signers.contains(Gazetteer.bandKey(a)) { d.signer = true }; d.decide(habits, neighbors: neighbors, siblings: BandResolver.shelfMark(d.unit.folder).flatMap { beside[$0] } ?? [], nights: festival(d.unit.folder)); d.doubtRecord(); drafts.append(d) } else { loose += d.unit.files.map(\.path) }
            }
        }
        let slots = Slots.proved(drafts.map(\.slotEntry))
        for (d, p) in zip(drafts, slots) where d.signals[.band]?.isEmpty == false { d.signals[.band]! += [("slot", p ? "y" : "n"), ("reads", d.readsWhole)] }
        // The same songs under two different nights: one of the two has them from the wrong page.
        var same: [String: [Int]] = [:]
        for (i, d) in drafts.enumerated() { let t = d.show.tracks.compactMap { $0.title.value.map(foldKey) }; if t.count > 2 { same[t.sorted().joined(separator: "|"), default: []].append(i) } }
        for (_, g) in same { for i in g where drafts[i].signals[.songs]?.isEmpty == false {
            let twin = g.contains { j in j != i && drafts[j].show.date.value != drafts[i].show.date.value || j != i && drafts[j].show.showOfDay != drafts[i].show.showOfDay }
            if twin { drafts[i].signals[.songs]!.append(("twin", "y")) }
        } }
        for d in drafts { 
            let mixed = d.isMixed
            d.doubt(mixed ? d.texts : d.texts.filter(d.isStranger))
            if mixed, !d.show.questions.contains(where: { $0.topic == .grouping }) { d.show.questions.append(Question(.grouping, "The files are named in two ways, each counting from one. Is there more than one show here?")) }
            else if d.mayBeTwoShows, !d.show.questions.contains(where: { $0.topic == .grouping }) { d.show.questions.append(Question(.grouping, "The note gives two sets that began hours apart. Are they two shows?")) }
            else if d.unit.mayBePart, !d.show.questions.contains(where: { $0.topic == .grouping }) { d.show.questions.append(Question(.grouping, "The folder beside this one has the same name but for a number or letter. Are they parts of one show?")) }
        }
        Draft.shared(drafts)
        Draft.neighbors(drafts)
        for d in drafts { Trust.settle(&d.show, d.signals); d.doubtScan(); d.lookTwice() }
        for d in drafts {
            guard let b = d.twoBands else { continue }
            d.show.band.certainty = .unsure
            d.show.questions.removeAll { $0.topic == .band || $0.topic == .grouping }
            d.show.questions.append(Question(.grouping, "The files go by two bands, first \(b[0]) and then \(b[1]). Are they two shows?"))
        }
        Draft.bills(drafts)
        Draft.consult(ListLines(files), drafts)
        Draft.borrowTowns(drafts)
        Draft.suggestBands(drafts)
        Draft.doubtMalformed(drafts)
        for d in drafts { d.askAboutSeveralActs(); d.doubtBand(); d.doubtTitles() }
        choices.settleQuestions(drafts)
        return (drafts, loose)
    }

    private static let dayFirstWords: Set<String> = ["fecha", "data", "datum", "dato", "enregistre le", "enregistre", "date du concert", "diffuse le", "aufnahme", "aufgenommen", "aufgenommen am", "sendung", "grabado", "grabado el", "emitido", "registrato", "registrato il", "opgenomen", "gravado em", "paiva", "le", "wann", "konzert"]

    /// How each collection writes its numeric dates, by parent folder and overall.
    private static func learnHabits(_ units: [Unit]) -> [String: DateHabit] {
        var out: [String: DateHabit] = [:]
        for u in units {
            let c = splitPath(u.folder)
            // "live 8-15-95" on one song says how the "4-1-95" on the next is meant.
            var said = Set<ShowDate>()
            for h in u.files.prefix(400).compactMap(\.name.date) + (TagSummary(u.files).album.map { DateScanner.scan(tidy($0)) } ?? []) where h.isComplete && !h.isRange && h.dates.count == 1 && said.insert(h.dates[0]).inserted {
                let parent = c.dropLast().joined(separator: "/")
                switch h.readings[0].style {
                case .monthFirst: out[parent, default: DateHabit()].monthFirst += 1; if !u.files.contains(where: { $0.stem.utf8.contains(where: { [45, 46, 47, 95].contains($0) }) }) { out[parent, default: DateHabit()].monthInRow += 1 }
                case .dayFirst: out[parent, default: DateHabit()].dayFirst += 1
                case .shortYearFirst: out[parent, default: DateHabit()].yearFirst += 1
                default: break
                }
            }
            let spelled = c.last.flatMap { n in DateScanner.scan(tidy(n)).first { $0.isComplete }.flatMap { $0.dates.count == 1 ? $0.dates[0] : nil } }
            // The pages show how their writer puts dates, most of all when they aren't in English.
            for t in u.texts.prefix(3) where !t.isSidecar && t.bytes.count < 100_000 {
                var h = DateHabit()
                for l in splitLines(t.string).prefix(25) where l.utf8.count < 200 && l.utf8.contains(where: \.isDigit) {
                    for d in DateScanner.scan(l) where d.isComplete {
                        // The folder writes the day out, and the note gives it in figures.
                        if d.dates.count > 1, let spelled { if let s = d.readings.first(where: { $0.date == spelled })?.style { if s == .monthFirst { h.monthFirst += 1 } else if s == .dayFirst { h.dayFirst += 1 } }; continue }
                        guard d.dates.count == 1, let s = d.readings.first?.style else { if let c = l.utf8.firstIndex(of: 58), dayFirstWords.contains(foldKey(String(l[..<c]))) { h.dayFirst += 1 }; continue }
                        if s == .monthFirst { h.monthFirst += 1 } else if s == .dayFirst { h.dayFirst += 1 }
                    }
                }
                let parent = c.dropLast().joined(separator: "/")
                out[parent, default: DateHabit()].monthFirst += h.monthFirst; out[parent, default: DateHabit()].dayFirst += h.dayFirst
            }
            guard let last = c.last, let h = DateScanner.scan(tidy(last)).first(where: \.isComplete), h.dates.count == 1, let s = h.readings.first?.style, s == .monthFirst || s == .dayFirst || s == .shortYearFirst else { continue }
            let parent = c.dropLast().joined(separator: "/")
            if s == .monthFirst { out[parent, default: DateHabit()].monthFirst += 1 } else if s == .dayFirst { out[parent, default: DateHabit()].dayFirst += 1 } else { out[parent, default: DateHabit()].yearFirst += 1 }
        }
        // A folder with nothing to go by takes after the rest of the collection.
        var all = DateHabit()
        for h in out.values { all.monthFirst += h.monthFirst; all.dayFirst += h.dayFirst; all.yearFirst += h.yearFirst; all.monthInRow += h.monthInRow }
        out["\u{1}"] = all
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
    var signals: [Question.Topic: Trust.Signals] = [:]
    /// This folder's songs are one block of a text that covers its neighbors too.
    fileprivate(set) var fromBlock = false
    private var repeated: [DuplicateCopy] = []
    /// Names taken for the band only because of where they stand in a folder's name.
    private var guesses: Set<String> = []
    private var drawer: String?
    /// The artist tag is the name of whoever burned the discs.
    var signer = false

    init(_ u: Unit) {
        unit = u
        Asides.untail(&u.files)
        if u.texts.contains(where: { !$0.isSidecar && $0.bytes.count < 20_000 && Asides.distrustsTitles($0.string) }) { for i in u.files.indices { u.files[i].info.tags.title = nil } }
        tags = TagSummary(u.files)
        if let a = tags.artist { context[Gazetteer.bandKey(a)] = Gazetteer.band(a)?.name ?? a }
        for t in unit.files.prefix(200) { if let a = t.info.tags.artist, context.count < 4 { let k = Gazetteer.bandKey(a); if context[k] == nil, Gazetteer.band(a) != nil { context[k] = Gazetteer.band(a)!.name } } }
        let comps = u.title.map { [$0] } ?? splitPath(u.folder)
        // "Davis, Miles" is a drawer in somebody's cabinet: that much is certain about who.
        for c in comps.dropLast().suffix(3) { let n = NameParser.unturned(c); if n != c, Gazetteer.region(n) == nil { context[Gazetteer.bandKey(n)] = Gazetteer.band(n)?.name ?? n; drawer = n } }
        func learn(_ f: NameFacts) {
            for b in f.bands where f.bands.count == 1 { context[Gazetteer.bandKey(b)] = b }
            if let g = f.bandGuess, f.bands.isEmpty, !f.isBill, g.utf8.contains(32) || f.place?.place.city == nil || f.place?.place.venue != nil, Gazetteer.bandKey(g).utf8.count > 1 { let k = Gazetteer.bandKey(g); if context[k] == nil { context[k] = g; guesses.insert(k) } }
        }
        // The name on the shelf, or in front of every file, tells where the band's name ends in the folder's.
        if let last = comps.last {
            let k = " " + foldKey(last) + " "
            for name in [Self.shelfName(u.folder), u.files.count > 2 ? u.files[0].name.lead : nil].compactMap({ $0 }).map({ trim($0, "-_.,") }) where name.utf8.count > 2 && DateScanner.scan(name).isEmpty {
                let b = Gazetteer.bandKey(name)
                if !b.isEmpty, k.contains(" " + foldKey(name) + " "), context[b] == nil, !Self.isCutShort(name, last) { context[b] = Gazetteer.band(name)?.name ?? name; guesses.insert(b) }
            }
        }
        var parts = comps.reversed().prefix(5).map(Self.starless).map { NameParser.part($0).flatMap { $0.stem.isEmpty ? nil : $0.stem } ?? $0 }
        // "… 1979 Mar 23 E", "… L", "… E+L": the early show, the late one, both
        if !parts.isEmpty, let g = parts[0].split(separator: " ").last.map(String.init), ["E", "L", "E+L", "E&L", "E/L"].contains(g), let h = DateScanner.scan(parts[0]).last(where: \.isComplete), h.range.upperBound + g.utf8.count + 1 >= parts[0].utf8.count {
            parts[0] = trim(String(parts[0].dropLast(g.count)))
            if g.utf8.count == 1, u.showOfDay == nil { u.showOfDay = g == "E" ? "early" : "late" }
        }
        if u.isNumbered, !parts.isEmpty, DateScanner.scan(parts[0]).first?.range.lowerBound != 0 { parts[0] = trim(String(parts[0].drop { $0.isNumber }), " .-_") }
        // A folder above that is nothing but the band's name settles who played.
        let above = parts.dropFirst().first { p in Gazetteer.band(p).map { !$0.isCommonWord || comps.count > 2 } ?? false || tags.artist.map { Gazetteer.bandKey($0) == Gazetteer.bandKey(p) } ?? false || NameParser.unturned(p) != p }
        for (n, c) in parts.enumerated() { let f = NameParser.parse(c, context: context, settled: n == 0 && above != nil); if n == 0 || !f.bands.isEmpty { learn(f) } }
        if let a = tags.album { album = NameParser.parse(a, context: context, settled: tags.artist != nil) }

        // A label such as "e1" in "vv_e1" is how the text may call the file.
        let labels = u.files.map(\.name.label), handy = Set(labels).count == labels.count && labels.allSatisfy { $0.utf8.count <= 6 && $0.utf8.first?.isLetter == true && $0.utf8.contains(where: \.isDigit) }
        let stems = Set(u.files.map { $0.stem.lowercased() } + (handy ? labels : [])), known = handy ? stems.union(u.labels) : stems
        for t in u.texts where !t.isSidecar { for s in ShowTextParser.parseAll(t.string, path: t.path, context: context, stems: known, files: u.files.count) { if s.isShowInfo || !s.index.isEmpty || s.bandGuess != nil && s.loose.isEmpty { texts.append(s) } } }
        if let c = tags.comment, c.utf8.count > 24, DateScanner.scan(c).contains(where: \.isComplete) || c.utf8.count > 80 {
            for var s in ShowTextParser.parseAll(Self.asLines(Repair.page(c)), path: "", context: context, stems: known, files: u.files.count) where s.isShowInfo { s.label = "comment tag"; texts.append(s) }
        }
        for t in u.shared { adopt(t, known, stems) }
        if let b = u.bill { for i in texts.indices { texts[i].lists = [TrackList(tracks: b.tracks, numbered: true)] } }
        if u.isSlice, u.section == nil, u.sliceDate == nil, texts.count > 1, Set(texts.map(\.path)).count == 1 {
            // Files under a label of their own take the part of the text that has as many songs.
            let fit = texts.filter { t in t.date?.isComplete == true && t.lists.contains { $0.tracks.count == u.files.count } }
            if fit.count == 1, let d = fit[0].date { u.section = (fit[0].path, d.dates.first); u.sliceDate = d }
        }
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
        // "Birchmere 1-1-87 (well, new yrs eve, they went past midnite)"
        if let h = own?.date, h.isComplete, h.dates.count == 1, let d = h.dates.first, d.month == 1, d.day == 1, Asides.isNewYearsEve(unit.folder), let eve = DateScanner.before(d, 1) { own?.date?.readings = [.init(date: eve, style: .named)] }
        // "My Music", "Voice Recorder": where files are kept, not where a band played
        if let w = parts.first.map(words), !w.isEmpty, w.allSatisfy({ Self.shelfWords.contains($0) || ["recorder", "voice", "memos", "memo", "napster", "kazaa", "limewire", "received"].contains($0) }), own?.bands.isEmpty == true { own = NameFacts() }
        for i in parents.indices where parents[i].bands.isEmpty { if let w = Optional(words(parts[i + 1])), !w.isEmpty, w.allSatisfy(Self.shelfWords.contains) { parents[i].place = nil } }
        if u.isOneOfMany, let o = own, !o.bands.isEmpty || o.bandGuess != nil {
            let files = " " + u.files.prefix(3).map { foldKey($0.stem) }.joined(separator: " ") + " "
            if !(o.bands + [o.bandGuess].compactMap { $0 }).contains(where: { files.contains(" " + foldKey($0) + " ") }) { own!.bands = []; own!.bandGuess = nil }
        }
        // "…/Early Show", "…/Night 2 (2015-05-12)": the folder above says who and where.
        if let o = own, o.bands.isEmpty, o.bandGuess == nil || NameParser.showOfDay(foldKey(parts[0])) != nil, o.place?.place.venue == nil, o.initials == nil, let p = parents.first, !p.bands.isEmpty || p.bandGuess != nil, p.place != nil, texts.allSatisfy({ $0.bands.isEmpty && $0.bandGuess == nil }),
           words(parts[0]).allSatisfy({ w in w.utf8.allSatisfy(\.isDigit) || DateScanner.monthNumber(w) != nil || DateScanner.isDayName(w) || ["early", "late", "show", "night", "day", "nite", "first", "second", "third", "1st", "2nd", "3rd", "one", "two", "three", "matinee", "evening", "afternoon", "concert", "gig", "flac", "mp3"].contains(w) }) {
            own!.bands = p.bands; own!.bandGuess = p.bandGuess; own!.place = p.place
            if o.date == nil { own!.date = p.date }
        }
        // "2015-05 May/04 - The Earl": the day stands in front, the rest above.
        if let last = comps.last, own?.date?.isComplete != true, own?.date?.monthDay.isEmpty != false, let h = parents.first?.date, !h.isComplete, let m = h.readings.first?.date, let mm = m.month,
           case let d = last.utf8.prefix(while: \.isDigit), (1...2).contains(d.count), let day = Int(string(Bytes(d))), last.utf8.count > d.count, let whole = DateScanner.make(m.year, mm, day) {
            own?.date = DateHit(range: 0..<d.count, readings: [.init(date: whole, style: .iso)])
        }
        if u.files.count == 1, u.files[0].name.date != nil {
            let f = u.files[0], long = (f.seconds ?? 0) > 1200
            if long || f.name.title == nil && u.isSlice, tags.artist == nil || tags.album == nil {
                // One file named the way a folder would be
                let whole = NameParser.parse(f.stem, context: context)
                if whole.date?.isComplete == true, whole.place != nil || whole.bandGuess != nil || !whole.bands.isEmpty { lead = whole; u.files[0].name.title = nil; u.files[0].name.lead = "" }
            } else if let t = f.name.title?.title, tags.artist == nil, own?.bands.isEmpty != false {
                let p = splitOn(" - ", t)
                if p.count == 2, TrackCode.parse(Bytes(p[0].utf8)[...]) == nil {
                    var g = NameFacts(); if let b = Gazetteer.band(p[0]) { g.bands = [b.name] } else { g.bandGuess = p[0] }
                    lead = g; u.files[0].name.title?.title = p[1]; u.files[0].name.lead = ""
                }
            }
        }
        if let l = u.files.first?.name.lead, u.files.count > 1 || !l.isEmpty && !u.isSlice {
            let shared = trim(l, "-_.,")
            if shared.utf8.count > 3 { let f = NameParser.parse(shared, context: context); lead = f }
        }
        if tags.artist == nil, own?.bands.isEmpty != false, own?.bandGuess == nil, parents.allSatisfy(\.bands.isEmpty), lead.map({ $0.bands.isEmpty && $0.bandGuess == nil && $0.place == nil && $0.date == nil }) ?? true,
           let b = LooseSongs.front(u.files.map(\.stem)).flatMap(Gazetteer.band) { var f = NameFacts(); f.bands = [b.name]; lead = f }
        // "Wilco - Hey Marie (Bottom Line 2-20-95)", "Wilco - Slow Boat (Bottom Line 2-20-95)": what stands around the titles is about the show.
        if u.files.count > 2, own?.place == nil, lead?.place == nil, let ends = Self.around(u.files.map(\.stem)) {
            let f = NameParser.parse(ends.front + " - " + ends.back, context: context)
            if f.place?.place.venue != nil || f.place?.place.city != nil, lead == nil || f.bands == lead!.bands || lead!.bands.isEmpty { lead = f }
        }
        // "20190803_225502 lucinda williams the ark", then "20190803_231140": the phone's owner wrote who and where on the first one.
        if u.files.count > 1 && FileNames.isStamped(u.files[0].stem) || u.files.count == 1 && u.isOneOfMany, tags.artist == nil, own?.bands.isEmpty != false, lead?.bands.isEmpty != false {
            // Without its date, which stands behind the place in "Hot Tuna Orpheum Theatre 1992-03-28"
            func said(_ f: AudioFile) -> [String] {
                var b = Bytes(f.stem.utf8)
                if let r = f.name.date?.range, r.lowerBound > 0, r.upperBound == b.count { b.removeSubrange(r) }
                return words(string(b.drop { !$0.isLetter && $0 < 128 }))
            }
            let w = said(u.files[0])
            if let (b, n) = Gazetteer.bandPrefix(w), !b.isCommonWord, !u.files.dropFirst().contains(where: { f in Gazetteer.bandPrefix(said(f)).map { !$0.0.isCommonWord } ?? false }) {
                var f = NameFacts(); f.bands = [b.name]
                if n < w.count { let p = PlaceParser.parse(w[n...].joined(separator: " ")); if p.knownVenue || p.venueWord || p.knownCity { f.place = p } }
                lead = f; u.files[0].name.title = nil; u.files[0].name.lead = ""
            }
        }
        if let c = u.texts.first(where: { $0.ext == "cue" })?.cue ?? u.files.first?.info.tags.cueSheet.map(CueSheet.parse) {
            if let t = c.title { cue = NameParser.parse(t, context: context, settled: c.performer != nil) }
            if let p = c.performer, !["various", "various artists", "unknown artist"].contains(foldKey(p)) { var f = cue ?? NameFacts(); if let b = Gazetteer.band(p) { f.bands = [b.name]; f.bandGuess = nil } else { f.bands = []; f.bandGuess = p }; cue = f }
        }
        if let a = tags.album { album = NameParser.parse(a, context: context, settled: tags.artist != nil) }
    }

    /// The words every name begins and ends with, when some stand at both ends.
    private static func around(_ stems: [String]) -> (front: String, back: String)? {
        let all = stems.map { Bytes($0.utf8) }, least = all.map(\.count).min() ?? 0
        guard let first = all.first else { return nil }
        var n = 0, m = 0
        while n < least, all.allSatisfy({ $0[n] == first[n] }) { n += 1 }
        while m < least - n, all.allSatisfy({ $0[$0.count - 1 - m] == first[first.count - 1 - m] }) { m += 1 }
        // Whole words only: titles may begin or end alike.
        while n > 0, first[n - 1].isWord { n -= 1 }
        while m > 0, first[first.count - m].isWord { m -= 1 }
        let marks: StaticString = " -_()[]{}.,"
        let front = trim(string(first[..<n]), marks), back = trim(string(first[(first.count - m)...]), marks)
        return front.utf8.count > 1 && words(back).count > 1 && back.utf8.contains(where: \.isLetter) ? (front, back) : nil
    }

    /// A comment holds a whole info file on one line; give each part its own.
    /// "**BLACK STAR** lyricist lounge"
    private static func starless(_ s: String) -> String { s.contains("**") ? splitOn("**", s).map { trim($0) }.filter { !$0.isEmpty }.joined(separator: " - ") : s }
    private static let noRoom: Set<String> = ["tour", "summer", "spring", "fall", "winter", "autumn", "night", "set", "show", "shows", "tape", "tapes", "disc", "cd", "album", "unknown", "recording", "recordings", "demo", "demos", "best", "greatest", "vol", "volume", "part", "early", "late", "acoustic", "electric", "solo", "band", "trio", "quartet", "last", "first", "final", "again", "copy", "my", "for", "from", "with", "live", "misc", "untitled", "new", "various", "complete", "voice", "recorder", "memos", "memo", "phone", "gig", "gigs", "midnight"]
    private static func couldBeRoom(_ s: String, _ band: String) -> Bool {
        let w = words(s)
        return !w.isEmpty && w.count < 6 && s.utf8.count > 3 && !w.contains(where: noRoom.contains) && !w.contains { $0.utf8.contains(where: \.isDigit) } && !NameParser.isAboutCopy(w) && !w.allSatisfy(shelfWords.contains)
            && !Facts.related(s, band) && DateScanner.seasonYears(s) == nil && !w.contains { DateScanner.monthNumber($0) != nil || DateScanner.isDayName($0) }
    }
    private static let shortWords: Set<String> = ["mt", "st", "ft", "dr", "mr", "mrs", "ms", "jr", "sr", "vs", "feat", "ave", "u", "s"]
    private static func asLines(_ c: String) -> String {
        var out = "", from = 0
        let b = Bytes(c.utf8)
        for i in b.indices where b[i] == 46 && i + 1 < b.count && b[i + 1] == 32 {
            // "1. Bertha" stays whole; "June 18, 2004. 1. Bertha" does not.
            var k = i; while k > 0, b[k - 1].isDigit { k -= 1 }
            if i - k > 0, i - k < 4 { continue }
            // "Mt. Zion", "S.S. President"
            var w = i; while w > from, b[w - 1] != 32 { w -= 1 }
            if b[w..<i].contains(46) || Self.shortWords.contains(foldKey(string(b[w..<i]))) { continue }
            out += string(b[from...i]) + "\n"; from = i + 1
        }
        out += string(b[from...])
        for m in ["\r", "; "] { out = splitOn(m, out).joined(separator: "\n") }
        // "1.\nBertha" belongs together
        var lines: [String] = []
        for l in splitLines(out) { if let p = lines.last, p.utf8.count <= 3, p.utf8.contains(where: \.isDigit) { lines[lines.count - 1] = p + " " + l } else { lines.append(l) } }
        return lines.joined(separator: "\n")
    }

    /// A text file above several folders: take the part about this one, else only what holds for all of them.
    private func adopt(_ file: TextFile, _ known: Set<String>, _ stems: Set<String>) {
        let all = ShowTextParser.parseAll(file.string, path: file.path, context: context, stems: known, files: unit.files.count), n = unit.files.count
        let here = Set((unit.sliceDate ?? unit.files.first?.name.date ?? splitPath(unit.folder).reversed().lazy.compactMap { DateScanner.scan($0).first { $0.isComplete && !$0.isRange } }.first)?.dates ?? [])
        func mine(_ t: ShowText) -> Bool { t.lists.contains { l in l.tracks.filter { $0.fileName.map { stems.contains(stem($0).0.lowercased()) } ?? false }.count * 10 >= n * 8 } }
        if all.count > 1 {
            let day = foldKey(splitPath(unit.folder).last ?? "")
            let byDate = all.filter { t in t.date.map { !here.isDisjoint(with: $0.dates) } ?? false }
            let today = unit.sliceDate == nil ? splitPath(unit.folder).last.flatMap { DateScanner.scan($0).first?.monthDay } ?? [] : []
            let byNight = byDate.isEmpty ? all.filter { t in t.monthDays.contains { m in today.contains { $0 == m } || here.contains { $0.month == m.0 && $0.day == m.1 } } } : []
            let byFile = all.filter(mine)
            let byDay = DateScanner.isDayName(day) ? all.filter { t in t.date?.dates.first.flatMap(DateScanner.weekday) == DateScanner.dayNumber(day) } : []
            let byCount = all.filter { $0.lists.contains { $0.tracks.count == n } }
            let byName = all.filter { $0.folderName != nil && $0.folderName == day }
            for pick in [byFile, byName, byDate, byNight, byDay, byCount] where pick.count == 1 { texts.append(pick[0]); return }
            return
        }
        guard var t = all.first else { return }
        let isList = unit.hasList && ListLines.isList(file.string, folders: [])
        if let d = t.date, d.isComplete, !d.isRange, !here.isEmpty, here.isDisjoint(with: d.dates) { return }
        if mine(t) { texts.append(t); return }
        // Blocks of songs under one another, one per folder below
        let blocks = ShowTextParser.blocks(t), fit = blocks.indices.filter { blocks[$0].count == n }
        let word = foldKey(splitPath(unit.folder).last ?? "")
        let pick = fit.count == 1 ? fit.first : blocks.indices.first { k in word.utf8.count > 2 && blocks[k].first?.heading.map { foldKey($0).contains(word) } ?? false && blocks[k].count == n }
        if blocks.count > 1, let k = pick {
            named = blocks[k]
            t.lists = [TrackList(tracks: blocks[k], numbered: true)] + [TrackList(tracks: blocks.flatMap { $0 }, numbered: false)]
            if isList { t.date = nil; t.place = nil; t.bands = []; t.bandGuess = nil }
            texts.append(t); fromBlock = true
            return
        }
        if isList { return }
        // "All of these were recorded at Caffe Lena, 47 Phila Street, Saratoga Springs, New York, on the house reel machine"
        if t.place == nil { t.place = Self.commonRoom(file.string) }
        // "(Eighth Step, Albany, Feb 28)" in the folder's own name: not where the others were.
        if let c = own?.place?.place.city, let g = t.place?.place.city, foldKey(c) != foldKey(g) { t.place = nil }
        guard t.date != nil || t.place != nil else { return }
        t.isGeneral = true; t.lists = []; t.showOfDay = nil
        if let span = t.date, let d = Weekend.day(folder: splitPath(unit.folder).last ?? "", page: file.string, span) { t.date = DateHit(range: 0..<0, readings: [.init(date: d, style: .named)]) }
        else if t.date?.isRange == true || t.date?.isComplete != true { t.date = nil }
        texts.append(t)
    }

    private static func commonRoom(_ page: String) -> ParsedPlace? {
        for l in splitLines(page).prefix(30) where l.utf8.count < 400 {
            let k = l.lowercased()
            guard k.contains("all ") || k.contains("every") || k.contains("these ") else { continue }
            for lead in ["recorded at ", "taped at ", "live at ", "made at ", "shows at ", "are from ", "were at "] {
                guard case let p = splitOn(lead, l), p.count > 1 else { continue }
                let cells = splitOn(",", splitOn(". ", p[1])[0]).map { trim($0) }.prefix(6).filter { c in !(c.utf8.first?.isDigit ?? true) }.prefix { $0.first?.isLowercase != true }
                for n in stride(from: cells.count, to: 1, by: -1) {
                    let q = PlaceParser.parse(cells[..<n].joined(separator: ", "))
                    if q.place.venue != nil, q.place.city.map(Gazetteer.isCity) == true { return q }
                }
            }
        }
        return nil
    }

    /// "marlow_01" in "Marlow Kites 1994-07-19": the files' names are just shorter. In "Harbor Uptown Theatre 1994-07-19" the rest is a room.
    private static func isCutShort(_ name: String, _ folder: String) -> Bool {
        let f = NameParser.parse(folder)
        guard words(name).count == 1, Gazetteer.band(name) == nil, f.bands.isEmpty, let whole = f.bandGuess, case let w = words(whole), w.count == 2, w[0] == foldKey(name) else { return false }
        let rest = PlaceParser.parse(whole.split(separator: " ").dropFirst().joined(separator: " "))
        return !rest.knownVenue && !rest.knownCity && !rest.venueWord && DateScanner.monthNumber(w[1]) == nil
    }

    /// One folder, several shows, told apart only by the text file's sections: "Filler:", or night after night.
    func partition() -> [Unit]? {
        guard !unit.isFixed, unit.section == nil, unit.bill == nil, unit.files.count > 3 || unit.files.count == 2 && Set(unit.files.compactMap { $0.name.code?.disc ?? $0.part?.disc ?? $0.name.code?.track }) == [1, 2] else { return nil }
        if !unit.isSlice, let b = byPages() { return b }
        if let b = byBill() { return b }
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
        return unit.isSlice ? nil : byPages(nights: true)
    }

    /// Minutes between the starts of two sets that no evening with a break in it explains
    private static let hoursApart = 200
    /// The note gives two sets hours apart, and the files can't be told apart by it.
    var mayBeTwoShows: Bool {
        show.showOfDay == nil && show.tracks.count > 1 && unit.texts.contains { t in
            guard !t.isSidecar, texts.contains(where: { $0.path == t.path && !$0.isGeneral }), case let s = Pages.starts(t.string), s.count == 2 else { return false }
            return s[1].at - s[0].at >= Self.hoursApart
        }
    }

    /// The text itself says which files are whose, or which side, or which of the day's two shows.
    private func byPages(nights: Bool = false) -> [Unit]? {
        for t in unit.texts where !t.isSidecar && t.bytes.count < 100_000 {
            let n = unit.files.count
            var parts: [Pages.Part], counts: [Int]
            if nights { parts = Pages.nights(t.string); counts = parts.map(\.songs) } else {
                parts = Pages.ranges(t.string, files: n); counts = parts.compactMap { $0.files?.count }
                if parts.isEmpty { parts = Pages.sides(t.string); counts = parts.map { p in unit.files.count { ($0.name.code?.disc ?? $0.part?.disc ?? (n == 2 ? $0.name.code?.track : nil)) == p.side } } }
                if parts.isEmpty, unit.showOfDay == nil { parts = Pages.twoShows(t.string); counts = parts.map { p in ShowTextParser.parseAll(p.page, path: t.path, context: context, files: n).first?.lists.first?.tracks.count ?? 0 } }
            }
            guard parts.count > 1, !counts.contains(0), counts.reduce(0, +) == n else { continue }
            let order = RunningOrder.find(unit.files, sidecars: [], lists: [], titles: unit.files.map(\.name.title))
            // Two sets are one show unless hours lie between them: most of an evening from one's start to the next, or 75 minutes of nothing.
            if let a = parts[0].start, let z = parts[1].start {
                let first = order.order.prefix(counts[0]).map { unit.files[$0].seconds ?? 0 }
                guard order.certainty > .unsure, first.contains(0) ? z - a >= Self.hoursApart : z - a >= 75 + Int(min(first.reduce(0, +) / 60, 9999)) else { continue }
            }
            guard order.certainty > .unsure else { return nil }
            var at = 0
            let name = " " + foldKey(splitPath(unit.folder).last ?? "") + " "
            return zip(parts, counts).map { p, c in
                let u = Unit(folder: unit.folder)
                u.files = order.order[at..<(at + c)].map { unit.files[$0] }; at += c
                u.texts = [t.with(p.page)]; u.images = unit.images; u.lists = unit.lists; u.isSlice = true; u.showOfDay = p.showOfDay
                u.isElsewhere = p.showOfDay == nil && p.date == nil && !name.contains(" " + foldKey(splitLines(p.page).first ?? "") + " ")
                return u
            }
        }
        return nil
    }

    /// "Disc 1: One Band … Disc 2: Another": every block of songs is headed by a different band and nothing above them names one.
    private func byBill() -> [Unit]? {
        guard let t = texts.first, texts.count == 1, t.bands.isEmpty, t.bandGuess == nil, tags.artist == nil, own?.bands.isEmpty != false else { return nil }
        let blocks = ShowTextParser.blocks(t), names = blocks.compactMap { $0.first?.heading.flatMap(Self.bandHeading) }
        guard (2...8).contains(blocks.count), names.count == blocks.count, Set(names.map(Gazetteer.bandKey)).count == names.count, blocks.map(\.count).reduce(0, +) == unit.files.count else { return nil }
        let order = RunningOrder.find(unit.files, sidecars: [], lists: [], titles: unit.files.map(\.name.title))
        guard order.certainty > .unsure else { return nil }
        var at = 0
        return zip(names, blocks).map { name, songs in
            let u = Unit(folder: unit.folder)
            u.files = order.order[at..<(at + songs.count)].map { unit.files[$0] }; at += songs.count
            u.texts = unit.texts; u.images = unit.images; u.lists = unit.lists; u.isSlice = true; u.bill = (name, songs)
            return u
        }
    }

    static let shelfWords: Set<String> = ["music", "live", "show", "shows", "concert", "concerts", "bootleg", "bootlegs", "boots", "tape", "tapes", "trade", "trades", "drive", "disk", "backup", "backups", "sort", "sorted", "unsorted", "new", "old", "misc", "miscellaneous", "various", "collection", "archive", "archives", "audio", "video", "flac", "flacs", "shn", "mp3", "mp3s", "lossless", "recordings", "recording",
        "download", "downloads", "desktop", "documents", "nas", "volumes", "media", "external", "usb", "hdd", "stuff", "favorites", "favourites", "faves", "jam", "jams", "jambands", "rock", "jazz", "folk", "bluegrass", "country", "blues", "festival", "festivals", "from", "my", "folder", "files", "incoming", "inbox", "seeds", "torrents", "share", "shared", "public", "users", "home", "library", "itunes", "artists", "bands", "etree", "sbd", "aud", "soundboards", "tour", "year", "years", "converted", "transfers", "masters", "disc", "discs", "cds", "dvd", "spring", "summer", "fall", "winter", "best", "complete", "dad", "mom", "listen", "listened", "done", "todo", "car", "phone", "phones", "untitled", "copy", "of", "for", "to", "the best", "other", "others", "unknown", "temp", "tmp", "stash", "reggae", "acoustic", "covers", "cover", "taper", "tapers", "taping", "section", "funk", "soul", "metal", "punk", "indie", "electronic", "electronica", "ambient", "classical", "americana", "alternative", "prog", "psychedelic", "hiphop", "roots", "ska", "latin", "pop", "matrix", "genres", "genre", "assorted", "random", "keep", "keepers", "check", "retag", "untagged", "fix", "family", "related", "projects", "side", "data", "saved", "zip", "zips", "radio", "tv", "a", "z"]

    /// The nearest folder above that could be a band's name and nothing else.
    private static func shelfName(_ folder: String) -> String? {
        for c in splitPath(folder).dropLast().reversed().prefix(3) {
            // "Some Band - New Year Run"
            var c = c
            // "Harbor Lights Spring Tour 2013"
            var bits = c.split(separator: " ").map(String.init)
            if bits.count > 2, words(c).contains("tour") {
                while bits.count > 1, let l = bits.last.map(foldKey), l == "tour" || ["spring", "summer", "fall", "autumn", "winter", "european", "europe", "us", "farewell", "reunion"].contains(l) || l.utf8.count == 4 && l.utf8.allSatisfy(\.isDigit) { bits.removeLast() }
                c = bits.joined(separator: " ")
            }
            let halves = splitOn(" - ", tidy(splitOn("_", c).joined(separator: " ")))
            let s = trim(halves.dropFirst().allSatisfy { NameParser.isEventTalk($0) || words($0).last == "run" || PlaceParser.parse($0).strength >= 2 } ? halves[0] : c, "-,."), w = words(s)
            // ライブ音源: "live recordings"
            if s.contains("ライブ") || s.contains("音源") || s.contains("ブート") { continue }
            // "2010s", "90s"
            if w.count == 1, w[0].hasSuffix("s"), w[0].dropLast().utf8.allSatisfy(\.isDigit) { continue }
            // A year or a bare number is a shelf within the band's.
            if w.count == 1, ["tour", "tours", "live", "shows", "flac", "flacs", "shn", "mp3", "sbd", "aud"].contains(w[0]) { continue }
            if w.isEmpty || w.allSatisfy({ $0.utf8.allSatisfy(\.isDigit) }) || NameParser.part(s)?.stem.isEmpty == true { continue }
            guard w.count <= 6, s.utf8.count >= 3, !w.contains(where: { shelfWords.contains($0) || $0.utf8.count > 3 && $0.utf8.allSatisfy(\.isDigit) }), !w[0].utf8.allSatisfy(\.isDigit), !s.hasSuffix("'s"), DateScanner.scan(s).isEmpty else { return nil }
            let p = PlaceParser.parse(s)
            return p.knownVenue || p.knownCity || Gazetteer.hasVenueWord([w[w.count - 1]]) || p.strength > 2 ? nil : NameParser.unturned(s)
        }
        return nil
    }

    /// The band a heading over some songs names, if it does.
    static func bandHeading(_ h: String) -> String? {
        var name = trim(splitOn(",", splitOn(": ", NameParser.afterCorrection(h)).last ?? h)[0], "\"-")
        // "LRB = Lonesome River Band"
        if case let two = splitOn(" = ", name), two.count == 2 { name = trim(two[1]) }
        // "SAM AND DAVE  SUNDAY AUG 31"
        var w = name.split(separator: " ").map(String.init)
        if let d = DateScanner.scan(name).first, d.range.lowerBound > 3, !d.isYearOnly { w = string(Bytes(name.utf8)[..<d.range.lowerBound]).split(separator: " ").map(String.init) }
        while w.count > 1, let e = w.last, DateScanner.isFullDayName(foldKey(e)) { w.removeLast() }
        name = w.joined(separator: " ")
        guard name.utf8.contains(where: { $0 >= 0x80 || $0.isLetter }), NameParser.showOfDay(foldKey(name)) == nil, TitleCleaner.time(Bytes(name.utf8), 0) == nil,
              PlaceParser.parse(name).strength < 2, NameParser.part(name) == nil, !DateScanner.scan(name).contains(where: \.isComplete) else { return nil }
        return Gazetteer.band(name)?.name ?? name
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

    /// The files carry songs of their own and the text's are others altogether.
    func clashes(_ t: ShowText) -> Bool {
        let own = zip(Songs.tagTitles(unit.files), unit.files).map { $0 ?? $1.name.title }.compactMap { $0.map { foldKey($0.title) } }
        // "New Recording 41", "New Recording 42" name nothing.
        guard own.count * 10 >= unit.files.count * 7, own.count > 2, !t.lists.isEmpty, !Trust.alike(own) else { return false }
        return !t.lists.contains { l in
            let keys = l.tracks.map { foldKey($0.title) }
            return own.filter { o in keys.contains { Songs.similar($0, o) >= 0.7 } }.count * 5 > own.count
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
            // "Wilco May 1996", "71-03 Paris Olympia", "Leningrad - SKK - 1991": a month or a town beside a year is no record's title.
            if let d = f.date?.readings.first?.date, d.month != nil || f.place?.place.city != nil { return true }
        }
        if tags.venue != nil { return true }
        // "Wilco 1996", "Wilco Summer 96": no title anywhere, only who and roughly when
        if let a = tags.album, let who = tags.artist {
            let said = Set(words(a)).filter { !$0.utf8.allSatisfy(\.isDigit) }, left = said.subtracting(words(who)), year = DateScanner.scan(a).first(where: \.isYearOnly)?.readings[0].date.year ?? DateScanner.seasonYears(a)?.0
            if let year, DateScanner.years.contains(year), a.utf8.last?.isDigit == true, !said.isEmpty, left.isSubset(of: ["spring", "summer", "fall", "autumn", "winter", "tour", "run"]) { return true }
            if own?.date?.isYearOnly == true, !left.isEmpty, left.isSubset(of: ["tapes", "tape", "shows", "show", "bootlegs", "boots", "recordings", "concerts", "gigs"]) { return true }
        }
        if let a = tags.album, LooseSongs.isNoTitle(album: a, artist: tags.artist) { return true }
        // A phone's own recordings are nobody's album.
        if signer || Self.isDevice(tags.artist, unit.folder), unit.files.count > 2 { return true }
        // "Концерт в Киеве", "Konzert Köln"
        if let a = tags.album, !Set(words(a)).isDisjoint(with: ["концерт", "концерте", "konzert", "koncert", "concierto", "concerto", "concert", "konsert", "ao", "vivo", "directo"]), !words(a).contains("no") { return true }
        // "Son Seals live, ask Ray where this is from"
        if let a = tags.album.map(words), let i = a.lastIndex(of: "live"), i + 1 == a.count || ["at", "in", "from", "on", "ask", "somewhere", "show", "tape", "unknown", "recording", "set"].contains(a[i + 1]) { return true }
        if let a = tags.album.map(words), a.contains("bootleg") || a.contains("boot") || a.contains("unknown") && !a.contains("album") && a.contains(where: { ["show", "gig", "venue", "date", "concert"].contains($0) }) { return true }
        if isNamedForARoom { return true }
        let named = Songs.tagTitles(unit.files).compactMap { $0 }.count
        if let a = tags.album, named * 2 > unit.files.count, !(Self.isDevice(tags.artist, unit.folder) && words(a).allSatisfy(Self.shelfWords.contains)) { return false }
        // One or two stray songs are not a show.
        return unit.files.count > 2 || LooseSongs.isPair(unit.files, tags) || unit.files.contains { ($0.seconds ?? 0) > 1500 }
    }

    /// "Marlow Kites/The Blue Heron Room" with "Copper Wire (live)" and "Banter": a record's title and a room's look alike, the stage doesn't.
    private var isNamedForARoom: Bool {
        guard let a = tags.album, unit.files.count > 2, tags.artist.map({ !Facts.related($0, a) }) ?? true else { return false }
        let p = PlaceParser.parse(a), k = words(a)
        guard p.knownCity && !p.cityFilled || p.venueWord || Gazetteer.hasVenueWord(Array(k.suffix(1))), !k.contains(where: ["sessions", "session", "studio", "studios", "demos"].contains) else { return false }
        let titles = unit.files.compactMap(\.info.tags.title)
        return titles.count { words($0).last == "live" } * 2 > unit.files.count || titles.contains { t in Songs.isBetweenSongs(t) && !["intro", "introduction", "noise", "talk", "talking", "crowd"].contains(foldKey(t)) }
    }

    private var isOtherRecord = false

    /// A whole folder of sound that is no show by its signs, and no record, podcast or memo either: better one show that asks than songs nobody asks about.
    func isLeftFolder(beside units: [Unit]) -> Bool {
        let parts = splitPath(unit.folder)
        guard !unit.isSlice, let last = parts.last, !units.contains(where: { $0 !== unit && ($0.folder == unit.folder || $0.folder.hasPrefix(unit.folder + "/")) }) else { return false }
        let said = Set((parts + unit.files.map(\.stem) + [tags.album, tags.artist].compactMap { $0 }).flatMap(words)), named = words(last).filter { !Self.shelfWords.contains($0) && $0.utf8.contains(where: \.isLetter) }
        // "TAPE_38" with two sides of a tape in it. A stray song or two in "Downloads" are not asked about.
        guard !named.isEmpty || unit.files.count > 2 || unit.files.reduce(0, { $0 + ($1.seconds ?? 0) }) > 900, said.isDisjoint(with: Self.spoken) else { return false }
        guard let a = tags.album, Songs.tagTitles(unit.files).compactMap({ $0 }).count * 2 > unit.files.count else { return true }
        if Self.hasDayInWords(last, besides: a) { return true }
        // The tags name a record that the folder knows nothing of, and the folder names a band: the wrong disc came up when it was ripped.
        guard unit.files.count > 2, let own, let who = tags.artist, !own.bands.isEmpty else { return false }
        isOtherRecord = !own.bands.contains { Facts.related($0, who) } && Set(named).isDisjoint(with: words(a) + words(who))
        return isOtherRecord
    }
    /// "21. veljače 1981" in a language whose months we don't know: a record isn't filed under a day. "4 Way Street 1971" is its own title.
    private static func hasDayInWords(_ folder: String, besides album: String) -> Bool {
        let w = words(folder), a = Set(words(album))
        return w.indices.dropFirst(2).contains { i in
            guard w[i].utf8.count == 4, let y = Int(w[i]), DateScanner.years.contains(y), let d = Int(w[i - 2]), (1...31).contains(d) else { return false }
            return w[i - 1].utf8.count > 2 && !w[i - 1].utf8.contains(where: \.isDigit) && !a.contains(w[i - 1])
        }
    }
    /// What such a record's tags say about the night is only worth a question.
    func doubtRecord() {
        guard isOtherRecord, let a = tags.album, let who = tags.artist else { return }
        for i in show.tracks.indices where show.tracks[i].title.certainty > .unsure { show.tracks[i].title.certainty = .unsure }
        if show.place.evidence == ["tags"] { show.place = .unknown }
        let isOpen = show.place.value == nil
        show.questions.removeAll { $0.topic == .songs || $0.topic == .venue && isOpen }
        if isOpen { show.questions.append(Question(.venue, "Where was this show?")) }
        show.questions.append(Question(.songs, "The song names are those of “\(a)” by \(who). Are they right?"))
    }
    private static let spoken: Set<String> = ["podcast", "podcasts", "episode", "episodes", "audiobook", "audiobooks", "audiobuch", "hörbuch", "chapter", "lecture", "lectures", "sermon", "ringtone", "ringtones", "samples", "loops", "effects", "memo", "memos", "voicemail", "voicemails", "lesson", "lessons", "demo", "demos"]

    // MARK: Votes

    /// "Janine's iPhone", "Taped By Gary", and "Dot" in "Dot's Music": whose machine it was
    private static func isDevice(_ artist: String?, _ folder: String) -> Bool {
        guard let a = artist, Gazetteer.band(a) == nil else { return false }
        let w = words(a), k = foldKey(a)
        if let l = w.last, w.count > 1, ["iphone", "ipad", "phone", "ipod", "macbook", "laptop", "computer", "recorder", "zoom", "pixel", "galaxy"].contains(l) { return true }
        if ["taped by ", "recorded by ", "ripped by ", "burned by ", "from "].contains(where: k.hasPrefix) { return true }
        guard w.count < 3, let top = splitPath(folder).first(where: { foldKey($0).hasPrefix(k) || foldKey($0).hasPrefix(k + "s ") }) else { return false }
        let rest = Set(words(top))
        return !rest.isDisjoint(with: ["music", "iphone", "tapes", "stuff", "drive", "cds", "recordings", "laptop", "computer", "collection", "shows", "bootlegs", "archive"]) && Bytes(top.utf8).contains(39)
    }

    /// "ask jen who this was", "no idea who that is"
    private static func wondersWho(_ text: String) -> Bool {
        let b = Bytes(text.utf8.prefix(3000)).map { $0 == 10 || $0 == 13 ? 32 : $0.lower }
        return ["not sure who", "who this was", "who this is", "who that is", "who that was", "who it is", "who it was", "no idea who", "who they are", "who they were", "who the band"].contains { m in
            guard let i = find(m, in: b) else { return false }
            let near = words(string(b[max(0, i - 10)..<min(b.count, i + 40)]))
            return !near.contains { ["opener", "opened", "opening", "guest", "guests", "taper", "taped", "tapers", "drummer", "singer", "guitarist", "recorded", "sat", "did", "made", "mixed", "mastered"].contains($0) }
        }
    }

    /// "swans" of "swans_1.flac", "swans_2.flac": a word every file starts with
    private static func sharedStem(_ files: [AudioFile]) -> String? {
        guard files.count > 1 else { return nil }
        func head(_ s: String) -> String { foldKey(string(Bytes(s.utf8).prefix { !$0.isDigit })) }
        let h = head(files[0].stem)
        return h.utf8.count > 2 && files.allSatisfy { head($0.stem) == h } ? h : nil
    }

    /// One source that reads whole: the band, a full date and a place, each where it belongs. Says which, or "n".
    var readsWhole: String {
        guard let b = show.band.value.map(foldKey) else { return "n" }
        func names(_ f: NameFacts?) -> Bool { f.map { ($0.bands + [$0.bandGuess].compactMap { $0 }).contains { foldKey($0) == b } } ?? false }
        func isPlaced(_ p: Place?) -> Bool { p.map { $0.venue != nil && ($0.city.map(Gazetteer.isCity) ?? false) } ?? false }
        if texts.prefix(3).contains(where: { t in t.saysBand && t.bandGuess.map { foldKey($0) == b } ?? t.bands.contains { foldKey($0) == b } }) { return "label" }
        func readsAlone(_ f: NameFacts) -> Bool { f.date?.isComplete == true && f.place?.place.venue != nil && f.unplaced.isEmpty && names(f) }
        if let own, readsAlone(own) { return "folder" }
        // "Harbor Lights 2016-02-19 The Earl, Atlanta, GA/SBD"
        if own.map({ $0.date == nil && $0.bands.isEmpty && $0.bandGuess == nil && $0.place == nil && $0.unplaced.isEmpty }) ?? true, let up = parents.first, readsAlone(up) { return "folder" }
        // "dry cleaning - the windmill brixton - 7 feb 2019", "Michael Cooney, Oct 7": the name fills its own part of the folder's, and the rest is a night or a room.
        if let last = splitPath(unit.folder).last {
            for cut in [" - ", ", ", " ("] {
                let p = splitOn(cut, last)
                guard p.count > 1, foldKey(BandResolver.peeled(p[0])) == b else { continue }
                let rest = p.dropFirst().joined(separator: " ")
                if !DateScanner.scan(rest).isEmpty || Gazetteer.isRoom(p[1]) || show.place.value?.venue.map({ foldKey(p[1]).contains(foldKey($0)) }) ?? false { return "front" }
            }
        }
        // Every file is tagged with it, and nothing here says otherwise.
        if !signer, tags.artistShare >= 0.8, tags.artist.map({ foldKey($0) == b }) ?? false, texts.allSatisfy({ t in t.bands.allSatisfy { foldKey($0) == b } && t.bandGuess.map { foldKey($0) == b } ?? true }), own.map({ o in o.bands.allSatisfy { foldKey($0) == b } }) ?? true { return "tag" }
        if show.date.value?.isComplete == true, let t = texts.first, let p = t.place?.place {
            let head = slotEntry.page.prefix(3).map(foldKey)
            if t.date?.isComplete == true, head.first == b || head.contains(b) && isPlaced(p) { return "page" }
            if isPlaced(p), head.first == b || head.contains(where: { $0.hasPrefix(b + " ") }) { return "page" }
        }
        return "n"
    }

    var slotEntry: Slots.Entry {
        func has(_ n: String, _ v: String) -> Bool { signals[.band]?.contains { $0.name == n && $0.value == v } ?? false }
        let page = unit.texts.first { !$0.isSidecar }.map { splitLines(String(decoding: Bytes($0.string.utf8.prefix(1000)), as: UTF8.self)).filter { !foldKey($0).isEmpty } } ?? []
        return Slots.Entry(folder: unit.folder, page: page, artist: TagSummary(unit.files).artist, band: show.band.value, isCertain: has("known", "y") || has("agree", "2") && has("odd", "n"))
    }

    private func bandEvidence(_ elsewhere: Bool, _ neighbors: Set<String>, _ siblings: Set<String>) -> BandEvidence {
        var e = BandEvidence(folder: own, parents: parents, fileNames: lead, cue: cue, album: album, texts: texts, tags: tags)
        e.cueNamesPerformer = unit.texts.contains { $0.ext == "cue" && $0.cue.performer != nil }
        e.folderName = splitPath(unit.folder).last ?? ""
        if unit.files.count > 1, let w = unit.files.first.flatMap({ words($0.stem).first }), unit.files.allSatisfy({ words($0.stem).first == w }) { e.firstWord = w }
        e.fileInitials = unit.files.first?.name.initials
        e.isSigned = signer || Self.isDevice(tags.artist, unit.folder)
        e.topLines = texts.prefix(2).flatMap { t in unit.texts.first { $0.path == t.path }.map { splitLines($0.string).lazy.filter { $0.utf8.contains(where: \.isWord) }.prefix(4) }.map(Array.init) ?? [] }
        e.doubts = unit.texts.prefix(3).contains { !$0.isSidecar && Self.wondersWho($0.string) } || Self.wondersWho(unit.folder)
        e.isTraderNaming = unit.files.first.map { $0.ext == "shn" || $0.name.code?.disc != nil } ?? false || own?.shnid != nil
        e.textLines = tags.artist == nil ? [] : unit.texts.filter { !$0.isSidecar }.prefix(3).flatMap { splitLines($0.string) }
        e.bill = unit.bill?.band; e.shelves = splitPath(unit.folder).dropLast().map(foldKey)
        e.years = Set(([own?.date, lead?.date, album?.date, unit.sliceDate, unit.files.first?.name.date] + texts.map(\.date)).compactMap { $0 }.flatMap { $0.readings.map(\.date.year) })
        // Several bands on one bill: each block of songs has its own heading.
        let headings = Set(named.compactMap(\.heading))
        if headings.count == 1, let h = headings.first, let t = texts.first, Set(t.lists.flatMap { $0.tracks.map { $0.heading ?? "" } }).count > 1 { e.heading = Self.bandHeading(h) }
        // "LRB = Lonesome River Band", and the files are LRB1, LRB2
        if unit.files.count > 0, case let mark = foldKey(string(Bytes(unit.files[0].stem.utf8).prefix { !$0.isDigit })), mark.utf8.count > 1, unit.files.allSatisfy({ foldKey($0.stem).hasPrefix(mark) }) {
            for t in unit.texts.prefix(3) where !t.isSidecar {
                for l in splitLines(t.string).prefix(300) { if case let two = splitOn(" = ", l), two.count == 2, foldKey(two[0]) == mark, two[1].utf8.count < 60, let n = Self.bandHeading(two[1]) { e.heading = n } }
            }
        }
        e.shelf = Self.shelfName(unit.folder); e.drawer = drawer
        e.fileStem = Self.sharedStem(unit.files); e.isLeadShared = Set(unit.files.map(\.name.lead)).count == 1
        // "downloads" is where the files are, not who made them.
        if let g = e.folder?.bandGuess, e.folder?.date == nil, words(g).allSatisfy(Self.shelfWords.contains) { e.folder?.bandGuess = nil }
        if let b = e.folder?.bands, b.count == 1, e.folder?.date == nil, Gazetteer.band(b[0]) == nil, words(b[0]).allSatisfy(Self.shelfWords.contains) { e.folder?.bands = [] }
        e.guesses = guesses; e.isElsewhere = elsewhere; e.neighbors = neighbors; e.siblings = siblings
        return e
    }

    private func standsFirst(_ venue: String, before band: String) -> Bool {
        let v = words(venue).joined(separator: " "), k = Gazetteer.bandKey(band)
        let name = foldKey(splitPath(unit.folder).last ?? "")
        guard !v.isEmpty, !k.isEmpty, let at = Bytes(name.utf8).firstRange(of: Bytes(v.utf8)) else { return false }
        return Gazetteer.bandKey(string(Bytes(name.utf8)[at.upperBound...])).hasPrefix(k)
    }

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
        // "6-10" in the folder and nothing but "2013" in the tags
        func yearOnly(_ s: String?) -> Int? { s.flatMap { $0.utf8.count == 4 ? Int($0) : nil }.flatMap { (1950...2100).contains($0) ? $0 : nil } }
        let year = years.first ?? yearOnly(tags.date) ?? album?.date.flatMap { !$0.isComplete && !$0.readings.isEmpty ? $0.readings[0].date.year : nil }
        func monthDay(_ f: NameFacts?, _ label: String) -> Bool {
            guard let md = f?.date?.monthDay, !md.isEmpty else { return false }
            let shelf = year == nil ? splitPath(unit.folder).dropLast().suffix(3).reversed().lazy.compactMap(DateScanner.seasonYears).first : nil
            let d = md.compactMap { m, day in (year ?? shelf.map { m > 6 ? $0.0 : $0.1 }).flatMap { DateScanner.make($0, m, day) } }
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
        if unit.sliceDate == nil, let best = names.values.max(by: { $0.1 < $1.1 }), best.1 * 2 >= unit.files.count { add(best.0, own?.date.map { !$0.isComplete || Set($0.dates).isDisjoint(with: best.0.dates) } ?? true ? 2.5 : 1, "file names") }
        let night = unit.texts.lazy.compactMap { t in t.isSidecar ? nil : Pages.night(t.string, splitPath(self.unit.folder).last ?? "") }.first
        for t in texts { add(night ?? t.date, 3, t.label) }
        for t in unit.texts where !t.isSidecar { if let d = t.nameDate { add(d, 1, "text file's name"); break } }
        if votes.isEmpty { for t in unit.texts where t.isSidecar { if let d = t.nameDate { add(d, 2, "checksum file's name"); break } } }
        add(album?.date, 2, "tags")
        add(cue?.date, 2.5, "cue sheet")
        for c in unit.texts where c.ext == "cue" { if let d = c.cue.date { add(DateScanner.scan(d).first, 1, "cue sheet"); break } }
        // "2013/06 June/…", "2013-06/…": the month's own folder says which number is the month.
        if own?.date.map({ $0.isComplete && $0.dates.count > 1 }) ?? false {
            for (p, name) in zip(parents, splitPath(unit.folder).dropLast().reversed()) {
                if let h = p.date, !h.isComplete, !h.readings.isEmpty, h.readings[0].date.month != nil { partial.append((h.readings[0].date, "folder names")); break }
                let w = words(name).filter { !$0.utf8.allSatisfy(\.isDigit) }
                if w.count == 1, let m = DateScanner.monthNumber(w[0]), let y = own?.date?.dates.first?.year { partial.append((ShowDate(y, m), "folder names")); break }
            }
        }
        // "15.–18. Juli 2004" over "Freitag, 16. Juli"
        for t in texts { if let h = t.date, h.isRange, let to = h.dates.first, let (m, d) = t.monthDays.first(where: { $0.0 == to.month && $0.1 != to.day }), let day = to.day, abs(day - d) < 5, let exact = DateScanner.make(to.year, m, d) {
            votes.removeAll { $0.label == t.label }; votes.append(DateVote(dates: [exact], styles: [.named], weight: 3, label: t.label)); break
        } }
        if votes.isEmpty { for t in unit.texts.prefix(4) where !t.isSidecar {
            if let d = Asides.lastNight(t.string) { votes.append(DateVote(dates: [d], styles: [.named], weight: 2.5, label: "text file")); break }
            if let h = Asides.only(t.string), !unit.isSlice, !texts.contains(where: { $0.aired.contains { $0.dates == h.dates } }) { add(h, 2, "text file"); break }
        } }
        // "June 5th" in the notes: the year stands elsewhere, or it tells which way round the figures go.
        for t in texts where t.date?.isComplete != true && !t.monthDays.isEmpty {
            func on(_ d: ShowDate) -> Bool { t.monthDays.contains { $0.0 == d.month && $0.1 == d.day } }
            let hit = Set(votes.flatMap(\.dates).filter(on)).sorted()
            if let d = hit.first { votes.append(DateVote(dates: [d], styles: [.named], weight: 2, label: t.label)) }
            else if votes.isEmpty, let p = partial.first(where: { p in p.0.month == nil || t.monthDays.contains { $0.0 == p.0.month } }) {
                let all = t.monthDays.filter { p.0.month == nil || $0.0 == p.0.month }.compactMap { DateScanner.make(p.0.year, $0.0, $0.1) }
                if !all.isEmpty { votes.append(DateVote(dates: all, styles: all.indices.map { $0 == 0 ? .monthFirst : .dayFirst }, weight: 2.5, label: t.label)) }
            }
            break
        }
        // The page spells out a day that the figures leave open.
        if votes.contains(where: \.isAmbiguous) {
            for t in texts where t.date?.isComplete != true && t.monthDays.isEmpty { if let d = votes.flatMap(\.dates).first(where: t.allDates.contains) { votes.append(DateVote(dates: [d], styles: [.named], weight: 2, label: t.label)); break } }
        }
        // "Recorded 16 November 2023, Sydney" in the comment
        if let c = tags.comment {
            let b = Bytes(c.utf8.prefix(2000))
            if let h = DateScanner.scan(b).first(where: \.isComplete) {
                let before = words(string(b[..<h.range.lowerBound])).suffix(4)
                if before.contains(where: { ["recorded", "live", "performed", "played", "concert", "show", "aufgenommen", "grabado", "grabada", "enregistre", "opgenomen", "registrato"].contains($0) }), !before.contains("transferred") { add(h, 2, "tags") }
            }
        }
        // "tags say lounge ax the night before. nope"
        if votes.isEmpty, partial.isEmpty {
            // "Wilco 1996 - Hey Marie" on every file; "Wilco - Summer 96"
            let fronts = Set(unit.files.map(\.name.lead))
            if fronts.count == 1, unit.files.count > 1, let h = DateScanner.scan(fronts.first!).first, !h.readings.isEmpty { add(h, 1, "file names") }
            else if let last = comps.last, let (a, b) = DateScanner.seasonYears(last), a == b { partial.append((ShowDate(a), "folder name")) }
        }
        if votes.contains(where: { $0.label != "tags" }), unit.texts.contains(where: { !$0.isSidecar && Asides.distrustsTags($0.string) }) { votes.removeAll { $0.label == "tags" }; return (votes, partial) }
        if let d = tags.date, !unit.files.contains(where: { DateDoubts.isDownload($0.stem) }) { let h = DateScanner.scan(d).first; if h?.isComplete == true { add(h, 1.5, "tags") } else { add(h, 1, "tags") } }
        return (votes, partial)
    }

    func decide(_ habits: [String: DateHabit], neighbors: Set<String> = [], siblings: Set<String> = [], nights: Set<ShowDate> = []) {
        var questions: [Question] = []
        // Leave out a text file that is plainly about another night.
        let fromNames = Set((unit.sliceDate ?? own?.date).flatMap { $0.isComplete ? $0.dates : nil } ?? unit.files.first?.name.date?.dates ?? [])
        let fromAlbum = Set(album?.date.flatMap { $0.isComplete ? $0.dates : nil } ?? [])
        for i in texts.indices where texts[i].corrected == nil && !texts[i].denied.isDisjoint(with: fromNames) {
            if let h = texts[i].date, h.isComplete, h.dates.count == 1, !texts[i].denied.contains(h.dates[0]) { texts[i].corrected = h.dates[0] }
        }
        let twice = !fromNames.isEmpty && (unit.files.first?.name.date.map { !fromNames.isDisjoint(with: $0.dates) } ?? false) && own?.date?.isComplete == true
        func fits(_ t: ShowText) -> Int {
            if t.overrulesNames { return 3 }
            if t.corrected != nil, !t.denied.isDisjoint(with: fromNames) || t.date?.isComplete != true || t.allDates.contains(where: fromNames.contains) { return 3 }
            guard let d = t.date, d.isComplete else { return 1 }
            if !fromNames.isEmpty, fromNames.isDisjoint(with: d.dates), fromNames.isDisjoint(with: t.allDates), songsFit(t) == false { return twice || !fromAlbum.isDisjoint(with: fromNames) || clashes(t) ? -1 : 0 }
            if !fromNames.isEmpty { if !fromNames.isDisjoint(with: d.dates) || !fromNames.isDisjoint(with: t.allDates) { return 3 } }
            if !fromAlbum.isEmpty { if !fromAlbum.isDisjoint(with: d.dates) { return 2 } }
            if fromNames.isEmpty && fromAlbum.isEmpty { return 2 }
            return !fromNames.isEmpty && !fromAlbum.isEmpty && !fromNames.isDisjoint(with: fromAlbum) ? -1 : 0
        }
        if texts.contains(where: { fits($0) >= 2 }) { texts.removeAll { fits($0) < 1 } } else { texts.removeAll { fits($0) < 0 } }
        for i in texts.indices { if texts[i].corrected == nil, let d = texts[i].date, !fromNames.isEmpty, fromNames.isDisjoint(with: d.dates), !fromNames.isDisjoint(with: texts[i].allDates) { texts[i].date = nil } }
        if texts.count > 1 {
            let n = unit.files.count
            func worth(_ t: ShowText) -> Int { fits(t) * 4 + (t.lists.contains { $0.tracks.count == n } ? 3 : 0) + (t.lists.isEmpty ? 0 : 2) + (t.place != nil ? 1 : 0) + (t.bands.isEmpty ? 0 : 1) }
            texts = texts.enumerated().sorted { (worth($0.element), $1.offset) > (worth($1.element), $0.offset) }.map(\.element)
        }

        // Band
        // Songs from another night: the folder's own name is about the rest of it.
        let elsewhere = unit.isElsewhere ? true : unit.section?.date.map { d in own?.date.map { $0.isComplete && !$0.dates.contains(d) } ?? false } ?? false
        let who = BandResolver.resolve(bandEvidence(elsewhere, neighbors, siblings))
        var band = who.band
        let rivals = who.rivals, bandQ = who.questions
        questions += bandQ

        // Place
        var places: [PlaceVote] = []
        if own?.place == nil, let p = lead?.place, p.strength > 0 { places.append(PlaceVote(place: p, weight: 2.5, label: "file names")) }
        if let p = cue?.place { places.append(PlaceVote(place: p, weight: 2.5, label: "cue sheet")) }
        for t in texts.prefix(2) { if var p = t.place { if let r = rivals[t.path] { p.place.venue = r }; places.append(PlaceVote(place: p, weight: t.isGeneral ? 2 : 3.2, label: t.label)) } }
        // "Old Quarter bootleg - 7.7.73 Houston TX" under the band's own folder: what's left names the room.
        if own?.bands.isEmpty == true, own?.bandGuess == nil, let u = own?.unplaced, u.count == 1, own?.date?.isComplete == true, own?.place?.place.venue == nil, let c = own?.place?.place.city, !places.contains(where: { $0.place.place.venue != nil }) {
            var w = u[0].split(separator: " ").map(String.init)
            while let l = w.last, ["bootleg", "boot", "tape", "live", "show", "gig", "master", "recording"].contains(foldKey(l)) { w.removeLast() }
            if !w.isEmpty { var p = own!.place!; p.place.venue = w.joined(separator: " "); p.place.city = c; places.append(PlaceVote(place: p, weight: 2, label: "folder name")) }
        }
        // "big thief - shacklewell arms - 24 may 2017": who, where, when. A third name of its own, with nothing else to say where, is worth asking about.
        if !elsewhere, let own, own.place == nil, own.date != nil, own.bandGuess != nil || !own.bands.isEmpty, own.unplaced.count == 1, !places.contains(where: { $0.place.place.venue != nil }), !PlaceParser.isTalk(own.unplaced[0]), !NameParser.isEventTalk(own.unplaced[0]), words(own.unplaced[0]).count < 6 {
            var p = ParsedPlace(); p.place.venue = own.unplaced[0]
            places.append(PlaceVote(place: p, weight: 1, label: "folder name"))
        }
        // "The New Deal/Paradise 3_12_11": in the band's own folder, what stands before the date
        else if !elsewhere, let own, own.place == nil, own.date?.isComplete == true, own.bands.isEmpty, own.unplaced.isEmpty, let g = own.bandGuess, let b = band.value, foldKey(b) == foldKey(splitPath(unit.folder).dropLast().last ?? ""), !Facts.related(g, b), Gazetteer.band(g) == nil, !places.contains(where: { $0.place.place.venue != nil }), !PlaceParser.isTalk(g), !NameParser.isEventTalk(g), words(g).count < 5 {
            var p = PlaceParser.parse(g); if p.place.venue == nil { p = ParsedPlace(); p.place.venue = g }
            places.append(PlaceVote(place: p, weight: 1, label: "folder name"))
        }
        // A name in the folder that nothing marks as a room: "Guitars Kissing (Manchester)"
        if !elsewhere, let p = own?.place { places.append(PlaceVote(place: p, weight: p.place.venue != nil && !p.knownVenue && !p.venueWord && p.strength <= 2 ? 2 : 3, label: "folder name")) }
        if tags.venue != nil || tags.location != nil {
            var p = PlaceParser.parse([tags.venue, tags.location].compactMap { $0 }.joined(separator: ", "))
            // The tag itself says it's the room.
            if tags.venue != nil { p.placed = true }
            places.append(PlaceVote(place: p, weight: 2.5, label: "tags"))
        }
        if let p = album?.place { places.append(PlaceVote(place: tags.albumIsCut ? PlaceParser.dropCutWord(p) : p, weight: 2, label: "tags")) }
        // "Brussels Affair (Forest National, Brussels, Belgium, 2nd show)"
        else if let a = tags.album, !tags.albumIsCut { let p = PlaceParser.parse(a); if p.place.venue != nil, p.knownCity, p.knownVenue || p.place.region != nil || p.place.country != nil { places.append(PlaceVote(place: p, weight: 2, label: "tags")) } }
        if let c = tags.comment, c.utf8.count < 60 {
            // "Bijou Theatre, Knoxville, TN": a room and a town, and that's the whole comment
            let whole = PlaceParser.parse(c)
            if whole.place.venue != nil, whole.knownCity, whole.strength >= 3 { places.append(PlaceVote(place: whole, weight: 1.5, label: "tags")) } else {
            // "live - denver" in every comment is worth a town.
            for bit in PlaceParser.split(c) where Gazetteer.isCity(bit) { var p = ParsedPlace(); p.place.city = presentable(Gazetteer.cityName(bit)); p.knownCity = true; places.append(PlaceVote(place: p, weight: 1, label: "tags")); break }
            }
        }
        // "1994-10-07 Rusty Hinge - Bozeman, MT" where the files name another band: the stranger is the room.
        func stranger(_ f: NameFacts?, _ weight: Double, _ label: String, placed: Bool) {
            guard let f, let g = f.bandGuess ?? f.bands.first ?? (label == "tags" && f.unplaced.count == 1 && !PlaceParser.isTalk(f.unplaced[0]) ? f.unplaced[0] : nil), f.bands.count < 2, !f.isBill, Gazetteer.band(g) == nil, band.certainty > .unsure || placed && band.value.map({ foldKey($0) == foldKey(splitPath(unit.folder).dropLast().last ?? "") }) ?? false, let b = band.value, !Facts.related(g, b), var p = f.place, p.place.venue == nil, p.place.city != nil else { return }
            p.place.venue = g; p.venueWord = Gazetteer.hasVenueWord(words(g)); p.placed = placed
            PlaceParser.fill(&p)
            places.append(PlaceVote(place: p, weight: weight, label: label))
        }
        if !elsewhere { stranger(own, 2, "folder name", placed: splitPath(unit.folder).last?.utf8.first?.isDigit ?? false) }
        // The artist has a tag of their own, so "Ember - Tulsa, OK" in the album is a room.
        if tags.artist != nil, !tags.albumIsCut { stranger(album, 2, "tags", placed: album?.place?.place.region != nil || album?.place?.place.country != nil) }
        // "Pete Ruskin's Tucson 5/9/03" in the album, the artist in a tag of their own
        if tags.artist != nil, !tags.albumIsCut, let a = album, a.place == nil, a.date?.isComplete == true, a.unplaced.count == 1, Gazetteer.band(a.unplaced[0]) == nil, !PlaceParser.isTalk(a.unplaced[0]), !NameParser.isEventTalk(a.unplaced[0]), let (room, town) = PlaceResolver.townBeside(a.unplaced[0], anyTown: true) {
            var p = ParsedPlace(); p.place = Place(venue: room, city: Gazetteer.cityAsShown(town)); p.knownCity = true; p.venueWord = Gazetteer.hasVenueWord(words(room)); p.placed = true
            PlaceParser.fill(&p); places.append(PlaceVote(place: p, weight: 2, label: "tags"))
        }
        // "2003-05-09 Tucson/Pete Ruskin's": the night and its town, then the room
        if own?.date == nil, own?.place == nil, let f = splitPath(unit.folder).last, let up = splitPath(unit.folder).dropLast().last, let night = DateScanner.scan(up).first(where: \.isComplete), night.dates.count == 1, words(f).count < 6, Gazetteer.band(f) == nil, Gazetteer.bandKey(f) != band.value.map(Gazetteer.bandKey), !PlaceParser.isTalk(f), !NameParser.isEventTalk(f), !NameParser.isAboutCopy(words(f)), DateScanner.scan(f).isEmpty, NameParser.part(f) == nil {
            let p = PlaceParser.parse(up)
            if p.place.venue == nil, let c = p.place.city, p.knownCity, !places.contains(where: { $0.place.place.venue != nil }) {
                var q = p; q.place.venue = f; q.place.city = c; q.placed = true; PlaceParser.fill(&q); places.append(PlaceVote(place: q, weight: 2, label: "folder name"))
            }
        }
        do { for p in parents { if own?.date?.isComplete != true && (p.date?.isComplete == true || p.date?.monthDay.isEmpty == false) || own?.place == nil && p.date.map({ h in h.isComplete && own?.date.map { !Set($0.dates).isDisjoint(with: h.dates) } ?? false }) ?? false, let q = p.place { places.append(PlaceVote(place: q, weight: 2, label: "folder name")); break } } }
        // "9-30 Club/Son Volt 10-17-95": a shelf kept by room
        if !places.contains(where: { $0.place.place.venue != nil }), let f = splitPath(unit.folder).dropLast().last {
            let p = PlaceParser.parse(f)
            // "Tucson/Pete Ruskin's/Calexico 2003-05-09"
            let above = splitPath(unit.folder).dropLast(2).last
            if p.place.city == nil, let t = above, Gazetteer.isCity(t), Gazetteer.band(f) == nil, !DateScanner.scan(f).contains(where: { !$0.readings.isEmpty }), !PlaceParser.isTalk(f), !NameParser.isEventTalk(f), !NameParser.isAboutCopy(words(f)) {
                var q = PlaceParser.parse(f + ", " + t)
                if q.place.venue == nil { q.place = Place(venue: f, city: Gazetteer.cityAsShown(t)); PlaceParser.fill(&q) }
                if band.value.map({ foldKey($0) != foldKey(f) }) ?? true { places.append(PlaceVote(place: q, weight: 2, label: "folder name")) }
            }
            else if own?.place == nil, p.place.venue != nil, p.knownCity, !DateScanner.scan(f).contains(where: \.isComplete), f.utf8.contains(44), let z = splitOn(",", f).last.map({ trim($0) }), Gazetteer.isCity(z) || Gazetteer.region(z) != nil { places.append(PlaceVote(place: p, weight: 2, label: "folder name")) }
            else if p.knownVenue || p.venueWord && p.place.venue != nil && !DateScanner.scan(f).contains(where: \.isComplete) && !NameParser.isAboutCopy(words(f)) { places.append(PlaceVote(place: p, weight: p.knownVenue ? 2 : 1, label: "folder name")) }
        }
        // Date
        var (dv, partial) = dateVotes()
        workOut(&dv, partial, nights: nights)
        // "The real date is 3/12/71. I left the folder name alone."
        let fixed = texts.prefix(2).first { $0.corrected != nil }
        if fixed == nil, let t = texts.first(where: { $0.overrulesNames && $0.date?.isComplete == true && $0.date?.dates.contains(where: fromNames.contains) == false }) {
            dv.removeAll { $0.label == "folder name" || $0.label == "file names" || $0.label == "text file's name" }
            partial.removeAll { $0.1 != t.label }
        }
        if let t = fixed, let c = t.corrected {
            dv = dv.filter { $0.dates.contains(c) || $0.label != t.label && t.denied.isDisjoint(with: $0.dates) && !($0.label == "folder name" || $0.label == "file names") }
            dv.append(DateVote(dates: [c], styles: [.iso], weight: 6, label: t.label))
        }
        if places.allSatisfy({ $0.place.place.venue == nil || $0.place.strength < 3 }) {
            let mine = Set(dv.flatMap(\.dates))
            // Two bands played that night, and the list has the other one.
            func isOtherBand(_ f: NameFacts) -> Bool { (f.bands.first ?? f.bandGuess).map { b in band.value.map { !Facts.related($0, b) } ?? false } ?? false }
            for t in unit.lists + unit.texts.filter({ t in texts.contains { $0.path == t.path && !$0.index.isEmpty } }) {
                if let f = ShowTextParser.shelfList(t.string, context).first(where: { f in !mine.isDisjoint(with: f.date?.dates ?? []) && !isOtherBand(f) }), let p = f.place { places.append(PlaceVote(place: p, weight: 2.5, label: "your list “\(t.stem)”")); break }
            }
        }
        // "some club near Tulsa": the writer had no name for the room, so no other word here is one. A room that is listed, or looks like one, still counts.
        let vagueLines = ([splitPath(unit.folder).last, tags.venue, tags.location, tags.album].compactMap { $0 } + texts.prefix(2).flatMap { t in unit.texts.first { $0.path == t.path }.map { Array(splitLines(String(decoding: Bytes($0.string.utf8.prefix(3000)), as: UTF8.self)).lazy.filter { $0.utf8.contains(where: \.isWord) }.prefix(12)) } ?? [] }).filter(PlaceParser.saysRoomUnknown).map(foldKey)
        let isRoomUnknown = !vagueLines.isEmpty && !places.contains { $0.place.knownVenue || $0.place.venueWord && !PlaceParser.saysRoomUnknown($0.place.place.venue ?? "") }
        if isRoomUnknown { 
            for i in places.indices {
                places[i].place.place.venue = nil
                // Nor is it a town, unless it is known or stands on that very line.
                if let c = places[i].place.place.city, !places[i].place.knownCity, !vagueLines.contains(where: { find(foldKey(c), in: Bytes($0.utf8)) != nil }) { places[i].place.place.city = nil }
            }
            places.removeAll { $0.place.place == Place() } }
        // Rooms the tables know, wherever they are written
        if !elsewhere, !isRoomUnknown {
            // A page shared by several shows names the others' rooms too.
            let shared = unit.section != nil || unit.sliceDate != nil || unit.bill != nil
            let read = // A page left out may be about another night, unless it names none.
                texts.isEmpty ? unit.texts.filter { t in !t.isSidecar && t.ext != "log" && !splitLines(t.string).prefix(40).contains { !DateScanner.scan(String($0.prefix(200))).isEmpty } }.prefix(1).map { ($0, "text file") } : texts.prefix(2).compactMap { t in unit.texts.first { $0.path == t.path }.map { ($0, t.label) } }
            let pages = (shared ? [] : read).map { t, label in (label: label, lines: Array(splitLines(String(decoding: Bytes(t.string.utf8.prefix(3000)), as: UTF8.self)).lazy.filter { $0.utf8.contains(where: \.isWord) }.prefix(12))) }
            places = RoomVotes.mended(places, sources: [(label: "folder name", lines: Array(splitPath(unit.folder).suffix(2).reversed())), (label: "file names", lines: unit.files.prefix(1).map(\.stem)), (label: "tags", lines: [tags.venue, tags.location, tags.album, tags.comment.map { String($0.prefix(200)) }].compactMap { $0 })] + pages,
                                      band: band.value)
        }
        // "big thief - shacklewell arms - 24 may 2017": band and day are known, so what is left is where, or at least worth asking about.
        if !isRoomUnknown, band.certainty > .unsure, let b = band.value, places.allSatisfy({ $0.place.place == Place() }), !dv.isEmpty || !partial.isEmpty {
            for (f, label) in [(own, "folder name"), (album, "tags"), (lead, "file names")] {
                guard let left = f?.unplaced.first(where: { Self.couldBeRoom($0, b) }) else { continue }
                var p = ParsedPlace(), w = left.split(separator: " ").map(String.init)
                // "blue note chicago ellington", "Jazz Alley Seattle"
                let names = Set(words(b))
                while w.count > 1, names.contains(foldKey(w[w.count - 1])) { w.removeLast() }
                for n in [2, 1] where w.count > n && Gazetteer.isCity(w.suffix(n).joined(separator: " ")) { p.place.city = presentable(w.suffix(n).joined(separator: " ")); p.knownCity = true; w.removeLast(n); break }
                p.place.venue = w.joined(separator: " ")
                places.append(PlaceVote(place: p, weight: 1, label: label)); break
            }
        }
        places = places.compactMap { v in
            guard let room = v.place.place.venue, !v.place.knownVenue, NameParser.isNoName(room) else { return v }
            var v = v; v.place.place.venue = nil
            return v.place.place == Place() ? nil : v
        }
        var (place, placeQ) = PlaceResolver.resolve(places, band: band.certainty > .unsure ? band.value : nil)
        // Nobody to say who played, and the only name for the room comes from the words that should have told.
        if band.value == nil, unit.bill == nil, place.evidence == ["folder name"], own?.place?.knownVenue != true, place.certainty > .unsure { place.certainty = .unsure }
        // Band or room: while that is open, both are.
        if band.certainty == .unsure, let v = place.value?.venue, bandQ.first?.choices.contains(v) == true { place.certainty = .unsure }
        // "KABELBRUG_dBs", "kabelbrug / dB's / utrecht": the band stands first, so a famous name behind one nobody knows may be the room's.
        if band.certainty > .unsure, place.certainty > .unsure, let b = band.value, let v = place.value?.venue, PlaceParser.parse(v).strength < 2, standsFirst(v, before: b) {
            band.certainty = .unsure; place.certainty = .unsure
            questions.removeAll { $0.topic == .band }; questions.append(Question(.band, "Is this \(b) or \(v)?", choices: [b, v]))
            placeQ = [Question(.venue, "Was this show at \(v) or \(b)?", choices: [v, b])]
        }
        let parent = splitPath(unit.folder).dropLast().joined(separator: "/")
        // The same day in two years: a slip of the pen in the notes, when the folder and its files agree or the notes name a year still to come.
        if fixed == nil, let f = own?.date, f.isComplete, f.dates.count == 1, let d = f.dates.first {
            let backed = unit.files.first?.name.date.map { $0.dates.contains(d) } ?? false || dv.contains { $0.label == "tags" && $0.dates.contains(d) }
            dv.removeAll { v in v.label != "folder name" && v.label != "file names" && v.label != "tags" && !v.dates.contains(d) && v.dates.contains { $0.month == d.month && $0.day == d.day && $0.year != d.year && (backed || $0.year > 2029) } }
        }
        // "Sendung vom 05.03.2011" in the name, and the notes say when it was recorded.
        if namesAir, dv.contains(where: { $0.label == "text file" }) { dv.removeAll { ["file names", "folder name", "text file's name"].contains($0.label) } }
        var (date, dateQ) = Facts.date(dv, partial: partial, habit: habits[parent].flatMap { $0.monthFirst + $0.dayFirst + $0.yearFirst > 0 ? $0 : nil } ?? habits["\u{1}"] ?? DateHabit(), place: place.value)
        // Only the day it went out on the air is known.
        if dv.isEmpty, partial.isEmpty, let a = texts.lazy.flatMap(\.aired).first?.dates.first { dateQ = [Question(.date, "The notes only say when this was broadcast (\(Facts.spoken(a))). When was it played?")] }
        // "File date is when it was on the air here."
        if date.certainty > .unsure, let d = date.value, !dv.contains(where: { $0.dates.contains(d) && !["file names", "folder name", "folder names", "text file's name"].contains($0.label) }), datesAreAirings {
            date.certainty = .unsure
            dateQ = [Question(.date, "The date here is a broadcast's. Was it played on \(Facts.spoken(d))?", choices: [d.text])]
        }
        if fixed != nil, date.certainty == .sure { date.certainty = .likely }
        // The person who had the tape says they don't know.
        let notes = unit.texts.filter { !$0.isSidecar }.map(\.string)
        if date.certainty > .unsure, let d = date.value, fixed == nil {
            let from = Set(dv.filter { $0.dates.contains(d) }.map(\.label)).subtracting(["text file"])
            if unit.files.contains(where: { DateDoubts.isSent($0.stem) }), from == ["file names"] {
                let told = dv.filter { $0.label == "text file" && !$0.dates.contains(d) }.flatMap(\.dates)
                date.certainty = .unsure
                dateQ = [Question(.date, "\(Facts.spoken(d)) is the day these files were sent. Was the show that day?", choices: (told + [d]).map(\.text))]
            } else if notes.contains(where: DateDoubts.speaksOfAnotherDay) {
                date.certainty = .unsure
                dateQ = [Question(.date, "The notes speak of another day too. Was this show on \(Facts.spoken(d))?", choices: [d.text])]
            }
        }
        if date.certainty > .unsure, let d = date.value, fixed == nil, texts.contains(where: \.doubtsDate) || Self.asksDate(unit.folder) || DateDoubts.leavesTwoDays(splitPath(unit.folder).last ?? "") || notes.contains(where: { DateDoubts.doubtsYear($0, d.year) }) {
            let near = texts.flatMap { Array($0.allDates) + ($0.date?.dates ?? []) }.filter { $0 != d && $0.year == d.year && $0.month == d.month }
            date.certainty = .unsure
            dateQ = [Question(.date, "The notes say this date isn't certain. Is \(Facts.spoken(d)) right?", choices: ([d] + Set(near).sorted()).map(\.text))]
        }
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
        lists += unit.texts.compactMap { Songs.playlist($0.playlist) }
        if unit.showOfDay == nil, own?.showOfDay == nil, !named.isEmpty { let d = Set(named.compactMap(\.showOfDay)); if d.count == 1, named.allSatisfy({ $0.showOfDay != nil }) { unit.showOfDay = d.first } }
        dropBandNames(band.value, place.value?.venue)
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
            let r = Songs.titles(files, lists: lists, textTrusted: textDate && !texts.isEmpty, tagsTrusted: tagBand && tagDate,
                                 pages: texts.map(\.page), facts: Set([band.value, place.value?.venue, place.value?.city, place.value?.region, place.value?.country].compactMap { $0 }.flatMap(words)), band: band.value)
            tracks = r.tracks
            if let l = r.list { lists = [l] }
            if let q = r.question { questions.append(q) }
        }
        if let q = order.question { questions.append(q) }

        var source = texts.first?.source ?? SourceInfo()
        polish(&band, &tracks)
        for (i, t) in Songs.encores(tracks.map(\.title.value)) { tracks[i].title.value = t; if tracks[i].set == nil { tracks[i].set = .encore(1) } }
        for i in tracks.indices {
            guard let t = tracks[i].title.value, Songs.isStandIn(t, place: [i + 1] + [files.indices.contains(i) ? files[i].name.code?.track : nil, files.indices.contains(i) ? files[i].info.tags.track : nil].compactMap { $0 }, band: band.value) else { continue }
            tracks[i].title = .unknown
        }
        // One long file, and its title says where or what the night was.
        if files.count == 1, tracks.count == 1, lists.isEmpty, (files[0].seconds ?? 0) > 1500, let t = tracks[0].title.value, Songs.isNight(t) { tracks[0].title = .unknown }
        if !unit.repeats.isEmpty {
            repeated = [DuplicateCopy(folder: unit.repeats[0].dir, files: unit.repeats.map(\.path), match: .partialCopy, reason: unit.repeats.count == 1 ? "One song is here twice." : "\(unit.repeats.count) songs are here twice.")]
        }
        for f in [own, album].compactMap({ $0 }) { if source.kind == .unknown { source.kind = f.kind }; if source.shnid == nil { source.shnid = f.shnid } }
        hashes = files.map(\.info.audioHash)
        let art = unit.images.first { let k = foldKey($0); return k.contains("cover") || k.contains("folder") || k.contains("front") } ?? unit.images.first
        // "early/1994-06-11 …" is a shelf of early music or early years.
        let shelfTime = own?.date?.isComplete == true && words(splitPath(unit.folder).dropLast().last ?? "").count == 1 ? nil : parents.first?.showOfDay
        show = SortedShow(id: identity(files), band: band, date: date, showOfDay: unit.showOfDay ?? own?.showOfDay ?? texts.first?.showOfDay ?? shelfTime ?? album?.showOfDay ?? Self.showTold(texts.first.flatMap { t in unit.texts.first { $0.path == t.path } }.map { splitLines($0.string) } ?? []),
                          place: tidyPlace(place), tracks: tracks, order: order.certainty, source: source, folders: unit.dirs, textFile: texts.first.flatMap { $0.path.isEmpty ? nil : $0.path }, artwork: art, questions: questions)
        show.duplicates = repeated

        let last = splitPath(unit.folder).last ?? "", p = show.place.value
        let raw = (unit.texts + unit.shared).filter { !$0.isSidecar }.prefix(4).map { String(decoding: Bytes($0.string.utf8.prefix(4000)), as: UTF8.self) }.joined(separator: "\n")
        let warned = Trust.hasWarning(raw)
        let nights = Trust.otherNights(splitPath(unit.folder).suffix(2).joined(separator: " / "), raw, show.date.value)
        let sources = Trust.Sources(names: " " + foldKey(splitPath(unit.folder).suffix(3).joined(separator: " ") + " " + (unit.files.first?.stem ?? "")) + " ", texts: " " + foldKey(raw) + " ",
                                    tags: " " + foldKey([tags.artist, tags.album, tags.venue, tags.location, tags.comment.map { String($0.prefix(400)) }].compactMap { $0 }.joined(separator: " ")) + " ",
                                    files: foldKey(unit.files.prefix(4).map(\.stem).joined(separator: " ")))
        let left = Trust.leftover(last, [show.band.value, p?.venue, p?.city, p?.region, p?.country] + tracks.prefix(60).map(\.title.value))
        if let b = show.band.value {
            var others = [own, album].compactMap { $0 }.flatMap { $0.bands.count == 1 ? $0.bands : [] } + texts.prefix(2).flatMap { $0.bands.count == 1 ? $0.bands : [] }
            if let a = tags.artist { others.append(a) }
            let guess = Gazetteer.band(b) == nil && ![own?.bands, texts.first?.bands].contains { $0?.contains { Facts.related($0, b) } ?? false } && tags.artist.map { Facts.related($0, b) } != true
            signals[.band] = Trust.band(show.band, sources, against: others.count { !Facts.related($0, b) && !Facts.related(b, $0) }, isGuess: guess, leftover: left, nights: nights,
                                        opening: Trust.opening(last, band: b, [p?.venue, p?.city, p?.region, p?.country] + tracks.prefix(60).map(\.title.value)), town: p?.city)
        }
        signals[.venue] = Trust.place(show.place, sources, votes: places, leftover: left, nights: nights, band: show.band.value, warned: warned)
        signals[.date] = Trust.date(show.date, votes: dv, nights: nights, folder: last, names: splitPath(unit.folder).suffix(2).joined(separator: " / "), page: raw, facts: [show.band.value, p?.venue, p?.city, p?.region, p?.country])
        signals[.songs] = Trust.songs(tracks, lists: lists, files: files.count, asked: questions.contains { $0.topic == .songs }, nights: nights, stems: files.map(\.stem), warned: warned)
        signals[.order] = [("prior", "\(order.certainty.rawValue)")]
    }

    /// "1998-11-05 (or 11/6?)", "3-14-71?"
    private static func asksDate(_ folder: String) -> Bool {
        let b = Bytes((splitPath(folder).last ?? "").utf8)
        return b.indices.contains { i in b[i] == 63 && i > 0 && (b[i - 1].isDigit || i > 1 && b[i - 1] == 41 && b[i - 2].isDigit) } && !DateScanner.scan(b).isEmpty
    }

    /// "Garnier Part 1", "wedding band 2": the band and a count are no song's name.
    private func dropBandNames(_ band: String?, _ venue: String?) {
        let known = Set(words(band ?? "") + words(venue ?? "") + words(unit.folder))
        let left = unit.files.map { f -> Bool in
            guard let t = f.name.title?.title else { return false }
            let w = words(t)
            // "Harbor Lights 1st set": the set is noted, the name is left.
            if unit.files.count <= 4, f.name.code?.set != nil || f.part != nil, let band, foldKey(t) == foldKey(band) { return true }
            let counts = w.contains { ["part", "pt", "parts", "side", "tape", "set", "half", "1st", "2nd", "3rd"].contains($0) || $0.utf8.allSatisfy(\.isDigit) || ($0.hasPrefix("part") || $0.hasPrefix("pt")) && $0.utf8.last!.isDigit }
            // "Live at Liquid Room Tokyo", one file
            if unit.files.count == 1, w.count > 1, let v = venue.map(words), !v.isEmpty, v.allSatisfy({ ["the", "a", "le"].contains($0) || w.contains($0) }) || w.first == "live" && ["at", "in", "from"].contains(w[1]) { return true }
            return counts && w.allSatisfy { known.contains($0) || ["part", "pt", "parts", "side", "tape", "set", "half", "1st", "2nd", "3rd", "live", "a", "b", "of", "the", "first", "second"].contains($0) || $0.utf8.allSatisfy(\.isDigit) || ($0.hasPrefix("part") || $0.hasPrefix("pt")) && $0.utf8.last!.isDigit }
        }
        guard left.filter({ $0 }).count * 10 >= unit.files.count * 8 else { return }
        for i in unit.files.indices where left[i] { unit.files[i].name.title = nil }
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
    private func identity(_ files: [AudioFile]) -> String { Self.identity(files.map { ($0.stem, $0.size, $0.info) }) }
    static func identity(_ files: [(stem: String, size: Int64, info: AudioInfo)]) -> String {
        var h = Hasher64()
        for k in files.map({ f in f.info.audioHash ?? (f.info.frames.map { "\(f.stem)|\($0)" } ?? "\(f.stem)|\(f.size)") }).sorted() { h.add(k) }
        return h.hex
    }
}
