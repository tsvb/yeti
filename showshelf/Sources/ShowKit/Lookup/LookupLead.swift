/// The app's rule, "the reader leads" (C in `lookup-merge`): on a show the sorter is unsure of, its facts are the second opinion.
/// A guess fills and settles nothing, and what the reader can't see stays the sorter's: which files belong together, copies,
/// early or late, the files' order, and which title goes with which file.
extension Lookup {
    static func lead(_ reply: LookupReply, _ show: SortedShow, _ request: LookupRequest, _ trials: Trials) -> SortedShow {
        guard reply.contains != .notAShow else { return show }
        var s = show
        let sent = SentText(request)
        var rival = Rival(show, request)
        rival.isShaky = isShaky(show, reply, request)
        leadBand(reply.band, sent, rival, trials, &s)
        leadDate(reply.date, sent, rival, trials, &s)
        leadPlace(reply.place, sent, rival, trials, &s)
        leadSongs(reply.songs, sent, rival, request, trials, &s)
        // A guess that was turned down is a choice of the question now. The same reply merged again must not find it there and take it.
        if trials.contains(.takeGuesses) {
            if reply.band?.value != nil, s.band.certainty == .unsure, !s.band.evidence.contains(label) { s.band.evidence.append(label) }
            if reply.date?.value != nil, s.date.certainty == .unsure, !s.date.evidence.contains(label) { s.date.evidence.append(label) }
            if reply.place != nil, s.place.certainty == .unsure, !s.place.evidence.contains(label) { s.place.evidence.append(label) }
        }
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

    // MARK: Guesses

    /// Likely at most, and marked. `isPossible`: nothing here contradicts it. Our own candidates for the answer must have it among them.
    private static func takesGuess<V>(_ f: Finding<V>, _ topic: Question.Topic, _ rival: Rival, _ trials: Trials, _ s: SortedShow, isPossible: Bool, _ isOurs: (String) -> Bool) -> Bool {
        guard trials.contains(.takeGuesses), f.certainty == .unsure, !f.evidence.contains(label), !rival.isShaky, isPossible else { return false }
        let ours = s.questions.filter { $0.topic == topic }.flatMap(\.choices)
        return ours.isEmpty || ours.contains(where: isOurs)
    }

    // MARK: Facts

    private static func leadBand(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival, _ trials: Trials, _ s: inout SortedShow) {
        guard !isDisputed(.band, s) else { return }
        guard let f, let name = clean(f.value, 120) else {
            if s.band.certainty > .unsure, !deserves(s.band, rival) { s.band.certainty = .unsure; unsupported(.band, &s) }
            return
        }
        let old = s.band.value, isSame = old.map { Facts.related($0, name) || isReworded($0, name, f.quote) } ?? false
        if f.basis == .stated, sent.holds(f.quote) {
            if let old, !isSame, !trials.contains(.takeDisagreements), rival.isOutranked(f.quote, by: s.band, old) { s.band.certainty = .unsure; return dispute(.band, old, name, &s) }
            s.band = isSame ? agreed(s.band, isForeign(old!) && !isForeign(name) ? old! : name) : Finding(name, .likely, evidence: [label])
        } else if takesGuess(s.band, .band, rival, trials, s, isPossible: (old == nil || isSame || s.questions.contains { $0.topic == .band && $0.choices.contains { Facts.related($0, name) } }) && !sent.hasOtherBand(than: name), { Facts.related($0, name) }) {
            s.band = Finding(isSame ? old! : name, .likely, evidence: [guessLabel])
        } else if isSame {
            // A guess settles nothing, not even beside another guess.
            return suggest(.band, old!, "Is this band “\(old!)”?", s.band.certainty, &s)
        } else if let old, s.band.certainty > .unsure {
            s.band.certainty = .unsure
            return dispute(.band, old, name, &s)
        } else { return suggest(.band, name, "Is this band “\(name)”?", s.band.certainty, &s) }
        s.questions.removeAll { $0.topic == .band }
    }

    private static func leadDate(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival, _ trials: Trials, _ s: inout SortedShow) {
        guard !isDisputed(.date, s) else { return }
        guard let f, let d = f.value.flatMap(day) else {
            if s.date.certainty > .unsure, !deserves(s.date, rival) { s.date.certainty = .unsure; unsupported(.date, &s) }
            return
        }
        let old = s.date.value
        func takes() -> Bool {
            takesGuess(s.date, .date, rival, trials, s, isPossible: (old.map { covers($0, d) } ?? true || s.questions.contains { $0.topic == .date && $0.choices.contains(d.text) }) && !sent.isAnotherDay(than: d), { day($0).map { covers($0, d) } ?? false })
        }
        let isChecked = f.basis == .stated && (sent.holds(f.quote, date: d) || sent.holdsInPieces(f.quote, date: d) || sent.settles(f.quote, date: d))
        if let old, old.isComplete, covers(d, old) {
            // The reader says as much or less, and nothing else.
            if d.isComplete, isChecked { s.date = agreed(s.date, old); s.questions.removeAll { $0.topic == .date } }
            else if d.isComplete, takes() { s.date = Finding(d, .likely, evidence: [guessLabel]); s.questions.removeAll { $0.topic == .date } }
            else if d.isComplete { suggest(.date, old.text, "Is \(Facts.spoken(old)) right?", s.date.certainty, &s) }
            return
        }
        guard d.isComplete else {
            if !isChecked, let old, s.date.certainty > .unsure, !covers(old, d) { s.date.certainty = .unsure; return dispute(.date, old.text, d.text, &s) }
            guard isChecked else { return suggest(.date, d.text, "Is \(Facts.spoken(d)) right?", s.date.certainty, &s) }
            if let old, old.isComplete, rival.isOutranked(f.quote, by: s.date, nil) { s.date.certainty = .unsure; return dispute(.date, old.text, d.text, &s) }
            if let old, covers(old, d) == false, covers(d, old) { return }
            s.date = Finding(d, .unsure, evidence: [label])
            s.questions.removeAll { $0.topic == .date }
            return ask(Question(.date, "Which day was this show? All we can tell is \(d.text)."), &s)
        }
        if isChecked {
            if let old, s.date.certainty > .unsure, !covers(old, d), rival.isOutranked(f.quote, by: s.date, nil) { s.date.certainty = .unsure; return dispute(.date, old.text, d.text, &s) }
            s.date = Finding(d, .likely, evidence: [label])
        } else if takes() {
            s.date = Finding(d, .likely, evidence: [guessLabel])
        } else if let old, s.date.certainty > .unsure {
            s.date.certainty = .unsure
            return dispute(.date, old.text, d.text, &s)
        } else { return suggest(.date, d.text, "Is \(Facts.spoken(d)) right?", s.date.certainty, &s) }
        s.questions.removeAll { $0.topic == .date }
    }

    private static func leadPlace(_ f: LookupReply.Location?, _ sent: SentText, _ rival: Rival, _ trials: Trials, _ s: inout SortedShow) {
        guard !isDisputed(.venue, s) else { return }
        let old = s.place.value ?? Place()
        guard let f, var p = place(f) else {
            if s.place.certainty > .unsure, !deserves(s.place, rival) { s.place.certainty = .unsure; unsupported(.venue, &s) }
            return
        }
        // Said once and left open: only the customer answers it.
        if s.place.certainty == .unsure, s.place.evidence.contains(label), s.questions.contains(where: { $0.topic == .venue }) { return }
        func isTown(_ a: Place, _ b: Place) -> Bool { !differ(Place(city: a.city, region: a.region), Place(city: b.city, region: b.region)) }
        let room = old.venue.flatMap { x in p.venue.map { PlaceResolver.sameVenue(x, $0) || isTown(old, p) && isReworded(x, $0, f.quote) } }
        let isRespelled = room == true && !PlaceResolver.sameVenue(old.venue!, p.venue!)
        // What the notes themselves doubt is no statement.
        let isNamed = (f.basis == .stated || f.basis == .known && p.venue != nil) && sent.holds(f.quote) && !sent.isDoubted(f.quote)
        // A town the reader knows from the room, whatever the reply calls it
        let isSupplied = p.city.map { c in f.basis == .known || !sent.names(c, f.quote) } ?? false
        let isAgainst = room != false && !isTown(old, p), isElsewhere = sent.isElsewhere(p)
        let leads = trials.contains(.takeDisagreements), isTownTheirs = (trials.contains(.sameVenueTown) || leads && s.place.certainty == .likely) && room == true && isAgainst && p.city != nil && !isElsewhere && !(isSupplied && old.city.map(sent.holds) ?? false)
        if isNamed, isSupplied, !isTownTheirs, isAgainst || isElsewhere {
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
        if isRespelled, isForeign(old.venue!), !isForeign(p.venue!) { p.venue = old.venue }
        guard let venue = p.venue else {
            if isNamed, isSame, old.venue != nil, s.place.certainty > .unsure, deserves(s.place, rival) { s.place.value = Place(venue: old.venue, city: p.city, region: p.region, country: p.country); return }
            guard isNamed else { return }
            // A town answers where, not which room; the sorter's room stays until the customer says.
            if old.venue != nil, s.place.certainty > .unsure { s.place.certainty = .unsure } else { s.place = Finding(p, .unsure, evidence: [label]) }
            s.questions.removeAll { $0.topic == .venue }
            ask(Question(.venue, "Where in \(p.city ?? "") was this show?", choices: old.venue == nil ? [] : [written(old)]), &s)
            return
        }
        if isNamed {
            if old.venue != nil, !isSame, !isTownTheirs, !leads, rival.isOutranked(f.quote, by: s.place, old.venue) { s.place.certainty = .unsure; return dispute(.venue, written(old), written(p), &s) }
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
        } else if p.city != nil, takesGuess(s.place, .venue, rival, trials, s, isPossible: (isSame || old.venue == nil && old.city == nil) && !isElsewhere && !sent.isDoubted(f.quote), { $0 == written(old) || find(Gazetteer.venueKey(venue), in: Bytes(Gazetteer.venueKey($0).utf8)) != nil }) {
            s.place = Finding(p, .likely, evidence: [guessLabel])
        } else if isSame, old.venue != nil {
            return suggest(.venue, written(p), "Was this at \(written(p))?", s.place.certainty, &s)
        } else if s.place.certainty > .unsure {
            s.place.certainty = .unsure
            return dispute(.venue, written(old), written(p), &s)
        } else { return suggest(.venue, written(p), "Was this at \(written(p))?", s.place.certainty, &s) }
        s.questions.removeAll { $0.topic == .venue }
    }

    // MARK: Songs

    private static func leadSongs(_ songs: [LookupReply.Song]?, _ sent: SentText, _ rival: Rival, _ request: LookupRequest, _ trials: Trials, _ s: inout SortedShow) {
        guard !isDisputed(.songs, s) else { return }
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
            // No name anywhere for this one; the others keep theirs.
            guard let n = said[i] else {
                if t.certainty == .likely, trials.contains(.emptyTitles) { s.tracks[i].title = .unknown }
                if s.tracks[i].title.certainty == .unsure { unnamed.append(i) }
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

extension SentText {
    /// The show's own folder or tags name a band we know, and it is another one.
    func hasOtherBand(than name: String) -> Bool {
        let known = (titled.flatMap { NameParser.parse($0).bands } + artists).filter { NameLookup.isKnown(band: $0, listed: true) }
        return !known.isEmpty && !known.contains { Facts.related($0, name) }
    }
    /// The show's own folder or tags give a date or a year that isn't this one, or a weekday it wasn't.
    func isAnotherDay(than d: ShowDate) -> Bool {
        let hits = titled.flatMap { DateScanner.scan(tidy($0)) }.filter { !$0.dates.isEmpty }
        if hits.contains(where: { h in !h.isRange && !h.dates.contains { Lookup.covers($0, d) } }) { return true }
        let days = Set(titled.flatMap { words($0).filter(DateScanner.isFullDayName).compactMap(DateScanner.dayNumber) })
        return !days.isEmpty && !days.contains { $0 == DateScanner.weekday(d) }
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
