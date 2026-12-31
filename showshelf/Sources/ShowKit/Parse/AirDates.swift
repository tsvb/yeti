/// "Shown: 2 January 1998", "list updated 3/2/2009": dates that aren't the night of the show, and the lines that say which one is.
enum AirDates {
    private static let air: Set<String> = ["aired", "airdate", "broadcast", "rebroadcast", "shown", "transmitted", "transmission", "streamed", "televised", "telecast", "webcast", "diffuse", "diffusion", "rediffuse", "gesendet", "sendung", "ausgestrahlt", "ausstrahlung", "erstsendung", "sendetermin", "emitido", "emitida", "emision", "trasmesso", "trasmissione", "uitgezonden", "uitzending", "sendt", "repeated", "exibido", "exibicao"]
    private static let copied: Set<String> = ["updated", "burned", "burnt", "ripped", "created", "printed", "typed", "copied", "stand", "of", "transferred", "digitized", "digitised", "uploaded", "aktualisiert", "aggiornato", "actualizado"]
    private static let played: Set<String> = ["recorded", "recording", "performed", "performance", "played", "filmed", "taped", "live", "enregistre", "enregistrement", "aufnahme", "aufgenommen", "aufgezeichnet", "grabado", "grabada", "grabacion", "registrato", "registrazione", "opgenomen", "opname", "inspelad", "gravado", "concert", "konzert", "show", "date"]
    private static let direct: Set<String> = ["live", "direct", "directo", "diretta", "direkt", "simulcast", "simultaneous"]
    private static let fillers: Set<String> = ["on", "date", "the", "le", "am", "el", "il", "op", "den", "first", "originally", "again", "in", "a", "at", "fm", "tv", "radio", "it", "was", "du", "del", "as"]
    private static let stations: Set<String> = ["channel", "station", "chaine", "kanal", "sender", "emittente", "emisora", "programme", "network"]
    private static let within: Set<String> = ["at", "in", "from", "im", "au", "a", "aus", "en"]

    static func settle(_ source: [String]) -> (lines: [String], aired: [DateHit]) {
        var out: [String] = [], aired: [DateHit] = []
        for l in source {
            let b = l.utf8
            guard b.count > 5, b.count < 240, let c = b.firstIndex(where: { $0 == 58 || $0.isDigit }) else { out.append(l); continue }
            if b[c] == 58 {
                let k = foldKey(String(l[..<c])), v = trim(String(l[b.index(after: c)...]))
                if stations.contains(k), !b.contains(where: \.isDigit) || DateScanner.scan(v).isEmpty { continue }
                // "From: the Royal Albert Hall, London", but not an email's "From:"
                if k == "from", !v.utf8.contains(64), PlaceParser.parse(v).strength > 1 { out.append("Location: " + dropThe(v)); continue }
            }
            guard b.contains(where: \.isDigit) else { out.append(l); continue }
            out += one(l, &aired)
        }
        return (out, aired)
    }

    private static func dropThe(_ s: String) -> String { s.hasPrefix("the ") ? String(s.dropFirst(4)) : s }

    private static func one(_ l: String, _ aired: inout [DateHit]) -> [String] {
        var b = Bytes(l.utf8)
        let hits = DateScanner.scan(b).filter(\.isComplete)
        guard !hits.isEmpty, hits.count < 5 else { return [l] }
        let all = Set(words(l)), live = !direct.isDisjoint(with: all) && !all.contains("repeat") && !all.contains("repeated") && !all.contains("rebroadcast")
        guard !all.isDisjoint(with: air) || !all.isDisjoint(with: copied) || !all.isDisjoint(with: played) else { return [l] }
        var kept = 0, dropped = false
        for (n, h) in hits.enumerated().reversed() {
            let from = n > 0 ? hits[n - 1].range.upperBound : 0
            // The word nearest before the date, skipping "on the", says what the date is.
            var at = h.range.lowerBound, kind: Set<String>?, start = at, steps = 0
            while at > from, steps < 5 {
                while at > from, !b[at - 1].isWord { at -= 1 }
                var s = at
                while s > from, b[s - 1].isWord { s -= 1 }
                guard s < at else { break }
                let w = foldKey(string(b[s..<at]))
                at = s; steps += 1
                if air.contains(w) { kind = air; start = s; break }
                if copied.contains(w), w != "of" || s > 2 && string(b[..<s]).lowercased().hasSuffix("as ") { kind = copied; start = s; break }
                if !fillers.contains(w), DateScanner.dayNumber(w) == nil { break }
            }
            if kind == nil || kind == air && live && hits.count == 1 { kept += 1; continue }
            if kind == air { aired.append(h) }
            dropped = true
            b.removeSubrange(start..<h.range.upperBound)
        }
        if dropped {
            guard kept > 0 else {
                // Anything else on the line is about the broadcast or the copy, unless it reads like a heading of its own.
                let rest = string(b).replacing("()", with: ""), p = NameParser.parse(rest)
                return p.place.map { $0.strength >= 3 } ?? false ? [trim(rest, " ,-;:()|")] : [""]
            }
            return one(string(trimmed(b[...], " ,;-|")).replacing("()", with: "").replacing("( ", with: "("), &aired)
        }
        // "Recorded: 18 July 1997 at The Troubadour, West Hollywood, CA", "Broadcast live 18 July 1997 from …"
        guard hits.count == 1, let h = hits.first else { return [l] }
        let before = words(string(b[..<h.range.lowerBound])), spoken = before.filter { !fillers.contains($0) }
        guard !spoken.isEmpty, spoken.count < 4, spoken.allSatisfy({ air.contains($0) || played.contains($0) }), spoken.contains(where: { $0 != "live" && $0 != "show" && $0 != "date" && $0 != "concert" }) else { return [l] }
        let rest = trimmed(b[h.range.upperBound...], " ,"), day = string(b[h.range])
        if rest.isEmpty { return ["Date: " + day] }
        guard let gap = rest.firstIndex(of: 32), within.contains(foldKey(string(rest[..<gap]))) else {
            return direct.isDisjoint(with: words(string(rest))) || words(string(rest)).count > 2 ? [l] : ["Date: " + day]
        }
        let place = dropThe(trim(string(rest[gap...])))
        return PlaceParser.parse(place).strength > 0 ? ["Date: " + day, "Location: " + place] : ["Date: " + day]
    }
}

private extension String {
    func replacing(_ a: String, with b: String) -> String {
        guard let i = find(a, in: Bytes(utf8)) else { return self }
        let u = Bytes(utf8)
        return string(u[..<i]) + b + string(u[(i + a.utf8.count)...])
    }
}
