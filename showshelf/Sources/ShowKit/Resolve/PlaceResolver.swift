/// Weighs what the folder, the text file and the tags say about where a show was.
enum PlaceResolver {
    private struct Pile {
        var name: String, weight: Double, best: Double, labels: [String], solid: Bool
    }

    /// At most one question comes back. No room, or a room only a guess stands behind, is never passed off as an answer.
    static func resolve(_ votes: [PlaceVote], band: String?) -> (Finding<Place>, [Question]) {
        let votes = votes.map { tidied($0, among: votes, band: band) }.filter { $0.place.place != Place() }
        guard !votes.isEmpty else { return (.unknown, [Question(.venue, "Where was this show?")]) }

        var out = Place(), certainty = Certainty.likely, question: Question?
        var piles = venuePiles(votes.filter { !$0.place.hedged })
        // Words that only stand where a room could stand don't compete with a room.
        if piles.contains(where: \.solid) { piles.removeAll { !$0.solid } }
        var labels: [String] = []
        if let top = piles.first {
            out.venue = top.name; labels = top.labels
            let rival = piles.count > 1 ? piles[1] : nil
            if let r = rival, r.weight >= top.weight * 0.75, r.weight >= 2 {
                if let both = eventAndSite(top.name, r.name) { out.venue = both; labels += r.labels }
                else {
                    certainty = .unsure
                    question = Question(.venue, "Was this at \(top.name) or \(r.name)?", choices: [top.name, r.name])
                }
            } else if !top.solid && top.labels.count < 2 || isDoubtful(top.name) {
                certainty = .unsure
                question = Question(.venue, "Is “\(top.name)” where this show was?", choices: [top.name])
            } else if top.weight >= 3 { certainty = .sure }
        } else if let maybe = votes.first(where: { $0.place.hedged && $0.place.place.venue != nil })?.place.place.venue {
            let name = trim(maybe, "? ")
            out.venue = name; certainty = .unsure
            question = Question(.venue, "Was this at \(name)? The notes aren't sure.", choices: [name])
        }

        var towns = cityPiles(votes, venue: out.venue)
        // "Beat Kitchen Chicago", "NYC Palladium": with no town anywhere else, the one written against the room
        if towns.isEmpty, question == nil || !(top(piles)?.solid ?? false), let v = out.venue, let (room, town) = townBeside(v), !votes.contains(where: { $0.place.place.region != nil }) {
            var p = ParsedPlace(); p.place = Place(venue: room, city: town); p.knownCity = true
            PlaceParser.fill(&p)
            out.venue = p.place.venue; towns = [(Place(city: Gazetteer.cityAsShown(town), region: p.place.region, country: p.place.country ?? Gazetteer.foreignCountry(town)), 1)]
        }
        // "SP" in São Paulo, "NYC Palladium" in New York: the town's short name is no part of the room
        if let c = towns.first?.place.city, let v = out.venue, Gazetteer.venue(v) == nil {
            if v.utf8.count < 5, sameCity(Gazetteer.cityName(v), c) || v.utf8.count == 2 && Gazetteer.isBrazilState(v) { out.venue = nil; question = nil }
            else if let (room, town) = townBeside(v), v.hasPrefix(town), sameCity(Gazetteer.cityName(town), c) { out.venue = room }
        }
        if let c = towns.first {
            out.city = c.place.city; out.region = c.place.region; out.country = c.place.country
            if let known = out.venue.flatMap({ Gazetteer.venue($0)?.place }), let k = known.city {
                if out.region == nil, out.country == nil || out.country == known.country, sameCity(k, c.place.city!) { out.region = known.region; out.country = known.country }
            }
            if towns.count > 1, towns[1].weight >= c.weight * 0.75, towns[1].weight >= 2 {
                let home = out.venue.flatMap { Gazetteer.venue($0)?.place.city }
                if let home, let i = towns.firstIndex(where: { sameCity($0.place.city!, home) }) {
                    out.city = towns[i].place.city; out.region = towns[i].place.region ?? out.region; out.country = towns[i].place.country
                    if certainty == .sure { certainty = .likely }
                } else if fullStatement(votes, for: c.place.city!, over: towns[1].place) { if certainty == .sure { certainty = .likely } }
                else if sameArea(c.place.city!, towns[1].place.city!) { if certainty == .sure { certainty = .likely } }
                else if question == nil {
                    certainty = .unsure
                    let a = c.place.city!, b = towns[1].place.city!
                    question = Question(.venue, "Was this in \(a) or \(b)?", choices: [a, b])
                }
            }
        } else if let v = votes.first(where: { ($0.place.place.region ?? $0.place.place.country) != nil && !$0.place.cityFilled }) {
            out.region = v.place.place.region; out.country = v.place.place.country
        }
        // With no town named, the first of them: the others came with theirs.
        if out.city == nil, out.region == nil, out.country == nil, let v = out.venue, ["fillmore", "the fillmore"].contains(foldKey(v)) {
            out = Place(venue: "The Fillmore", city: "San Francisco", region: "CA", country: nil)
            if certainty == .sure { certainty = .likely }
        }
        // A room in no town isn't an answer yet: there is a Palace in every state.
        if out.venue != nil, out.city == nil, out.region == nil, question == nil {
            certainty = .unsure
            let room = out.venue!, home = Gazetteer.venue(room)?.place
            question = home?.city.map { town in Question(.venue, "Is this the \(room) in \(town)? No town is named.", choices: [[room, town, home?.region ?? home?.country].compactMap(\.self).joined(separator: ", "), room]) }
                ?? Question(.venue, "Which town is \(room) in? Without one, the venue can stand alone.", choices: [room])
        }
        if out.venue == nil {
            let town = out.city.map { " in \($0)" } ?? ""
            return (Finding(out == Place() ? nil : out, .unsure, evidence: unique(votes.map(\.label))), [Question(.venue, "Which venue\(town) was this?")])
        }
        return (Finding(out, certainty, evidence: labels), question.map { [$0] } ?? [])
    }

    private static func top(_ p: [Pile]) -> Pile? { p.first }

    /// A known town at either end of a room's name, unless that name is known whole or the town belongs in it ("Chicago Theatre").
    static func townBeside(_ v: String, anyTown: Bool = false) -> (room: String, town: String)? {
        guard Gazetteer.venue(v) == nil, !v.utf8.contains(44) else { return nil }
        let w = v.split(separator: " ").map(String.init)
        func isTown(_ t: String) -> Bool { Gazetteer.isCity(t) && (anyTown && t.utf8.count > 3 || Gazetteer.isShortCity(t) || Gazetteer.foreignCountry(t) != nil || Gazetteer.lendsItsName(t)) && (t.utf8.first?.isLower == true) == (w[0].utf8.first?.isLower == true) }
        for n in [3, 2, 1] where w.count > n && w.count - n < 6 {
            let tail = w.suffix(n).joined(separator: " "), before = foldKey(w[w.count - n - 1])
            if isTown(tail), !["of", "at", "the", "de", "di", "du", "von", "new", "little", "west", "east", "north", "south"].contains(before) { return (w.dropLast(n).joined(separator: " "), tail) }
        }
        for n in [2, 1] where w.count > n {
            let head = w.prefix(n).joined(separator: " ")
            if Gazetteer.isShortCity(head) { return (w.dropFirst(n).joined(separator: " "), head) }
        }
        return nil
    }

    // MARK: Rooms

    /// One vote with the band's name, its own town and other votes' towns taken out of the room.
    private static func tidied(_ v: PlaceVote, among all: [PlaceVote], band: String?) -> PlaceVote {
        var v = v
        // "hartford_oct_1977" is John Hartford's tape, not a night in Hartford.
        if let b = band, v.place.place.venue == nil, v.place.place.region == nil, let c = v.place.place.city, words(b).contains(foldKey(c)) || foldKey(b) == foldKey(c) { v.place = ParsedPlace(); return v }
        // The band Beirut at the Fillmore wasn't in Lebanon.
        if let b = band, let c = v.place.place.city, foldKey(b) == foldKey(c), v.place.place.region == nil, !v.place.cityFilled { v.place.place.city = nil; v.place.place.country = nil; v.place.knownCity = false; PlaceParser.fill(&v.place) }
        guard var name = v.place.place.venue else { return v }
        if let b = band, name.utf8.contains(44) {
            let bits = splitOn(", ", name), other = bits.filter { !isBand(foldKey($0), b) || Gazetteer.venue($0) != nil }
            if !other.isEmpty { name = other.joined(separator: ", ") }
        }
        let k = foldKey(name)
        if let b = band, Gazetteer.venue(name) == nil, isBand(k, b) { v.place.place.venue = nil; v.place.venueWord = false; return v }
        if let b = band, Gazetteer.venue(name) == nil {
            // "Josh Ritter on The World Cafe", "rre Fillmore"
            var w = name.split(separator: " ").map(String.init)
            let n = b.split(separator: " ").count
            let one = foldKey(b).split(separator: " ").joined()
            var led = false
            if let c = (1...max(n, 1)).first(where: { w.count > $0 && foldKey(w[..<$0].joined(separator: " ")).split(separator: " ").joined() == one }) { w.removeFirst(c); led = true }
            else if w.count > 1, w[0].utf8.count <= 5, w[0].utf8.allSatisfy(\.isLower), w[1].utf8.first?.isUpper == true, NameParser.initialsMatch(w[0], Gazetteer.bandKey(b)) { w.removeFirst() }
            while w.count > 1, ["on", "at", "live", "from"].contains(foldKey(w[0])) && (led || w[0].utf8.first?.isLower == true) || led && ["en", "el", "la", "ao", "vivo", "em", "no", "na", "im", "in", "au", "a", "dal", "i", "directo", "concierto", "concert"].contains(foldKey(w[0])) { w.removeFirst() }
            name = w.joined(separator: " ")
        }
        let towns = all.compactMap(\.place.place.city)
        // "Orpheum Boston" beside "Orpheum, Boston, MA"
        for t in towns {
            let w = name.split(separator: " ").map(String.init), n = t.split(separator: " ").count
            guard w.count > n, sameCity(w.suffix(n).joined(separator: " "), t), !["of", "at", "the"].contains(foldKey(w[w.count - n - 1])) else { continue }
            let rest = trim(w.dropLast(n).joined(separator: " "), ",-")
            // A "Festival" by itself is no name.
            if words(rest).allSatisfy({ ["festival", "festiwal", "fest", "concert", "koncert", "show", "live", "the", "w", "in", "at", "club", "hall", "theatre", "theater", "arena", "stadium"].contains($0) }) { continue }
            let short = Gazetteer.venue(name).flatMap { Gazetteer.withoutTown($0.place) }
            if Gazetteer.venue(name) == nil || Gazetteer.venue(rest) != nil || short.map({ foldKey($0) == foldKey(rest) }) == true { name = rest; if v.place.place.city == nil { v.place.place.city = t } }
            break
        }
        if towns.contains(where: { sameCity($0, name) }), Gazetteer.venue(name) == nil { v.place.place.venue = nil; return v }
        if !v.place.hedged, let known = Gazetteer.misspelledVenue(name, in: v.place.place.city ?? towns.first) {
            name = Gazetteer.withoutTown(known) ?? name
            v.place.knownVenue = true
            if v.place.place.city == nil { v.place.place.city = known.city; v.place.cityFilled = true }
            if v.place.place.region == nil, v.place.place.country == nil || v.place.place.country == known.country { v.place.place.region = known.region }
        }
        v.place.place.venue = name
        return v
    }

    private static func isBand(_ key: String, _ band: String) -> Bool {
        let b = Gazetteer.bandKey(band), k = key.hasPrefix("the ") ? String(key.dropFirst(4)) : key
        if k == b || b.hasPrefix(k + " ") && !Gazetteer.hasVenueWord(words(k)) || b.hasSuffix(" " + k) { return true }
        return b.utf8.count > 5 && Facts.editDistance(k, b, limit: 1) <= 1
    }

    private static func venuePiles(_ votes: [PlaceVote]) -> [Pile] {
        var piles: [Pile] = []
        for v in votes.sorted(by: { $0.weight > $1.weight }) {
            guard let name = v.place.place.venue else { continue }
            let p = v.place, solid = p.knownVenue || p.venueWord || p.placed
            // "Peel Session" names a program, and a bare word may be anything; any room beats them.
            let w = PlaceParser.isSession(name) ? v.weight * 0.3 : p.strength == 0 ? v.weight * 0.5 : v.weight
            if let i = piles.firstIndex(where: { sameVenue($0.name, name) }) {
                piles[i].weight += w; piles[i].solid = piles[i].solid || solid
                if !piles[i].labels.contains(v.label) { piles[i].labels.append(v.label) }
                piles[i].name = better(piles[i].name, name)
            } else { piles.append(Pile(name: name, weight: w, best: w, labels: [v.label], solid: solid)) }
        }
        for i in piles.indices where isShort(piles[i].name) || Gazetteer.isNickname(piles[i].name) { if let full = Gazetteer.venue(piles[i].name).flatMap({ Gazetteer.withoutTown($0.place) }) { piles[i].name = full } }
        return piles.sorted { $0.weight > $1.weight }
    }

    private static func isShort(_ s: String) -> Bool { !s.utf8.contains(32) && s.utf8.count <= 5 && s.utf8.allSatisfy(\.isUpper) }

    /// Of two ways to write one room, the one that says more: "Bluebird" and "Bluebird Nightclub", "MSG" and "Madison Square Garden".
    private static func better(_ a: String, _ b: String) -> String {
        if isShort(a) != isShort(b) { return isShort(a) ? b : a }
        let x = Gazetteer.venueKey(a), y = Gazetteer.venueKey(b)
        if y.hasPrefix(x + " "), y.split(separator: " ").count - x.split(separator: " ").count <= 2, Gazetteer.hasVenueWord([String(y.split(separator: " ").last!)]) { return b }
        // "Suwannee" and "Spirit of the Suwannee Music Park"
        if Gazetteer.venue(a) == nil, Gazetteer.venue(b) != nil || y.split(separator: " ").count <= 7 && Gazetteer.hasVenueWord(words(b)) && !Gazetteer.hasVenueWord(words(a)), Set(x.split(separator: " ")).isStrictSubset(of: Set(y.split(separator: " "))) { return b }
        if x == y, !a.utf8.contains(where: \.isLower), b.utf8.contains(where: \.isLower) { return b }
        return a
    }

    /// A festival and the field it was held in are one place.
    private static func eventAndSite(_ a: String, _ b: String) -> String? {
        func isEvent(_ s: String) -> Bool { words(s).contains { ["festival", "fest", "festivalen", "jamboree", "jam", "ramble", "picnic", "campout", "gathering", "celebration", "cruise", "fair", "holiday"].contains($0) } }
        guard isEvent(a) != isEvent(b) else { return nil }
        return isEvent(a) ? "\(a), \(b)" : "\(b), \(a)"
    }

    /// Not a room: tape talk, arrows, question marks, or no words at all.
    static func isDoubtful(_ v: String) -> Bool {
        let w = words(v)
        return v.utf8.contains(62) || v.utf8.contains(63) || !v.utf8.contains(where: \.isLetter) || w.count > 9 || NameParser.isAboutCopy(w) && !Gazetteer.hasVenueWord(w)
    }

    private static let generic: Set<Substring> = ["the", "hall", "theatre", "center", "arena", "auditorium", "club", "at", "of", "and", "music", "stadium", "park", "university", "college", "ballroom", "civic", "memorial", "house"]
    private static let compass: Set<Substring> = ["east", "west", "north", "south", "1", "2", "3", "ii"]
    static func sameVenue(_ a: String, _ b: String) -> Bool {
        let x = Gazetteer.venueKey(a), y = Gazetteer.venueKey(b)
        if x == y { return true }
        if let p = Gazetteer.venue(a) ?? Gazetteer.venue(splitOn(",", a)[0]), let q = Gazetteer.venue(b) ?? Gazetteer.venue(splitOn(",", b)[0]) { return p.place.venue == q.place.venue }
        let u = x.split(separator: " ").map(spelled), v = y.split(separator: " ").map(spelled)
        let (s, l) = u.count <= v.count ? (u, v) : (v, u)
        guard !s.isEmpty else { return false }
        if s.count == 1, l.count > 1, String(s[0]) == String(decoding: l.compactMap(\.utf8.first), as: UTF8.self) { return true }
        // "Fillmore East" and "Fillmore West" are two rooms.
        if !compass.intersection(s).symmetricDifference(compass.intersection(l)).isEmpty, !compass.isDisjoint(with: s), !compass.isDisjoint(with: l) { return false }
        let sharp = s.filter { !generic.contains($0) }
        let common = sharp.filter { w in l.contains { $0 == w || (w.utf8.count > 4 && Facts.editDistance(String(w), String($0), limit: 1) <= 1) || (w.utf8.count >= 4 && $0.hasPrefix(w)) } }.count
        if !sharp.isEmpty { return common * 2 >= sharp.count && common > 0 }
        return Set(s).isSubset(of: Set(l)) || x.utf8.count > 4 && Facts.editDistance(x, y, limit: 2) <= 2
    }
    private static func spelled(_ w: Substring) -> Substring {
        switch w { case "aud": "auditorium"; case "ctr": "center"; case "colosseum": "coliseum"; case "univ": "university"; case "mem": "memorial"; case "amph": "amphitheatre"; case "saint": "st"; default: w }
    }

    // MARK: Towns

    private static func cityPiles(_ votes: [PlaceVote], venue: String?) -> [(place: Place, weight: Double)] {
        var cities: [(place: Place, weight: Double)] = []
        for v in votes.sorted(by: { $0.weight > $1.weight }) {
            let p = v.place.place
            guard let c = p.city else { continue }
            // A town that came with some other room says nothing about this one.
            if v.place.cityFilled, let mine = p.venue, let chosen = venue, !sameVenue(mine, chosen) { continue }
            let w = v.place.cityFilled ? 0.5 : v.place.knownCity || p.region != nil || p.country != nil ? v.weight : v.weight * 0.5
            if let i = cities.firstIndex(where: { sameCity($0.place.city!, c) && ($0.place.region == nil || p.region == nil || $0.place.region == p.region) }) {
                cities[i].weight += w
                if cities[i].place.region == nil { cities[i].place.region = p.region }
                if cities[i].place.country == nil { cities[i].place.country = p.country }
            } else { cities.append((p, w)) }
        }
        return cities.sorted { $0.weight > $1.weight }
    }

    /// A line naming both room and town outweighs a lone town's name elsewhere, often just the big city nearby.
    private static func fullStatement(_ votes: [PlaceVote], for city: String, over other: Place) -> Bool {
        let rivals = votes.filter { v in v.place.place.city.map { !sameCity($0, city) } ?? false }
        return rivals.allSatisfy { $0.place.place.venue == nil && $0.place.place.region == nil }
            && votes.contains { v in v.place.place.venue != nil && (v.place.knownVenue || v.place.venueWord || v.place.placed) && v.place.place.city.map { sameCity($0, city) } ?? false
                && (v.place.place.country == other.country || v.place.place.country == nil || other.country == nil) }
    }

    static func sameCity(_ a: String, _ b: String) -> Bool {
        let x = foldKey(Gazetteer.cityName(a)), y = foldKey(Gazetteer.cityName(b))
        if x == y { return true }
        func plain(_ s: String) -> String { s.split(separator: " ").map { $0 == "saint" ? "st" : $0 == "nyc" ? "new york" : $0 == "ft" ? "fort" : $0 == "mt" ? "mount" : $0 }.filter { $0 != "city" }.joined(separator: " ") }
        // "Portland" and "Portlnd" are one slip apart; "Dayton" and "Easton" are two towns.
        return plain(x) == plain(y) || (x.utf8.count > 5 && !(Gazetteer.isCity(a) && Gazetteer.isCity(b)) && Facts.editDistance(x, y, limit: 1) <= 1)
    }

    /// Boroughs and suburbs are as often given as the city they belong to.
    static func sameArea(_ a: String, _ b: String) -> Bool {
        let near = [["new york", "brooklyn", "queens", "bronx", "manhattan"], ["los angeles", "inglewood", "west hollywood", "hollywood", "universal city", "burbank", "pasadena", "santa monica", "long beach"], ["tokyo", "渋谷", "新宿", "下北沢", "恵比寿", "六本木", "代官山", "原宿", "青山", "shibuya", "shimokitazawa"], ["sao paulo", "barueri"], ["denver", "morrison", "englewood", "greenwood village"], ["philadelphia", "upper darby", "camden"], ["boston", "allston", "cambridge", "somerville"], ["chicago", "rosemont", "tinley park", "hoffman estates"], ["detroit", "clarkston", "auburn hills", "pontiac"], ["portland", "troutdale"], ["washington", "landover", "vienna", "columbia"]]
        let x = foldKey(Gazetteer.cityName(a)), y = foldKey(Gazetteer.cityName(b))
        return near.contains { $0.contains(x) && $0.contains(y) }
    }

    private static func unique(_ s: [String]) -> [String] { var seen: Set<String> = []; return s.filter { seen.insert($0).inserted } }
}
