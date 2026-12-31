struct ParsedPlace: Sendable {
    var place = Place()
    var knownVenue = false, venueWord = false, knownCity = false
    /// The writer wasn't sure: "Mountain Park?? unsure".
    var hedged = false
    /// City came from the room's name, not from what was written.
    var cityFilled = false
    /// How much this looks like a place rather than any other words.
    var strength: Int {
        (knownVenue ? 3 : 0) + (venueWord ? 2 : 0) + (knownCity ? 2 : 0) + (place.region != nil && !cityFilled ? 2 : 0) + (place.country != nil && !cityFilled ? 1 : 0)
    }
}

enum PlaceParser {
    private static let leadIns = ["live at ", "live from ", "recorded live at ", "recorded at ", "at ", "@ ", "@", "live in ", "live on ", "live @ ", "venue: ", "from "]

    static func parse(_ raw: String) -> ParsedPlace {
        var s = trim(tidy(raw), ",;-.|:@")
        for l in leadIns where s.utf8.count > l.utf8.count && string(s.utf8.prefix(l.utf8.count).map(\.lower)) == l {
            s = string(s.utf8.dropFirst(l.utf8.count)); break
        }
        s = afterCorrection(s)
        if let p = hedge(s) { return p }
        s = NameParser.withoutGear(s)
        // "Le Transbordeur, Villeurbanne (Lyon)": the big town nearby
        if s.hasSuffix(")"), let o = s.utf8.lastIndex(of: 40) {
            let inner = String(decoding: s.utf8[s.utf8.index(after: o)...].dropLast(), as: UTF8.self), before = trim(String(decoding: s.utf8[..<o], as: UTF8.self))
            if Gazetteer.isCity(inner), before.utf8.contains(44) {
                var p = parse(before)
                if p.place.city != nil { if p.place.region == nil, p.place.country == nil { p.place.country = Gazetteer.foreignCountry(inner) }; return p }
            }
        }
        if let p = station(s) { return p }
        var parts = split(s).filter { p in p.utf8.contains(where: \.isLetter) && !DateScanner.isFullDayName(foldKey(p)) && !p.utf8.contains(62) }
        // "John Peel Session, BBC Maida Vale Studios": the session isn't the room
        if parts.count > 1 { let k = parts.filter { !isSession($0) }; if !k.isEmpty { parts = k } }
        // "São Paulo/SP": the state after a slash
        for i in parts.indices {
            let h = parts[i].split(separator: "/").map(String.init)
            if h.count == 2, h[1].utf8.count == 2, h[1].utf8.allSatisfy(\.isUpper) {
                parts[i] = trim(h[0])
                if Gazetteer.region(h[1]) != nil, Gazetteer.foreignCountry(h[0]) == nil { parts.insert(h[1], at: i + 1) }
                break
            }
        }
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
        // "Bremen DE" is Germany, not Delaware.
        if out.place.country == nil, let last = parts.last, last.hasSuffix("DE") {
            let w = last.split(separator: " ").map(String.init)
            if w.last == "DE", w.count > 1 || parts.count > 1, Gazetteer.foreignCountry(w.count > 1 ? w.dropLast().joined(separator: " ") : parts[parts.count - 2]) == "Germany" {
                out.place.country = "Germany"
                if w.count > 1 { parts[parts.count - 1] = w.dropLast().joined(separator: " ") } else { parts.removeLast() }
            }
        }
        // "telluride CO sheridan opera house": town and state came first
        if parts.count == 1, let (city, region, venue) = townFirst(parts[0]) {
            out.place = Place(venue: venue, city: city, region: region, country: out.place.country)
            out.knownCity = Gazetteer.isCity(city); out.venueWord = Gazetteer.hasVenueWord(words(venue))
            fill(&out)
            return out
        }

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
                    if n == 1, isLowerWord(tail), tail.utf8.count == 2, let r = Gazetteer.region(tail),
                       Gazetteer.isCity(w[w.count - 2]) || (w.count > 2 && Gazetteer.isCity(w[(w.count - 3)...(w.count - 2)].joined(separator: " "))) {
                        out.place.region = r.code; glued = true
                        parts[parts.count - 1] = w.dropLast().joined(separator: " "); break
                    }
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
            } else if let city = cityThenTalk(last) {
                out.place.city = city; out.knownCity = true; parts.removeLast()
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
            out.place.city = Gazetteer.cityName(c)
        }
        let venue = trim(parts.joined(separator: ", "), ",-;.:")
        if !venue.isEmpty { out.place.venue = venue; out.venueWord = Gazetteer.hasVenueWord(words(venue)) }
        fill(&out)
        if out.place.city == nil, !venue.isEmpty, !out.knownVenue {
            // "Chicago Theatre, IL", "Milton Keynes National Bowl, England"
            let w = venue.split(separator: " ").map(String.init)
            for n in [3, 2, 1] where w.count > n {
                let c = w[..<n].joined(separator: " ")
                if Gazetteer.isCity(c), out.place.region != nil || out.place.country != nil || Gazetteer.foreignCountry(c) != nil { out.place.city = c; out.knownCity = true; break }
            }
        }
        if out.place.country == nil, out.place.region == nil, let c = out.place.city, let land = Gazetteer.foreignCountry(c) { out.place.country = land }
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

    /// Guesswork written down as such keeps its town, if one is named, and loses its certainty.
    private static func hedge(_ s: String) -> ParsedPlace? {
        let l = Bytes(s.utf8).map(\.lower)
        guard find("??", in: l) != nil || find("(?)", in: l) != nil || ["unsure", "not sure", "maybe ", "i think", "probably", "possibly", "i guess", "unknown venue", "venue unknown", "could be "].contains(where: { find($0, in: l) != nil }) else { return nil }
        var out = ParsedPlace(); out.hedged = true
        let w = trim(s).split(whereSeparator: { " ,;.?!()".contains($0) }).map(String.init)
        for n in [3, 2, 1] { for i in w.indices where i + n <= w.count {
            let t = w[i..<(i + n)].joined(separator: " ")
            if t.utf8.first?.isUpper == true, Gazetteer.isCity(t) {
                out.place.city = Gazetteer.cityName(t); out.knownCity = true
                if i + n < w.count, Gazetteer.isRegionCode(w[i + n]) { out.place.region = Gazetteer.region(w[i + n])?.code }
                return out
            }
        } }
        return out
    }

    static func isSession(_ s: String) -> Bool { let k = foldKey(s); return k.hasSuffix("session") || k.hasSuffix("sessions") }

    /// "KEXP session", "KEXP 90.3 Seattle": a radio station's call letters
    private static func station(_ s: String) -> ParsedPlace? {
        let w = s.split(separator: " ").map { trim(String($0), ",()") }
        guard let c = w.first, w.count <= 7, c.utf8.count == 4 || c.hasSuffix("-FM"), c.utf8.first == 75 || c.utf8.first == 87, c.utf8.prefix(4).allSatisfy(\.isUpper) else { return nil }
        let rest = w.dropFirst().filter { !$0.isEmpty && !["session", "sessions", "fm", "am", "radio", "studio", "studios"].contains(foldKey($0)) && !$0.utf8.allSatisfy { $0.isDigit || $0 == 46 } }
        guard rest.count < w.count - 1 || w.count == 1 else { return nil }
        var out = rest.isEmpty ? ParsedPlace() : parse(rest.joined(separator: " "))
        if out.place.city == nil, let v = out.place.venue, Gazetteer.isCity(v) { out.place.city = v; out.knownCity = true }
        guard rest.isEmpty || out.place.city != nil else { return nil }
        out.place.venue = c; out.venueWord = true
        return out
    }

    private static func townFirst(_ s: String) -> (String, String, String)? {
        let w = s.split(separator: " ").map(String.init)
        guard w.count >= 4 else { return nil }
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

    /// People correct themselves on the line: "Belly Up... I mean the Double Diamond".
    private static func afterCorrection(_ s: String) -> String {
        let b = Bytes(s.utf8), l = b.map(\.lower)
        guard find("...", in: b) != nil || b.contains(63) || find(" no ", in: l) != nil || find("not ", in: l) != nil else { return s }
        for m in ["i mean ", " it was ", "actually ", "this is ", "rather "] { if let i = find(m, in: l) { return string(b[(i + m.utf8.count)...]) } }
        return s
    }

    /// Adds town and state from a room everyone knows, when what's written doesn't contradict it.
    static func fill(_ p: inout ParsedPlace) {
        guard let venue = p.place.venue else { return }
        var hit = Gazetteer.venue(venue)
        if hit == nil, let first = splitOn(",", venue).first, first.utf8.count < venue.utf8.count { hit = Gazetteer.venue(first) }
        if hit == nil, let c = p.place.city { hit = Gazetteer.venue(venue + " " + c) }
        if hit == nil, let c = p.place.city, let full = Gazetteer.venue(startingWith: venue, in: c) { hit = full; p.place.venue = full.place.venue }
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
            // 東京・オーチャードホール
            if c == 0xE3, i + 2 < b.count, b[i + 1] == 0x83, b[i + 2] == 0xBB, Gazetteer.isCity(string(cur)) { flush(); i += 3; continue }
            if c == 40 || c == 91 {
                // "Levon Helm Studios (the barn)": a nickname in brackets, unless it's the town
                let close: UInt8 = c == 40 ? 41 : 93
                if let e = b[i...].firstIndex(of: close), !cur.isEmpty || !out.isEmpty {
                    let inner = string(b[(i + 1)..<e])
                    if !Gazetteer.isCity(inner), Gazetteer.region(inner) == nil, Gazetteer.country(inner) == nil, !inner.utf8.contains(44), trim(string(cur), " ").utf8.count > 2 || !out.isEmpty, trim(string(b[(e + 1)...]), " ,.;-").isEmpty || Gazetteer.hasVenueWord(words(string(cur))) || !inner.utf8.contains(where: \.isUpper) { i = e + 1; continue }
                }
                flush(); i += 1; continue
            }
            if c == 41 || c == 93 { flush(); i += 1; continue }
            if c == 44 || c == 59 || c == 124 { flush(); i += 1; continue }
            if c == 32, i + 2 < b.count, b[i + 1] == 45 || b[i + 1] == 47 || b[i + 1] == 42, b[i + 2] == 32 { flush(); i += 3; continue }
            cur.append(c); i += 1
        }
        flush()
        // "Washington, D.C." loses its last dot above.
        return out.map { $0 == "D.C" ? "DC" : $0 == "N.Y" ? "NY" : $0 == "St" ? "St." : $0.hasSuffix(" S.F") ? String($0.dropLast(3)) + "SF" : $0 == "S.F" ? "SF" : $0 }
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
