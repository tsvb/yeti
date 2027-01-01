/// Where two of a show's own sources don't agree, or a name is nobody's we know. Whatever the table says, these only open a question.
extension Draft {
    func lookTwice() {
        doubtCode()
        doubtPlace()
    }

    /// "Artist: Harbor Choir" in this show's note, and another band read out of "hlb1977-05-08": a label beats a code.
    private func doubtCode() {
        guard let b = show.band.value, show.band.evidence.allSatisfy({ ["folder name", "file names", "folder names", "your other folders", "tags"].contains($0) }), show.band.evidence != ["tags"],
              let last = splitPath(unit.folder).last, !last.utf8.contains(32), let t = texts.first, !t.isGeneral, let page = unit.texts.first(where: { $0.path == t.path }),
              let said = Self.labelled(splitLines(String(decoding: Bytes(page.string.utf8.prefix(3000)), as: UTF8.self))) else { return }
        // "Artist: Wilco with Nels Cline" says the same.
        if Facts.related(said, b) || Facts.related(b, said) || (" " + foldKey(said) + " ").contains(" " + Gazetteer.bandKey(b) + " ") || Gazetteer.isLetters(b, for: said) || Gazetteer.isLetters(said, for: b) { return }
        show.band = Finding(Gazetteer.band(said)?.name ?? said, .unsure, evidence: [t.label])
        ask(.band, "The notes say “\(said)”, and the folder's name looks like “\(b)”. Who played?", [said, b])
    }

    /// What one line calls the artist: "Artist/Band: …", "[Artist] …", "Artist | …". nil when two such lines differ.
    static func labelled(_ lines: [String]) -> String? {
        var said: [String] = []
        for l in lines.prefix(60) where l.utf8.count < 120 {
            let b = Bytes(l.utf8)
            guard let i = b.indices.first(where: { [58, 61, 124, 93, 9].contains(b[$0]) && $0 > 0 }) else { continue }
            let label = words(string(Bytes(b[..<i]))).filter { $0 != "s" && $0 != "name" }, value = trim(string(Bytes(b[(i + 1)...])), " \t:=|-.\"*")
            guard !label.isEmpty, label.count < 3, label.allSatisfy(["artist", "artists", "band", "bands", "act", "performer", "group"].contains),
                  value.utf8.contains(where: \.isLetter), words(value).count < 7, !["various", "various artists", "unknown", "unknown artist"].contains(foldKey(value)) else { continue }
            if !said.contains(where: { foldKey($0) == foldKey(value) }) { said.append(value) }
        }
        return said.count == 1 ? said[0] : nil
    }

    /// Two nights of one band in the same room, side by side, and only one page says which town that is.
    static func borrowTowns(_ drafts: [Draft]) {
        func shelf(_ d: Draft) -> String { Grouping.dirName(d.unit.folder).0 }
        let open = drafts.filter { d in
            d.show.place.certainty == .unsure && d.show.band.certainty > .unsure && d.show.place.value.map { $0.venue != nil && $0.city == nil && $0.region == nil && $0.country == nil } ?? false
                && !shelf(d).isEmpty && d.show.questions.allSatisfy { q in q.topic != .venue || q.choices.allSatisfy { PlaceResolver.sameVenue($0, d.show.place.value!.venue!) } }
        }
        if open.isEmpty { return }
        let notes: Set<String> = ["text file", "cue sheet"]
        for d in open {
            let room = d.show.place.value!.venue!, band = d.show.band.value ?? ""
            let beside = drafts.filter { o in
                o !== d && shelf(o) == shelf(d) && o.show.place.certainty > .unsure && !notes.isDisjoint(with: o.show.place.evidence) && Facts.related(o.show.band.value ?? "", band)
                    && o.show.place.value?.venue.map { Gazetteer.venueKey($0) == Gazetteer.venueKey(room) } ?? false
            }.compactMap(\.show.place.value).filter { $0.city.map(isTown) ?? false }
            guard let p = beside.first, beside.allSatisfy({ PlaceResolver.sameCity($0.city!, p.city!) && $0.region == p.region }) else { continue }
            d.show.place = Finding(Place(venue: room, city: p.city, region: p.region, country: p.country), .likely, evidence: d.show.place.evidence + ["the notes of the show beside it"])
            d.show.questions.removeAll { $0.topic == .venue }
        }
    }

    /// "Alder Hall, Fenwick, OR", for a question.
    static func written(_ p: Place) -> String { [p.venue, p.city, p.city == nil ? nil : p.region ?? p.country].compactMap(\.self).joined(separator: ", ") }

    private func doubtPlace() {
        guard show.place.certainty > .unsure, let p = show.place.value else { return }
        // The folder and the album each name a place, and nothing else says which it was.
        if let a = own?.place, let b = album?.place, !show.place.evidence.contains(where: { $0 == "text file" || $0 == "cue sheet" }), Self.isElsewhere(a, b) {
            show.place.certainty = .unsure
            return ask(.venue, "The folder says “\(Self.written(a.place))”, and the album says “\(Self.written(b.place))”. Where was this show?", [Self.written(a.place), Self.written(b.place)])
        }
        // "Midnight Parade" in the album and nowhere a hall of that name: what somebody called the recording.
        if let v = p.venue, isTitle(v) {
            show.place.certainty = .unsure
            return ask(.venue, "Is “\(v)” a venue, or the name of this recording?", [v])
        }
        // "Mariaville, NY" is written the way towns are.
        if let c = p.city, p.region.flatMap(Gazetteer.region) == nil, p.country == nil, !Self.isTown(c) {
            show.place.certainty = .unsure
            ask(.venue, "“\(c)” isn't a town this app knows. Was this show at “\(Self.written(p))”?", [Self.written(p)])
        }
    }

    /// "This was the 2nd show of the evening." Not "the second show of the night is lost", nor "second show of the tour".
    static func showTold(_ lines: [String]) -> String? {
        var said = Set<String>()
        for l in lines.prefix(60) where l.utf8.count < 200 {
            for part in splitOn(". ", l) {
                let w = words(part)
                guard let i = w.indices.first(where: { $0 > 0 && w[$0] == "show" }), let day = ["second": "late", "2nd": "late", "late": "late", "first": "early", "1st": "early", "early": "early"][w[i - 1]] else { continue }
                let after = Array(w[(i + 1)...]), before = w[..<(i - 1)]
                let isOfNight = after.count > 1 && ["of", "that", "this"].contains(after[0]) && after.prefix(4).contains { ["night", "evening", "day", "two"].contains($0) }
                let isThis = before.count > 1 && ["this", "its", "it"].contains(w[0]) && ["is", "was", "s", "the"].contains(w[1]) && !(after.first == "of" && !isOfNight)
                if !isOfNight && !isThis || w.contains(where: otherShow.contains) { continue }
                said.insert(day)
            }
        }
        return said.count == 1 ? said.first : nil
    }
    /// Words that speak of the show that isn't here
    private static let otherShow: Set<String> = ["not", "isn", "wasn", "no", "missing", "lost", "other", "also", "circulates", "survive", "survives", "survived", "need", "looking", "wanted", "before", "after", "left", "missed", "skipped", "if", "maybe", "or", "and", "both", "tour", "run", "from"]

    private func ask(_ topic: Question.Topic, _ text: String, _ choices: [String]) {
        show.questions.removeAll { $0.topic == topic }
        show.questions.append(Question(topic, text, choices: choices))
    }

    private static func isElsewhere(_ a: ParsedPlace, _ b: ParsedPlace) -> Bool {
        if let x = a.place.city, let y = b.place.city, a.knownCity, b.knownCity, !a.cityFilled, !b.cityFilled { return !PlaceResolver.sameCity(x, y) && !PlaceResolver.sameArea(x, y) }
        if let x = a.place.venue, let y = b.place.venue, a.knownVenue, b.knownVenue { return !PlaceResolver.sameVenue(x, y) }
        return false
    }

    static func isTown(_ c: String) -> Bool {
        Gazetteer.isCity(c) || Gazetteer.isShortCity(c) || Gazetteer.isNeighborhood(c) || Gazetteer.foreignCountry(c) != nil
            || !NameTables.townIDs(key: foldKey(c)).isEmpty || !NameTables.townIDs(key: foldKey(Gazetteer.cityName(c))).isEmpty
    }

    /// The album says this and nothing more, but for who and when, and no list of rooms has it.
    private func isTitle(_ room: String) -> Bool {
        guard let a = tags.album, Gazetteer.venue(room) == nil, !Gazetteer.isRoom(room), !Gazetteer.hasVenueWord(words(room)), NameTables.rooms(key: Gazetteer.venueKey(room)).isEmpty else { return false }
        func plain(_ s: String) -> [String] {
            var b = Bytes(s.utf8)
            for h in DateScanner.scan(s).reversed() { b.replaceSubrange(h.range, with: [32]) }
            let who = Set(words(show.band.value ?? ""))
            return words(string(b)).filter { !who.contains($0) && !["live", "at", "the", "in"].contains($0) }
        }
        let w = plain(room)
        return !w.isEmpty && plain(a) == w
    }
}
