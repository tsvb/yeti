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
