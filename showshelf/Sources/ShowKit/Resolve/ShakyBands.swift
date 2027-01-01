/// Signs that the band's name was cut short, runs on into something else, or is no band's at all.
extension Draft {
    func doubtBand() {
        guard show.band.certainty > .unsure, let band = show.band.value else { return }
        let heads = unit.texts.filter { t in !t.isSidecar && texts.contains { $0.path == t.path && !$0.isGeneral } }.map { Self.head($0.string) }
        // On a page with two acts, the one over this show's day
        if let d = show.date.value {
            for t in unit.texts where !t.isSidecar {
                let acts = Self.headedActs(t.string), mine = acts.filter { $0.dates.contains(d) }
                guard acts.count > 1, mine.count == 1, !Facts.related(mine[0].name, band), !Facts.related(band, mine[0].name) else { continue }
                show.band.certainty = .unsure
                show.questions.removeAll { $0.topic == .band }
                show.questions.append(Question(.band, "Is this \(mine[0].name) or \(band)?", choices: [mine[0].name, band]))
                return
            }
        }
        guard let q = Self.doubt(band, folder: splitPath(unit.folder).last ?? "", heads: heads) else { return }
        show.band.certainty = .unsure
        show.questions.removeAll { $0.topic == .band }
        show.questions.append(q)
    }

    private static func head(_ s: String) -> [String] {
        Array(splitLines(String(decoding: Bytes(s.utf8.prefix(1500)), as: UTF8.self)).lazy.map { trim($0) }.filter { !words($0).isEmpty }.prefix(3))
    }

    static func doubt(_ band: String, folder: String, heads: [[String]]) -> Question? {
        let name = words(band).filter { $0 != "the" }
        guard !name.isEmpty else { return nil }
        let isKnown = Gazetteer.band(band) != nil
        if name.allSatisfy(noBand.contains) { return Question(.band, "Is “\(band)” a band, or only a word about these files?", choices: [band]) }
        if !isKnown, runsOn(band) { return Question(.band, "Is “\(band)” the band's name, or is more than that in it?", choices: [band]) }
        for h in heads {
            let first = h[0], pieces = splitOn(",", first).map { trim($0) }, lead = words(pieces[0]).filter { $0 != "the" }
            // "COPPER INN, LEEDS": a room and its town
            if lead.starts(with: name), lead.count <= name.count + 1, pieces.count > 1, lead.count == 1 || lead.count > name.count && Gazetteer.hasVenueWord([lead.last!]),
               case let town = trim(splitOn(".", pieces[1])[0]), Gazetteer.isCity(town), !isKnown || lead.count > name.count {
                let isAlone = h.dropFirst().allSatisfy { DateScanner.scan(Bytes($0.utf8)).isEmpty && PlaceParser.parse($0).strength < 3 }
                if isAlone { return Question(.band, "Is “\(band)” who played, or where?", choices: [band]) }
            }
            // "soft ladder, mill hall" where only "Soft" was taken for the band
            if let longer = longer(pieces[0], than: name, isKnown: isKnown) { return Question(.band, "Is this \(longer) or \(band)?", choices: [longer, band]) }
        }
        // "primos" is hardly Primus.
        if isKnown, name.count == 1, name[0].utf8.count < 7 {
            let said = ([folder] + heads.flatMap { $0 }).flatMap(words)
            if !said.contains(name[0]), !said.contains(where: { $0.hasPrefix(name[0]) }), let near = said.first(where: { $0.utf8.count > 3 && Facts.editDistance($0, name[0], limit: 1) == 1 }) {
                return Question(.band, "Is “\(near)” here \(band)?", choices: [band])
            }
        }
        let bare = trim(splitOn(" - ", folder)[0])
        if let longer = longer(bare, than: name, isKnown: isKnown), heads.isEmpty || heads.contains(where: { $0.contains { foldKey($0).contains(foldKey(longer)) } }) { return Question(.band, "Is this \(longer) or \(band)?", choices: [longer, band]) }
        return nil
    }

    /// The whole of a short heading that holds the name and more letters or words of the same kind
    private static func longer(_ heading: String, than name: [String], isKnown: Bool) -> String? {
        let w = words(heading), k = w.filter { $0 != "the" }
        guard k.count > name.count || !isKnown && k.count == name.count, k.count <= name.count + 2, k.count < 7, k != name, !heading.utf8.contains(where: \.isDigit), !heading.contains(" - "), !heading.contains(where: { "/@:([\"+&".contains($0) }) else { return nil }
        guard let at = (0...(k.count - name.count)).first(where: { i in
            // "Ekersund" in "EKERSUNDS STORBAND"
            zip(name, k[i...]).enumerated().allSatisfy { n, p in p.0 == p.1 || n == name.count - 1 && !isKnown && p.1 == p.0 + "s" }
        }) else { return nil }
        let more = k[..<at] + k[(at + name.count)...]
        guard !more.isEmpty, more.allSatisfy({ !beside.contains($0) && !Gazetteer.isCity($0) && !Gazetteer.hasVenueWord([$0]) && DateScanner.monthNumber($0) == nil }) else { return nil }
        // "Bill Evans Trio" is Bill Evans; "Sun City Girls" isn't Sun City.
        if isKnown { return Gazetteer.band(heading).map { Gazetteer.bandKey($0.name) != Gazetteer.bandKey(Gazetteer.band(name.joined(separator: " "))?.name ?? "") } == true ? heading : nil }
        return heading
    }

    /// "Grocery Boy!! Basement", "Forró do Porto ao vivo", "Ann Lee's Winter Songs"
    private static func runsOn(_ band: String) -> Bool {
        let k = foldKey(band), b = Bytes(band.utf8)
        if [" ao vivo", " en vivo", " en directo", " en direct", " dal vivo", " in concerto", " en concert", " in concert", " im konzert", " na zywo", " na koncerte", " zive", " elaven", " live"].contains(where: k.hasSuffix) { return true }
        if let i = find("!!", in: b), b[i...].contains(where: \.isLetter) { return true }
        for mark in ["'s ", "’s "] { if let i = find(mark, in: b), i > 0, words(string(b[..<i])).count == 2, words(string(b[(i + mark.utf8.count)...])).count > 2 { return true } }
        return false
    }

    /// Words that stand beside a band's name and are no part of it
    private static let beside: Set<String> = [
        "live", "at", "in", "on", "from", "with", "and", "feat", "featuring", "vs", "plus", "w", "by", "presents", "show", "shows", "set", "sets", "setlist", "list", "tour", "concert", "konzert", "concerto", "concierto", "gig", "gigs", "night", "early", "late", "acoustic", "solo", "duo", "unplugged", "band", "und", "et", "y", "e", "i", "og", "och", "en", "a", "an", "of", "de", "am", "im", "op",
        "tape", "tapes", "cd", "disc", "disk", "disco", "master", "aud", "sbd", "fm", "dat", "flac", "mp3", "shn", "wav", "bootleg", "rec", "recording", "recorded", "opname", "aufnahme", "complete", "full", "part", "vol", "volume", "encore", "soundcheck", "rehearsal", "demo", "demos", "session", "sessions", "radio", "tv", "remaster", "remastered", "matrix", "upgrade", "new", "best", "collection", "spring", "summer", "fall", "autumn", "winter", "songs", "tracks", "festival", "fest", "benefit", "party", "wedding", "secret", "surprise", "reunion", "unknown", "maybe", "says", "playing", "opening", "opener", "support", "headliner", "day", "usa", "uk", "us", "ca", "ny", "stereo", "mono", "incomplete", "info", "notes", "again",
    ]
    private static let noBand: Set<String> = [
        "notes", "note", "notas", "nota", "notizen", "notities", "noter", "notatki", "setlist", "setlists", "audio", "recording", "recordings", "recorder", "voice", "memo", "memos", "files", "file", "exported", "export", "untitled", "unnamed", "misc", "various", "stuff", "backup", "download", "downloads", "desktop", "concert", "concerts", "konzert", "concierto", "concerto", "show", "shows", "gig", "gigs", "live", "music", "musica", "musik", "info", "readme", "festival", "nxne", "sxsw", "cmj", "matinee", "soundcheck", "tape", "tapes", "photos", "video", "videos", "zoom", "new", "folder", "my", "our", "old",
    ]
}
