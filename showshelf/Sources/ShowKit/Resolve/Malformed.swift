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

    // No word that a room's name begins with: "De Oosterpoort", "Zum Anker", "On Broadway"
    private static let before: Set<String> = ["at", "near", "from", "au", "aux", "im", "beim", "bei", "nel", "nella", "presso", "ao", "em", "op", "bij", "te", "w", "we", "pa", "ved", "hos", "ve", "в", "у", "на"]
    private static let behind: Set<String> = ["at", "near", "from", "of", "de", "du", "des", "d", "au", "aux", "a", "en", "di", "del", "della", "dello", "dei", "da", "do", "dos", "em", "von", "vom", "im", "am", "bei", "van", "te", "op", "bij", "w", "pa", "ved", "hos", "ve", "в", "у", "на"]
    static func isCutOff(_ venue: String) -> Bool {
        let w = venue.split(separator: " ").map { foldKey(String($0)) }
        guard w.count > 1, let first = w.first, let last = w.last else { return false }
        return before.contains(first) || behind.contains(last)
    }
}
