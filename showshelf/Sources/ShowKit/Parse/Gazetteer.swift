/// Looks names up in the hand-written lists. A miss is normal and must never count against a name.
enum Gazetteer {
    struct Band: Sendable { var name: String; var isCommonWord: Bool }
    struct Region: Sendable { var code: String; var country: String? }

    /// Band names that are also ordinary words or towns: only a whole, standalone match counts.
    private static let commonWords: Set<String> = [
        "yes", "free", "love", "rush", "heart", "boston", "chicago", "cake", "can", "focus", "traffic", "kansas", "rainbow", "them",
        "band", "who", "gong", "journey", "zero", "camel", "taste", "faces", "queen", "television", "eagles", "stones", "police", "cure",
        "pulp", "wings", "outlaws", "styx", "tool", "utopia", "cream", "slip", "duo", "word", "national", "free", "trax", "lotus", "clash",
        "jam", "garcia", "reconstruction", "caravan", "blur", "muse", "particle", "genesis", "cracker", "guster", "dispatch", "lettuce",
        "conspirator", "soulive", "love", "boston", "meters", "motet", "werks", "radiators", "television", "doors", "prince", "shakti", "dead", "panic", "dylan", "mule", "biscuits", "springsteen", "floyd", "sabbath", "maiden", "priest", "tull", "airplane", "creedence",
        "low", "ride", "area", "wire", "magma", "ange", "dio", "saxon", "exodus", "testament", "destruction", "discharge", "dismember", "obituary", "carcass", "immortal", "emperor", "suicide", "avail", "oregon", "nucleus", "masada", "embryo", "faust", "goblin", "triana", "boris", "swans", "pixies", "tortoise", "slade", "accept", "venom", "sodom", "mayhem", "misfits", "subhumans", "pentagram", "scorpions", "happy end", "fall", "ex", "pogues", "entombed", "damned", "undertones", "exploited", "descendents", "replacements", "breeders", "waterboys", "dubliners", "mutantes", "bathory", "anthrax", "pentangle", "planxty", "slint", "codeine",
        "culture", "neu", "kult", "republika", "kino", "ghost", "magazine", "lush", "luna", "sleep", "overkill", "autopsy", "coroner", "cameo", "zapp", "polvo", "pavement", "lucero", "shellac", "high rise", "third world", "black flag", "big black", "black star", "church", "clean", "saints", "chills"]

    private static let bands: (names: [String: Band], initials: [String: [String]]) = {
        var names: [String: Band] = [:], initials: [String: [String]] = [:]
        let commonWords = Self.commonWords.union(moreCommonNames.split(separator: "|").map(String.init))
        for row in bandRows.split(separator: "\n") + moreBandRows.split(separator: "\n") {
            let p = row.split(separator: "|", omittingEmptySubsequences: false)
            guard p.count == 3 else { continue }
            let name = String(p[0])
            for n in [name] + p[1].split(separator: ",").map(String.init).filter({ !$0.hasPrefix(" ") }) {
                let k = bandKey(n)
                // "Sun Ra Arkestra" is said that way on purpose; only shorter or odd spellings turn into the usual name.
                if names[k] == nil { names[k] = Band(name: k.hasPrefix(bandKey(name) + " ") && !k.contains(" and his ") ? n : name, isCommonWord: commonWords.contains(k)) }
            }
            names[bandKey(name)] = Band(name: name, isCommonWord: commonWords.contains(bandKey(name)))
            for a in p[2].split(separator: ",") { initials[String(a), default: []].append(name) }
        }
        for (k, n) in numberNames where names[bandKey(k)] == nil { names[bandKey(k)] = Band(name: n, isCommonWord: false) }
        return (names, initials)
    }()

    /// "The Band" and "Band" compare equal; so do "&" and "and".
    static func bandKey(_ s: String) -> String {
        let k = foldKey(s)
        return k.hasPrefix("the ") && k.utf8.count > 4 ? String(k.dropFirst(4)) : k
    }

    static var allBands: [(key: String, name: String, isCommonWord: Bool)] { bands.names.map { ($0.key, $0.value.name, $0.value.isCommonWord) }.sorted { $0.0 < $1.0 } }
    static func band(_ s: String) -> Band? { bands.names[bandKey(s)] }
    static func bands(initials: String) -> [String] { bands.initials[foldKey(initials)] ?? [] }

    /// Bands whose names read like a year, a date or a count.
    static let numberNames = ["the 1975": "The 1975", "1964 the tribute": "1964 The Tribute", "10000 maniacs": "10,000 Maniacs", "10 000 maniacs": "10,000 Maniacs", "10cc": "10cc", "3 doors down": "3 Doors Down", "38 special": ".38 Special",
        "blink 182": "blink-182", "sum 41": "Sum 41", "matchbox 20": "Matchbox Twenty", "level 42": "Level 42", "ub40": "UB40", "maroon 5": "Maroon 5", "the b 52s": "The B-52s", "b 52s": "The B-52s", "7 walkers": "7 Walkers", "2 skinnee js": "2 Skinnee J's", "13th floor elevators": "13th Floor Elevators"]

    /// "SCI" for the String Cheese Incident: a name on the list that is only its letters. "Stones" is a word of the name.
    static func isLetters(_ s: String, for name: String) -> Bool {
        let k = foldKey(s)
        return k.utf8.count <= 5 && bands(initials: k).contains(name) && !foldKey(name).split(separator: " ").contains { $0.hasPrefix(k) }
    }

    /// Initials that mean one band wherever tapes are traded. Two letters could be anybody's.
    static func isTelling(initials: String, traded: Bool = false) -> Bool { let k = foldKey(initials); return k.utf8.count > 2 || k == "gd" || traded && k == "ph" }

    private static let relatives: [String: Set<String>] = {
        var out: [String: Set<String>] = [:]
        for row in relativeRows.split(separator: "\n") {
            let p = row.split(separator: "|").map { bandKey(String($0)) }
            out[p[0]] = Set(p.dropFirst())
        }
        return out
    }()
    static func isSideProject(_ a: String, of b: String) -> Bool { relatives[bandKey(b)]?.contains(bandKey(a)) ?? false }

    /// By number of words and letters: at most two words are off, by a letter each, so only names about as long can match.
    private static let spellings: [Int: [(words: [Bytes], band: Band)]] = {
        var out: [Int: [(words: [Bytes], band: Band)]] = [:]
        for (k, b) in bands.names where k.utf8.count >= 6 && !b.isCommonWord {
            let w = k.split(separator: " ").map { Bytes($0.utf8) }
            out[w.count * 256 + k.utf8.count, default: []].append((w, b))
        }
        return out
    }()
    /// The band somebody meant by "Greatful Dead" or "Alman Brothers Band"; nil when two could be meant.
    static func misspelled(_ s: String) -> Band? {
        let k = bandKey(s)
        guard k.utf8.count >= 6, k.utf8.count < 60, bands.names[k] == nil else { return nil }
        let w = k.split(separator: " ").map { Bytes($0.utf8) }
        var hit: Band?
        for size in (k.utf8.count - 2)...(k.utf8.count + 2) { for (n, b) in spellings[w.count * 256 + size] ?? [] {
            // A single word has to start right.
            if n[0][0] != w[0][0], n.count == 1 || k.utf8.count < 17 { continue }
            if n.count == 2, n[0][0] != w[0][0], n[1] != w[1] { continue }
            var off = 0
            // One odd letter is a slip when the rest of a long name is right.
            let right = zip(w, n).reduce(0) { $0 + ($1.0 == $1.1 ? $1.0.count : 0) }
            for (x, y) in zip(w, n) where x != y {
                off += 1
                let (s, l) = x.count < y.count ? (x, y) : (y, x)
                let plural = n.count > 1 && l.count == s.count + 1 && l.last == 115 && s.count >= 4 && l.starts(with: s)
                if off > 2 || !(isSlip(x, y) || n.count > 1 && s.count == 3 && l.count == 4 && l.starts(with: s) && l[3] == l[2] || plural || right >= 12 && s.count >= 4 && Facts.editDistance(string(x), string(y), limit: 1) == 1) { off = 9; break }
            }
            if off > 0, off < 9 { if let h = hit, h.name != b.name { return nil }; hit = b }
        } }
        return hit
    }

    /// Two spellings of one word: a letter doubled or not, two swapped, a wrong vowel, or one missing from a long word.
    /// "Moose" is not a slip for "Goose".
    static func isSlip(_ a: Bytes, _ b: Bytes) -> Bool {
        let (s, l) = a.count <= b.count ? (a, b) : (b, a)
        guard s.count >= 4, l.count - s.count <= 1, s[0] == l[0] else { return false }
        func vowel(_ c: UInt8) -> Bool { [97, 101, 105, 111, 117, 121].contains(c) }
        guard let i = s.indices.first(where: { s[$0] != l[$0] }) ?? (l.count > s.count ? s.count : nil) else { return true }
        if l.count > s.count {
            guard s[i...].elementsEqual(l[(i + 1)...]) else { return false }
            return l[i] == l[i - 1] || vowel(l[i]) && l.count >= 6 && i < s.count || l.count >= 8 && i < s.count
        }
        let rest = s.indices.filter { s[$0] != l[$0] }
        if rest.count == 2, rest[1] == i + 1, s[i] == l[i + 1], s[i + 1] == l[i] { return s.count >= 5 }
        return s.count >= 6 && rest.count <= (s.count >= 8 ? 2 : 1) && rest.allSatisfy { vowel(s[$0]) && vowel(l[$0]) || [s[$0], l[$0]].sorted() == [109, 110] }
    }

    /// Longest band name at the front of `words`, with how many words it used.
    static func bandPrefix(_ w: [String]) -> (Band, Int)? {
        let skip = w.first == "the" ? 1 : 0
        var n = min(w.count - skip, 9)
        while n > 0 {
            let k = w[skip..<(skip + n)].joined(separator: " ")
            if let b = bands.names[k] { return (b, n + skip) }
            n -= 1
        }
        return nil
    }

    struct Venue: Sendable { var place: Place }
    private static var venues: [String: Venue] { rooms.byName }
    /// "Radio City" is Radio City Music Hall: names (marked ~ in the list) that fans use and nobody prints on a ticket
    static func fullName(_ s: String) -> String? { let k = venueKey(s); return rooms.byName[k] == nil ? nil : rooms.nicknames[k] }
    private static let rooms: (byName: [String: Venue], nicknames: [String: String]) = {
        var out: [String: Venue] = [:], nicknames: [String: String] = [:], clash: Set<String> = []
        func text(_ s: Substring) -> String? { s.isEmpty ? nil : String(s) }
        for row in venueRows.split(separator: "\n") {
            let p = row.split(separator: "|", omittingEmptySubsequences: false)
            guard p.count == 5 else { continue }
            let v = Venue(place: Place(venue: String(p[0]), city: text(p[1]), region: text(p[2]), country: text(p[3])))
            for n in [p[0]] + p[4].split(separator: ",") {
                let k = venueKey(String(n))
                if n.utf8.first == 126 { nicknames[k] = String(p[0]) }
                if let old = out[k], old.place.city != v.place.city { clash.insert(k) }
                out[k] = v
            }
        }
        for k in clash { out[k] = nil }
        return (out, nicknames)
    }()

    static func venueKey(_ s: String) -> String {
        let w = foldKey(s).split(separator: " ").map { $0 == "theater" ? "theatre" : $0 == "amphitheater" ? "amphitheatre" : $0 == "centre" ? "center" : $0 }
        return (w.first == "the" && w.count > 1 ? w.dropFirst() : w[...]).joined(separator: " ")
    }
    private static let roomKeys: Set<String> = Set(venueRows.split(separator: "\n").flatMap { r -> [String] in
        let p = r.split(separator: "|", omittingEmptySubsequences: false)
        guard p.count == 5 else { return [] }
        let bare = withoutTown(Place(venue: String(p[0]), city: String(p[1]))) ?? ""
        let short = bare.split(separator: " ").count == 2 && isBuilding(foldKey(String(bare.split(separator: " ")[1]))) ? [Substring(bare.split(separator: " ")[0])] : []
        return ([p[0], Substring(bare)] + short + p[4].split(separator: ",")).map { venueKey(String($0)) }
    })
    /// A room on the list, even one of several by that name.
    static func isRoom(_ s: String) -> Bool { roomKeys.contains(venueKey(s)) }
    static func venue(_ s: String) -> Venue? {
        let k = venueKey(s)
        // "930club", "7thStEntry"
        return venues[k] ?? (k.utf8.count > 6 && !k.utf8.contains(32) ? oneWord[k] : nil)
    }
    /// Rooms by this very name are known in ten towns or more.
    static func isCommonRoom(_ s: String) -> Bool { Set(NameTables.rooms(key: venueKey(s)).map(\.town)).count >= 10 }
    private static let oneWord: [String: Venue] = {
        var out: [String: Venue] = [:]
        for (k, v) in venues where k.split(separator: " ").count > 1 {
            let one = k.split(separator: " ").joined()
            if Gazetteer.bands.names[one] == nil, !isCity(one) { out[one] = v }
        }
        return out
    }()
    /// "Orpheum Theatre Boston" is how the list tells the Orpheums apart, not what the room is called.
    static func withoutTown(_ p: Place) -> String? {
        guard let v = p.venue, let c = p.city else { return p.venue }
        let w = v.split(separator: " "), n = c.split(separator: " ").count
        // "Milton Keynes National Bowl": big outdoor sites carry the town in front, for people coming from elsewhere.
        if w.count > n + 1, let kind = words(v).last, ["bowl", "stadium", "park", "racecourse", "showground", "showgrounds", "speedway"].contains(kind),
           foldKey(w[..<n].joined(separator: " ")) == foldKey(c), !["county", "state", "city", "municipal", "university", "memorial", "international"].contains(foldKey(String(w[n]))) { return w[n...].joined(separator: " ") }
        guard w.count > n, foldKey(cityName(w.suffix(n).joined(separator: " "))) == foldKey(cityName(c)), !v.utf8.contains(40) else { return v }
        return w.dropLast(n).joined(separator: " ")
    }
    /// "First Ave" for First Avenue: a cut-off word nobody would put on a poster.
    static func isNickname(_ s: String) -> Bool { ["first ave", "1st ave", "1st avenue", "the cap", "cap theatre"].contains(foldKey(s)) || !s.utf8.contains(32) && venues[venueKey(s)] == nil && venue(s) != nil }
    private static let venuesByCity: [String: [(venue: Venue, key: String)]] = {
        var out: [String: [(venue: Venue, key: String)]] = [:]
        for row in venueRows.split(separator: "\n") {
            let p = row.split(separator: "|", omittingEmptySubsequences: false)
            if p.count == 5, let v = venue(String(p[0])) { out[foldKey(String(p[1])), default: []].append((v, venueKey(withoutTown(v.place) ?? "") + " ")) }
        }
        return out
    }()
    /// "Great American" in San Francisco: a known room cut short, when only one there begins that way.
    static func venue(startingWith s: String, in city: String) -> Venue? {
        let k = venueKey(s) + " "
        guard k.utf8.count > 5, let all = venuesByCity[foldKey(cityName(city))] else { return nil }
        // Only the kind of building may be missing: "World Cafe" isn't short for "World Cafe Live".
        let hits = all.filter { $0.key == k || $0.key.hasPrefix(k) && hasVenueWord([String($0.key.split(separator: " ").last!)]) }
        return hits.count == 1 ? hits[0].venue : nil
    }

    /// The well-known room somebody meant by "Wembly Areena, London"; nil when two could be meant. Without a town only a long name will do.
    static func misspelledVenue(_ s: String, in city: String?) -> Place? {
        let k = squashed(s), b = Bytes(k.utf8), digits = b.filter(\.isDigit)
        guard b.count >= (city == nil ? 14 : 8), b.count < 60, venue(s) == nil, let first = b.first else { return nil }
        // Every other town has a Capitol or a Majestic, and somebody spells one of them that way.
        if city == nil, let last = words(s).last, ["theatre", "theater", "hall", "club", "ballroom"].contains(last) { return nil }
        let limit = b.count >= 12 ? 2 : 1
        var hit: Venue?, best = limit + 1
        for (name, v) in squashedVenues where name.utf8.first == first && abs(name.utf8.count - b.count) <= limit {
            if let city, v.place.city.map({ PlaceResolver.sameCity($0, city) }) != true { continue }
            guard name.utf8.filter(\.isDigit) == digits else { continue }
            let d = Facts.editDistance(k, name, limit: limit)
            if d < best { best = d; hit = v } else if d == best, d <= limit, hit?.place.venue != v.place.venue { hit = nil }
        }
        return best <= limit ? hit?.place : nil
    }
    private static func squashed(_ s: String) -> String { venueKey(s).split(separator: " ").joined() }
    private static let squashedVenues: [(String, Venue)] = venues.map { ($0.key.split(separator: " ").joined(), $0.value) }.filter { $0.0.utf8.count >= 7 }.sorted { $0.0 < $1.0 }

    private static let regions: [String: Region] = {
        var out: [String: Region] = [:]
        for (rows, country) in [(regionRows, "USA"), (provinceRows, nil as String?)] {
            for row in rows.split(whereSeparator: { $0 == "|" || $0 == "\n" }) {
                guard let sp = row.firstIndex(of: " ") else { continue }
                let r = Region(code: String(row[..<sp]), country: country ?? (row[..<sp].count == 2 ? "Canada" : "Australia"))
                out[foldKey(String(row[..<sp]))] = r
                out[foldKey(String(row[row.index(after: sp)...]))] = r
            }
        }
        out["pq"] = out["qc"]; out["ont"] = out["on"]; out["mass"] = out["ma"]; out["calif"] = out["ca"]; out["colo"] = out["co"]
        out["conn"] = out["ct"]; out["penn"] = out["pa"]; out["d c"] = out["dc"]; out["n y"] = out["ny"]; out["n j"] = out["nj"]
        out["r i"] = out["ri"]; out["n c"] = out["nc"]; out["s c"] = out["sc"]; out["n h"] = out["nh"]; out["n m"] = out["nm"]; out["tenn"] = out["tn"]; out["wash"] = out["wa"]; out["ariz"] = out["az"]; out["ill"] = out["il"]; out["mich"] = out["mi"]; out["minn"] = out["mn"]; out["wisc"] = out["wi"]; out["wis"] = out["wi"]; out["fla"] = out["fl"]; out["tex"] = out["tx"]; out["okla"] = out["ok"]; out["ore"] = out["or"]; out["ind"] = out["in"]; out["neb"] = out["ne"]; out["nev"] = out["nv"]; out["mont"] = out["mt"]; out["virg"] = out["va"]; out["w va"] = out["wv"]; out["la"] = out["la"]
        out["b c"] = out["bc"]; out["n s w"] = out["nsw"]; out["que"] = out["qc"]; out["alta"] = out["ab"]; out["sask"] = out["sk"]; out["man"] = out["mb"]
        return out
    }()
    static func region(_ s: String) -> Region? { regions[foldKey(s)] }
    static func isRegionCode(_ w: String) -> Bool {
        let b = Bytes(w.utf8)
        return b.count >= 2 && b.count <= 3 && b.allSatisfy(\.isUpper) && regions[foldKey(w)] != nil
    }

    private static let brazilStates: Set<String> = ["AC", "AL", "AM", "AP", "BA", "CE", "DF", "ES", "GO", "MA", "MG", "MS", "MT", "PA", "PB", "PE", "PI", "PR", "RJ", "RN", "RO", "RR", "RS", "SC", "SE", "SP", "TO"]
    static func isBrazilState(_ s: String) -> Bool { brazilStates.contains(s) }

    private static let countries: [String: String] = {
        var out: [String: String] = [:]
        for row in countryRows.split(whereSeparator: { $0 == "|" || $0 == "\n" }) {
            let p = row.split(separator: ",")
            for n in p { out[foldKey(String(n))] = String(p[0]) }
        }
        out["u s a"] = "USA"; out["u k"] = "UK"
        return out
    }()
    static func country(_ s: String) -> String? {
        let k = foldKey(s)
        guard let c = countries[k] else { return nil }
        // "Ísland" is Iceland; "Long Island" isn't.
        if k == "island", s.utf8.first == 73 || s.utf8.first == 105 { return nil }
        // "it", "be", "at", "us" are words before they are countries.
        return k.utf8.count == 2 && Bytes(s.utf8).contains(where: \.isLower) ? nil : c
    }

    private static let cities: Set<String> = {
        var out: Set<String> = []
        for rows in [cityRows, moreCityRows, townRows] { for c in rows.split(whereSeparator: { $0 == "," || $0 == "\n" }) { out.insert(foldKey(String(c))) } }
        for (k, _) in cityNames { out.insert(k) }
        for row in venueRows.split(separator: "\n") {
            let p = row.split(separator: "|", omittingEmptySubsequences: false)
            if p.count == 5, !p[1].isEmpty { out.insert(foldKey(String(p[1]))) }
        }
        return out
    }()
    static func isCity(_ s: String) -> Bool { let k = foldKey(s); return cities.contains(k) || foreign[k] != nil || areas[k] != nil }

    /// Islands and stretches of country people name instead of the town.
    private static let areas: [String: String] = {
        var out: [String: String] = [:]
        for (state, names) in ["MA": "Martha's Vineyard,Marthas Vineyard,Nantucket,Cape Cod,The Berkshires", "NY": "Long Island,Fire Island,The Hamptons,Shelter Island,The Catskills", "NC": "Outer Banks,The Outer Banks", "CA": "Big Sur,Napa Valley,Catalina Island,Lake Arrowhead",
                              "HI": "Maui,Oahu,Kauai", "MI": "Mackinac Island", "RI": "Block Island", "NJ": "Long Beach Island", "WA": "Orcas Island,San Juan Island,Whidbey Island,Vashon Island", "ME": "Mount Desert Island", "SC": "Hilton Head,Hilton Head Island,Isle of Palms", "GA": "Tybee Island,St. Simons Island", "FL": "Florida Keys,The Florida Keys", "BC": "Salt Spring Island,Vancouver Island"] {
            for n in names.split(separator: ",") { out[foldKey(String(n))] = state }
        }
        return out
    }()
    static func areaRegion(_ s: String) -> String? { areas[foldKey(s)] }

    private static let cityNames: [String: String] = {
        var out: [String: String] = [:]
        for rows in [cityAliasRows, townLanguageRows] {
            for row in rows.split(whereSeparator: { $0 == "|" || $0 == "\n" }) {
                let p = row.split(separator: ",")
                for n in p { out[foldKey(String(n))] = String(p[0]) }
            }
        }
        return out
    }()
    /// The town's English name, however it was written. For comparing; people read `cityAsShown`.
    static func cityName(_ s: String) -> String { cityNames[foldKey(s)] ?? s }

    /// Nicknames and initials nobody would use for anything but the town.
    private static let shortCities = ["nyc": "New York", "n y c": "New York", "sf": "San Francisco", "s f": "San Francisco", "slc": "Salt Lake City", "mtl": "Montréal", "atl": "Atlanta", "philly": "Philadelphia", "la": "Los Angeles", "l a": "Los Angeles", "nola": "New Orleans", "kc": "Kansas City", "mpls": "Minneapolis", "minneap": "Minneapolis", "wash dc": "Washington", "rio": "Rio de Janeiro", "bs as": "Buenos Aires", "bsas": "Buenos Aires", "mexico df": "Mexico City", "mexico d f": "Mexico City", "ciudad de mexico": "Mexico City", "cdmx": "Mexico City",
        // A visitor's name for a town: neither the town's own nor the English one
        "nueva york": "New York", "nova york": "New York", "nova iorque": "New York", "londres": "London", "londra": "London", "londen": "London", "filadelfia": "Philadelphia", "nueva orleans": "New Orleans", "kopenhagen": "Copenhagen", "kopenhamn": "Copenhagen", "tokio": "Tokyo", "moskau": "Moscow", "keulen": "Cologne", "mailand": "Milan", "parigi": "Paris", "parijs": "Paris", "berlijn": "Berlin", "berlino": "Berlin", "wenen": "Vienna",
        "washington dc": "Washington", "washington d c": "Washington", "new york city": "New York", "manhattan": "New York", "ft collins": "Fort Collins", "ft worth": "Fort Worth", "ft lauderdale": "Fort Lauderdale", "ft wayne": "Fort Wayne",
        "duesseldorf": "Düsseldorf", "zuerich": "Zürich", "malmoe": "Malmö",
"muenchen": "München", "koeln": "Köln", "nuernberg": "Nürnberg", "kobenhavn": "København",
        "спб": "Санкт-Петербург", "мск": "Москва", "екб": "Екатеринбург", "нск": "Новосибирск"]
    static func isShortCity(_ s: String) -> Bool { let k = foldKey(s); return shortCities[k] != nil && (k != "la" && k != "l a" || s.utf8.contains(46)) }
    static func isNewYork(_ s: String) -> Bool { ["nyc", "n y c", "new york city", "manhattan", "brooklyn", "queens"].contains(foldKey(s)) }
    /// The town as written, unless it was written short or in characters that English pages always spell out.
    static func cityAsShown(_ s: String) -> String {
        if let full = shortCities[foldKey(s)] { return full }
        return s.utf8.contains { $0.isLower || $0.isUpper || $0 == 0xD0 || $0 == 0xD1 } ? s : cityName(s)
    }
    /// Towns that put their name on their halls, and that aren't people's names or other towns' too.
    private static let lenders: Set<String> = {
        var out: Set<String> = []
        for c in lenderRows.split(whereSeparator: { $0 == "," || $0 == "\n" }) { out.insert(foldKey(String(c))) }
        return out
    }()
    static func lendsItsName(_ s: String) -> Bool { lenders.contains(foldKey(s)) }
    /// 東京… and 大阪… at the front of a hall's name.
    static func eastAsianCity(startOf s: String) -> String? {
        guard let c = s.utf8.first, c >= 0xE3, c <= 0xE9 else { return nil }
        for (name, city) in cityNames where name.utf8.first! >= 0xE3 && s.hasPrefix(name) { return city }
        return nil
    }
    private static let neighborhoods: Set<String> = {
        var out: Set<String> = []
        for c in neighborhoodRows.split(whereSeparator: { $0 == "," || $0 == "\n" }) { out.insert(foldKey(String(c))) }
        return out
    }()
    static func isNeighborhood(_ s: String) -> Bool { neighborhoods.contains(foldKey(s)) }

    /// Towns outside the USA whose name points at one country.
    private static let foreign: [String: String] = {
        var out: [String: String] = [:]
        for row in foreignRows.split(separator: "\n") {
            let p = row.split(separator: ":")
            guard p.count == 2 else { continue }
            for c in p[1].split(separator: ",") { out[foldKey(trim(String(c)))] = String(p[0]) }
        }
        return out
    }()
    static func foreignCountry(_ city: String) -> String? { foreign[foldKey(city)] ?? foreign[foldKey(cityName(city))] }

    private static let venueWords: Set<String> = [
        "hall", "theatre", "theater", "theatres", "arena", "auditorium", "center", "centre", "coliseum", "colosseum", "stadium", "ballroom",
        "club", "park", "amphitheatre", "amphitheater", "amphitheatre", "pavilion", "garden", "gardens", "university", "college", "church",
        "cafe", "lounge", "bar", "tavern", "house", "room", "festival", "fest", "farm", "farms", "field", "fields", "fairgrounds", "fairground",
        "opera", "casino", "palace", "forum", "gym", "gymnasium", "school", "saloon", "inn", "hotel", "playhouse", "barn", "ranch", "winery",
        "brewery", "speedway", "raceway", "civic", "memorial", "halle", "zentrum", "salle", "zenith", "fieldhouse", "armory", "armoury",
        "pub", "grill", "cinema", "odeon", "plaza", "resort", "bowl", "studio", "studios", "museum", "library", "chapel", "cathedral",
        "temple", "lodge", "campground", "campgrounds", "beach", "pier", "dome", "rink", "ampitheatre", "ampitheater", "nightclub", "taproom",
        "music", "stage", "union", "polo", "grounds", "academy", "roadhouse", "loft", "warehouse", "depot", "station", "cellar", "keller",
        "teatro", "stadthalle", "sporthalle", "stadion", "arts", "conservatory", "commons", "green", "amphitheatre", "jamboree", "fairgrounds",
        "stadio", "teatro", "estadio", "halli", "zaal", "sporthal", "schlachthof", "philharmonie", "vfw", "legion", "shop", "session", "sessions", "town", "sala", "palais", "palasport", "parc", "schouwburg", "pub", "hangar", "yard", "mansion", "lawn", "mall", "quad", "institute",
        "aud", "ctr", "amph", "coffeehouse", "coffee", "roadhouse", "danceteria", "discotheque", "disco", "bandshell", "waterfront", "fillmore", "orpheum", "paramount", "palladium", "roxy", "rialto", "hippodrome", "coliseo", "auditori", "auditorio", "auditorium", "anfiteatro", "arene", "arenes", "stade", "kulturhaus",
        "konserthuset", "koncerthuset", "konzerthaus", "palazzo", "palazzetto", "palasport", "piazza", "piscine", "patinoire", "maison", "espace", "teater", "teatr", "teatret", "klub", "hala", "kaikan", "budokan", "koseinenkin", "kokaido", "dom", "bbc", "records", "bookstore", "winebar", "brewpub", "rathskeller", "ratskeller", "rec", "racetrack", "race", "velodrome", "velodromo", "castle", "abbey", "schloss", "amphitheatre", "courtyard",
        "palac", "palacio", "pavelló", "pabellon", "pavello", "kultury", "polideportivo", "plaza", "praca", "ginasio", "ginasium", "domkirke", "kirke", "kirche", "kyrka", "eglise", "chiesa", "iglesia", "volkshaus", "folkets", "jugendhaus", "zelt", "zeltmusikfestival", "messehalle", "festhalle", "festsaal", "kesselhaus", "nosturi", "sporthall", "ishall", "ishallen", "hallenstadion", "sportpaleis", "musikhalle", "liederhalle", "opernhaus", "operahuset", "spodek", "torwar", "stodola",
        "арена", "стадион", "дворец", "театр", "клуб", "зал"]
    private static let venueEndings = ["halle", "theater", "theatre", "hallen", "haus", "huset", "saal", "zaal", "stadion", "buhne", "palast", "gebouw", "fabrik", "teatern", "teatret", "talo", "hall", "keller", "klubi", "kirche", "kirke", "kyrkan", "kyrka", "church", "huis", "house", "bunker", "scheune", "arena", "club", "palatset", "parken", "slottet", "salen"]
    /// Parts of Japanese and Chinese hall names.
    private static let eastAsianEndings = ["ホール", "会館", "公会堂", "ドーム", "アリーナ", "スタジアム", "武道館", "劇場", "体育館", "クラブ", "シアター", "音楽堂", "球場", "體育館", "會館", "劇院"]
    static func hasVenueWord(_ keys: [String]) -> Bool {
        keys.contains { k in
            if venueWords.contains(k) { return true }
            if let c = k.utf8.first, c >= 0xE3, c <= 0xE9 { return eastAsianEndings.contains { k.hasSuffix($0) } }
            return k.utf8.count > 7 && venueEndings.contains { k.hasSuffix($0) }
        }
    }
    private static let buildings: Set<String> = ["hall", "theatre", "theater", "arena", "auditorium", "coliseum", "colosseum", "stadium", "ballroom", "club", "amphitheatre", "amphitheater", "pavilion", "garden", "opera", "casino", "palace", "gym", "gymnasium", "fieldhouse", "armory", "playhouse", "center", "centre"]
    /// A word that finishes a building's name.
    static func isBuilding(_ key: String) -> Bool { buildings.contains(key) }
}
