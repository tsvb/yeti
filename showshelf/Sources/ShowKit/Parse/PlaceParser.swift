struct ParsedPlace: Sendable {
    var place = Place()
    var knownVenue = false, venueWord = false, knownCity = false
    /// The writer wasn't sure: "Mountain Park?? unsure".
    var hedged = false
    /// City came from the room's name, not from what was written.
    var cityFilled = false
    /// The room's name stands on its own beside a town or state, so it needn't look like a room.
    var placed = false
    /// "some club near Tulsa": the writer says there was a room and that nobody knows its name. No other word may stand in for it.
    var unknownRoom = false
    /// How much this looks like a place rather than any other words.
    var strength: Int {
        (knownVenue ? 3 : 0) + (venueWord ? 2 : 0) + (knownCity ? 2 : 0) + (place.region != nil && !cityFilled ? 2 : 0) + (place.country != nil && !cityFilled ? 1 : 0)
    }
}

/// Reads room, town, state and country out of one line, in whatever order they were written.
enum PlaceParser {
    static func parse(_ raw: String) -> ParsedPlace {
        var s = trim(tidy(raw.utf8.count > 400 ? string(raw.utf8.prefix(400)) : raw), ",;-.|:@!")
        s = withoutCutEnd(withoutLeadIn(oneSentence(s)))
        if let p = corrected(s) { return p }
        if let p = hedge(s) { return p }
        if let p = vague(s) { return p }
        s = NameParser.withoutGear(s)
        if s.lowercased().hasPrefix("somewhere in "), let r = Gazetteer.region(String(s.dropFirst(13))) {
            var out = ParsedPlace(); out.place.region = r.code; return out
        }
        // "Venue Fox Theatre": the colon got lost
        for m in ["venue ", "location ", "place "] where s.lowercased().hasPrefix(m) {
            let rest = trim(String(s.dropFirst(m.count)), ":-= "), room = splitOn(",", rest)[0]
            if rest.utf8.first?.isUpper == true, Gazetteer.venue(room) != nil || words(room).count > 1 && Gazetteer.hasVenueWord(words(room)), Gazetteer.venue(splitOn(",", s)[0]) == nil { s = rest }
        }
        if !s.utf8.contains(44), find(" - ", in: Bytes(s.utf8)) == nil, let p = station(s) { return p }
        // "Pier 48; City: Seattle, WA"
        if s.utf8.contains(58) {
            s = splitOn(";", s).flatMap { splitOn(",", $0) }.map { p in
                let t = trim(p), at = splitOn(":", t)
                return at.count == 2 && ["venue", "city", "location"].contains(ShowTextParser.labelKind(at[0])) ? trim(at[1]) : t
            }.filter { !$0.isEmpty }.joined(separator: ", ")
        }
        var parts = pieces(s)
        // "Phish-The Fillmore-San Francisco"
        if !parts.isEmpty, parts[0].text.utf8.contains(45), !parts[0].isWhere, Gazetteer.venue(parts[0].text) == nil {
            let bits = splitOn("-", parts[0].text).map { Part(trim($0)) }
            if bits.count > 1, bits.contains(where: \.isCity), let v = bits.first(where: { !$0.isCity && Gazetteer.venue($0.text) != nil }) ?? (bits.count > 2 ? bits.first(where: { !$0.isCity && Gazetteer.hasVenueWord($0.keys) }) : nil) {
                parts = bits.filter { $0.isWhere || $0.text == v.text } + parts.dropFirst()
            }
        }
        // "John Peel Session, BBC Maida Vale Studios": the session isn't the room
        if parts.count > 1 { let k = parts.filter { !isSession($0.text) }; if !k.isEmpty { parts = k } }
        // "zwei lange Improvisationen, ohne Titel": a remark starts small where names around it don't
        func named(_ p: Part) -> Bool {
            if p.isWhere { return false }
            let w = p.text.split(separator: " ").map(String.init), n = w.count > 1 && Gazetteer.isRegionCode(w[w.count - 1]) ? w.count - 1 : w.count
            return !Gazetteer.isCity(w[..<n].joined(separator: " ")) && p.text.utf8.contains(where: \.isUpper)
        }
        // "recital gratuito en La Rural": the room comes after the remark
        for i in parts.indices where parts[i].text.utf8.first?.isLower == true && parts[i].keys.count > 2 && !parts[i].isWhere && !parts[i].isVenueLike {
            for m in [" en ", " at ", " im ", " in the ", " au ", " na ", " no "] {
                if let at = find(m, in: Bytes(parts[i].text.utf8)), let c = parts[i].text.utf8.dropFirst(at + m.utf8.count).first, c.isUpper { parts[i] = Part(string(parts[i].text.utf8.dropFirst(at + m.utf8.count)), bracketed: parts[i].bracketed); break }
            }
        }
        if parts.contains(where: named) {
            // and once somebody is talking, only a place still counts
            if let i = parts.firstIndex(where: isRemark) { parts = parts[..<i] + parts[i...].filter { $0.isWhere || $0.isVenueLike } }
        }
        // "Night Owls (Paradiso, Amsterdam, Holland)": the title of a bootleg, then the place
        let inside = parts.filter(\.bracketed), outside = parts.filter { !$0.bracketed }
        if inside.count > 1, inside.contains(where: \.isCity), inside.contains(where: { !$0.isWhere && ($0.isVenueLike || inside.count > 2) }), !outside.contains(where: { $0.isWhere || Gazetteer.venue($0.text) != nil }) { parts = inside.map { Part($0.text) } }
        splitStateSlash(&parts)
        // "Desperados, L.A. Freeway, Texas, Rita Ballou, Homegrown Tomatoes": names go on behind the state, so it is part of a list of songs.
        if parts.count > 4, let i = parts.firstIndex(where: { Gazetteer.region($0.text) != nil }), i > 1, !parts.contains(where: { $0.isCity || $0.bracketed || $0.isVenueLike }), parts[(i + 1)...].count(where: { $0.keys.count > 1 && !$0.isWhere && $0.text.utf8.first?.isUpper == true }) > 1 { return ParsedPlace() }
        // "Asheville, NC The Orange Peel": the comma that isn't there
        for i in parts.indices.dropFirst() where parts[i - 1].isCity {
            let w = parts[i].text.split(separator: " ").map(String.init)
            if w.count > 1, Gazetteer.isRegionCode(w[0]), w[1].utf8.contains(where: \.isLetter) { parts[i] = Part(w[0]); parts.insert(Part(w.dropFirst().joined(separator: " ")), at: i + 1); break }
        }
        guard !parts.isEmpty else { return ParsedPlace() }

        var out = ParsedPlace()
        takeCountry(&parts, &out)
        if parts.count == 1, let (city, region, venue) = townFirst(parts[0].text) {
            // "telluride CO sheridan opera house"
            out.place.city = city; out.place.region = region; out.knownCity = Gazetteer.isCity(city)
            parts = [Part(venue)]
        } else {
            takeBrazilState(&parts, &out)
            let anchor = out.place.region == nil ? takeRegion(&parts, &out) : nil
            takeCity(&parts, anchor, &out)
        }
        takeVenue(parts, &out)
        settle(&out)
        return out
    }

    private static let articles: Set<String> = ["the", "le", "la", "les", "el", "los", "las", "il", "lo", "de", "den", "der", "die", "das", "het", "o", "a", "os", "as", "al", "au", "im", "in", "at", "van", "von"]
    private static func isRemark(_ p: Part) -> Bool {
        guard let c = p.text.utf8.first, c.isLower, p.keys.count > 2, !p.isWhere, !p.isVenueLike else { return false }
        return (!articles.contains(p.keys[0]) || p.keys.count > 5) && !p.keys.contains { Gazetteer.hasVenueWord([$0]) }
    }

    /// The room everyone knows at the end of a longer phrase: "SKB 1998 Great American Music Hall", "97 Calvin Theatre".
    /// Two words will do only when what stands before them can't be part of a name.
    static func roomInside(_ s: String, city: String?) -> String? {
        let w = s.split(separator: " ").map(String.init)
        guard w.count > 2, w.count < 12, Gazetteer.venue(s) == nil else { return nil }
        for i in 1..<(w.count - 1) {
            let tail = w[i...].joined(separator: " "), before = w[i - 1]
            guard let v = Gazetteer.venue(tail), let last = words(tail).last, Gazetteer.hasVenueWord([last]) else { continue }
            if let c = city, let home = v.place.city, !PlaceResolver.sameCity(c, home) { continue }
            if ["of", "at", "and", "new", "old", "little", "the"].contains(foldKey(before)) && w.count - i < 3 { return nil }
            let shouts = before.utf8.count > 3 && before.utf8.allSatisfy(\.isUpper) && tail.utf8.contains(where: \.isLower)
            if w.count - i >= 3 || shouts || before.utf8.allSatisfy({ $0.isDigit || $0 == 39 }) { return tail }
        }
        return nil
    }

    /// Tags stop after thirty letters: "Atlanta, GA Febr", "Chapel Hill, NC 22", "Athens GA 1". What follows the state is the start of a date.
    private static func withoutCutEnd(_ s: String) -> String {
        let w = s.split(separator: " ").map(String.init)
        // "Pembroke Pines F"
        if w.count > 1, let z = w.last, z.utf8.count == 1, z.utf8.first!.isUpper, s.utf8.contains(44), let c = splitOn(",", s).last.map({ trim($0) }), Gazetteer.isCity(c.split(separator: " ").dropLast().joined(separator: " ")), countryLetters[z] == nil || Gazetteer.foreignCountry(c.split(separator: " ").dropLast().joined(separator: " ")) == nil { return trim(w.dropLast().joined(separator: " "), ",-") }
        guard w.count > 2, let z = w.last, Gazetteer.isRegionCode(trim(w[w.count - 2], ",.")), z.utf8.count < 10 else { return s }
        // "BURN ME 4" is no town in Maine.
        guard s.utf8.contains(44) || Gazetteer.isCity(w[w.count - 3]) || w.count > 3 && Gazetteer.isCity(w[(w.count - 4)...(w.count - 3)].joined(separator: " ")) else { return s }
        let k = foldKey(z), day = z.utf8.contains(where: \.isDigit) && z.utf8.allSatisfy { $0.isDigit || [45, 46, 47].contains($0) } && z.utf8.count != 5
        guard day || k.utf8.count > 2 && monthWords.contains(where: { $0.utf8.count > 4 && $0.hasPrefix(k) }) else { return s }
        return trim(w.dropLast().joined(separator: " "), ",-")
    }

    /// Words beside a room that say who, when or which seat: "Trio, Kaufleuten", "Terminal 5, October run", "Hara Arena, Row 9"
    private static func isBeside(_ p: Part) -> Bool {
        guard let z = p.keys.last, Gazetteer.venue(p.text) == nil else { return false }
        if p.keys.count == 1 { return ["trio", "quartet", "quintet", "sextet", "band", "friends", "besetzung", "aftershow", "afterparty", "lineup", "run", "solo", "guests"].contains(z) || ["le", "la", "el", "the", "den", "der", "am"].contains(z) || p.text.utf8.allSatisfy { !$0.isLetter && $0 < 128 } }
        if p.keys.count < 4, ["run", "residency", "tape", "tapes"].contains(z) || ["row", "section", "seat", "balcony"].contains(p.keys[0]) { return true }
        // "30 X", "Valentine's Day 87"
        return p.keys.count == 2 && isNumber(p.keys[0]) && ["i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x", "xi", "xii"].contains(z) || p.keys.contains("day") && !Gazetteer.hasVenueWord(p.keys) && z.utf8.allSatisfy { $0.isDigit }
    }

    // MARK: Pieces

    struct Part {
        var text: String, bracketed = false
        var keys: [String]
        init(_ t: String, bracketed: Bool = false) { text = t; self.bracketed = bracketed; keys = words(t) }
        var isVenueLike: Bool { text.lowercased().hasSuffix("open air") || Gazetteer.hasVenueWord(keys) || Gazetteer.venue(text) != nil }
        var isCity: Bool { Gazetteer.isCity(text) }
        var isWhere: Bool { isCity || Gazetteer.region(text) != nil || Gazetteer.country(text) != nil }
    }

    private static let leadIns = ["en concierto en ", "en vivo en el ", "en directo en el ", "en concert a ", "en concert à ", "en public a ", "en public à ", "live i ", "live på ", "live in de ", "live à ", "live au ", "ao vivo no ", "ao vivo nos ", "ao vivo em ", "ao vivo na ", "en vivo en ", "en directo en ", "live im ", "live in der ", "live aus ", "dal vivo a ", "recorded live at ", "recorded live in ", "recorded live from ", "live in concert at ", "in concert at ", "recorded at ", "recorded in ", "live at ", "live from ", "live in ", "live on ", "live @ ",
        "upstairs at ", "downstairs at ", "livestream from ", "live stream from ", "webcast from ", "live webcast from ", "broadcast from ", "live broadcast from ", "fm broadcast from ", "simulcast from ", "it was the ", "it was ", "it's from the ", "it's from ", "this is from the ", "this is from ", "this was the ", "this was ", "we were at the ", "i was at the ", "i saw them at the ", "saw them at the ", "venue: ", "location: ", "place: ", "於:", "於：", "於 ", "会場:", "会場：", "場所:", "場所：", "from ", "at ", "@ ", "@", "ao vivo ", "en vivo ", "en directo ", "en concierto ", "en concert "]
    /// "Grace St basement, Richmond VA. Four bands, one light bulb": the place ends with its sentence, unless the stop marks an abbreviation.
    /// "Got you. MSG, I came in late": of several sentences, the one that names a room or a town
    private static func oneSentence(_ s: String) -> String {
        let b = Bytes(s.utf8)
        guard b.count > 12, b.count < 400, Gazetteer.venue(s) == nil else { return s }
        var from = 0, bits: [String] = []
        for i in b.indices where i + 2 < b.count && b[i + 1] == 32 && (b[i] == 46 || b[i] == 33 || b[i] == 63) {
            let word = Bytes(b[from..<i].split(whereSeparator: { $0 == 32 || $0 == 44 }).last ?? [])
            // "St. Paul", "Swing Aud. San Bernardino", "N. Y."
            guard b[i] != 46 || ["yes", "no", "nope", "ok"].contains(string(word).lowercased()) || word.count > 5 || word.count > 2 && word.allSatisfy(\.isLower) && !["feat", "nr", "vs", "bei"].contains(string(word)), word.count < 5 || !["theat", "audit", "univ"].contains(string(word).lowercased()) else { continue }
            bits.append(trim(string(Bytes(b[from..<i])))); from = i + 2
        }
        guard !bits.isEmpty else { return s }
        bits.append(trim(string(Bytes(b[from...])), " ."))
        // How much of a place it is: a room we know, then a town, then a word for a room
        func rank(_ t: String) -> Int {
            let c = splitOn(",", t).map { trim($0) }
            guard c.contains(where: { !$0.isEmpty }), !words(t).contains(where: { chatWords.contains($0) }) else { return 0 }
            return c.contains { Gazetteer.venue($0) != nil } ? 3 : c.contains { Gazetteer.isCity($0) } ? 2 : words(t).count < 9 && Gazetteer.hasVenueWord(words(t)) ? 1 : 0
        }
        let r = bits.map(rank), top = r.max()!
        // One place spread over two sentences stays whole.
        guard top > 0, r.count(where: { $0 > 0 }) == 1, let best = r.firstIndex(of: top) else { return s }
        return bits.indices.contains { i in i != best && bits[i].split(separator: " ").contains { $0.utf8.first!.isUpper && $0.utf8.count > 3 && Gazetteer.isCity(String($0)) } } ? s : bits[best]
    }
    private static func firstSentence(_ s: String) -> String {
        let b = Bytes(s.utf8)
        for i in b.indices where b[i] == 46 && i + 1 < b.count && b[i + 1] == 32 && i > 8 {
            let word = b[..<i].split(whereSeparator: { $0 == 32 || $0 == 44 }).last ?? []
            let year = word.count == 4 && word.allSatisfy(\.isDigit), state = word.count == 2 && word.allSatisfy(\.isUpper)
            guard year || state || word.count > 5 && word.allSatisfy(\.isLetter), string(b[(i + 2)...]).split(separator: " ").count > 2 else { continue }
            let head = string(b[..<i])
            if Gazetteer.isRegionCode(string(Bytes(word))) || Gazetteer.isCity(string(Bytes(word))) || year { return head }
        }
        return s
    }
    private static func withoutLeadIn(_ s: String) -> String {
        var s = s
        // "n1 = Pilot Light, Knoxville TN": the taper's own code for the night
        if let i = find("= ", in: Bytes(s.utf8.prefix(8))), i > 0 { s = trim(string(s.utf8.dropFirst(i + 2))) }
        s = firstSentence(s)
        for _ in 0..<2 {
            let l = Bytes(s.utf8.prefix(24)).map(\.lower)
            guard let hit = leadIns.first(where: { s.utf8.count > $0.utf8.count && l.starts(with: Bytes($0.utf8)) }) else { break }
            s = trim(string(s.utf8.dropFirst(hit.utf8.count)))
        }
        // "Live Copper Room", but "Live Oak Theater" and "Live Music Hall" are called that.
        let w = words(splitOn(",", s)[0])
        if w.count > 2, w[0] == "live", !["oak", "oaks", "music", "wire", "aid", "earth", "house", "nation", "lounge", "arts", "bait", "spot", "life", "and", "stock", "art"].contains(w[1]), Gazetteer.venue(splitOn(",", s)[0]) == nil, s.utf8.dropFirst(4).first == 32 {
            let rest = trim(string(s.utf8.dropFirst(5)), " -:")
            if Gazetteer.hasVenueWord(words(splitOn(",", rest)[0])) || Gazetteer.venue(splitOn(",", rest)[0]) != nil { s = rest }
        }
        return s
    }

    /// Commas, slashes, dashes and brackets, cut and cleaned of everything that is about the tape or the night.
    private static func pieces(_ s: String) -> [Part] {
        var out: [Part] = []
        for (text, bracketed) in cut(s) {
            // "Live in Ohio", "somewhere in Ohio"
            let t = clean(text)
            if !t.isEmpty { out.append(Part(t, bracketed: bracketed)) }
        }
        // "Lisdoonvarna, Co. Clare": a county is neither the town nor the room.
        out.removeAll(where: isCounty)
        return Array(out.prefix(12))
    }
    private static func isCounty(_ p: Part) -> Bool {
        p.keys.count == 2 && ["co", "county"].contains(p.keys[0]) && ["clare", "cork", "kerry", "galway", "mayo", "sligo", "donegal", "dublin", "wicklow", "wexford", "waterford", "kilkenny", "tipperary", "limerick", "kildare", "meath", "westmeath", "louth", "antrim", "down", "armagh",
            "derry", "londonderry", "tyrone", "fermanagh", "cavan", "monaghan", "longford", "leitrim", "roscommon", "offaly", "laois", "carlow", "durham"].contains(p.keys[1])
    }

    static func split(_ s: String) -> [String] { cut(s).map(\.0) }

    private static let dotted: Set<String> = ["univ", "blvd", "conv", "perf", "amph", "audi", "mount", "saint", "fort", "park", "rock"]
    private static func cut(_ s: String) -> [(String, Bool)] {
        var out: [(String, Bool)] = [], cur = Bytes(), depth = 0
        let b = Bytes(s.utf8)
        func flush() { let t = trim(string(cur), ",;-."); if !t.isEmpty { out.append((repair(t), depth > 0)) }; cur.removeAll() }
        var i = 0
        while i < b.count {
            let c = b[i]
            if c == 0xE3, i + 2 < b.count, b[i + 1] == 0x83, b[i + 2] == 0xBB, Gazetteer.isCity(string(cur)) { flush(); i += 3; continue }
            // ， 、 （ ）
            if c == 0xEF || c == 0xE3, i + 2 < b.count, c == 0xEF && b[i + 1] == 0xBC && [0x8C, 0x88, 0x89].contains(b[i + 2]) || c == 0xE3 && b[i + 1] == 0x80 && b[i + 2] == 0x81 { flush(); i += 3; continue }
            if c == 40 || c == 91 { flush(); depth += 1; i += 1; continue }
            if c == 41 || c == 93 { flush(); depth = max(0, depth - 1); i += 1; continue }
            if c == 44 || c == 59 || c == 124 { flush(); i += 1; continue }
            if c == 32, i + 2 < b.count, b[i + 2] == 32 || (b[i + 1] == 45 && b[i + 2] == 45), [45, 47, 42, 126, 64].contains(b[i + 1]) { flush(); i += 3; continue }
            // A sentence's end, not "St. Paul" or "Mt. Tam"
            if c == 46, i + 1 < b.count, b[i + 1] == 32 {
                var j = cur.count
                while j > 0, cur[j - 1].isLetter { j -= 1 }
                let w = Bytes(cur[j...])
                if w.count >= 4, w.last!.isLower || w.allSatisfy(\.isUpper), !dotted.contains(string(w.map(\.lower))) { flush(); i += 2; continue }
            }
            cur.append(c); i += 1
        }
        flush()
        return out
    }
    /// Cutting takes the last dot off "Washington, D.C."
    private static func repair(_ t: String) -> String {
        switch t { case "D.C": return "DC"; case "N.Y": return "NY"; case "N.J": return "NJ"; case "St": return "St."; default: break }
        for (e, f) in [(" S.F", " SF"), (" L.A", " L.A."), (" D.C", " DC"), (" N.Y", " NY"), (" N.J", " NJ"), (" N.Y.C", " NYC")] where t.hasSuffix(e) { return String(t.dropLast(e.count)) + f }
        return t
    }

    /// Words that say which part of the night, which copy or which tour; never where.
    private static let nightWords: Set<String> = ["set", "sets", "disc", "disk", "discs", "cd", "cds", "show", "shows", "early", "late", "first", "second", "third", "1st", "2nd", "3rd", "4th", "5th", "only", "complete", "partial", "incomplete", "full", "concert", "gig",
        "live", "night", "nights", "nite", "day", "evening", "afternoon", "matinee", "acoustic", "electric", "solo", "soundcheck", "rehearsal", "rehearsals", "encore", "encores", "unknown", "venue", "location", "tba", "tbd", "none", "instore", "tour", "opener", "opening", "filler", "gen", "generation", "part", "both", "new", "years", "year", "eve", "nye", "halloween", "birthday", "anniversary", "benefit", "private", "party", "session", "sessions",
        "master", "tape", "tapes", "bootleg", "master", "recording", "date", "city", "state", "undated", "broadcast", "webcast", "livestream", "simulcast", "and", "of", "the", "in", "a", "n", "w", "with", "store", "somewhere", "one", "two", "three", "four", "i", "ii", "iii", "easter", "christmas", "thanksgiving", "weekend", "spring", "summer", "fall", "autumn", "winter", "world", "european", "us", "north", "american", "final", "last", "ao", "vivo", "en", "directo", "dal", "konzert", "konsert", "concierto", "concerto", "concerts", "im"]
    private static let copyWords: Set<String> = ["sbd", "sbds", "dsbd", "soundboard", "aud", "audience", "matrix", "mtx", "fm", "prefm", "flac", "shn", "mp3", "wav", "dat", "cdr", "eac", "gen", "generation", "khz", "kbps", "bit", "schoeps", "neumann", "akg", "nak", "nakamichi", "sennheiser", "mics", "lineage",
        "filler", "opener", "openers", "remaster", "remastered", "patched", "transfer", "torrent", "taper", "tapers", "taped", "dpa", "mbho", "beyer", "tascam", "dtrpt", "shnid", "seeded", "unedited", "fob", "dfc"]
    private static let talkStarts: Set<String> = ["contact", "trader", "mail", "email", "e-mail", "phone", "tel", "fax", "seeder", "uploader", "transferer", "taped", "recorded", "taper", "source", "transferred", "mixed", "engineered", "opening", "opened", "opener", "opens", "support", "supporting", "featuring", "feat", "with", "w", "label", "labeled", "labelled", "mislabeled", "listed", "aka", "formerly", "lineage", "seeded", "uploaded", "thanks", "courtesy", "filler", "mics", "guest", "guests", "not", "incl", "including", "sold", "show", "disc", "patched"]
    private static let chatWords: Set<String> = ["natives", "blanks", "keeps", "look", "announced", "announcer", "thanks", "enjoy", "everybody", "says", "said", "wrong", "sorry", "please", "maybe", "probably", "stated", "listed", "given", "idea", "unlisted", "unnamed", "unspecified", "made", "manufactured", "it's", "isn't", "don't", "couldn't", "i'm", "i've", "didn't", "wasn't", "sounds", "sleeve", "somewhere", "somebody", "someone",
        "desconhecido", "desconhecida", "desconocido", "desconocida", "inconnu", "inconnue", "unbekannt", "unbekannter", "onbekend", "onbekende", "sconosciuto", "sconosciuta", "okand", "ukendt", "ukjent", "tuntematon", "nieznany", "nieznane",
        "grabacion", "gravacao", "registrazione", "enregistrement", "aufnahme", "aufgenommen", "mitschnitt", "opname", "inspelning", "optagelse", "nagranie", "publico", "pubblico", "publikum", "cinta", "fita", "bande", "kassette", "qualidade", "qualite", "calidad", "qualitat", "kwaliteit"]
    private static let monthWords: Set<String> = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december", "jan", "feb", "mar", "apr", "jun", "jul", "aug", "sep", "sept", "oct", "nov", "dec"]
    private static let dayKanji: Set<String> = ["月", "火", "水", "木", "金", "土", "日", "祝"]
    private static func isNumber(_ k: String) -> Bool {
        let d = k.utf8.prefix(while: \.isDigit).count
        return d > 0 && (d == k.utf8.count || ["st", "nd", "rd", "th"].contains(String(k.dropFirst(d))))
    }

    /// Nothing in these words can be a place.
    static func isTalk(_ text: String) -> Bool {
        let k = words(text)
        guard let first = k.first, text.utf8.contains(where: \.isLetter) else { return true }
        if Gazetteer.venue(text) != nil || Gazetteer.isCity(text) || Gazetteer.isRegionCode(text) { return false }
        if DateScanner.isFullDayName(k.joined(separator: " ")) || dayKanji.contains(text) || text.utf8.contains(62) { return true }
        if k.allSatisfy({ nightWords.contains($0) || copyWords.contains($0) || isNumber($0) || NameParser.isTechnical($0) && $0 != "bbc" }) { return true }
        if k.allSatisfy({ monthWords.contains($0) || isNumber($0) || DateScanner.isFullDayName($0) }) { return true }
        let l = text.lowercased(), wordy = Gazetteer.hasVenueWord([k[k.count - 1]])
        if l.contains("http") || l.contains("www.") || !wordy && (l.contains(".com") || l.contains(".org") || l.contains(".net")) { return true }
        if talkStarts.contains(first), first == "not" || first == "w" || first == "with" || !wordy || k.contains("by") || k.contains("for") { return true }
        if let t = k.lastIndex(of: "tour"), k[(t + 1)...].allSatisfy({ isNumber($0) }) { return true }
        if k.last == "presents" || k.last == "broadcast" && k.count < 5 || k.last == "anniversary" || k.last == "birthday" || k.last == "recordings" { return true }
        // "date and hall not announced", "look it up", "14:20", "made in Italy"
        if k.contains(where: { chatWords.contains($0) }), !wordy || k.count > 5 || k.contains("made") { return true }
        if let t = text.split(separator: " ").last, k.count > 2, t.utf8.contains(58), t.utf8.allSatisfy({ $0.isDigit || $0 == 58 }) { return true }
        // "VARA radio", "NDR 2": who sent it out, not from where
        if k.count < 4, first != "bbc", text.utf8.prefix(while: { $0 != 32 }).allSatisfy(\.isUpper), k.count > 1, ["radio", "tv", "television", "rundfunk"].contains(k[k.count - 1]) { return true }
        if let c = k.firstIndex(where: { $0 == "cd" || $0 == "lp" || $0 == "cdr" }), c + 1 < k.count, k[c + 1].utf8.contains(where: \.isDigit) { return true }
        // "Maxell XLII-90", "and she was in wonderful voice", "four bands", "Labor Day Wknd", the "To:" of a letter
        if k.contains(where: { ["maxell", "tdk", "memorex", "xlii", "c90", "c60", "dolby"].contains($0) }) { return true }
        if k.count > 3, !wordy, ["and", "but", "so", "i", "we", "she", "he", "they", "it"].contains(first) || k.contains(where: { ["was", "were", "had", "didn", "wasn", "because", "missed", "is", "are", "got", "came"].contains($0) }) { return true }
        if k.count == 1, ["to", "from", "subject", "re", "fwd", "hi", "hey", "channel", "date"].contains(first) || text.utf8.count == 2 && text.utf8.first!.isLower && text.utf8.last!.isDigit { return true }
        // "Shockoe something or other"
        if k.contains("something") || k.contains("whatever") || k.contains("whatsit"), !wordy { return true }
        // "21.30 hs", "20 Uhr", "56:51 one track", "AUD B- 55m"
        let t = text.split(separator: " ").map { $0.utf8 }
        if t[0].contains(where: \.isDigit), t[0].allSatisfy({ $0.isDigit || $0 == 58 || $0 == 46 }), t[0].contains(58) || t.count == 2 && ["hs", "h", "hrs", "uhr", "min", "mins", "pm", "am"].contains(k[k.count - 1]) { return true }
        if k.count > 1, k.allSatisfy({ copyWords.contains($0) || $0.utf8.count == 1 || $0.utf8.first!.isDigit && ["m", "min"].contains(String($0.drop { $0.isNumber })) }), k.contains(where: { copyWords.contains($0) }) { return true }
        if k.count == 2, ["bands", "songs", "sets", "tapes", "tracks", "track", "discs", "bucks", "dollars", "quid"].contains(k[1]) { return true }
        if let i = k.firstIndex(of: "side"), i + 1 < k.count, k[i + 1] == "a" || k[i + 1] == "b", k.count > i + 2 || i == 0 { return true }
        if k.joined(separator: " ") == "in order" { return true }
        if !wordy, let d = k.firstIndex(of: "day"), d > 0, ["labor", "memorial", "boxing", "independence"].contains(k[d - 1]) || k[d - 1] == "s" { return true }
        if k.count < 4, k.last == "day", ["valentines", "new", "mothers", "fathers", "st", "christmas", "thanksgiving", "canada", "earth", "leap"].contains(first) { return true }
        // "Friday the" of "Friday the 13th"; "dzień 1", "Tag 2", "NY night 2"
        if k.count < 4, DateScanner.isFullDayName(first) && first.utf8.count > 3, k.dropFirst().allSatisfy({ ["the", "den", "der", "le", "de", "of", "night", "nite", "evening", "late", "early"].contains($0) || isNumber($0) }) { return true }
        if k.count > 1, k.count < 4, let z = k.last, z.utf8.count < 3, z.utf8.allSatisfy(\.isDigit), ["day", "night", "nite", "dzien", "tag", "dag", "dia", "jour", "giorno", "noche", "noite", "nuit", "nacht", "nat", "natt", "abend", "avond", "soir", "sera", "kvall", "aften", "den", "день", "set", "part", "show"].contains(k[k.count - 2]) { return true }
        if k.count > 1, k.count < 4, ["wknd", "weekend"].contains(k[k.count - 1]) { return true }
        // The folders every computer comes with
        if ["my music", "my documents", "my library", "my recordings", "my shows", "itunes music", "itunes media", "audio", "music", "downloads", "desktop", "documents", "backup", "shared", "voice memos", "unknown album", "unknown artist"].contains(k.joined(separator: " ")) || k.count == 1 && text.unicodeScalars.count == 1 && Gazetteer.region(text) == nil && !text.utf8.allSatisfy({ $0 > 0xE2 }) && text.unicodeScalars.first!.value < 0x2E80 { return true }
        // "no date", "No Hall and No Town", "Venue not known": the writer says there is none
        if first == "no", k.count > 1, k.count < 7, ["date", "hall", "town", "venue", "city", "name", "place", "info", "idea", "location", "title"].contains(k[1]) { return true }
        if k.count > 1, k.count < 7, k[k.count - 2] == "not", ["known", "given", "listed", "stated", "named", "sure", "noted", "written", "legible", "readable"].contains(k[k.count - 1]) { return true }
        // "Lado A", "Cara 2", "Program Log", "апрель"
        if k.count == 2, ["lado", "cara", "seite", "face", "lato", "kant", "strona"].contains(first), ["a", "b", "1", "2"].contains(k[1]) { return true }
        if k.count == 2, ["program", "track", "tape", "trade", "show", "song"].contains(first), ["log", "list", "sheet", "notes"].contains(k[1]) { return true }
        if k.count == 1, ["morning", "afternoon", "evening", "midnight", "styczeń", "luty", "marzec", "kwiecień", "maj", "czerwiec", "lipiec", "sierpień", "wrzesień", "październik", "listopad", "grudzień", "январь", "февраль", "март", "апрель", "май", "июнь", "июль", "август", "сентябрь", "октябрь", "ноябрь", "декабрь"].contains(text.lowercased()) { return true }
        // "рок-фестиваль", "Festival": a kind of event, no name
        if k.allSatisfy({ ["рок", "фестиваль", "концерт", "festival", "festiwal", "concert", "konzert", "concerto", "concierto", "rock"].contains($0) }) { return true }
        // "SDB A- 38m"
        if !wordy, k.count > 1, let z = k.last, z.utf8.count > 2, z.utf8.last == 109, z.utf8.dropLast().allSatisfy(\.isDigit) { return true }
        // "private house concert", "church show": a kind of night, not where it was
        if k.count > 1, ["show", "concert", "gig", "party", "session", "matinee"].contains(k[k.count - 1]), k.dropLast().allSatisfy({ ["private", "house", "church", "secret", "free", "living", "room", "backyard", "school", "college", "benefit", "acoustic", "solo", "reunion", "birthday", "wedding", "early", "late", "surprise", "in", "store", "instore", "radio", "record", "release", "warm", "up", "warmup", "farewell", "small", "outdoor", "garage", "basement", "holiday", "the", "a"].contains($0) }) { return true }
        if first == "unknown" || first == "unidentified" { return true }
        if first == "studio" && k.count == 2 && k[1] == "album" { return true }
        return k.contains(where: { copyWords.contains($0) && !($0 == "aud" && k.count > 1) }) && !wordy
    }

    private static let cutters = [" w/", " w. ", " w ", " with ", " feat. ", " feat ", " featuring ", " opening for ", " opener for ", " supporting ", " taped by ", " recorded by ", " broadcast on ", " aired on ", " presented by "]
    private static let anyRoom: Set<String> = ["club", "bar", "venue", "place", "hall", "joint", "theater", "theatre", "dive", "pub", "festival", "fest", "church", "basement", "house", "barn", "gym", "room", "cafe", "coffeehouse", "coffee", "shop", "tavern", "party", "park", "field", "warehouse", "spot", "loft", "school", "college", "campus", "nightclub", "town"]
    private static let anyKind: Set<String> = ["small", "little", "tiny", "big", "local", "old", "music", "jazz", "rock", "folk", "blues", "punk", "nameless", "unnamed", "unknown", "outdoor", "private", "downtown", "random", "college", "high", "other", "smoky", "dingy"]
    private static let beside: Set<String> = ["near", "in", "outside", "by", "around", "at", "on", "off", "close", "north", "south", "east", "west", "nearby"]
    /// "some club near Tulsa, OK", "somewhere in Ohio", "a small bar outside Austin": the town counts, the room is unknown. nil for a room that is called so: "Somewhere Else Tavern".
    static func saysRoomUnknown(_ line: String) -> Bool {
        guard line.utf8.count < 120 else { return false }
        return splitOn(" - ", tidy(line)).contains { l in
            let b = Bytes(l.utf8), c = b.firstIndex(of: 58)
            var s = l
            if let c, c < 20, ["venue", "location", "place", "where"].contains(foldKey(string(b[..<c]))) { s = string(Bytes(b[(c + 1)...])) }
            // "Wilco 1994-07-20 some club near Tulsa"
            if let h = DateScanner.scan(s).last(where: \.isComplete) { s = string(Bytes(Bytes(s.utf8)[h.range.upperBound...])) }
            return vague(trim(s, " ,;-.|:@!"))?.unknownRoom == true
        }
    }
    private static func vague(_ s: String) -> ParsedPlace? {
        var parts = splitOn(",", s).map { trim($0) }
        for i in parts.indices.prefix(4) {
            let t = parts[i].split(separator: " ").map(String.init), k = t.map(foldKey)
            guard let first = k.first, Gazetteer.venue(parts[i]) == nil, !Gazetteer.isCity(parts[i]) else { continue }
            var n = 1
            if first != "somewhere" {
                guard ["some", "unknown", "unnamed", "unidentified", "random"].contains(first) || first == "a" || first == "an" else { continue }
                while n < k.count, anyKind.contains(k[n]), !anyRoom.contains(k[n]) || n + 1 < k.count && anyRoom.contains(k[n + 1]) { n += 1 }
                let noun = n
                while n < k.count, anyRoom.contains(k[n]) { n += 1 }
                guard n > noun else { continue }
                // "A Bar in Denver" is called that; "a bar in Denver" isn't called anything.
                if first == "a" || first == "an", t[1..<n].contains(where: { $0.utf8.first?.isUpper == true }) { continue }
            }
            guard n == k.count || beside.contains(k[n]) else { continue }
            // "Somewhere, TX" is somewhere in Texas.
            while n < k.count, beside.contains(k[n]) || ["of", "to", "the"].contains(k[n]) { n += 1 }
            parts[i] = t[n...].joined(separator: " ")
            var out = ParsedPlace(); out.unknownRoom = true
            let rest = parts.filter { !$0.isEmpty }.joined(separator: ", ")
            if !rest.isEmpty {
                let p = parse(rest)
                if !p.cityFilled { out.place.city = p.place.city; out.knownCity = p.knownCity }
                out.place.region = p.place.region; out.place.country = p.place.country
                if out.place.city == nil, out.place.region == nil, out.place.country == nil, let r = Gazetteer.region(rest) { out.place.region = r.code }
            }
            return out
        }
        return nil
    }

    /// Takes remarks off the end: "Fox Theatre w/ Guest", "Winterland early show", "Donington 88".
    private static func clean(_ raw: String) -> String {
        var s = trim(properName(raw), "\"*~_=:")
        let b = Bytes(s.utf8), l = b.map(\.lower)
        for c in cutters { if let i = find(c, in: l), i > 2 { s = trim(string(b[..<i]), ",-"); break } }
        for m in ["it was the ", "it was at the ", "it was at ", "this was at the ", "this was at "] where s.lowercased().hasPrefix(m) { s = String(s.dropFirst(m.count)); break }
        for m in ["somewhere in ", "somewhere near ", "unknown venue in ", "in "] where s.lowercased().hasPrefix(m) {
            let rest = String(s.dropFirst(m.count)); if Gazetteer.isCity(rest) || Gazetteer.region(rest) != nil || m != "in " { s = rest; break }
        }
        for m in ["現場", "现场", "公演", "ライブ", "ライヴ"] where s.hasSuffix(m) { s = trim(String(s.dropLast(m.count))) }
        if isTalk(s) { return "" }
        if Gazetteer.venue(s) != nil { return s }
        var w = s.split(separator: " ").map { ["intl", "int l", "internat l"].contains(foldKey(String($0))) ? ($0.utf8.allSatisfy { !$0.isLower } ? "INTERNATIONAL" : "International") : String($0) }
        if w.count > 1, let c = w.last!.utf8.first, c >= 0xE3, c <= 0xE9, Gazetteer.isNeighborhood(w.last!) { w.removeLast() }
        func key(_ back: Int) -> String { w.count >= back ? foldKey(w[w.count - back]) : "" }
        // "Nora's 11/4/98", "1994-10-07 Rusty Hinge"
        func isDate(_ t: String) -> Bool { t.utf8.count >= 6 && t.utf8.filter(\.isDigit).count >= 3 && t.utf8.filter { [45, 46, 47].contains($0) }.count == 2 && t.utf8.allSatisfy { $0.isDigit || [45, 46, 47].contains($0) } }
        while w.count > 1, isDate(w[w.count - 1]) { w.removeLast() }
        while w.count > 1, isDate(w[0]) { w.removeFirst() }
        while w.count > 1 {
            let k = key(1), before = key(2)
            if isNumber(k), k.utf8.count <= 4, monthWords.contains(before), before != "may" || w.count == 2 || w.count > 3 { w.removeLast(min(2, w.count)); if w.isEmpty { return "" }; continue }
            if ["show", "set"].contains(k), ["early", "late", "1st", "2nd", "3rd", "first", "second", "third", "afternoon", "evening"].contains(before), w.count > 2 { w.removeLast(2); continue }
            if k == "only", w.count > 2 { w.removeLast(); continue }
            if ["matinee", "soundcheck", "rehearsal", "early", "late"].contains(k) || k.isEmpty { w.removeLast(); continue }
            // "Memorial Aud." is a building, "Fox Theatre AUD" a recording.
            if k == "aud", !Gazetteer.isBuilding(before), w[w.count - 1].utf8.first?.isUpper == true, w.last != "AUD" || !s.utf8.contains(where: \.isLower) { break }
            if copyWords.contains(k) { w.removeLast(); continue }
            // "mohawk outside": which side of the door
            if ["outside", "inside", "indoors", "outdoors"].contains(k), before != "the", w.count < 4 || Gazetteer.isBuilding(before) { w.removeLast(); continue }
            let digits = k.utf8.allSatisfy(\.isDigit)
            if digits, k.utf8.count == 4, k.hasPrefix("19") || k.hasPrefix("20"), before != "studio", before != "room", before != "club" { w.removeLast(); continue }
            // "Hara Arena 84", but Studio 54 and Pier 17
            if digits, k.utf8.count == 2, k > "64", !["studio", "club", "pier", "local", "room", "bar", "route", "area", "highway", "hwy", "stage", "gate", "lokal", "cafe", "no"].contains(before), !(Int(before) != nil) { w.removeLast(); continue }
            if digits, k.utf8.count == 2, w[w.count - 1].hasPrefix("'") || Gazetteer.isCity(w.dropLast().joined(separator: " ")) { w.removeLast(); continue }
            break
        }
        s = trim(w.joined(separator: " "), ",-;:*~")
        s = withoutNight(s)
        return isTalk(s) ? "" : s
    }

    /// "Vic Theatre N3", "Mississippi Nights on Laclede's Landing", "Radio City night 2": a room we know, and something about the night
    private static func withoutNight(_ s: String) -> String {
        guard s.utf8.contains(32), s.utf8.count < 120, Gazetteer.venue(s) == nil else { return s }
        let w = s.split(separator: " ").map(String.init), k = w.map(foldKey)
        for n in stride(from: w.count - 1, to: 0, by: -1) {
            guard k[n].utf8.count == 2 && k[n].utf8.first == 110 && k[n].utf8.last!.isDigit || ["on", "night", "nite", "late", "early", "show", "uptown", "downtown", "set", "pt", "part", "disc", "cd"].contains(k[n]) else { continue }
            let head = w[..<n].joined(separator: " ")
            if head.utf8.count > 5, Gazetteer.venue(head) != nil { return head }
        }
        return s
    }

    /// "São Paulo/SP": the state after a slash
    private static func splitStateSlash(_ parts: inout [Part]) {
        for i in parts.indices {
            let h = parts[i].text.split(separator: "/").map(String.init)
            guard h.count == 2 else { continue }
            // "Frankfurt/Main"
            if ["Main", "M", "Oder", "M."].contains(h[1]), foldKey(h[0]).hasSuffix("frankfurt") { parts[i] = Part(h[0], bracketed: parts[i].bracketed); return }
            if h[1].utf8.count == 2, h[1].utf8.allSatisfy(\.isUpper) {
                parts[i] = Part(trim(h[0]), bracketed: parts[i].bracketed)
                if Gazetteer.region(h[1]) != nil && Gazetteer.foreignCountry(h[0]) == nil || Gazetteer.isBrazilState(h[1]) && Gazetteer.foreignCountry(h[0]) == "Brazil" { parts.insert(Part(h[1]), at: i + 1) }
                return
            }
            if Gazetteer.isCity(h[0]) || Gazetteer.isCity(h[1]), Gazetteer.venue(parts[i].text) == nil { parts[i] = Part(h[0]); parts.insert(Part(h[1]), at: i + 1); return }
        }
    }

    // MARK: Country and state

    private static let countryLetters = ["D": "Germany", "F": "France", "I": "Italy", "E": "Spain", "B": "Belgium", "A": "Austria", "S": "Sweden", "N": "Norway", "P": "Portugal", "DE": "Germany", "CA": "Canada", "IL": "Israel", "AR": "Argentina", "CO": "Colombia", "IN": "India", "ES": "Spain", "PT": "Portugal", "PL": "Poland", "CZ": "Czech Republic", "NO": "Norway", "FI": "Finland"]
    /// Italian provinces that read as American states.
    private static let provinces = ["milan": "MI", "palermo": "PA", "varese": "VA", "como": "CO", "modena": "MO", "messina": "ME", "arezzo": "AR", "parma": "PR", "trento": "TN", "cagliari": "CA", "catania": "CT", "viterbo": "VT", "alessandria": "AL"]

    private static func takeCountry(_ parts: inout [Part], _ out: inout ParsedPlace) {
        // The name of a country that is no more says when as well as where.
        for i in parts.indices.reversed() {
            let w = parts[i].text.split(separator: " ").map(String.init)
            guard let last = w.last, ["СССР", "USSR", "DDR", "GDR", "ČSSR"].contains(last) else { continue }
            out.place.country = last
            if w.count == 1 { parts.remove(at: i) } else { parts[i] = Part(w.dropLast().joined(separator: " "), bracketed: parts[i].bracketed) }
            return
        }
        for i in parts.indices.reversed() {
            let t = parts[i].text
            if i > 0, let land = Gazetteer.foreignCountry(parts[i - 1].lastTown ?? parts[i - 1].text) {
                // "Hamburg (D)", "Bremen, DE", "Milano (MI)"
                if countryLetters[t] == land { out.place.country = land; parts.remove(at: i); return }
                let town = foldKey(Gazetteer.cityName(parts[i - 1].text))
                if provinces[town] == t { out.place.country = "Italy"; parts.remove(at: i); return }
            }
            if let c = Gazetteer.country(t) {
                if parts.count == 1 { if t.utf8.count > 3 { out.place.country = c; parts.removeAll() }; return }
                if t == "Jamaica", i + 1 < parts.count { continue }
                out.place.country = c; parts.remove(at: i); return
            }
            // "Santiago de Chile"
            if Gazetteer.isCity(t) { continue }
            let w = t.split(separator: " ").map(String.init)
            // "Gent, Belgium Vooruit"
            if i > 0, w.count > 1, w[0].utf8.count > 3, let c = Gazetteer.country(w[0]), Gazetteer.foreignCountry(parts[i - 1].lastTown ?? parts[i - 1].text) == c {
                out.place.country = c; parts[i] = Part(w.dropFirst().joined(separator: " "), bracketed: parts[i].bracketed); return
            }
            for n in [3, 2, 1] where w.count > n {
                let tail = w.suffix(n).joined(separator: " "), rest = w.dropLast(n).joined(separator: " ")
                guard let c = Gazetteer.country(tail) ?? (countryLetters[tail] == Gazetteer.foreignCountry(Part(rest).lastTown ?? rest) ? countryLetters[tail] : nil), c != "Jamaica" || i > 0 && i == parts.count - 1 && !["queens", "ny"].contains(foldKey(rest)), rest != "New", rest != "Little" else { continue }
                if Gazetteer.isCity(rest) || Part(rest).lastTown != nil || Gazetteer.region(w[w.count - n - 1]) != nil || (i == parts.count - 1 && !["of", "the", "club", "hotel"].contains(foldKey(w[w.count - n - 1]))) {
                    out.place.country = c; parts[i] = Part(rest, bracketed: parts[i].bracketed); return
                }
            }
        }
    }

    /// "Teatro Castro Alves, Salvador, BA": Brazil writes its states the way the USA does, and shares some of the codes.
    private static func takeBrazilState(_ parts: inout [Part], _ out: inout ParsedPlace) {
        guard out.place.country == nil || out.place.country == "Brazil" else { return }
        for i in parts.indices.reversed() {
            var t = parts[i].text, town = i > 0 ? parts[i - 1].text : ""
            let w = t.split(separator: " ").map(String.init), glued = w.count > 1 && !Gazetteer.isBrazilState(t)
            if glued { t = w[w.count - 1]; town = w.dropLast().joined(separator: " ") }
            // Letters no other country uses
            if !glued, i > 0, ["RJ", "SP", "RS", "MG"].contains(t), out.place.country == nil, parts[i - 1].isVenueLike { out.place.region = t; parts.remove(at: i); return }
            guard Gazetteer.isBrazilState(t), out.place.country == "Brazil" || Gazetteer.foreignCountry(town) == "Brazil" else { continue }
            out.place.region = t
            if glued { parts[i] = Part(town) } else { parts.remove(at: i) }
            return
        }
    }

    private static let alsoTowns: Set<String> = ["new york", "washington", "quebec", "victoria"]
    private static func stripZip(_ s: String) -> String {
        let w = s.split(separator: " ")
        // "London E2", "Manchester M1"
        // "Paris 5e", "Lyon 2ème"
        if w.count > 1, let z = w.last, z.utf8.first?.isDigit == true, ["e", "er", "eme", "ème"].contains(String(z.drop { $0.isNumber })), Gazetteer.isCity(w.dropLast().joined(separator: " ")) { return w.dropLast().joined(separator: " ") }
        if w.count > 1, let z = w.last, z.utf8.count <= 4, z.utf8.first?.isUpper == true, z.utf8.contains(where: \.isDigit), z.utf8.allSatisfy({ $0.isUpper || $0.isDigit }), Gazetteer.isCity(w.dropLast().joined(separator: " ")) { return w.dropLast().joined(separator: " ") }
        guard w.count > 1, let z = w.last, z.utf8.count == 5 || (z.utf8.count == 10 && z.utf8.contains(45)), z.utf8.prefix(5).allSatisfy(\.isDigit) else { return s }
        return w.dropLast().joined(separator: " ")
    }

    /// Finds the state; answers with the index of the part the town should be in.
    private static func takeRegion(_ parts: inout [Part], _ out: inout ParsedPlace) -> (at: Int, glued: Bool)? {
        for i in parts.indices { let z = stripZip(parts[i].text); if z != parts[i].text { parts[i] = Part(z, bracketed: parts[i].bracketed) } }
        // "Mariaville, New York (NY)": the state twice, not the city and its state
        if let i = parts.indices.last, i > 1, parts[i].bracketed, let r = Gazetteer.region(parts[i].text), Gazetteer.region(parts[i - 1].text)?.code == r.code, couldBeTown(parts[i - 2]), !parts[i - 2].isVenueLike { parts.remove(at: i - 1) }
        // A part of its own
        var whole: Int?
        for i in parts.indices {
            let t = parts[i].text, k = foldKey(t)
            guard let r = Gazetteer.region(t), parts.count > 1 || Gazetteer.isRegionCode(t) else { continue }
            let before = i > 0 ? parts[i - 1] : nil
            if alsoTowns.contains(k) {
                guard let p = before, p.isCity || p.lastTown != nil && !p.isVenueLike || (i > 1 && !p.isVenueLike) || p.lastTown.map({ foldKey($0) == k }) == true else { continue }
            }
            if r.code == "LA", t.utf8.count == 2, let p = before, !p.isCity, p.lastTown == nil, Gazetteer.venue(p.text)?.place.region != "LA" { parts[i] = Part("Los Angeles"); continue }
            if whole == nil || before?.isCity == true || parts[whole! > 0 ? whole! - 1 : 0].isCity == false { whole = i }
        }
        if let i = whole {
            out.place.region = Gazetteer.region(parts[i].text)!.code
            parts.remove(at: i)
            if i == 0 { return parts.isEmpty ? nil : (0, false) }
            return (i - 1, false)
        }
        // "Hartford, Connecticut Copper Lantern"
        for i in parts.indices.dropFirst() where parts[i - 1].isCity && Gazetteer.venue(parts[i].text) == nil {
            let w = parts[i].text.split(separator: " ").map(String.init)
            for n in [2, 1] where w.count > n {
                let state = w.prefix(n).joined(separator: " ")
                guard state.utf8.count > 3, let r = Gazetteer.region(state) else { continue }
                out.place.region = r.code; parts[i] = Part(w.dropFirst(n).joined(separator: " "), bracketed: parts[i].bracketed)
                return (i - 1, false)
            }
        }
        // The last words of a part
        for i in parts.indices.reversed() {
            let w = parts[i].text.split(separator: " ").map(String.init)
            for n in [3, 2, 1] where w.count > n {
                let tail = w.suffix(n).joined(separator: " "), k = foldKey(tail), rest = trim(w.dropLast(n).joined(separator: " "), ",.")
                guard let r = Gazetteer.region(tail) else { continue }
                let link = foldKey(w[w.count - n - 1])
                // "Santiago de"
                if tail == "de" || tail == "la" || tail == "La" { continue }
                if ["of", "the", "club", "hotel", "cafe", "bar"].contains(link) { continue }
                let town = Gazetteer.isCity(rest) || Part(rest).lastTown != nil
                if alsoTowns.contains(k), !(town && k != "victoria") { continue }
                let isCode = Gazetteer.isRegionCode(tail)
                // "Tempe Arizona" is a town and its state; "Hotel Indiana, Denver" is a name.
                guard town || isCode || ((tail.utf8.count > 4 && w.count > n + 1 || i > 0 && tail.utf8.count > 3) && i == parts.count - 1 && !parts.contains(where: \.isCity)) else { continue }
                if k == "la", !town, isCode { parts[i] = Part(rest); parts.insert(Part("Los Angeles"), at: i + 1); return nil }
                out.place.region = r.code; parts[i] = Part(link == "in" && w.count > n + 1 ? w.dropLast(n + 1).joined(separator: " ") : rest, bracketed: parts[i].bracketed)
                return (i, true)
            }
        }
        return nil
    }

    // MARK: Town

    private static let townFronts: Set<String> = ["n", "s", "e", "w", "no", "so", "north", "south", "east", "west", "new", "old", "upper", "lower", "lake", "mount", "mt", "fort", "ft", "port", "saint", "st", "san", "santa", "point", "glen", "great", "little"]
    private static let townEndings: Set<String> = ["beach", "park", "city", "springs", "falls", "lake", "hills", "heights", "village", "valley", "junction", "harbor", "harbour", "island", "river", "creek", "bay", "forest", "ridge", "grove", "center", "station", "farms", "green", "grounds", "fields", "town", "township", "point", "rapids", "bluffs", "gardens", "church", "house", "union"]
    private static let boroughs: Set<String> = ["brooklyn", "queens", "bronx", "the bronx", "staten island", "manhattan"]

    /// Could these unknown words be a town's name?
    private static func couldBeTown(_ p: Part) -> Bool {
        guard !p.keys.isEmpty, p.keys.count <= 4, !p.text.utf8.contains(where: { $0.isDigit || $0 == 38 || $0 == 34 || $0 == 63 || $0 == 33 }), !p.text.hasSuffix("'s"), Gazetteer.band(p.text) == nil else { return false }
        if p.text.utf8.count == 2, p.text.utf8.allSatisfy(\.isUpper), !Gazetteer.isShortCity(p.text) { return false }
        let w = p.text.split(separator: " "), proper = w[0].utf8.first?.isLower == false
        // "The Dalles" and "The Woodlands" exist, but a room is far likelier.
        return p.keys[0] != "the" && p.keys[0] != "le" && (!proper || w.allSatisfy { $0.utf8.first?.isLower == false || ["on", "of", "the", "am", "an", "der", "de", "la", "sur", "les", "in", "upon", "del", "im"].contains($0) })
    }

    private static func takeCity(_ parts: inout [Part], _ anchor: (at: Int, glued: Bool)?, _ out: inout ParsedPlace) {
        guard !parts.isEmpty else { return }
        func take(_ i: Int, _ name: String, _ rest: String? = nil) {
            out.place.city = name; out.knownCity = Gazetteer.isCity(name)
            if let rest { parts[i] = Part(rest, bracketed: parts[i].bracketed) } else { parts.remove(at: i) }
        }
        if let (at, glued) = anchor, at < parts.count {
            let p = parts[at], others = parts.indices.filter { $0 != at }
            if p.isCity { return take(at, p.text) }
            // "NY - Buffalo - Memorial Auditorium", "Toronto - Massey Hall, ON"
            if !(Gazetteer.isNeighborhood(p.text) == false && couldBeTown(p) && !p.isVenueLike), let i = others.first(where: { parts[$0].isCity }) { return take(i, parts[i].text) }
            if let (room, town) = peelCity(p.text, sure: true) { return take(at, town, room) }
            if Gazetteer.venue(p.text) != nil { return }
            if !glued {
                if couldBeTown(p), !p.isVenueLike || (!others.isEmpty && townEndings.contains(p.keys.last!) && p.keys.count > 1 && !Gazetteer.isBuilding(p.keys[p.keys.count - 1]) && p.keys.count < 4) { return take(at, p.text) }
                return
            }
            if let (room, town) = afterVenueWord(p.text) { return take(at, town, room) }
            if couldBeTown(p), !p.isVenueLike, !others.isEmpty || p.keys.count <= 2 { return take(at, p.text) }
            return
        }
        // Towns we know, standing alone
        var known = parts.indices.filter { parts[$0].isCity }
        if known.count > 1 {
            // "Paris, Olympia" and "Olympia, Paris"
            known = known.filter { i in !(Gazetteer.venue(parts[i].text)?.place.city.map { c in known.contains { $0 != i && PlaceResolver.sameCity(parts[$0].text, c) } } ?? false) }
            if known.count > 1, parts[known.last!].bracketed { known.removeLast() }
        }
        if let i = known.last {
            // "Le Transbordeur, Villeurbanne (Lyon)": the big town nearby
            if parts[i].bracketed, i > 1, !parts[i - 1].bracketed, couldBeTown(parts[i - 1]), !parts[i - 1].isVenueLike, parts[..<(i - 1)].contains(where: \.isVenueLike) || i > 1 {
                let big = parts[i].text
                parts.remove(at: i)
                if out.place.country == nil { out.place.country = Gazetteer.foreignCountry(big) }
                return take(i - 1, parts[i - 1].text)
            }
            let t = parts[i].text
            if foldKey(t) == "new york", i > 0, let j = parts[..<i].lastIndex(where: { boroughs.contains(foldKey($0.text)) }) {
                parts.remove(at: i); out.place.region = "NY"; return take(j, parts[j].text)
            }
            if parts.count == 1, Gazetteer.venue(t) != nil, Gazetteer.venue(t)?.place.city.map({ PlaceResolver.sameCity($0, t) }) != true, out.place.country == nil { return }
            return take(i, t)
        }
        // "Academy, Brixton London", "Eddie's, Bethnal Green London"
        if parts.count > 1, let p = parts.last, !p.isVenueLike, p.keys.count > 1, p.keys.count < 4, out.place.country == nil || out.place.country == "England" {
            let w = p.text.split(separator: " ").map(String.init), c = w[w.count - 1]
            if ["london", "berlin", "paris"].contains(foldKey(c)), !Gazetteer.isCity(p.text), !["in", "of", "de"].contains(p.keys[p.keys.count - 2]) { return take(parts.count - 1, c) }
        }
        // "riviera chicago": only one room in that town begins so
        for i in parts.indices {
            let w = parts[i].text.split(separator: " ").map(String.init)
            for n in [2, 1] where w.count > n && w.count < 5 {
                let town = w.suffix(n).joined(separator: " "), room = w.dropLast(n).joined(separator: " ")
                if Gazetteer.isCity(town), let full = Gazetteer.venue(startingWith: room, in: town) { return take(i, town, Gazetteer.withoutTown(full.place)) }
            }
        }
        for i in parts.indices.reversed() where Gazetteer.venue(parts[i].text) == nil {
            if let c = cityThenTalk(parts[i].text) { return take(i, c) }
            if let (room, town) = peelCity(parts[i].text, sure: out.place.country != nil) { return take(i, town, room) }
            // 大阪フェスティバルホール
            let w = splitOn(" ", parts[i].text)
            if w.count > 1, let c = w[0].utf8.first, c >= 0xE3, c <= 0xE9, Gazetteer.isCity(w[0]) { return take(i, w[0], w.dropFirst().joined(separator: " ")) }
            if let c = Gazetteer.eastAsianCity(startOf: parts[i].text) {
                out.place.city = c; out.knownCity = true; return
            }
        }
        if out.place.country != nil, let p = parts.last, couldBeTown(p), !p.isVenueLike { return take(parts.count - 1, p.text) }
        if parts.count > 1, let p = parts.last, !p.bracketed, couldBeTown(p), !p.isVenueLike, p.keys.count <= 3, !Gazetteer.isNeighborhood(p.text) { return take(parts.count - 1, p.text) }
    }

    /// "Madison Square Garden New York" → room and town, when the town is one we know. `sure`: a state or country follows.
    private static func peelCity(_ s: String, sure: Bool) -> (String, String)? {
        let w = s.split(separator: " ").map(String.init)
        for n in [4, 3, 2, 1] where w.count > n {
            let tail = w.suffix(n).joined(separator: " ")
            guard Gazetteer.isCity(tail), Bytes(tail.utf8).first.map({ !$0.isLower }) ?? false || w[0].utf8.first?.isUpper != true else { continue }
            var head = Array(w.dropLast(n)), linked = false
            if let l = head.last?.lowercased(), l == "in" || l == "-", head.count > 1 { head.removeLast(); linked = true }
            if ["of", "at", "the", "and", "de", "du", "di"].contains(foldKey(head.last ?? "")) { return nil }
            // "S. Burlington" and "West Allis" are towns whole.
            if head.count == 1, townFronts.contains(foldKey(head[0])) { return nil }
            let room = trim(head.joined(separator: " "), ",-")
            guard sure || linked || Gazetteer.isShortCity(tail) && foldKey(tail) != "rio" || Gazetteer.venue(room) != nil || Gazetteer.hasVenueWord(words(room)) else { continue }
            return (room, tail)
        }
        return nil
    }

    private static func afterVenueWord(_ s: String) -> (String, String)? {
        let w = s.split(separator: " ").map(String.init)
        guard let at = w.lastIndex(where: { Gazetteer.hasVenueWord([foldKey($0)]) }), at + 1 < w.count else { return nil }
        let town = w[(at + 1)...].joined(separator: " ")
        guard couldBeTown(Part(town)), !["of", "at", "and", "for", "the", "&", "in"].contains(foldKey(w[at + 1])) else { return nil }
        return (w[...at].joined(separator: " "), town)
    }

    private static func townFirst(_ s: String) -> (String, String, String)? {
        let w = s.split(separator: " ").map(String.init)
        guard w.count >= 3 else { return nil }
        for i in 1..<min(4, w.count - 1) where Gazetteer.isRegionCode(w[i]) && Gazetteer.isCity(w[..<i].joined(separator: " ")) {
            return (w[..<i].joined(separator: " "), Gazetteer.region(w[i])!.code, w[(i + 1)...].joined(separator: " "))
        }
        return nil
    }

    /// "Dusseldorf per the DJ" → "Dusseldorf"
    private static func cityThenTalk(_ s: String) -> String? {
        let w = s.split(separator: " ").map(String.init)
        for n in [3, 2, 1] where w.count > n + 1 && w[n].utf8.first?.isLower == true && w[0].utf8.first?.isLower == false {
            let c = w[..<n].joined(separator: " ")
            if Gazetteer.isCity(c), !Gazetteer.hasVenueWord(words(s)) { return c }
        }
        return nil
    }

    // MARK: Room

    private static let stageWords: Set<String> = ["main", "stage", "mainstage", "second", "third", "side", "big", "small", "tent", "north", "south", "east", "west", "the", "1", "2", "3", "a", "b", "acoustic", "electric", "outdoor", "indoor", "campground"]
    private static let roomWords: Set<String> = ["zaal", "kleine", "grote", "grosser", "kleiner", "saal", "room", "main", "upstairs", "downstairs", "stage", "big", "small", "bovenzaal", "oude", "old", "nieuwe", "mainstage", "tent", "lawn", "parking", "lot", "inside", "outside", "outdoors"]
    private static let streetEnds: Set<String> = ["st", "street", "ave", "avenue", "rd", "road", "blvd", "boulevard", "broadway", "hwy", "highway", "drive", "dr", "lane", "ln", "way", "strasse", "straat"]

    private static func isStage(_ p: Part) -> Bool {
        guard p.keys.contains(where: { $0 == "stage" || $0 == "mainstage" || $0 == "tent" }), Gazetteer.venue(p.text) == nil else { return false }
        return p.keys.allSatisfy { stageWords.contains($0) } || p.keys.last == "stage" && p.keys.count <= 3
    }
    private static func isAddress(_ p: Part) -> Bool {
        p.keys.count > 1 && p.keys.count < 7 && p.keys[0].utf8.allSatisfy(\.isDigit) && streetEnds.contains(p.keys.last!)
    }

    private static func takeVenue(_ all: [Part], _ out: inout ParsedPlace) {
        var parts = all
        func dropIfOthers(_ bad: (Part) -> Bool) { let k = parts.filter { !bad($0) }; if !k.isEmpty { parts = k } }
        let city = out.place.city
        // "Keystone, Palo Alto": a room may be called what a town is, if it stands where the room stands.
        let roomFirst = parts.first.map { p in p.isCity && !p.bracketed && parts.count == 1 && city.map { !PlaceResolver.sameCity(p.text, $0) && !PlaceResolver.sameArea(p.text, $0) } ?? false } ?? false
        if !roomFirst { parts.removeAll { p in city.map { PlaceResolver.sameCity(p.text, $0) } ?? false || (p.isCity && city != nil && Gazetteer.venue(p.text) == nil && !Gazetteer.hasVenueWord(p.keys)) } }
        parts.removeAll { Gazetteer.isNeighborhood($0.text) }
        parts.removeAll { p in p.text.split(separator: " ").count <= 3 && p.isWhere && Gazetteer.venue(p.text) == nil && !p.isCity }
        dropIfOthers(isAddress); dropIfOthers(isStage)
        dropIfOthers { isBroadcast($0.text) }
        // The other name may be the station's own studio.
        if !parts.contains(where: { !Set($0.keys).isDisjoint(with: ["studio", "studios", "session", "sessions"]) }) { dropIfOthers { isBroadcaster($0.text) } }
        dropIfOthers(isBeside)
        dropIfOthers { ["upstairs", "downstairs", "outside", "inside", "outdoors", "backstage"].contains($0.keys.joined(separator: " ")) }
        dropIfOthers(\.bracketed)
        guard !parts.isEmpty else { return }
        if !roomFirst, parts[0].isWhere, parts.count == 1, Gazetteer.venue(parts[0].text) == nil { return }
        var seen: Set<String> = []
        parts = parts.filter { seen.insert(Gazetteer.venueKey($0.text)).inserted }
        // "Paradiso kleine zaal" is a room in a building we know.
        let w = parts[0].text.split(separator: " ").map(String.init)
        for n in stride(from: w.count - 1, to: 0, by: -1) where w[n...].allSatisfy({ roomWords.contains(foldKey($0)) }) {
            let head = w[..<n].joined(separator: " ")
            if Gazetteer.venue(head) != nil, Gazetteer.venue(parts[0].text) == nil { parts[0] = Part(head); break }
        }
        // "stones, el mocambo": beside a room we know, a name that is no part of a building isn't where it was.
        if parts.contains(where: { Gazetteer.venue($0.text) != nil }) { dropIfOthers { Gazetteer.venue($0.text) == nil && !Gazetteer.hasVenueWord($0.keys) && !$0.keys.contains { $0.utf8.contains(where: \.isDigit) } } }
        var venue = trim(properName(parts.map(\.text).joined(separator: ", ")), ",-;.:")
        venue = withoutBroadcaster(once(withoutNight(venue)))
        // "Los Lobos en el Carnegie Hall": what follows is a room we know
        if Gazetteer.venue(venue) == nil {
            for m in [" live at ", " en el ", " en la ", " en ", " no ", " na ", " em ", " at ", " @ ", " im ", " in der ", " in ", " au ", " à la ", " à ", " nel ", " al "] {
                if let i = find(m, in: Bytes(venue.utf8)), i > 0 { let tail = trim(string(venue.utf8.dropFirst(i + m.utf8.count))); if Gazetteer.venue(tail) != nil { venue = tail; break } }
            }
        }
        // "The Low show from Hollow Oak Ballroom"
        for m in [" show from ", " show at ", " set from ", " tape from ", " recording from "] { if let i = find(m, in: Bytes(venue.utf8)) { let t = trim(string(venue.utf8.dropFirst(i + m.utf8.count))); if t.utf8.first?.isUpper == true { venue = t }; break } }
        // "in a church": the kind of place, not the place
        if ["in a ", "in an ", "at a ", "some "].contains(where: { venue.hasPrefix($0) }) { return }
        // "Caffe Lena tapes": the shelf is named for the room
        if Gazetteer.venue(venue) == nil, let i = venue.utf8.lastIndex(of: 32), ["tapes", "shows", "recordings", "bootlegs", "boots", "live", "gigs", "concerts", "bootleg", "tape", "show"].contains(foldKey(String(decoding: venue.utf8[i...], as: UTF8.self))) {
            let head = String(decoding: venue.utf8[..<i], as: UTF8.self); if Gazetteer.venue(head) != nil { venue = head }
        }
        // "Fleetwood's on Haywood Rd"
        if let i = find(" on ", in: Bytes(venue.utf8)), i > 3, let z = words(venue).last, ["rd", "road", "st", "street", "ave", "avenue", "blvd"].contains(z) { venue = trim(string(venue.utf8.prefix(i))) }
        // "recital en La Rural"
        for m in ["en ", "im ", "na ", "no ", "au ", "w "] where venue.hasPrefix(m) && venue.utf8.dropFirst(m.utf8.count).first?.isUpper == true { venue = String(venue.dropFirst(m.count)); break }
        if venue.hasPrefix("the "), venue.utf8.contains(where: \.isUpper) { venue = "The " + venue.dropFirst(4) }
        guard !venue.isEmpty else { return }
        if venue.hasSuffix(" Aud") || venue.hasSuffix(" Ctr") { venue += "." }
        if let full = Gazetteer.fullName(venue) { venue = full }
        out.place.venue = venue
        out.venueWord = Gazetteer.hasVenueWord(words(venue)) || venue.lowercased().hasSuffix("open air")
        out.placed = out.place.city != nil || out.place.region != nil || out.place.country != nil
    }

    /// Большая спортивная арена "Лужники": the name is what's in the quotes.
    private static func properName(_ s: String) -> String {
        let b = Bytes(s.utf8)
        guard let a = b.firstIndex(of: 34), let z = b.lastIndex(of: 34), z > a + 3 else { return s.utf8.contains(34) ? splitOn("\"", s).joined() : s }
        let outside = b[..<a] + b[(z + 1)...]
        if a > 0, !outside.contains(where: { $0.isLower || $0.isUpper }) { return string(b[(a + 1)..<z]) }
        return splitOn("\"", s).joined()
    }

    private static func settle(_ out: inout ParsedPlace) {
        if let c = out.place.city {
            if Gazetteer.isNewYork(c) { out.place.region = "NY" }
            out.place.city = Gazetteer.cityAsShown(c)
        }
        fill(&out)
        if out.place.city == nil, out.place.region == "DC" { out.place.city = "Washington"; out.knownCity = true }
        if out.place.city == nil, let v = out.place.venue, !out.knownVenue {
            // "Chicago Theatre, IL", "Milton Keynes National Bowl, England"
            let w = v.split(separator: " ").map(String.init)
            for n in [3, 2, 1] where w.count > n {
                let c = w[..<n].joined(separator: " ")
                guard Gazetteer.isCity(c) else { continue }
                // "St. Johns Church", "Paris Theatre" (London), "Dublin Castle" (Camden): a room may be named for a saint or a town far away.
                let isNamesake = foldKey(w[0]) == "st" || w.count == n + 1 && ["theatre", "theater", "castle", "church", "arms", "hotel", "cafe", "bar", "pub", "club", "house", "tavern", "street", "road"].contains(foldKey(w[n]))
                if out.place.region != nil || out.place.country != nil || !isNamesake && Gazetteer.foreignCountry(c) != nil && Gazetteer.hasVenueWord(words(v)) || Gazetteer.lendsItsName(c) && Gazetteer.venue(startingWith: w[n...].joined(separator: " "), in: c) != nil || Gazetteer.lendsItsName(c) && w[n...].allSatisfy({ Gazetteer.hasVenueWord([foldKey($0)]) || foldKey($0) == "civic" || foldKey($0) == "memorial" }) {
                    out.place.city = c; out.knownCity = true
                    if Gazetteer.lendsItsName(c), Gazetteer.venue(startingWith: w[n...].joined(separator: " "), in: c) != nil { out.knownVenue = true }
                    break
                }
            }
        }
        if out.place.country == nil, out.place.region == nil, let c = out.place.city, let r = Gazetteer.areaRegion(c) { out.place.region = r }
        if out.place.country == nil, out.place.region == nil, let c = out.place.city, let land = Gazetteer.foreignCountry(c), case let where_ = homeland(c, land, room: out.place.venue) { out.place.region = where_.region; out.place.country = where_.country }
    }

    /// "Jammin Java, Vienna" is in Virginia, and "Peterborough" could be in England or Ontario.
    private static func homeland(_ city: String, _ land: String, room: String?) -> (region: String?, country: String?) {
        let all = NameTables.towns(key: foldKey(city)), mine = all.filter { $0.country == land }.map(\.size).max()
        guard all.count > 1, let mine else { return (nil, land) }
        if let room {
            let there = Set(NameTables.rooms(key: Gazetteer.venueKey(room)).map(\.town)), hits = all.filter { there.contains($0.id) }
            if let h = hits.first { return hits.contains { $0.country != h.country || $0.region != h.region } ? (nil, hits.contains { $0.country == land } ? land : nil) : h.country == land ? (nil, land) : (h.region, h.region == nil ? h.country : nil) }
        }
        return (nil, mine < 3 && all.contains { $0.country != land && $0.size >= mine } ? nil : land)
    }

    /// Adds town and state from a room everyone knows, when what's written doesn't contradict it.
    static func fill(_ p: inout ParsedPlace) {
        if let v = p.place.venue, let room = roomInside(v, city: p.place.city) { p.place.venue = room }
        guard let venue = p.place.venue else { return }
        var hit = Gazetteer.venue(venue)
        if hit == nil { for bit in splitOn(", ", venue) where hit == nil && bit.utf8.count < venue.utf8.count { hit = Gazetteer.venue(bit) } }
        if hit == nil, let c = p.place.city { hit = Gazetteer.venue(venue + " " + c) }
        if hit == nil, let c = p.place.city, !Gazetteer.isBuilding(words(venue).last ?? ""), let full = Gazetteer.venue(startingWith: venue, in: c) { hit = full; p.place.venue = Gazetteer.withoutTown(full.place) }
        guard let known = hit?.place else { return }
        p.knownVenue = true
        // "Fillmore San Francisco", listed with its town to tell it from the others
        if let v = p.place.venue, let c = known.city, Gazetteer.withoutTown(known) != known.venue {
            if Gazetteer.venueKey(v) == Gazetteer.venueKey(known.venue ?? "") { p.place.venue = Gazetteer.withoutTown(known) }
            let w = v.split(separator: " ").map(String.init), n = c.split(separator: " ").count
            if w.count > n, PlaceResolver.sameCity(w.suffix(n).joined(separator: " "), c), !["of", "at"].contains(foldKey(w[w.count - n - 1])) { p.place.venue = trim(w.dropLast(n).joined(separator: " "), ",-") }
        }
        // A name in the local script comes out in full, and so does "930club".
        if Gazetteer.isNickname(venue) || !(p.place.venue ?? "").utf8.contains(where: { $0.isLower || $0.isUpper || $0.isDigit }) { p.place.venue = Gazetteer.withoutTown(known) }
        // A bare "Roxy" or "Olympia" stands in a dozen towns.
        if p.place.city == nil, p.place.region == nil, p.place.country == nil || p.place.country != known.country, Gazetteer.isCommonRoom(venue) { return }
        if p.place.city == nil, p.place.region == nil || p.place.region == known.region {
            p.place.city = known.city; p.place.region = known.region; p.cityFilled = true
            if p.place.country == nil { p.place.country = known.country }
        } else if p.place.region == nil, let c = p.place.city, let k = known.city, PlaceResolver.sameCity(c, k) {
            p.place.region = known.region
            if p.place.country == nil { p.place.country = known.country }
        }
    }

    /// "Fox Theatre Fox Theatre" → "Fox Theatre"
    private static func once(_ s: String) -> String {
        let w = s.split(separator: " ").map(String.init), n = w.count / 2
        return w.count >= 4 && w.count % 2 == 0 && words(w[..<n].joined(separator: " ")) == words(w[n...].joined(separator: " ")) ? w[..<n].joined(separator: " ") : s
    }

    // MARK: Radio

    /// Who sent the show out. Their own studios and halls are still rooms.
    private static let broadcasters: Set<String> = ["bbc", "vpro", "vara", "kro", "avro", "ncrv", "nps", "ndr", "wdr", "swr", "swr1", "swr2", "swr3", "swf", "swf3", "sdr", "sdr3", "br", "mdr", "rbb", "sfb", "rias", "zdf", "ard", "3sat", "orf", "drs", "srf", "rsi", "rai", "rtve", "tve", "rtbf", "vrt", "brt", "nrk", "yle", "rte", "cbc", "jjj", "arte", "rockpalast", "mtv", "vh1", "pbs", "hbo", "itv"]
    /// Initials that stand for a station and nothing else, and what its own rooms and programs are called
    private static let senders: Set<String> = ["vpro", "ndr", "wdr", "swr", "swr1", "swr2", "swr3", "swf", "swf3", "sdr", "sdr3", "mdr", "sfb", "orf"]
    private static let ownRooms = ["studio", "studios", "saal", "haus", "halle", "theater", "theatre", "fest", "festival", "festspiele", "konzert", "konzerte", "concert", "concerts", "nacht", "session", "sessions", "orchester", "chor", "band", "treff", "zeit", "reihe", "workshop", "club", "live", "jazz", "radio", "tv", "fernsehen", "kulisse", "garten", "open"]
    private static let afterBroadcaster: Set<String> = ["radio", "tv", "fm", "one", "two", "three", "concert", "in", "live", "broadcast", "session", "sessions", "rockpalast", "simulcast", "webcast"]
    private static func isBroadcaster(_ s: String) -> Bool {
        let w = words(s)
        guard let a = w.first, Gazetteer.venue(s) == nil else { return false }
        if ["triple j", "radio bremen", "radio france", "france inter", "radio nova", "europe 1", "radio luxembourg", "deutschlandfunk", "westwood one", "king biscuit", "king biscuit flower hour"].contains(w.joined(separator: " ")) { return true }
        return broadcasters.contains(a) && w.dropFirst().allSatisfy { afterBroadcaster.contains($0) || $0.utf8.allSatisfy(\.isDigit) }
    }
    /// "VPRO Paradiso", "BBC Radio 1 Hammersmith Odeon"
    private static func withoutBroadcaster(_ s: String) -> String {
        let w = s.split(separator: " ").map(String.init)
        guard w.count > 1, Gazetteer.venue(s) == nil else { return s }
        for n in stride(from: w.count - 1, to: 0, by: -1) where isBroadcaster(w[..<n].joined(separator: " ")) && w[0].utf8.allSatisfy({ $0.isUpper || $0.isDigit }) {
            let rest = w[n...].joined(separator: " ")
            // "NDR Fabrik": a room nobody here knows, and not one of the station's own
            if senders.contains(foldKey(w[0])), Gazetteer.venue(rest) == nil, rest.utf8.first?.isUpper == true, !rest.utf8.contains(where: \.isDigit), !words(rest).contains(where: { k in ownRooms.contains { k.hasSuffix($0) } }) { return rest }
            return Gazetteer.venue(rest) != nil && !words(rest).contains(where: { ["studio", "studios", "funkhaus", "maida", "theatre", "theater", "festival", "sendesaal", "club"].contains($0) && n < 2 }) ? rest : s
        }
        return s
    }

    static func isSession(_ s: String) -> Bool { let k = foldKey(s); return k.hasSuffix("session") || k.hasSuffix("sessions") }

    private static let radioWords: Set<String> = ["session", "sessions", "fm", "am", "radio", "studio", "studios", "broadcast", "simulcast", "webcast"]
    private static func callLetters(_ s: String) -> Bool {
        s.utf8.count == 4 && (s.utf8.first == 75 || s.utf8.first == 87) && s.utf8.allSatisfy(\.isUpper) || s.hasSuffix("-FM")
    }
    /// "KSAN broadcast", "WNEW-FM 102.7"
    private static func isBroadcast(_ s: String) -> Bool {
        let w = s.split(separator: " ").map(String.init)
        guard let c = w.first, callLetters(c) else { return false }
        return w.dropFirst().allSatisfy { let k = foldKey($0); return k != "studio" && k != "studios" && (radioWords.contains(k) || $0.utf8.allSatisfy { $0.isDigit || $0 == 46 }) }
    }

    /// "KEXP session", "KEXP 90.3 Seattle": a radio station's call letters
    private static func station(_ s: String) -> ParsedPlace? {
        let w = s.split(separator: " ").map { trim(String($0), ",()") }
        guard let c = w.first, w.count <= 7, callLetters(c) else { return nil }
        let rest = w.dropFirst().filter { !$0.isEmpty && !radioWords.contains(foldKey($0)) && !$0.utf8.allSatisfy { $0.isDigit || $0 == 46 } }
        guard rest.count < w.count - 1 || w.count == 1 else { return nil }
        // In a line all in capitals any four letters look like a station.
        if w.count == 1 { return nil }
        var out = rest.isEmpty ? ParsedPlace() : parse(rest.joined(separator: " "))
        if out.place.city == nil, let v = out.place.venue, Gazetteer.isCity(v) { out.place.city = v; out.knownCity = true }
        guard rest.isEmpty || out.place.city != nil else { return nil }
        out.place.venue = c; out.venueWord = true
        return out
    }

    // MARK: Doubts

    private static let strongFixes = ["actually ", "i mean ", "should be ", "correct venue is ", "correction: ", "really the ", "(no, ", "(no ", " no, it was ", " no it was "]
    private static let mildFixes = [" it was ", " it's ", " this is ", " rather ", " but ", " no, ", " no "]
    /// People correct themselves on the line: "Belly Up... I mean the Double Diamond", "Roseland (actually the Orpheum), Boston".
    private static func corrected(_ s: String) -> ParsedPlace? {
        let b = Bytes(s.utf8), l = b.map(\.lower)
        let mild = l.starts(with: Bytes("not ".utf8)) || l.starts(with: Bytes("no wait".utf8)) || find(" no wait", in: l) != nil || find(" not ", in: l) != nil || find("...", in: b) != nil || b.contains(63)
        guard let (at, end) = (strongFixes + (mild ? mildFixes : [])).lazy.compactMap({ m in find(m, in: l).map { ($0, $0 + m.utf8.count) } }).first(where: { $0.1 < b.count }) else { return nil }
        var after = string(b[end...])
        for _ in 0..<3 {
            for m in ["no ", "no, ", "wait ", "wait, ", "it was ", "it's ", "that's ", "this is ", "was ", "at ", "in "] where after.lowercased().hasPrefix(m) { after = String(after.dropFirst(m.count)) }
        }
        var out = parse(after)
        guard out.place != Place() else { return nil }
        if out.place.city == nil || out.cityFilled || out.place.region == nil, at > 0 {
            let old = parse(trim(string(b[..<at]), "(,.? "))
            if out.place.city == nil, !old.cityFilled, old.place.city != nil { out.place.city = old.place.city; out.knownCity = old.knownCity; out.place.region = old.place.region; out.place.country = old.place.country }
            // "Fox Theatre, actually Denver": only the town was wrong.
            if out.place.venue == nil, old.place.venue != nil { out.place.venue = old.place.venue; out.venueWord = old.venueWord; out.knownVenue = old.knownVenue }
        }
        return out
    }

    /// Guesswork written down as such keeps its town, if one is named, and loses its certainty.
    static func isHedged(_ s: String) -> Bool {
        let l = Bytes(s.utf8).map(\.lower)
        return l.contains(63) || ["unsure", "not sure", "maybe ", "i think", "probably", "possibly", "i guess", "could be "].contains { find($0, in: l) != nil }
    }
    private static func hedge(_ s: String) -> ParsedPlace? {
        guard isHedged(s) else { return nil }
        let l = Bytes(s.utf8).map(\.lower)
        var out = ParsedPlace(); out.hedged = true
        // One mark after an otherwise clean line leaves the name in place, mark and all, to be asked about.
        if l.last == 63, l.filter({ $0 == 63 }).count == 1, find("(?", in: l) == nil {
            var p = parse(string(s.utf8.dropLast()))
            guard p.strength > 0 else { return out }
            p.hedged = true
            if let v = p.place.venue { p.place.venue = v + "?" }
            return p
        }
        let w = trim(s).split(whereSeparator: { " ,;.?!()".contains($0) }).map(String.init)
        for n in [3, 2, 1] { for i in w.indices where i + n <= w.count {
            let t = w[i..<(i + n)].joined(separator: " ")
            if t.utf8.first?.isUpper == true, Gazetteer.isCity(t) {
                out.place.city = Gazetteer.cityAsShown(t); out.knownCity = true
                if i + n < w.count, Gazetteer.isRegionCode(w[i + n]) { out.place.region = Gazetteer.region(w[i + n])?.code }
                return out
            }
        } }
        return out
    }

    /// ID3v1 stops at 30 characters: "Paramount Theatre D" was going to be Denver.
    static func dropCutWord(_ p: ParsedPlace) -> ParsedPlace {
        guard let v = p.place.venue, p.place.city == nil || p.cityFilled else {
            var q = p; if !p.knownCity { q.place.city = nil }; return q
        }
        let w = v.split(separator: " ").map(String.init)
        guard w.count > 1, !p.knownVenue else { return p }
        let short = w.dropLast().joined(separator: " ")
        guard Gazetteer.hasVenueWord(words(short)), !Gazetteer.hasVenueWord(words(w[w.count - 1])) else { return p }
        return parse(short)
    }
}

private extension PlaceParser.Part {
    /// A town we know at the end of the words: "Fox Theatre Atlanta" → "Atlanta".
    var lastTown: String? {
        let w = text.split(separator: " ").map(String.init)
        for n in [3, 2, 1] where w.count > n {
            let t = w.suffix(n).joined(separator: " ")
            if Gazetteer.isCity(t), !["of", "the"].contains(foldKey(w[w.count - n - 1])) { return t }
        }
        return nil
    }
}
