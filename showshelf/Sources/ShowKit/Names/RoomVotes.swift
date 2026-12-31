/// What the listed rooms add to the votes on where a show was: rooms cut out of longer phrases, and rooms nobody had read as one.
enum RoomVotes {
    /// `sources`: the lines that may name a room, each with its label.
    static func mended(_ votes: [PlaceVote], sources: [(label: String, lines: [String])], band: String?) -> [PlaceVote] {
        var finder = RoomFinder(towns: votes.filter { !$0.place.hedged }.map(\.place.place), band: band)
        var added = 0.0
        for (_, lines) in sources { for l in lines { finder.hear(l) } }
        var votes = votes.map { housed(trimmed($0, finder), finder) }
        // A room read in its place and known, or listed in the town beside it, needs no help and no rival.
        func stands(_ v: PlaceVote) -> Bool {
            guard let r = v.place.place.venue, !v.place.hedged else { return false }
            if v.place.knownVenue { return true }
            // "harry o's, park city ut": room, town and state, each in its place
            if v.place.place.city != nil, !v.place.cityFilled, v.place.place.region != nil, words(r).count < 5, !r.utf8.contains(44) { return true }
            let there = v.place.place.city.map { Set(NameTables.townIDs(key: foldKey($0))) } ?? []
            return NameTables.rooms(key: Gazetteer.venueKey(r)).contains { there.contains($0.town) }
        }
        if votes.contains(where: { stands($0) || $0.place.hedged }) {
            if let sure = votes.first(where: stands) { votes.removeAll { v in !stands(v) && v.place.place.city == nil && !v.place.hedged && v.place.place.venue.map { isScrap($0, sure.place.place) } ?? false } }
            return votes
        }
        for (label, lines) in sources {
            var best: RoomFinder.Hit?, other = false
            for (n, l) in lines.enumerated() where !isDoubtful(l) && (n < 4 || l.utf8.count < 80) {
                for h in finder.hits(l) where weight(h) > 0 && (h.backing == .beside || l.utf8.count < 60) && (h.backing != .alone || label == "tags" || label == "folder name") {
                    if let b = best, !PlaceResolver.sameVenue(b.room, h.room), h.backing == b.backing { other = true }
                    if best.map({ weight(h) > weight($0) }) ?? true { best = h }
                }
            }
            // Two rooms on one page: another night's, or the filler's. Which is which isn't for a list to say.
            guard let h = best, !other, !votes.contains(where: { v in v.place.place.venue.map { PlaceResolver.sameVenue($0, h.room) } ?? false }) else { continue }
            votes.append(PlaceVote(place: place(h), weight: weight(h), label: label)); added = max(added, weight(h))
        }
        // "more later" stood where a room could stand; now there is one.
        if added >= 2 { for i in votes.indices where !stands(votes[i]) && !votes[i].place.venueWord && votes[i].place.place.venue != nil { votes[i].weight *= 0.4 } }
        return votes
    }

    /// "Hara Arena 84", "The House of Blues Cambridge MA June": the room inside, when the whole is none.
    private static func trimmed(_ v: PlaceVote, _ finder: RoomFinder) -> PlaceVote {
        guard let name = v.place.place.venue, !v.place.hedged, !v.place.knownVenue, NameTables.rooms(key: Gazetteer.venueKey(name)).isEmpty else { return v }
        let hits = finder.hits(name).filter { $0.backing == .beside && $0.length > 1 || !$0.isPlain && ($0.backing != .alone || $0.length > 1 && $0.hasShows) }
        guard hits.count == 1, let h = hits.first else { return v }
        // "Culture Center Theater" keeps what the page calls it; only talk, numbers and towns fall away.
        let mine = Set(words(h.room)), town = Set(words(h.town.name) + words(h.townAsWritten ?? ""))
        let rest = words(name).filter { !mine.contains($0) && !town.contains($0) && Gazetteer.region($0) == nil && !$0.utf8.allSatisfy(\.isDigit) && DateScanner.monthNumber($0) == nil }
        guard rest.isEmpty || !Gazetteer.hasVenueWord(rest) && !rest.contains(where: { $0.utf8.count > 3 }) else { return v }
        var out = v
        out.place.place.venue = h.room; out.place.knownVenue = true
        if out.place.place.city == nil, let t = h.townAsWritten { out.place.place.city = t.utf8.count < 5 ? h.town.name : presentable(t); out.place.knownCity = true; out.place.place.region = h.town.region; if h.town.region == nil { out.place.place.country = h.town.country } }
        return out
    }

    /// "deaf institute" on the folder, "manchester!!" in the text: the room of that name in the town the pages speak of.
    private static func housed(_ v: PlaceVote, _ finder: RoomFinder) -> PlaceVote {
        guard let name = v.place.place.venue, v.place.place.city == nil, !v.place.hedged, let h = finder.hits(name).first, h.backing == .elsewhere, !h.isPlain || h.length > 1, foldKey(h.room) == foldKey(name) else { return v }
        var out = v
        out.place.place.city = h.town.name; out.place.cityFilled = true; out.place.place.region = h.town.region
        if h.town.region == nil { out.place.place.country = h.town.country }
        return out
    }

    /// "sci-park city" beside "harry o's, park city ut", "aud.ccm4v": the town over again, or tape gear.
    private static func isScrap(_ name: String, _ sure: Place) -> Bool {
        let w = words(name), town = words(sure.city ?? "")
        if w.contains(where: { $0.utf8.contains(where: \.isDigit) && $0.utf8.contains(where: \.isLetter) }) { return true }
        return !town.isEmpty && town.allSatisfy(w.contains) && w.allSatisfy { town.contains($0) || $0.utf8.count < 4 }
    }

    /// "Eugene, OR - WOW Hall??? not sure"
    private static func isDoubtful(_ l: String) -> Bool { let k = " " + foldKey(l) + " "; return l.contains("??") || l.contains(">") || [" or the ", " no way to tell ", " not sure ", " unsure ", " maybe ", " filler ", " not the "].contains { k.contains($0) } }

    private static func weight(_ h: RoomFinder.Hit) -> Double {
        switch h.backing {
        case .beside: h.isPlain ? h.length > 1 ? 2 : 1 : 2.5
        case .elsewhere: h.isPlain ? 0 : h.length > 1 ? 2 : 1.5
        case .alone: h.isPlain || !h.hasShows || h.length < 2 ? 0 : 1.5
        }
    }

    private static func place(_ h: RoomFinder.Hit) -> ParsedPlace {
        var p = ParsedPlace()
        p.place.venue = h.room; p.knownVenue = !h.isPlain; p.placed = h.backing == .beside
        if let t = h.townAsWritten { p.place.city = t.utf8.count < 5 ? h.town.name : presentable(t); p.knownCity = true; p.place.region = h.town.region; if h.town.region == nil { p.place.country = h.town.country } }
        // One room of that name anywhere
        else { p.place.city = h.town.name; p.cityFilled = true; p.place.region = h.town.region; if h.town.region == nil { p.place.country = h.town.country } }
        return p
    }
}
