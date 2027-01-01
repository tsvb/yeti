/// Cheap signs that a value was cut out of its line in the wrong place. They say nothing about what is right, only that somebody has to look.
extension Draft {
    static func doubtMalformed(_ drafts: [Draft]) {
        // "El Rey/Calexico 10-12-08": where the shelves are rooms, the next one is no band either.
        var rooms: [String: Set<String>] = [:]
        for d in drafts where key(d.show.place.value?.venue) != nil && key(d.show.place.value?.venue) == key(Grouping.dirName(d.shelf).1) { rooms[Grouping.dirName(d.shelf).0, default: []].insert(d.shelf) }
        for d in drafts { d.doubtMalformed(isOnRoomShelf: rooms[Grouping.dirName(d.shelf).0].map { !$0.subtracting([d.shelf]).isEmpty } ?? false) }
    }
    private var shelf: String { Grouping.dirName(unit.folder).0 }

    private func doubtMalformed(isOnRoomShelf: Bool) {
        func open(_ q: Question) { if !show.questions.contains(where: { $0.topic == q.topic }) { show.questions.append(q) } }
        if show.band.certainty > .unsure, let b = show.band.value, let name = Self.key(b) {
            if Self.key(show.place.value?.venue) == name || isOnRoomShelf && Self.key(Grouping.dirName(shelf).1) == name {
                show.band.certainty = .unsure
                if show.place.certainty > .unsure { show.place.certainty = .unsure }
                open(Question(.band, "Is “\(b)” who played, or where?", choices: [b]))
                open(Question(.venue, "Is “\(b)” where this show was, or who played?", choices: [b]))
            }
        }
        if show.place.certainty > .unsure, let v = show.place.value?.venue, Self.isCutOff(v) {
            show.place.certainty = .unsure
            open(Question(.venue, "“\(v)” may be only a part of the venue's name. Where was this show?", choices: [v]))
        }
        if show.place.certainty > .unsure, let p = show.place.value, let v = p.venue, Self.isNoRoom(v, band: show.band.value) {
            show.place.certainty = .unsure
            open(Question(.venue, "Is “\(v)” the venue's name, or is more than that in it?", choices: [v]))
        }
        // No town in Maine is called "Zoë".
        if show.place.certainty > .unsure, let p = show.place.value, let c = p.city, p.region.flatMap(Gazetteer.region)?.country == "USA", c.utf8.contains(where: { $0 > 127 }), !Self.isTown(c) {
            show.place.certainty = .unsure
            open(Question(.venue, "Where was this show?"))
        }
        var odd = show.tracks.indices.filter { i in show.tracks[i].title.certainty > .unsure && show.tracks[i].title.value.map(Self.isNumberOrMark) ?? false }
        // "Gesamt 45:17" under a list of start times
        if let t = show.tracks.last, show.tracks.count > 1, t.title.certainty > .unsure, let start = t.startSeconds, start > 0, let end = unit.files.first(where: { $0.path == t.file })?.seconds, start > end - 5 { odd.append(show.tracks.count - 1) }
        if let first = odd.first {
            for i in odd { show.tracks[i].title.certainty = .unsure }
            open(Question(.songs, "Is “\(show.tracks[first].title.value ?? "")” a song?"))
        }
    }

    private static func key(_ s: String?) -> String? { s.map { words($0).filter { $0 != "the" }.joined(separator: " ") }.flatMap { $0.isEmpty ? nil : $0 } }

    /// "10", "?? a slow one". Songs are called "1999" and "1949", so only a number that could count them.
    static func isNumberOrMark(_ t: String) -> Bool { t.hasPrefix("??") || (1...3).contains(t.utf8.count) && Int(t.utf8.last == 46 ? String(t.dropLast()) : t).map { $0 < 100 } ?? false }

    /// "Packed", "Najaar", "One Side", "Whelans, first gig back after everything", "Ann Lee in der Stadthalle": written where a room stands, and more or less than one.
    static func isNoRoom(_ venue: String, band: String?) -> Bool {
        if Gazetteer.venue(venue) != nil || !NameTables.rooms(key: Gazetteer.venueKey(venue)).isEmpty { return false }
        let raw = venue.split(separator: " ").map(String.init), w = words(venue)
        guard let first = w.first, let last = w.last else { return true }
        if w.allSatisfy({ noRoom.contains($0) || $0.utf8.allSatisfy(\.isDigit) && w.count > 1 }) { return true }
        if w.count == 1, kinds.contains(first) { return true }
        if w.count > 1, ["in", "and", "und", "et", "with", "mit", "avec", "con", "met", "og", "och", "same"].contains(first) || ["here", "there", "again", "yesterday", "tonight"].contains(last) { return true }
        // "uNK", "SAT": three letters that no list knows, and not written like a name
        if w.count == 1, first.utf8.count < 4, first.utf8.allSatisfy(\.isLetter), !(raw[0].first!.isUppercase && raw[0].dropFirst().allSatisfy(\.isLowercase)) { return true }
        if let c = raw.firstIndex(where: { $0.hasSuffix(",") }), c + 1 < raw.count, raw[c + 1].first?.isLowercase == true { return true }
        // "Ann Lee in der Stadthalle", "the Night Owls at Mill Chapel"
        if let i = raw.indices.dropFirst().first(where: { ["in", "im", "at", "w", "na", "dans", "au", "op"].contains(raw[$0]) }), i + 1 < raw.count {
            if let b = band, Facts.related(raw[..<i].joined(separator: " "), b) || Facts.related(b, raw[..<i].joined(separator: " ")) { return true }
            if Gazetteer.hasVenueWord(words(raw[(i + 1)...].joined(separator: " "))), !Gazetteer.hasVenueWord(words(raw[..<i].joined(separator: " "))) { return true }
        }
        // "Copper Café na Dlouhé": the street is no part of the name
        if let i = raw.indices.dropFirst().first(where: { ["na", "v", "ve", "przy", "ul.", "på", "aan"].contains(raw[$0]) }), i + 1 < raw.count, Gazetteer.hasVenueWord(words(raw[..<i].joined(separator: " "))) { return true }
        return false
    }
    private static let noRoom: Set<String> = [
        "spring", "summer", "autumn", "fall", "winter", "najaar", "voorjaar", "zomer", "herfst", "lente", "fruhjahr", "fruhling", "sommer", "herbst", "printemps", "ete", "automne", "hiver", "primavera", "verano", "otono", "invierno", "estate", "autunno", "inverno", "var", "sommar", "host", "vinter", "jaro", "leto", "podzim", "zima", "lato", "jesien", "wiosna",
        "tour", "packed", "crowded", "sold", "out", "full", "empty", "house", "one", "both", "side", "sides", "only", "outdoor", "outdoors", "indoors", "outside", "inside", "free", "gratis", "here", "there", "unk", "unknown", "unbekannt", "onbekend", "inconnu", "desconocido",
        "gig", "show", "concert", "live", "party", "private", "session", "night", "day", "weekend", "the", "a", "my", "our", "very", "first", "second", "last", "great", "good", "awesome", "amazing", "raining", "rain", "cold", "hot", "windy",
    ]
    private static let kinds: Set<String> = ["inn", "club", "hall", "theatre", "theater", "venue", "room", "bar", "pub", "stage", "tent"]

    // No word that a room's name begins with: "De Oosterpoort", "Zum Anker", "On Broadway"
    private static let before: Set<String> = ["at", "near", "from", "au", "aux", "im", "beim", "bei", "nel", "nella", "presso", "ao", "em", "op", "bij", "te", "w", "we", "pa", "ved", "hos", "ve", "в", "у", "на"]
    private static let behind: Set<String> = ["at", "near", "from", "of", "de", "du", "des", "d", "au", "aux", "a", "en", "di", "del", "della", "dello", "dei", "da", "do", "dos", "em", "von", "vom", "im", "am", "bei", "van", "te", "op", "bij", "w", "pa", "ved", "hos", "ve", "в", "у", "на"]
    static func isCutOff(_ venue: String) -> Bool {
        let w = venue.split(separator: " ").map { foldKey(String($0)) }
        guard w.count > 1, let first = w.first, let last = w.last else { return false }
        return before.contains(first) || behind.contains(last)
    }
}
