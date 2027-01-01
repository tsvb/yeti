/// "Shown: 2 January 1998", "list updated 3/2/2009": dates that aren't the night of the show, and the lines that say which one is.
enum AirDates {
    private static let air: Set<String> = ["aired", "air", "airdate", "broadcast", "rebroadcast", "shown", "transmitted", "transmission", "streamed", "televised", "telecast", "webcast", "diffuse", "diffusion", "rediffuse", "gesendet", "sendung", "ausgestrahlt", "ausstrahlung", "erstsendung", "sendetermin", "emitido", "emitida", "emision", "trasmesso", "trasmissione", "uitgezonden", "uitzending", "nadane", "nadano", "nadana", "nadany", "nad", "wyemitowano", "emisja", "sand", "sandes", "vysilano", "published", "premiered", "posted", "sent", "enviado", "verzonden", "gepost", "veroffentlicht", "publie", "publicado", "sendt", "repeated", "exibido", "exibicao"]
    private static let copied: Set<String> = ["updated", "burned", "burnt", "ripped", "created", "printed", "typed", "copied", "stand", "of", "transferred", "digitized", "digitised", "uploaded", "aktualisiert", "aggiornato", "actualizado", "anderung", "nderung", "geandert", "modified", "gewijzigd", "modifie"]
    private static let played: Set<String> = ["recorded", "recording", "performed", "performance", "played", "filmed", "taped", "live", "enregistre", "enregistrement", "aufnahme", "aufgenommen", "aufgezeichnet", "grabado", "grabada", "grabacion", "registrato", "registrazione", "opgenomen", "opname", "inspelad", "gravado", "concert", "konzert", "show", "date"]
    private static let direct: Set<String> = ["live", "direct", "directo", "diretta", "direkt", "simulcast", "simultaneous"]
    private static let fillers: Set<String> = ["on", "date", "the", "le", "am", "el", "il", "op", "den", "first", "originally", "again", "in", "a", "at", "fm", "tv", "radio", "it", "was", "du", "del", "as", "vom", "von", "van", "dnia", "w", "of", "air", "week", "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
    private static let stations: Set<String> = ["channel", "station", "chaine", "kanal", "sender", "emittente", "emisora", "programme", "network"]
    private static let within: Set<String> = ["at", "in", "from", "im", "au", "a", "aus", "en"]

    static func settle(_ source: [String]) -> (lines: [String], aired: [DateHit]) {
        var out: [String] = [], aired: [DateHit] = [], underFiller = false, source = corrected(mail(source)).map(withoutSlip)
        let all = Bytes(source.prefix(60).joined(separator: " ").utf8.prefix(6000)).map(\.lower)
        // "folder is right, txt is wrong"
        if ["folder is right", "folder is correct", "folder name is right", "folder name is correct", "txt is wrong", "text file is wrong"].contains(where: { find($0, in: all) != nil }), let i = source.firstIndex(where: { DateScanner.scan($0).contains(where: \.isComplete) }), let h = DateScanner.scan(source[i]).first(where: \.isComplete) {
            var b = Bytes(source[i].utf8); b.removeSubrange(h.range); source[i] = string(b)
        }
        for l in source {
            let b = l.utf8
            if b.count < 240, let f = filler(l) { out += ["", f]; underFiller = true; continue }
            if underFiller, b.contains(where: { $0 > 32 }) {
                underFiller = false
                let s = trim(l)
                if splitOn(",", s).count > 1 || splitOn(" > ", s).count > 1, foldKey(s).hasPrefix("setlist") == false { out.append("Setlist: " + s); continue }
            }
            // "Saturday June 3 2006     my DAT, ORTF pair at the sound tent": the day stands apart from the gear.
            if out.count < 12, b.count < 240, let gap = find("   ", in: Bytes(b)), gap > 5, case let day = String(l[..<b.index(b.startIndex, offsetBy: gap)]), let h = DateScanner.scan(day).first, h.isComplete, words(day).count < 6, h.range.lowerBound < 13, h.range.upperBound + 2 > trim(day).utf8.count,
               case let rest = trim(String(l[b.index(b.startIndex, offsetBy: gap)...])), Bytes(rest.utf8).contains(where: \.isLetter), PlaceParser.parse(rest).strength == 0, DateScanner.scan(rest).isEmpty { out += [day, rest]; continue }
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

    /// A remark whose date isn't about broadcasting or copying
    static func isPlain(_ s: String) -> Bool { let w = Set(words(s)); return w.isDisjoint(with: air) && w.isDisjoint(with: copied.subtracting(["of"])) }

    static func isCorrection(_ source: [String]) -> Bool { corrected(source) != source }

    /// "Fox Theatre?? no, Orpheum, Boston": the writer put it right on the spot, so only the second word counts. A label, a song's number and, where one
    /// part alone was wrong, the parts before it stay.
    static func withoutSlip(_ l: String) -> String {
        guard l.utf8.count < 240 else { return l }
        let b = Bytes(l.utf8), low = b.map(\.lower)
        var from = b.startIndex
        while let q = b[from...].firstIndex(where: { $0 == 63 }) {
            var e = q
            while e < b.count, [63, 41, 33].contains(b[e]) { e += 1 }
            let marks = b[q..<e].count { $0 == 63 }
            from = e
            while e < b.count, [32, 46, 44, 45, 59, 40].contains(b[e]) { e += 1 }
            guard let turn = turns.first(where: { low[e...].starts(with: $0.utf8) && (e + $0.utf8.count == b.count || !low[e + $0.utf8.count].isWord) }) else { continue }
            e += turn.utf8.count
            // "What? No, Really" may be a song; "Fox? no, Orpheum" is none.
            guard marks > 1 || b[e - turn.utf8.count].isLower, e < b.count, [32, 44, 58, 46, 59, 45, 33].contains(b[e]) else { continue }
            var rest = trim(string(Bytes(b[e...])), " ,.:;-!)")
            for w in ["wait, ", "wait ", "it was ", "it's ", "it’s ", "its ", "this is ", "that's ", "make that ", "must be ", "actually ", "the ", "sorry, "] where rest.lowercased().hasPrefix(w) { rest = String(rest.dropFirst(w.count)) }
            // "Blue Ox?? (no, the Cabooze), Minneapolis"
            if let z = rest.utf8.firstIndex(of: 41), !rest.utf8[..<z].contains(40) { rest.remove(at: z) }
            // A whole explanation is read where it stands.
            guard !rest.contains(". "), !rest.contains("\""), words(rest).count > 0, words(rest).count < 12, !rest.utf8.contains(63), !PlaceParser.isHedged(rest), !["idea", "clue", "one", "way", "longer", "info", "label", "date", "venue", "more"].contains(words(rest)[0]) else { return l }
            var head = string(Bytes(b[..<q]))
            let i = find(": ", in: Bytes(head.utf8)).map { $0 + 2 } ?? Bytes(head.utf8).prefix(5).firstIndex(where: { $0 == 46 || $0 == 41 }).flatMap { k in Bytes(head.utf8)[..<k].allSatisfy(\.isDigit) && k > 0 ? k + 2 : nil } ?? 0
            var label = string(Bytes(head.utf8.prefix(i))); head = string(Bytes(head.utf8.dropFirst(i)))
            let before = splitOn(" - ", head).dropLast()
            if !before.isEmpty { label += before.joined(separator: " - ") + " - "; head = splitOn(" - ", head).last! }
            let kept = splitOn(", ", head).dropLast()
            return label + (rest.contains(",") || kept.isEmpty ? "" : kept.joined(separator: ", ") + ", ") + rest
        }
        return l
    }
    private static let turns = ["no wait", "no", "nope", "nah", "wait no", "actually", "correction", "scratch that", "strike that", "edit", "nein", "non"]

    /// "this one isnt bonnaroo like the folder says, its the Louisville Palace": what comes after the correction, a line for each point
    private static func corrected(_ source: [String]) -> [String] {
        for (n, l) in source.prefix(12).enumerated() {
            let b = Bytes(l.utf8), low = b.map(\.lower)
            // "its actually BIKINI KILL @ ABC NO RIO, new york ny, april 10 1993", "mis-tagged. this folder = slowdive, …"
            if b.count < 600, let i = ["this folder = ", "this folder is actually ", "this folder is really "].compactMap({ m in find(m, in: low).map { $0 + m.utf8.count } }).min() ?? ["its actually ", "it's actually ", "it’s actually ", "this is actually ", "this is really ", "actually its ", "actually it's "].first(where: { low.starts(with: $0.utf8) }).map(\.utf8.count) {
                let points = splitOn(". ", string(b[i...]))
                guard points[0].contains(",") || points[0].contains(" @ ") else { continue }
                return source[..<n].filter { !words($0).isEmpty && DateScanner.scan($0).contains(where: \.isComplete) } + splitOn(" @ ", trim(points[0], " .")) + points.dropFirst() + source[(n + 1)...]
            }
            guard b.count < 600, let said = ["folder says", "folder name says", "filename says", "label says", "labeled", "tagged as", " thinks this is", " thinks it is"].compactMap({ find($0, in: low) }).min(),
                  let turn = (find(" thinks ", in: low) != nil ? [" its ", " it's ", " it’s "] : [" its ", " it's ", " it’s ", " it is ", " this is ", " really ", " actually "]).compactMap({ w in find(w, in: low, from: said).map { $0 + w.utf8.count } }).min() else { continue }
            var rest = string(b[turn...])
            // "iTunes thinks this is a piano record. It's WEEN" with the room on the next line
            for w in ["the ", "really ", "actually "] where rest.lowercased().hasPrefix(w) { rest = String(rest.dropFirst(w.count)) }
            var points = splitOn(". ", rest)
            // "BURN THE PRIEST, before they were lamb of god"
            if let c = points[0].utf8.firstIndex(of: 44), ["before", "back", "when", "not", "i", "you", "with"].contains(words(String(points[0][c...])).first ?? "") { points[0] = String(points[0][..<c]) }
            return Array(source[..<n]) + points.map { trim($0, " .") } + source[(n + 1)...]
        }
        return source
    }

    /// "filler d3t04-06, uptown theatre, chicago 2/1/78:" is a heading; which tracks it covers can be counted.
    private static func filler(_ l: String) -> String? {
        let w = l.split(separator: " ")
        guard w.count > 2, w.count < 24, w.prefix(3).contains(where: { let k = foldKey(String($0)); return k == "filler" || k == "fillers" }),
              let k = w.prefix(6).firstIndex(where: { t in let b = Bytes(t.utf8); return b.contains(where: \.isDigit) && b[0].lower == 100 && b.count > 3 && b[1].isDigit && b[2].lower == 116 && b[3].isDigit }) else { return nil }
        let rest = w[(k + 1)...].joined(separator: " ")
        return DateScanner.scan(rest).contains(where: \.isComplete) ? "Filler: " + trim(rest, " :,-") : nil
    }

    /// A page that is an email: its heading is no show's, and "last night" counts from the day it was sent.
    private static func mail(_ source: [String]) -> [String] {
        let heads = ["from:", "to:", "date:", "subject:", "sent:", "cc:", "reply-to:"]
        func isHead(_ l: String) -> Bool { let k = trim(l).lowercased(); return heads.contains { k.hasPrefix($0) } }
        let n = source.prefix(12).filter(isHead), subject = n.contains { trim($0).lowercased().hasPrefix("subject:") }
        guard subject else { return source }
        let sent = n.first { let k = trim($0).lowercased(); return k.hasPrefix("date:") || k.hasPrefix("sent:") }.flatMap { DateScanner.scan($0).first(where: \.isComplete)?.dates.first }
        var out: [String] = [], placed = false
        for (i, l) in source.enumerated() {
            if i < 12, isHead(l) { continue }
            if l.utf8.first == 62 { continue }
            out.append(l)
            guard let sent, !placed, i < 40 else { continue }
            let w = words(l)
            func night(_ back: Int) -> ShowDate? { DateScanner.before(sent, back) }
            var day: ShowDate?
            if zip(w, w.dropFirst()).contains(where: { $0 == "last" && $1 == "night" }) { day = night(1) }
            // "This was Friday (the 9th)"
            else if let k = w.firstIndex(where: { DateScanner.dayNumber($0) != nil }), !DateScanner.scan(l).contains(where: \.isComplete) {
                let on = DateScanner.dayNumber(w[k])!, of = w[(k + 1)...].prefix(3).compactMap { t in ["st", "nd", "rd", "th"].contains { t.hasSuffix($0) } ? Int(t.dropLast(2)) : nil }.first
                let fit = (0..<(of == nil ? 7 : 31)).compactMap(night).filter { DateScanner.weekday($0) == on && (of == nil || $0.day == of) }
                if fit.count == 1, w.contains("was") || w.contains("from") || w.contains("on") { day = fit[0] }
            }
            if let day { out.insert("Date: " + day.text, at: 0); placed = true }
        }
        return out
    }

    private static func dropThe(_ s: String) -> String { s.hasPrefix("the ") ? String(s.dropFirst(4)) : s }

    /// "Jan Garbarek - Sendung vom 05.03.2011": a name that gives the day it was sent. "FM Broadcast 7-8-78" is as often the show's own.
    static func saysAired(_ name: String) -> Bool {
        let w = words(name)
        guard !w.contains(where: { english.contains($0) || direct.contains($0) }) else { return false }
        var aired: [DateHit] = []
        _ = one(name, &aired)
        return !aired.isEmpty
    }
    private static let english: Set<String> = ["broadcast", "rebroadcast", "shown", "transmitted", "transmission", "streamed", "televised", "telecast", "webcast"]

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
