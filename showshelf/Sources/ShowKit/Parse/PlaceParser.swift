struct ParsedPlace: Sendable {
    var place = Place()
    var knownVenue = false, venueWord = false, knownCity = false
    /// City came from the room's name, not from what was written.
    var cityFilled = false
    /// How much this looks like a place rather than any other words.
    var strength: Int {
        (knownVenue ? 3 : 0) + (venueWord ? 2 : 0) + (knownCity ? 2 : 0) + (place.region != nil && !cityFilled ? 2 : 0) + (place.country != nil && !cityFilled ? 1 : 0)
    }
}

enum PlaceParser {
    private static let leadIns = ["live at ", "live from ", "recorded live at ", "recorded at ", "at ", "@ ", "@", "live in ", "live @ ", "venue: ", "from "]

    static func parse(_ raw: String) -> ParsedPlace {
        var s = trim(tidy(raw), ",;-.|:@")
        for l in leadIns where s.utf8.count > l.utf8.count && string(s.utf8.prefix(l.utf8.count).map(\.lower)) == l {
            s = string(s.utf8.dropFirst(l.utf8.count)); break
        }
        var parts = split(s)
        var out = ParsedPlace()
        guard !parts.isEmpty else { return out }

        func popCountry() {
            guard let last = parts.last else { return }
            if let c = Gazetteer.country(last), !(parts.count == 1) { out.place.country = c; parts.removeLast(); return }
            let w = last.split(separator: " ").map(String.init)
            if w.count > 1, let c = Gazetteer.country(w[w.count - 1]), c != "Jamaica" {
                out.place.country = c; parts[parts.count - 1] = w.dropLast().joined(separator: " ")
            }
        }
        popCountry()

        var glued = false
        if let last = parts.last {
            let k = foldKey(last), alsoCity = k == "new york" || k == "washington" || k == "quebec"
            if parts.count > 1 || alsoCity || Gazetteer.isRegionCode(last), let r = Gazetteer.region(stripZip(last)), last.utf8.count > 3 || !isLowerWord(last) {
                let prev = parts.count > 1 ? parts[parts.count - 2] : ""
                if alsoCity, !(Gazetteer.isCity(prev) || (parts.count > 2 && !Gazetteer.hasVenueWord(words(prev)))) {
                    // "Fillmore East, New York" names the town.
                } else { out.place.region = r.code; parts.removeLast() }
            } else {
                let w = last.split(separator: " ").map(String.init)
                for n in [3, 2, 1] where w.count > n {
                    let tail = w.suffix(n).joined(separator: " ")
                    guard n > 1 ? Gazetteer.region(tail) != nil && !["new york", "washington"].contains(foldKey(tail))
                            : Gazetteer.isRegionCode(tail) || (Gazetteer.region(tail) != nil && tail.utf8.count > 3 && !["washington", "quebec", "victoria"].contains(foldKey(tail))),
                          let r = Gazetteer.region(tail) else { continue }
                    out.place.region = r.code; glued = true
                    parts[parts.count - 1] = trim(w.dropLast(n).joined(separator: " "), ",.")
                    break
                }
            }
        }
        if out.place.country == nil { popCountry() }

        if let last = parts.last {
            let k = words(last)
            if Gazetteer.isCity(last) {
                out.place.city = last; out.knownCity = true; parts.removeLast()
            } else if let (venue, city) = peelCity(last) {
                out.place.city = city; out.knownCity = true; parts[parts.count - 1] = venue
            } else if Gazetteer.venue(last) == nil {
                let wordy = Gazetteer.hasVenueWord(k)
                if out.place.region != nil || out.place.country != nil {
                    if !wordy || (parts.count > 1 && Gazetteer.hasVenueWord(words(parts[parts.count - 2])) && k.last.map { !Gazetteer.hasVenueWord([$0]) } ?? false) {
                        out.place.city = last; parts.removeLast()
                    } else if glued, let (venue, city) = afterVenueWord(last) {
                        out.place.city = city; parts[parts.count - 1] = venue
                    }
                } else if parts.count > 1, !wordy, k.count <= 3, !last.utf8.contains(where: \.isDigit) {
                    out.place.city = last; parts.removeLast()
                }
            }
        }
        if let c = out.place.city {
            let k = foldKey(c)
            if k == "nyc" || k == "new york city" { out.place.city = "New York" }
        }
        let venue = trim(parts.joined(separator: ", "), ",-;.:")
        if !venue.isEmpty { out.place.venue = venue; out.venueWord = Gazetteer.hasVenueWord(words(venue)) }
        fill(&out)
        return out
    }

    /// Adds town and state from a room everyone knows, when what's written doesn't contradict it.
    static func fill(_ p: inout ParsedPlace) {
        guard let venue = p.place.venue else { return }
        var hit = Gazetteer.venue(venue)
        if hit == nil, let first = splitOn(",", venue).first, first.utf8.count < venue.utf8.count { hit = Gazetteer.venue(first) }
        if hit == nil, let c = p.place.city { hit = Gazetteer.venue(venue + " " + c) }
        guard let known = hit?.place else { return }
        p.knownVenue = true
        if p.place.city == nil, p.place.region == nil || p.place.region == known.region {
            p.place.city = known.city; p.place.region = known.region; p.cityFilled = true
            if p.place.country == nil { p.place.country = known.country }
        }
    }

    static func split(_ s: String) -> [String] {
        var out: [String] = [], cur = Bytes()
        let b = Bytes(s.utf8)
        func flush() { let t = trim(string(cur), ",;-."); if !t.isEmpty { out.append(t) }; cur.removeAll() }
        var i = 0
        while i < b.count {
            let c = b[i]
            if c == 40 || c == 91 { flush(); i += 1; continue }
            if c == 41 || c == 93 { flush(); i += 1; continue }
            if c == 44 || c == 59 || c == 124 { flush(); i += 1; continue }
            if c == 32, i + 2 < b.count, b[i + 1] == 45 || b[i + 1] == 47 || b[i + 1] == 42, b[i + 2] == 32 { flush(); i += 3; continue }
            cur.append(c); i += 1
        }
        flush()
        // "Washington, D.C." loses its last dot above.
        return out.map { $0 == "D.C" ? "DC" : $0 == "N.Y" ? "NY" : $0 == "St" ? "St." : $0 }
    }

    private static func isLowerWord(_ s: String) -> Bool { s.utf8.allSatisfy(\.isLower) }
    private static func stripZip(_ s: String) -> String {
        let w = s.split(separator: " ")
        return w.count > 1 && w.last!.utf8.count == 5 && w.last!.utf8.allSatisfy(\.isDigit) ? w.dropLast().joined(separator: " ") : s
    }

    /// "Madison Square Garden New York" → room and town, when the town is one we know.
    private static func peelCity(_ s: String) -> (String, String)? {
        let w = s.split(separator: " ").map(String.init)
        for n in [4, 3, 2, 1] where w.count > n {
            let tail = w.suffix(n).joined(separator: " ")
            guard Gazetteer.isCity(tail), Bytes(tail.utf8).first.map({ !$0.isLower }) ?? false || isLowerWord(w[0]) else { continue }
            var head = Array(w.dropLast(n))
            if head.last?.lowercased() == "in", head.count > 1 { head.removeLast() }
            let room = trim(head.joined(separator: " "), ",-")
            guard Gazetteer.venue(room) != nil || Gazetteer.hasVenueWord(words(room)) else { continue }
            return (room, tail)
        }
        return nil
    }

    private static func afterVenueWord(_ s: String) -> (String, String)? {
        let w = s.split(separator: " ").map(String.init)
        guard let at = w.lastIndex(where: { Gazetteer.hasVenueWord([foldKey($0)]) }), at + 1 < w.count, at > 0 || true else { return nil }
        return (w[...at].joined(separator: " "), w[(at + 1)...].joined(separator: " "))
    }
}
