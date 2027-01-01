/// How a reply and the sorter's answer relate, for measuring on made-up shows. The app has no use for it.
extension Lookup {
    package enum Relation: Int, Sendable, CaseIterable {
        /// `alike`: written differently, but close enough that merging takes it for the same.
        case same, alike, stated, guess, silent
    }

    /// The show as if the reply were the whole answer. Which files belong together, and the copies, stay the sorter's.
    package static func alone(_ reply: LookupReply?, _ show: SortedShow, _ request: LookupRequest?, acceptingGuesses: Bool) -> SortedShow {
        var s = show
        s.band = .unknown; s.date = .unknown; s.place = .unknown; s.order = .unsure
        for i in s.tracks.indices { s.tracks[i].title = .unknown }
        s.questions.removeAll { $0.topic != .duplicate && $0.topic != .grouping }
        guard let reply, let request else { return s }
        func sure(_ b: LookupReply.Basis?) -> Certainty { b == .stated || b == .known || acceptingGuesses ? .likely : .unsure }
        if reply.contains == .severalShows { s.questions.append(Question(.grouping, "")) }
        if let f = reply.band { s.band = Finding(clean(f.value, 120), sure(f.basis)) }
        if let f = reply.date, let d = f.value.flatMap(day) { s.date = Finding(d, d.isComplete ? sure(f.basis) : .unsure) }
        if let p = place(reply.place) { s.place = Finding(p, p.venue == nil ? .unsure : sure(reply.place?.basis)) }
        for (i, t) in (titles(reply.songs, request, s) ?? []).enumerated() { if let t { s.tracks[i].title = Finding(t.title, sure(t.basis)) } }
        if let order = reply.order, isEveryFile(order, request) {
            s.tracks = played(order, request, s)
            for i in s.tracks.indices { s.tracks[i].number = i + 1 }
            s.order = .likely
        }
        return s
    }

    package static func relation(_ reply: LookupReply?, _ s: SortedShow, _ request: LookupRequest?, _ topic: Question.Topic) -> Relation {
        guard let reply, let request else { return .silent }
        func differs(_ b: LookupReply.Basis?) -> Relation { b == .stated || b == .known ? .stated : .guess }
        switch topic {
        case .band:
            guard let f = reply.band, let new = clean(f.value, 120) else { return .silent }
            guard let old = s.band.value, Facts.related(old, new) else { return differs(f.basis) }
            return Gazetteer.bandKey(old) == Gazetteer.bandKey(new) ? .same : .alike
        case .date:
            guard let f = reply.date, let new = f.value.flatMap(day) else { return .silent }
            guard let old = s.date.value, covers(old, new) || covers(new, old) else { return differs(f.basis) }
            return old == new ? .same : .alike
        case .venue:
            guard let new = place(reply.place) else { return .silent }
            guard let old = s.place.value, !differ(old, new) else { return differs(reply.place?.basis) }
            func key(_ p: Place) -> [String] { [Gazetteer.venueKey(p.venue ?? ""), foldKey(p.city ?? "")] }
            return key(old) == key(new) ? .same : .alike
        case .songs:
            guard let new = titles(reply.songs, request, s) else { return .silent }
            let unlike = zip(s.tracks, new).compactMap { t, n in n.map { (t, $0) } }.filter { foldKey($0.title.value ?? "") != foldKey($1.title) }
            if unlike.isEmpty { return .same }
            let far = unlike.filter { Songs.similar(foldKey($0.title.value ?? ""), foldKey($1.title)) < 0.7 }
            return far.isEmpty ? .alike : differs(far.allSatisfy { $0.1.basis == .stated } ? .stated : .guess)
        case .order:
            guard let order = reply.order, isEveryFile(order, request) else { return .silent }
            return played(order, request, s).map(\.number) == s.tracks.map(\.number).sorted() ? .same : .guess
        case .duplicate, .grouping: return topic == .grouping && reply.contains == .severalShows ? .guess : .silent
        }
    }

    package static func value(_ s: SortedShow, _ topic: Question.Topic) -> String {
        switch topic {
        case .band: s.band.value ?? ""
        case .date: s.date.value?.text ?? ""
        case .venue: s.place.value.map(written) ?? ""
        case .songs: list(s.tracks.map { $0.title.value ?? "" })
        case .order: list(s.tracks.map(\.file))
        case .duplicate, .grouping: ""
        }
    }
}

extension Lookup {
    /// Whether the name is the whole of a tag, a note's line or a folder's name, or a part set off in one. File names don't count. false when the show can't be sent.
    package static func isWrittenAlone(_ name: String, _ show: SortedShow, _ files: [InputFile]) -> Bool {
        guard var r = anyRequest(for: show, in: files) else { return false }
        for i in r.files.indices { r.files[i].path = Grouping.dirName(r.files[i].path).0 }
        return SentText(r).hasField(name)
    }
}

// MARK: The reply alone, against the sheet

extension Lookup {
    package enum Part: String, Sendable, CaseIterable { case band, date, venue, town, songs }
    /// `unquoted`: called stated or known, but its quote isn't in what was sent.
    package enum Kind: String, Sendable, CaseIterable { case stated, known, guess, unquoted }
    /// `extra`: the sheet says the files don't reveal it.
    package enum Mark: String, Sendable, CaseIterable { case right, wrong, extra }
    package struct Claim: Sendable, Hashable {
        package var part: Part, kind: Kind, mark: Mark
        package init(part: Part, kind: Kind, mark: Mark) { self.part = part; self.kind = kind; self.mark = mark }
    }

    /// Every fact in the reply, marked. A song counts for the file the app has at that place; where the counts differ, songs aren't marked.
    package static func marks(_ reply: LookupReply, _ show: SortedShow, _ request: LookupRequest, _ a: AnswerShow) -> [Claim] {
        guard reply.contains != .notAShow else { return [] }
        let sent = SentText(request)
        var out: [Claim] = []
        func add(_ part: Part, _ basis: LookupReply.Basis?, _ quote: String?, isKnown: Bool, _ isRight: Bool) {
            let kind: Kind = basis == .stated || basis == .known ? sent.holds(quote) ? basis == .stated ? .stated : .known : .unquoted : .guess
            out.append(Claim(part: part, kind: kind, mark: isRight ? .right : isKnown ? .wrong : .extra))
        }
        if let f = reply.band, let v = clean(f.value, 120) {
            let names = [a.band].compactMap(\.self) + (a.bandAlso ?? [])
            add(.band, f.basis, f.quote, isKnown: !names.isEmpty, names.contains { Names.sameBand($0, v) })
        }
        if let f = reply.date, let d = f.value.flatMap(day) {
            let wanted = (a.date ?? a.partialDate).flatMap(Names.date)
            add(.date, f.basis, f.quote, isKnown: wanted != nil, wanted.map { $0 == d || Names.narrows($0, d) } ?? false)
        }
        if let f = reply.place, let p = place(f) {
            if let v = p.venue {
                let names = [a.venue].compactMap(\.self) + (a.venueAlso ?? [])
                add(.venue, f.basis, f.quote, isKnown: !names.isEmpty, names.contains { Names.sameVenue($0, v, city: a.city, region: a.region) })
            }
            if let c = p.city {
                let names = [a.city].compactMap(\.self) + (a.cityAlso ?? [])
                add(.town, f.basis, f.quote, isKnown: !names.isEmpty, names.contains { Names.sameCity($0, c) })
            }
        }
        if let said = titles(reply.songs, request, show), let wanted = a.songs, wanted.count == said.count {
            let at = show.tracks.indices.sorted { show.tracks[$0].number < show.tracks[$1].number }
            for (w, i) in zip(wanted.indices, at) where a.notSongs?.contains(w) != true {
                guard let s = said[i] else { continue }
                add(.songs, s.basis, s.quote, isKnown: wanted[w] != nil, wanted[w].map { x in ([x] + (a.songsAlso?[x] ?? [])).contains { Names.sameSong($0, s.title) } } ?? false)
            }
        }
        return out
    }
}
