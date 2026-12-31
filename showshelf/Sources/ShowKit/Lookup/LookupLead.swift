/// The app's rule, "the reader leads" (C in `lookup-merge`): on a show the sorter is unsure of, its facts are the second opinion.
/// A guess still fills nothing by itself, and what the reader can't see stays the sorter's: which files belong together, copies,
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

    // MARK: Facts

    private static func leadBand(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival, _ s: inout SortedShow) {
        guard !isDisputed(.band, s) else { return }
        guard let f, let name = clean(f.value, 120) else {
            if s.band.certainty > .unsure, !deserves(s.band, rival) { s.band.certainty = .unsure; unsupported(.band, &s) }
            return
        }
        let old = s.band.value, isSame = old.map { Facts.related($0, name) || isReworded($0, name, f.quote) } ?? false
        if f.basis == .stated, sent.holds(f.quote) {
            if let old, !isSame, rival.isOutranked(f.quote, by: s.band, old) { s.band.certainty = .unsure; return dispute(.band, old, name, &s) }
            s.band = isSame ? agreed(s.band, isForeign(old!) && !isForeign(name) ? old! : name) : Finding(name, .likely, evidence: [label])
        } else if isSame {
            s.band = agreed(s.band, old!)
        } else if let old, s.band.certainty > .unsure {
            s.band.certainty = .unsure
            return dispute(.band, old, name, &s)
        } else { return suggest(.band, name, "Is this band “\(name)”?", s.band.certainty, &s) }
        s.questions.removeAll { $0.topic == .band }
    }

    private static func leadDate(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival, _ s: inout SortedShow) {
        guard !isDisputed(.date, s) else { return }
        guard let f, let d = f.value.flatMap(day) else {
            if s.date.certainty > .unsure, !deserves(s.date, rival) { s.date.certainty = .unsure; unsupported(.date, &s) }
            return
        }
        let old = s.date.value, isChecked = f.basis == .stated && (sent.holds(f.quote, date: d) || sent.holdsInPieces(f.quote, date: d) || sent.settles(f.quote, date: d))
        if let old, old.isComplete, covers(d, old) {
            // The reader says as much or less, and nothing else.
            if d.isComplete { s.date = agreed(s.date, old); s.questions.removeAll { $0.topic == .date } }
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
        } else if let old, s.date.certainty > .unsure {
            s.date.certainty = .unsure
            return dispute(.date, old.text, d.text, &s)
        } else { return suggest(.date, d.text, "Is \(Facts.spoken(d)) right?", s.date.certainty, &s) }
        s.questions.removeAll { $0.topic == .date }
    }

    private static func leadPlace(_ f: LookupReply.Location?, _ sent: SentText, _ rival: Rival, _ s: inout SortedShow) {
        guard !isDisputed(.venue, s) else { return }
        let old = s.place.value ?? Place()
        guard let f, var p = place(f) else {
            if s.place.certainty > .unsure, !deserves(s.place, rival) { s.place.certainty = .unsure; unsupported(.venue, &s) }
            return
        }
        func isTown(_ a: Place, _ b: Place) -> Bool { !differ(Place(city: a.city, region: a.region), Place(city: b.city, region: b.region)) }
        let isRespelled = old.venue.flatMap { x in p.venue.map { isTown(old, p) && Self.isReworded(x, $0, f.quote) } } ?? false
        let isSame = isRespelled || !differ(old, p), isChecked = f.basis == .stated && sent.holds(f.quote)
        // Rooms move and share names: a town the sorter only supposed isn't inherited, unless the text names it.
        let isTownKnown = p.city != nil || s.place.certainty == .sure || old.city.map(sent.holds) ?? true
        if isSame, isTownKnown {
            p.city = p.city ?? old.city; p.region = p.region ?? old.region; p.country = p.country ?? old.country
            if isRespelled, isForeign(old.venue!), !isForeign(p.venue!) { p.venue = old.venue }
        }
        guard p.venue != nil else {
            if isChecked, isSame, old.venue != nil, s.place.certainty > .unsure, deserves(s.place, rival) { s.place.value = Place(venue: old.venue, city: p.city, region: p.region, country: p.country); return }
            guard isChecked, old.venue != nil || !isSame || !s.place.evidence.contains(label) else { return }
            s.place = Finding(p, .unsure, evidence: [label])
            s.questions.removeAll { $0.topic == .venue }
            ask(Question(.venue, "Where in \(p.city ?? "") was this show?", choices: old.venue == nil ? [] : [written(old)]), &s)
            return
        }
        if isChecked {
            if old.venue != nil, !isSame, rival.isOutranked(f.quote, by: s.place, old.venue) { s.place.certainty = .unsure; return dispute(.venue, written(old), written(p), &s) }
            s.place = isSame && old.venue != nil ? agreed(s.place, p) : Finding(p, .likely, evidence: evidence(s.place, keep: isSame))
        } else if isSame, old.venue != nil {
            s.place = agreed(s.place, old)
        } else if s.place.certainty > .unsure {
            s.place.certainty = .unsure
            return dispute(.venue, written(old), written(p), &s)
        } else { return suggest(.venue, written(p), "Was this at \(written(p))?", s.place.certainty, &s) }
        s.questions.removeAll { $0.topic == .venue }
    }

    // MARK: Songs

    private static func leadSongs(_ songs: [LookupReply.Song]?, _ sent: SentText, _ rival: Rival, _ request: LookupRequest, _ s: inout SortedShow) {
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
        var open = false, clash: (String, String)?
        for i in s.tracks.indices {
            let n = said[i], t = s.tracks[i].title, old = t.value
            let isSame = old.map { foldKey($0) == foldKey(n.title) || Songs.similar(foldKey($0), foldKey(n.title)) >= 0.7 || isReworded($0, n.title, n.quote) } ?? false
            if n.basis == .stated, sent.holds(n.quote) {
                if let old, !isSame, rival.isOutranked(n.quote, by: t, old) { s.tracks[i].title.certainty = .unsure; clash = clash ?? (old, n.title); continue }
                s.tracks[i].title = isSame ? agreed(t, isForeign(old!) && !isForeign(n.title) || isOwnWords(old!, n) ? old! : n.title) : Finding(n.title, .likely, evidence: [label])
            } else if isSame { s.tracks[i].title = agreed(t, old!) }
            else if let old, t.certainty > .unsure { s.tracks[i].title.certainty = .unsure; clash = clash ?? (old, n.title) }
            else { open = true }
        }
        if let (old, new) = clash { ask(Question(.songs, "Is this song “\(old)” or “\(new)”? \(disagree)", choices: [old, new]), &s) }
        else if open { suggest(.songs, list(said.map(\.title)), "Are these the songs?", .unsure, &s) }
        else { s.questions.removeAll { $0.topic == .songs } }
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
