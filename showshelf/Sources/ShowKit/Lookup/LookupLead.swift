/// The app's rule, "the reader leads" (C in `lookup-merge`): on a show the sorter is unsure of, its facts are the second opinion.
/// A guess can name the band, no more than likely, and only suggests the rest. What the reader can't see stays the sorter's: which files belong together, copies,
/// early or late, the files' order, and which title goes with which file.
extension Lookup {
    static func lead(_ reply: LookupReply, _ show: SortedShow, _ request: LookupRequest) -> SortedShow {
        guard reply.contains != .notAShow else { return show }
        var s = show
        let sent = SentText(request)
        var rival = Rival(show, request)
        rival.isShaky = isShaky(show, reply, request)
        leadBand(reply.band, sent, rival, &s)
        leadDate(reply.date, sent, rival, &s)
        leadPlace(reply.place, sent, rival, &s)
        leadSongs(reply.songs, sent, rival, request, &s)
        // A band that was only a guess and turned down is a choice of the question now. The same reply merged again must not find it there and take it.
        if clean(reply.band?.value, 120) != nil, s.band.certainty == .unsure, !isDisputed(.band, s), !s.band.evidence.contains(label) { s.band.evidence.append(label) }
        if s.order == .unsure, let order = reply.order, isEveryFile(order, request) {
            if played(order, request, s).map(\.number) == s.tracks.map(\.number).sorted() { s.order = .likely; s.questions.removeAll { $0.topic == .order } }
            else { mergeOrder(order, request, &s) }
        }
        if reply.contains == .severalShows, !s.questions.contains(where: { $0.topic == .grouping }) { ask(severalQuestion, &s) }
        return s
    }

    /// What the reader replaced, for offering the sorter's answer beside it: at most one for each topic, `choices` [value now, sorter's value],
    /// no text. `before` is the sorter's show, `after` what `merge` made of it. Not in it: a fact that has a question, and one the reader only completed.
    public static func alternatives(before: SortedShow, after: SortedShow) -> [Question] {
        [Question.Topic.band, .date, .venue, .songs].compactMap { t in
            guard !after.questions.contains(where: { $0.topic == t }) else { return nil }
            switch t {
            case .date: if let a = before.date.value, let b = after.date.value, covers(a, b) { return nil }
            case .venue: if before.place.value?.venue == nil || after.place.value?.venue == nil { return nil }
            case .songs: if (before.tracks + after.tracks).contains(where: { $0.title.value == nil }) { return nil }
            default: break
            }
            let old = value(before, t), new = value(after, t)
            return old.isEmpty || new.isEmpty || foldKey(old) == foldKey(new) ? nil : Question(t, "", choices: [new, old])
        }
    }

    // MARK: Weighing

    /// Two readings that agree are worth more than one. The same reply merged again is no third one.
    private static func agreed<V>(_ f: Finding<V>, _ value: V) -> Finding<V> {
        let isNew = !f.evidence.contains(label)
        return Finding(value, f.certainty == .unsure ? .likely : isNew ? .sure : f.certainty, evidence: evidence(f, keep: true))
    }

    /// The reader found nothing. What the sorter was sure of stands; a doubt on each side is a question.
    /// Nor does what only a note says stand, when the note may be about another show.
    private static func deserves<V>(_ f: Finding<V>, _ rival: Rival) -> Bool {
        f.certainty == .sure && !(rival.isShaky && !f.evidence.isEmpty && f.evidence.filter { !Rival.isCustom($0) }.allSatisfy { ["text file", "cue sheet", "text file's name", "checksum file's name"].contains($0) })
    }
    /// Several shows here, or a note that lies above this folder and its neighbors
    private static func isShaky(_ s: SortedShow, _ reply: LookupReply, _ request: LookupRequest) -> Bool {
        if reply.contains == .severalShows || s.questions.contains(where: { $0.topic == .grouping }) { return true }
        guard let t = s.textFile, !request.nearby.isEmpty else { return false }
        return !Set(request.folders + s.folders + request.files.map { Grouping.dirName($0.path).0 }).contains(Grouping.dirName(t).0)
    }
    private static func unsupported(_ topic: Question.Topic, _ s: inout SortedShow) {
        suggest(topic, value(s, topic), "Is this right? The online lookup found nothing to support it.", .unsure, &s)
    }

    /// The new value is the old one with words left out: "Wharf Rat" for "Jam > Wharf Rat", "Fox" for "Fox Theatre". What we had as sure or likely is never
    /// traded for that. Words that are no part of a name don't count: a number in front, remarks about the tape, a set's label, in a room's name the kind of room, and `known`, the show's other facts.
    static func saysLess(_ new: String, than old: String, known: [String?] = [], isRoom: Bool = false) -> Bool {
        let o = words(isRoom ? old : withoutLabel(old)), n = words(new), facts = Set(known.compactMap(\.self).flatMap(words))
        guard !n.isEmpty, n.count < o.count else { return false }
        var left: [String] = [], k = 0
        for (i, w) in o.enumerated() {
            if k < n.count, w == n[k] || w.utf8.count > 3 && Facts.editDistance(w, n[k], limit: 1) <= 1 { k += 1; continue }
            if i == 0 && w.utf8.allSatisfy(\.isDigit) || facts.contains(w) || remarks.contains(w) || NameParser.isTechnical(w) || isRoom && roomKinds.contains(w) { continue }
            left.append(w)
        }
        return k == n.count && !left.isEmpty
    }
    /// "Set 2: Copper Wire", "Encore - Karl", "E: Karl": the song alone. "Encore Baby" has no mark after the word and stays.
    static func withoutLabel(_ s: String) -> String {
        let b = Bytes(s.utf8)
        guard let i = b.prefix(16).firstIndex(of: 58) ?? find(" - ", in: b).flatMap({ $0 < 16 ? $0 + 1 : nil }) else { return s }
        let front = string(Bytes(b[..<i])), rest = trim(string(Bytes(b[(i + 1)...])), " -:"), h = ShowTextParser.heading(front)
        guard h.set != nil && !h.rest.utf8.contains(where: \.isWord) || ["e", "e1", "e2", "enc", "encore", "encores"].contains(foldKey(front)), rest.utf8.contains(where: { $0.isLetter || $0 > 127 }) else { return s }
        return rest
    }
    private static let roomKinds: Set<String> = ["hall", "theatre", "theater", "club", "nightclub", "arena", "auditorium", "ballroom", "stadium", "center", "centre", "venue", "room", "cafe", "lounge", "bar", "tavern", "pavilion", "amphitheatre", "amphitheater", "coliseum", "gym", "gymnasium"]
    private static let remarks: Set<String> = ["the", "a", "an", "live", "tuning", "banter", "crowd", "applause", "noise", "cut", "cuts", "cutoff", "fade", "fades", "faded", "incomplete", "partial", "track", "trk", "title", "song", "unknown", "aka", "version", "check", "flip", "tape", "master", "remaster", "remastered"]

    // MARK: Facts

    private static func leadBand(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival, _ s: inout SortedShow) {
        guard !isDisputed(.band, s) else { return }
        guard let f, let name = clean(f.value, 120) else {
            if s.band.certainty > .unsure, !deserves(s.band, rival) { s.band.certainty = .unsure; unsupported(.band, &s) }
            return
        }
        let old = s.band.value, isLess = s.band.certainty > .unsure && old.map { saysLess(name, than: $0, known: [s.place.value?.venue, s.place.value?.city]) } ?? false
        let isSame = old.map { isLess || Facts.related($0, name) || isReworded($0, name, f.quote) } ?? false
        if f.basis == .stated, sent.holds(f.quote) {
            s.band = isSame ? agreed(s.band, isForeign(old!) && !isForeign(name) || isLess ? old! : name) : Finding(name, .likely, evidence: [label])
        } else if f.basis == .guess, isPossible(name, isSame: isSame, sent, rival, s) {
            // A guess that only looks like our open candidate settles neither: "Copper Wire Trio" or "Copper Wire"?
            if let old, isSame, Gazetteer.bandKey(old) != Gazetteer.bandKey(name), !isReworded(old, name, f.quote) {
                suggest(.band, name, "Is this band “\(name)”?", .unsure, &s)
                return suggest(.band, old, "Is this band “\(old)”?", .unsure, &s)
            }
            s.band = Finding(isSame ? old! : name, .likely, evidence: [guessLabel])
        } else if isSame {
            return suggest(.band, old!, "Is this band “\(old!)”?", s.band.certainty, &s)
        } else if let old, s.band.certainty > .unsure {
            s.band.certainty = .unsure
            return dispute(.band, old, name, &s)
        } else { return suggest(.band, name, "Is this band “\(name)”?", s.band.certainty, &s) }
        s.questions.removeAll { $0.topic == .band }
    }

    /// Whether a guess may answer who played: it is open, and nothing here speaks against the name. Our own candidates must have it among them.
    /// Not for a statement whose quote is nowhere: that one is only suggested.
    private static func isPossible(_ name: String, isSame: Bool, _ sent: SentText, _ rival: Rival, _ s: SortedShow) -> Bool {
        guard s.band.certainty == .unsure, !s.band.evidence.contains(label), !rival.isShaky, !sent.hasOtherBand(than: name) else { return false }
        // What is no name can't stand against one.
        let ours = s.questions.filter { $0.topic == .band }.flatMap(\.choices).filter { !NameParser.isNoName($0) }
        return ours.isEmpty ? s.band.value.map(NameParser.isNoName) ?? true || isSame : ours.contains { Facts.related($0, name) }
    }

    static func isChecked(_ f: LookupReply.Fact, _ d: ShowDate, _ sent: SentText) -> Bool {
        f.basis == .stated && (sent.holds(f.quote, date: d) || sent.holdsInPieces(f.quote, date: d) || sent.settles(f.quote, date: d))
    }

    static func leadDate(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival, _ s: inout SortedShow) {
        guard !isDisputed(.date, s) else { return }
        guard let f, let d = f.value.flatMap(day) else {
            if s.date.certainty > .unsure, !deserves(s.date, rival) { s.date.certainty = .unsure; unsupported(.date, &s) }
            return
        }
        let old = s.date.value
        let isBorneOut = isChecked(f, d, sent)
        if let old, old.isComplete, covers(d, old) {
            // The reader says as much or less, and nothing else.
            if d.isComplete, isBorneOut { s.date = agreed(s.date, old); s.questions.removeAll { $0.topic == .date } }
            else if d.isComplete { suggest(.date, old.text, "Is \(Facts.spoken(old)) right?", s.date.certainty, &s) }
            return
        }
        guard d.isComplete else {
            if !isBorneOut, let old, s.date.certainty > .unsure, !covers(old, d) { s.date.certainty = .unsure; return dispute(.date, old.text, d.text, &s) }
            guard isBorneOut else { return suggest(.date, d.text, Facts.asked(d), s.date.certainty, &s) }
            // A month is less than the day we had, whatever it is worth against it.
            if let old, old.isComplete, s.date.certainty > .unsure { s.date.certainty = .unsure; return dispute(.date, old.text, d.text, &s) }
            if let old, covers(old, d) == false, covers(d, old) { return }
            s.date = Finding(d, .unsure, evidence: [label])
            s.questions.removeAll { $0.topic == .date }
            return ask(Question(.date, "Which day was this show? All we can tell: \(Facts.spoken(d))."), &s)
        }
        if isBorneOut {
            if let old, s.date.certainty > .unsure, !covers(old, d), rival.isOutranked(f.quote, by: s.date, nil) { s.date.certainty = .unsure; return dispute(.date, old.text, d.text, &s) }
            s.date = Finding(d, .likely, evidence: [label])
        } else if let old, s.date.certainty > .unsure {
            s.date.certainty = .unsure
            return dispute(.date, old.text, d.text, &s)
        } else { return suggest(.date, d.text, Facts.asked(d), s.date.certainty, &s) }
        s.questions.removeAll { $0.topic == .date }
    }

    static func leadPlace(_ f: LookupReply.Location?, _ sent: SentText, _ rival: Rival, _ s: inout SortedShow) {
        guard !isDisputed(.venue, s) else { return }
        var old = s.place.value ?? Place()
        guard let f, var p = place(f) else {
            if s.place.certainty > .unsure, !deserves(s.place, rival) { s.place.certainty = .unsure; unsupported(.venue, &s) }
            return
        }
        // Said once and left open: only the customer answers it.
        if s.place.certainty == .unsure, s.place.evidence.contains(label), s.questions.contains(where: { $0.topic == .venue }) { return }
        // "October" or "Grand Street" read as a town doesn't stand against one that is on the map. "Mariaville, NY" does.
        if let c = old.city, let d = p.city, old.region.flatMap(Gazetteer.region) == nil, !isOnMap(c), isOnMap(d), !sent.isElsewhere(p), sent.holds(f.quote) { old.city = nil; old.region = nil; old.country = nil }
        // "Fillmore" is the room here, and the town we read is the same word.
        if let c = old.city, let d = p.city, let v = p.venue, isNamedAfter(v, c), !PlaceResolver.sameCity(c, d), old.venue.map({ isNamedAfter($0, c) }) ?? true, !sent.namesTownBeside(c) {
            old.city = nil
            if old.region != p.region { old.region = nil; old.country = nil }
        }
        func isTown(_ a: Place, _ b: Place) -> Bool { !differ(Place(city: a.city, region: a.region), Place(city: b.city, region: b.region)) }
        let room = old.venue.flatMap { x in p.venue.map { PlaceResolver.sameVenue(x, $0) || isTown(old, p) && isReworded(x, $0, f.quote) } }
        let isRespelled = room == true && !PlaceResolver.sameVenue(old.venue!, p.venue!)
        // What the notes themselves doubt is no statement.
        let isNamed = (f.basis == .stated || f.basis == .known && p.venue != nil) && sent.holds(f.quote) && !sent.isDoubted(f.quote)
        // A town the reader knows from the room, whatever the reply calls it
        let isSupplied = p.city.map { c in f.basis == .known || !sent.names(c, f.quote) } ?? false
        let isAgainst = room != false && !isTown(old, p), isElsewhere = sent.isElsewhere(p)
        // The same room in two towns: theirs, unless they only know it and ours stands in the text.
        let isTownTheirs = room == true && isAgainst && p.city != nil && !isElsewhere && !(isSupplied && old.city.map(sent.holds) ?? false)
        if isNamed, isSupplied, !isTownTheirs, isAgainst || isElsewhere {
            // The same reply once more: it gave the room, and our town stood.
            if room == true, isAgainst, s.place.evidence.contains(label) { return }
            if room == true, isAgainst { s.place.certainty = .unsure; return dispute(.venue, written(old), written(p), &s) }
            p.city = nil; p.region = nil; p.country = nil
        }
        let isSame = isRespelled || !differ(old, p)
        var isTownOpen = false
        if p.city == nil, isSame || old.city.map(sent.holds) ?? false {
            // The reply leaves the town empty. What the sorter has stays, and so does the question when no text names it.
            isTownOpen = old.city.map { !(isSame && s.place.certainty > .unsure) && !(isSame && sent.holds($0)) } ?? false
            p.city = old.city; p.region = p.region ?? old.region; p.country = p.country ?? old.country
        } else if isSame, old.city != nil { p.region = p.region ?? old.region; p.country = p.country ?? old.country }
        // What is the same town or the same room keeps what only the sorter knows of it.
        if s.place.certainty > .unsure, let a = old.city, let b = p.city, PlaceResolver.sameCity(a, b) {
            if p.region == nil, p.country.map({ c in old.country.map { foldKey($0) == foldKey(c) } ?? true }) ?? true { p.region = old.region }
            p.country = p.country ?? old.country
            if saysLess(b, than: a, known: [p.region]) { p.city = a }
        }
        if s.place.certainty > .unsure, isSame, let a = old.venue, let b = p.venue, saysLess(b, than: a, known: [p.city, p.region, p.country, s.band.value], isRoom: true) { p.venue = a }
        if isRespelled, isForeign(old.venue!), !isForeign(p.venue!) { p.venue = old.venue }
        guard let venue = p.venue else {
            if isNamed, isSame, old.venue != nil, s.place.certainty > .unsure, deserves(s.place, rival) { s.place.value = Place(venue: old.venue, city: p.city, region: p.region, country: p.country); return }
            guard isNamed else { return }
            // A town answers where, not which room; the sorter's room stays until the customer says.
            if old.venue != nil, s.place.certainty > .unsure { s.place.certainty = .unsure; s.place.evidence = evidence(s.place, keep: true) } else { s.place = Finding(p, .unsure, evidence: [label]) }
            s.questions.removeAll { $0.topic == .venue }
            ask(Question(.venue, "Where in \(p.city ?? "") was this show?", choices: old.venue == nil ? [] : [written(old)]), &s)
            return
        }
        if isNamed {
            let had = s.place
            s.place = isSame && old.venue != nil ? agreed(s.place, p) : Finding(p, .likely, evidence: evidence(s.place, keep: isSame))
            if isSupplied, had.certainty != .sure || old.city == nil { s.place.certainty = .likely }
            // There is a Palace in every state: a room without its town is still a question.
            if isTownOpen || p.city == nil && p.region == nil && !(isSame && old.venue != nil && had.certainty > .unsure) {
                s.place.certainty = .unsure
                s.questions.removeAll { $0.topic == .venue }
                let others = isSame || old.venue == nil ? [] : [written(old)]
                return ask(Question(.venue, p.city == nil ? "Which town is \(venue) in? Without one, the venue can stand alone." : "Is this the \(venue) in \(p.city!)? No text names the town.", choices: [written(p)] + others), &s)
            }
        } else if isSame, old.venue != nil {
            return suggest(.venue, written(p), "Was this at \(written(p))?", s.place.certainty, &s)
        } else if s.place.certainty > .unsure {
            s.place.certainty = .unsure
            return dispute(.venue, written(old), written(p), &s)
        } else { return suggest(.venue, written(p), "Was this at \(written(p))?", s.place.certainty, &s) }
        s.questions.removeAll { $0.topic == .venue }
    }

    /// "The Fillmore" and "Fillmore Auditorium" for Fillmore
    static func isNamedAfter(_ room: String, _ town: String) -> Bool {
        let t = words(town).filter { $0 != "the" }, r = words(room)
        return !t.isEmpty && (r.filter { $0 != "the" } == t || r.filter { !roomKinds.contains($0) && $0 != "the" } == t)
    }
    private static func isOnMap(_ city: String) -> Bool { DateScanner.monthNumber(foldKey(city)) == nil && Draft.isTown(city) }

    // MARK: Songs

    private static func leadSongs(_ songs: [LookupReply.Song]?, _ sent: SentText, _ rival: Rival, _ request: LookupRequest, _ s: inout SortedShow) {
        guard !isDisputed(.songs, s) else { return }
        dropRemarks(songs, request, &s)
        for i in s.tracks.indices { if let t = s.tracks[i].title.value { s.tracks[i].title.value = withoutLabel(t) } }
        guard let said = titles(songs, request, s) else {
            // A list that doesn't fit the files says nothing about them.
            // Nor does no list at all when some song has no name anywhere: the reader gives every name or none.
            if songs == nil, s.tracks.allSatisfy({ $0.title.certainty > .unsure }), !s.tracks.allSatisfy({ deserves($0.title, rival) }) {
                for i in s.tracks.indices where !deserves(s.tracks[i].title, rival) { s.tracks[i].title.certainty = .unsure }
                unsupported(.songs, &s)
            }
            return
        }
        // The text says just "Half-Step" and the reader knows the long name. Both are right, so the customer's own words stay.
        // A name cut short by its tag is not what anybody wrote.
        func isOwnWords(_ old: String, _ n: SaidTitle) -> Bool {
            let w = foldKey(old), more = " " + foldKey(n.title) + " "
            return !(28...30).contains(old.utf8.count) && n.quote.map { Facts.editDistance(foldKey($0), w, limit: 2) <= 2 } == true && more != " " + w + " " && find(" " + w + " ", in: Bytes(more.utf8)) != nil
        }
        var open = false, unnamed: [Int] = [], clash: (String, String)?
        for i in s.tracks.indices {
            let t = s.tracks[i].title, old = t.value
            // The reader has names for others and none for this one: ours stands only when sure.
            guard let n = said[i] else {
                if t.certainty == .likely || old.map(Songs.isUnnamed) == true { s.tracks[i].title = .unknown }
                if s.tracks[i].title.certainty == .unsure { unnamed.append(i) }
                continue
            }
            // "Wharf Rat" for "Jam > Wharf Rat": half of it is no better answer. What the reply has on another file isn't lost.
            if let old, t.certainty > .unsure, saysLess(n.title, than: old, known: [s.band.value, s.place.value?.venue, s.place.value?.city] + said.indices.filter { $0 != i }.map { said[$0]?.title }) { continue }
            // "Bertha?": whoever wrote it wasn't sure either.
            if Songs.isDoubted(n.title) {
                if t.certainty == .unsure || old.map({ foldKey($0) == foldKey(n.title) }) != false { s.tracks[i].title = Finding(old ?? n.title, .unsure, evidence: t.evidence); open = true }
                continue
            }
            let isSame = old.map { foldKey($0) == foldKey(n.title) || Songs.similar(foldKey($0), foldKey(n.title)) >= 0.7 || isReworded($0, n.title, n.quote) } ?? false
            if n.basis == .stated, sent.holds(n.quote) {
                if let old, !isSame, rival.isOutranked(n.quote, by: t, old) { s.tracks[i].title.certainty = .unsure; clash = clash ?? (old, n.title); continue }
                s.tracks[i].title = isSame ? agreed(t, isForeign(old!) && !isForeign(n.title) || isOwnWords(old!, n) ? old! : n.title) : Finding(n.title, .likely, evidence: [label])
            } else if isSame { if t.certainty == .unsure { open = true } }
            else if let old, t.certainty > .unsure { s.tracks[i].title.certainty = .unsure; clash = clash ?? (old, n.title) }
            else { open = true }
        }
        if let (old, new) = clash { ask(Question(.songs, "Is this song “\(old)” or “\(new)”? \(disagree)", choices: [old, new]), &s) }
        else if open {
            if unnamed.isEmpty { suggest(.songs, list(said.compactMap { $0?.title }), "Are these the songs?", .unsure, &s) }
            else if !s.questions.contains(where: { $0.topic == .songs }) { ask(Question(.songs, "Are these the songs?"), &s) }
        } else if let first = unnamed.first {
            s.questions.removeAll { $0.topic == .songs }
            let name = Grouping.dirName(s.tracks[first].file).1
            ask(Question(.songs, unnamed.count == 1 ? "What is the song in “\(name)” called?" : "\(unnamed.count) songs have no name yet, the first in “\(name)”. What are they called?"), &s)
        }
        else { s.questions.removeAll { $0.topic == .songs } }
    }
}

extension Lookup {
    /// One long file's list read to the end of the page, closing remark and all, and the reader names the same songs without it.
    private static func dropRemarks(_ songs: [LookupReply.Song]?, _ request: LookupRequest, _ s: inout SortedShow) {
        guard let songs, isEveryFile(songs.map(\.file), request), let last = s.tracks.last, let song = songs.first(where: { request.files[$0.file - 1].path == last.file }) else { return }
        let on = s.tracks.indices.filter { s.tracks[$0].file == last.file }, names = splitOn(" > ", song.title ?? "").compactMap { clean($0, 200) }
        guard names.count > 1, on.count > names.count, on.last! - on[0] == on.count - 1,
              zip(on, names).allSatisfy({ i, n in s.tracks[i].title.value.map { Songs.similar(foldKey($0), foldKey(n)) >= 0.7 } ?? false }),
              on.dropFirst(names.count).allSatisfy({ s.tracks[$0].title.value.map(Songs.isRemark) ?? false }) else { return }
        s.tracks.removeLast(on.count - names.count)
    }
}

extension SentText {
    /// The show's own folder or tags name a band we know, and it is another one.
    func hasOtherBand(than name: String) -> Bool {
        let known = (titled.flatMap { NameParser.parse($0).bands } + artists).filter { NameLookup.isKnown(band: $0, listed: true) }
        return !known.isEmpty && !known.contains { Facts.related($0, name) }
    }
}

extension Rival {
    /// The sorter read `words` in a note about this very show, which says it one way only, and the quote comes from a lesser place.
    /// nil: a date, whose words can be many.
    func isOutranked<V>(_ quote: String?, by f: Finding<V>, _ words: String?) -> Bool {
        f.certainty > .unsure && f.evidence.contains { $0 == "text file" || $0 == "cue sheet" } && !f.evidence.contains(where: Self.isCustom)
            && places.contains { $0.rank == 5 && (words == nil || $0.text.holds(words)) } && !places.contains { $0.rank == 5 && $0.text.holds(quote) }
    }
}
