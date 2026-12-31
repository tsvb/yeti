/// What most of a show's files carry in their tags.
struct TagSummary {
    var artist: String?, artistShare = 0.0
    var album: String?, albumIsCut = false, venue: String?, location: String?, date: String?, comment: String?
    var count = 0

    init(_ files: [AudioFile]) {
        count = files.count
        func most(_ get: (RawTags) -> String?) -> (String, Double)? {
            var n: [String: Int] = [:], raw: [String: String] = [:]
            for f in files { if let v = get(f.info.tags) { let t = tidy(v), k = foldKey(t); if !k.isEmpty { n[k, default: 0] += 1; if raw[k] == nil { raw[k] = t } } } }
            guard let best = n.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }), best.value * 2 >= files.count else { return nil }
            return (raw[best.key]!, Double(best.value) / Double(files.count))
        }
        let vague: Set<String> = ["unknown artist", "unknown", "various", "various artists", "artist", "va", "live", "no artist", "unbekannter interpret", "artiste inconnu", "none", "misc"]
        for v in [most(\.albumArtist), most(\.artist)] { if let (a, s) = v, !vague.contains(foldKey(a)), !["recorded by", "taped by", "taper", "transferred", "www", "http"].contains(where: { foldKey(a).hasPrefix($0) }) { artist = a; artistShare = s; break } }
        album = most(\.album)?.0
        albumIsCut = album.map { (28...30).contains($0.utf8.count) } ?? false
        if let a = album, ["unknown album", "unknown", "unknown title", "live", "untitled"].contains(foldKey(a)) { album = nil }
        venue = most { $0.venue ?? $0.other["VENUE"] }?.0
        location = most { $0.location ?? $0.other["LOCATION"] ?? $0.other["CITY"] }?.0
        date = most(\.date)?.0
        comment = most { $0.comment ?? $0.other["DESCRIPTION"] }?.0
    }
}

struct DateVote { var dates: [ShowDate]; var styles: [DateStyle]; var weight: Double; var label: String; var isAmbiguous: Bool { dates.count > 1 } }
struct BandVote { var name: String; var weight: Double; var label: String; var isGuess = false; var initials: String? }
struct PlaceVote { var place: ParsedPlace; var weight: Double; var label: String }

/// Which way a pile of numeric dates is written, learned from the ones that can only be read one way.
struct DateHabit { var monthFirst = 0, dayFirst = 0, yearFirst = 0 }

enum Facts {
    // MARK: Band

    static func related(_ a: String, _ b: String) -> Bool {
        let x = Gazetteer.bandKey(a), y = Gazetteer.bandKey(b)
        if x == y || x.isEmpty || y.isEmpty { return x == y }
        let (s, l) = x.utf8.count < y.utf8.count ? (x, y) : (y, x)
        // "Bob Dylan" / "Bob Dylan and His Band"; "Phish" / "Phish (USA)"; "Stańko Quartet" / "Tomasz Stańko Quartet"
        if l.hasPrefix(s + " ") { return true }
        if s.utf8.contains(32) || s.utf8.count >= 9 || (s.utf8.count >= 4 && Gazetteer.band(s) == nil), l.hasSuffix(" " + s) { return true }
        // "deathcab" / "Death Cab for Cutie"
        if s.utf8.count >= 6, l.split(separator: " ").joined().hasPrefix(s.split(separator: " ").joined()) { return true }
        if s.utf8.count >= 6, editDistance(s, l, limit: 2) <= (s.utf8.count >= 10 ? 2 : 1) { return true }
        return s.split(separator: " ").joined() == l.split(separator: " ").joined()
    }

    static func band(_ votes: [BandVote], initials: [String]) -> (Finding<String>, [Question]) {
        var piles: [(name: String, weight: Double, labels: [String], solid: Bool)] = []
        // "MM" next to "Midnight Mercury" is the same band written short, not a rival. A name spelled out beats what initials might mean.
        let full = votes.filter { $0.initials == nil && !isShort($0.name) }
        for v in votes.map({ v -> BandVote in
            let short = v.initials ?? (isShort(v.name) ? v.name : nil)
            guard let short else { return v }
            var w = v
            // "mp 850612" and nothing else: initials, and nobody to say whose.
            if full.isEmpty, v.initials == nil, short.utf8.count <= 4, !short.utf8.contains(where: \.isUpper) { w.weight = min(w.weight, 1.2) }
            if let f = full.first(where: { NameParser.initialsMatch(short, Gazetteer.bandKey($0.name)) }) { w.name = f.name; w.weight = min(v.weight, 1.8); w.isGuess = false }
            else if !full.isEmpty, v.initials != nil { w.weight = 0.8 }
            return w
        }).map({ v -> BandVote in
            // Words nobody knows as a band give way to a name everybody does.
            var v = v; v.name = NameParser.whoOnly(NameParser.dropDoctor(v.name))
            // Another script is the same name written at home.
            if !v.name.utf8.contains(where: { $0.isUpper || $0.isLower }), votes.contains(where: { $0.weight >= 1.5 && $0.name.utf8.contains(where: { $0.isUpper || $0.isLower }) }) { v.weight *= 0.3; return v }
            guard v.isGuess, Gazetteer.band(v.name) == nil, votes.contains(where: { !$0.isGuess && $0.initials == nil && $0.weight >= 2.5 && Gazetteer.band($0.name) != nil }) else { return v }
            v.weight *= 0.6; return v
        }).sorted(by: { $0.weight > $1.weight }) {
            if let i = piles.firstIndex(where: { related($0.name, v.name) }) {
                piles[i].weight += v.weight
                piles[i].name = fuller(piles[i].name, v.name)
                if !piles[i].labels.contains(v.label) { piles[i].labels.append(v.label) }
                piles[i].solid = piles[i].solid || !v.isGuess
            } else { piles.append((v.name, v.weight, [v.label], !v.isGuess)) }
        }
        // Shared initials ("bs") join whichever full name something else supports.
        if !initials.isEmpty {
            if let i = piles.firstIndex(where: { p in initials.contains { related($0, p.name) } }) { piles[i].weight += 2; piles[i].labels.append("file names") }
            else if piles.isEmpty { return (.unknown, [Question(.band, "Which band is this? The file names only give initials.", choices: initials)]) }
        }
        piles.sort { $0.weight > $1.weight }
        guard let top = piles.first else { return (.unknown, [Question(.band, "Which band is this?")]) }
        let rival = piles.count > 1 ? piles[1] : nil
        if let r = rival, r.weight >= top.weight * 0.75, r.weight >= 2 {
            return (Finding(top.name, .unsure, evidence: top.labels), [Question(.band, "Is this \(top.name) or \(r.name)? The \(top.labels[0]) and the \(r.labels[0]) disagree.", choices: [top.name, r.name])])
        }
        if top.weight < 1.5, let r = rival, r.weight >= 1 { return (Finding(top.name, .unsure, evidence: top.labels), [Question(.band, "Is this \(top.name) or \(r.name)?", choices: [top.name, r.name])]) }
        if top.weight < 1.5 { return (Finding(top.name, .unsure, evidence: top.labels), [Question(.band, "Is this band “\(top.name)”?", choices: [top.name])]) }
        return (Finding(top.name, rival == nil && (top.weight >= 5 || (top.solid && top.weight >= 3)) ? .sure : .likely, evidence: top.labels), [])
    }

    /// Of two ways to write one band, the complete one: "Nick Cave" and "Nick Cave & the Bad Seeds".
    private static func fuller(_ a: String, _ b: String) -> String {
        let x = Gazetteer.band(a), y = Gazetteer.band(b)
        if x != nil, y == nil { let k = Gazetteer.bandKey(b), l = Gazetteer.bandKey(a); return k.hasPrefix(l + " and ") && !k.hasSuffix(" friends") ? b : a }
        if y != nil, x == nil { let k = Gazetteer.bandKey(a), l = Gazetteer.bandKey(b); return k.hasPrefix(l + " and ") && !k.hasSuffix(" friends") ? a : b }
        if x != nil, y != nil { return Gazetteer.bandKey(b).utf8.count > Gazetteer.bandKey(a).utf8.count ? b : a }
        // "Sierra" was "Sierra Hull" before a town was seen in it.
        let k = Gazetteer.bandKey(a), l = Gazetteer.bandKey(b)
        for (short, long, name) in [(k, l, b), (l, k, a)] where long.hasPrefix(short + " ") {
            let more = long.split(separator: " ").count - short.split(separator: " ").count
            if more == 1, Gazetteer.isCity(String(long.split(separator: " ").last!)) { return name }
        }
        return Gazetteer.bandKey(b).hasSuffix(Gazetteer.bandKey(a)) || Gazetteer.bandKey(b).split(separator: " ").count > Gazetteer.bandKey(a).split(separator: " ").count + 1 && editDistance(Gazetteer.bandKey(a), Gazetteer.bandKey(b), limit: 2) > 2 && b.utf8.count < 40 ? b : a
    }

    private static func isShort(_ s: String) -> Bool { s.utf8.count <= 6 && !s.utf8.contains(32) && Gazetteer.band(s) == nil }

    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let x = Bytes(a.utf8.prefix(80)), y = Bytes(b.utf8.prefix(80))
        if abs(x.count - y.count) > limit { return limit + 1 }
        var row = Array(0...y.count)
        for i in 0..<x.count {
            var diag = row[0]; row[0] = i + 1
            var best = row[0]
            for j in 0..<y.count {
                let v = min(row[j + 1] + 1, row[j] + 1, diag + (x[i] == y[j] ? 0 : 1))
                diag = row[j + 1]; row[j + 1] = v; best = min(best, v)
            }
            if best > limit { return limit + 1 }
        }
        return row[y.count]
    }

    // MARK: Date

    static func date(_ votes: [DateVote], partial: [(ShowDate, String)], habit: DateHabit, place: Place?) -> (Finding<ShowDate>, [Question]) {
        guard !votes.isEmpty else {
            if let p = partial.max(by: { ($0.0.month == nil ? 0 : 1) < ($1.0.month == nil ? 0 : 1) }) {
                let what = p.0.month == nil ? "\(p.0.year)" : p.0.text
                return (Finding(p.0, .unsure, evidence: [p.1]), [Question(.date, "Which day was this show? All we can tell is \(what).")])
            }
            return (.unknown, [Question(.date, "When was this show?")])
        }
        var score: [ShowDate: Double] = [:], labels: [ShowDate: [String]] = [:], plain: [ShowDate: Double] = [:]
        for v in votes {
            for d in Set(v.dates) {
                score[d, default: 0] += v.weight
                if !v.isAmbiguous { plain[d, default: 0] += v.weight }
                if labels[d]?.contains(v.label) != true { labels[d, default: []].append(v.label) }
            }
        }
        for (p, _) in partial { for d in score.keys where d.year == p.year && (p.month == nil || p.month == d.month) { score[d]! += 0.25 } }
        let ranked = score.sorted { $0.value > $1.value || ($0.value == $1.value && $0.key < $1.key) }
        var best = ranked[0].key
        let ties = ranked.filter { ranked[0].value - $0.value < 0.01 }.map(\.key)
        let sameNumbers = ties.count > 1 && votes.contains { v in ties.allSatisfy { v.dates.contains($0) } }
        if ties.count > 1, sameNumbers {
            // One string, two readings: let the rest of the shelf, then the country, decide.
            func style(_ d: ShowDate) -> DateStyle? { for v in votes { if let i = v.dates.firstIndex(of: d), v.isAmbiguous { return v.styles[i] } }; return nil }
            let us = ties.first { style($0) == .monthFirst }, eu = ties.first { style($0) == .dayFirst }
            var pick: ShowDate?, why = ""
            let yy = ties.first { style($0) == .shortYearFirst }
            if let yy, habit.yearFirst > 0, habit.monthFirst + habit.dayFirst == 0 { pick = yy; why = "how the other folders write dates" }
            else if let eu, us == nil, let c = place?.country, c != "USA", c != "Canada", c != "Japan" { pick = eu; why = "the country it was played in" }
            else if let us, let eu {
                if habit.monthFirst > 0, habit.dayFirst == 0 { pick = us; why = "how the other folders write dates" }
                else if habit.dayFirst > 0, habit.monthFirst == 0 { pick = eu; why = "how the other folders write dates" }
                else if let c = place?.country ?? (place?.region != nil || place?.city.map { Gazetteer.isCity($0) && Gazetteer.foreignCountry($0) == nil } ?? false ? "USA" : nil) {
                    if c == "USA" { pick = us; why = "an American venue" } else if c != "Canada" { pick = eu; why = "the country it was played in" }
                }
            }
            guard let p = pick else {
                let choices = [us, eu].compactMap { $0 } + ties.filter { $0 != us && $0 != eu }
                return (Finding(choices[0], .unsure, evidence: labels[choices[0]] ?? []), [Question(.date, "Is this \(spoken(choices[0])) or \(spoken(choices[1]))? The date can be read both ways.", choices: choices.map(\.text))])
            }
            best = p
            return (Finding(best, .likely, evidence: (labels[best] ?? []) + [why]), [])
        }
        let against = votes.filter { !$0.dates.contains(best) }.map(\.weight).reduce(0, +)
        let mine = score[best]!
        if ties.count > 1 || against >= mine * 0.75 {
            let other = ranked.dropFirst().first { r in votes.contains { !$0.dates.contains(best) && $0.dates.contains(r.key) } }?.key ?? ranked[1].key
            return (Finding(best, .unsure, evidence: labels[best] ?? []), [Question(.date, "Is this \(spoken(best)) or \(spoken(other))? The \(labels[best]?.first ?? "folder") and the \(labels[other]?.first ?? "text file") disagree.", choices: [best.text, other.text])])
        }
        let firm = against == 0 && ((plain[best] ?? 0) >= 2 || (labels[best]?.count ?? 0) > 1)
        return (Finding(best, firm ? .sure : .likely, evidence: labels[best] ?? []), [])
    }

    private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    static func spoken(_ d: ShowDate) -> String {
        guard let m = d.month, let day = d.day, m >= 1, m <= 12 else { return d.text }
        return "\(months[m - 1]) \(day), \(d.year)"
    }

    // MARK: Place

    static func sameVenue(_ a: String, _ b: String) -> Bool {
        let x = Gazetteer.venueKey(a), y = Gazetteer.venueKey(b)
        if x == y { return true }
        if let p = Gazetteer.venue(a) ?? Gazetteer.venue(splitOn(",", a)[0]), let q = Gazetteer.venue(b) ?? Gazetteer.venue(splitOn(",", b)[0]) { return p.place.venue == q.place.venue }
        let u = x.split(separator: " "), v = y.split(separator: " ")
        let (s, l) = u.count <= v.count ? (u, v) : (v, u)
        guard !s.isEmpty else { return false }
        if s.count == 1, l.count > 1, String(s[0]) == String(decoding: l.compactMap(\.utf8.first), as: UTF8.self) { return true }
        let generic: Set<Substring> = ["the", "hall", "theatre", "center", "arena", "auditorium", "club", "at", "of", "and", "music", "stadium", "park", "university", "college", "ballroom"]
        let sharp = s.filter { !generic.contains($0) }
        let common = sharp.filter { w in l.contains { $0 == w || (w.utf8.count > 4 && editDistance(String(w), String($0), limit: 1) <= 1) || (w.utf8.count >= 4 && $0.hasPrefix(w)) } }.count
        if !sharp.isEmpty { return common * 2 >= sharp.count && common > 0 }
        return x.utf8.count > 4 && editDistance(x, y, limit: 2) <= 2
    }

    /// Not a room: tape talk, arrows, question marks, or no words at all.
    static func isDoubtful(_ v: String) -> Bool {
        let w = words(v)
        return v.utf8.contains(62) || v.utf8.contains(63) || !v.utf8.contains(where: \.isLetter) || w.count > 9 || NameParser.isAboutCopy(w) && !Gazetteer.hasVenueWord(w)
    }

    static func place(_ votes: [PlaceVote]) -> (Finding<Place>, [Question]) {
        guard !votes.isEmpty else { return (.unknown, [Question(.venue, "Where was this show?")]) }
        var out = Place(), labels: [String] = [], questions: [Question] = [], certainty = Certainty.likely

        var venues: [(name: String, weight: Double, labels: [String])] = []
        for v in votes.sorted(by: { $0.weight > $1.weight }) {
            guard let name = v.place.place.venue, !v.place.hedged else { continue }
            // "Peel Session" names a program; any room beats it.
            let v = PlaceParser.isSession(name) ? PlaceVote(place: v.place, weight: v.weight * 0.3, label: v.label) : v
            if let i = venues.firstIndex(where: { sameVenue($0.name, name) }) {
                venues[i].weight += v.weight; if !venues[i].labels.contains(v.label) { venues[i].labels.append(v.label) }
                // "Bluebird" and "Bluebird Nightclub"
                let a = Gazetteer.venueKey(venues[i].name), b = Gazetteer.venueKey(name), extra = b.split(separator: " ").count - a.split(separator: " ").count
                if b.hasPrefix(a + " "), extra <= 2, Gazetteer.hasVenueWord([String(b.split(separator: " ").last!)]) { venues[i].name = name }
            }
            else { venues.append((name, v.weight, [v.label])) }
        }
        venues.sort { $0.weight > $1.weight }
        if let top = venues.first {
            out.venue = top.name; labels = top.labels
            if venues.count > 1, venues[1].weight >= top.weight * 0.75, venues[1].weight >= 2 {
                certainty = .unsure
                questions.append(Question(.venue, "Was this at \(top.name) or \(venues[1].name)?", choices: [top.name, venues[1].name]))
            } else if isDoubtful(top.name) {
                certainty = .unsure
                questions.append(Question(.venue, "Is “\(top.name)” where this show was?", choices: [top.name]))
            } else if top.weight >= 3 { certainty = .sure }
        }

        var cities: [(vote: ParsedPlace, weight: Double)] = []
        for v in votes {
            guard let c = v.place.place.city else { continue }
            // A town that came with some other room says nothing about this one.
            if v.place.cityFilled, let mine = v.place.place.venue, let chosen = out.venue, !sameVenue(mine, chosen) { continue }
            let w = v.place.cityFilled ? 0.5 : v.weight
            if let i = cities.firstIndex(where: { sameCity($0.vote.place.city!, c) }) {
                cities[i].weight += w
                if cities[i].vote.place.region == nil { cities[i].vote.place.region = v.place.place.region }
                if cities[i].vote.place.country == nil { cities[i].vote.place.country = v.place.place.country }
            } else { cities.append((v.place, w)) }
        }
        cities.sort { $0.weight > $1.weight }
        if let c = cities.first {
            out.city = c.vote.place.city; out.region = c.vote.place.region; out.country = c.vote.place.country
            if cities.count > 1, cities[1].weight >= c.weight * 0.75, cities[1].weight >= 2, certainty == .sure { certainty = .likely }
        } else {
            out.region = votes.compactMap(\.place.place.region).first; out.country = votes.compactMap(\.place.place.country).first
        }
        if out.venue == nil {
            let town = out.city.map { " in \($0)" } ?? ""
            return (Finding(out == Place() ? nil : out, .unsure, evidence: votes.map(\.label)), [Question(.venue, "Which venue\(town) was this?")])
        }
        return (Finding(out, certainty, evidence: labels), questions)
    }

    static func sameCity(_ a: String, _ b: String) -> Bool {
        let x = foldKey(Gazetteer.cityName(a)), y = foldKey(Gazetteer.cityName(b))
        if x == y { return true }
        func plain(_ s: String) -> String { s.split(separator: " ").map { $0 == "saint" ? "st" : $0 == "nyc" ? "new york" : $0 }.filter { $0 != "city" }.joined(separator: " ") }
        return plain(x) == plain(y) || (x.utf8.count > 5 && editDistance(x, y, limit: 1) <= 1)
    }
}
