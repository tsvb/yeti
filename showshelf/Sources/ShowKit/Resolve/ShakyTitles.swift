/// Signs that a song's name is a file's, a tape side's or a remark's.
extension Draft {
    func doubtTitles() {
        let at = show.tracks.indices.filter { show.tracks[$0].title.certainty > .unsure }
        func name(_ i: Int) -> String { show.tracks[i].title.value ?? "" }
        func ask(_ which: [Int], _ text: String) {
            for i in which { show.tracks[i].title.certainty = .unsure }
            if !show.questions.contains(where: { $0.topic == .songs }) { show.questions.append(Question(.songs, text)) }
        }
        guard !at.isEmpty else { return }
        // A line about the gear, or the names of a form's fields, among the songs: every name below it has moved by one.
        if let i = at.first(where: { Self.isGearLine(name($0)) }) { return ask(at, "“\(name(i))” is no song. Do the other names stand beside the right files?") }
        let fields = at.filter { Self.fields.contains(foldKey(name($0))) }
        if fields.count > 1 { return ask(at, "“\(name(fields[0]))” and “\(name(fields[1]))” look like headings. What are the songs called?") }
        if unit.texts.contains(where: { !$0.isSidecar && Self.saysUnlisted($0.string) }) { return ask(at, "The notes say that a song isn't on their list. Do the names stand beside the right files?") }
        // "Winter Coat Track", "Kitchen Radio Track"; "Slow Boat, wow", "Half a Mile, wow"
        if at.count > 3, let last = words(name(at[0])).last, ["track", "tracks", "song", "titel", "take", "file", "audio", "live"].contains(last), at.allSatisfy({ let w = words(name($0)); return w.count > 1 && w.last == last }) { return ask(at, "Every name here ends in “\(last)”. Does that belong to the songs?") }
        let tails = at.compactMap { i -> String? in let p = splitOn(", ", name(i)); return p.count > 1 && p.last!.first?.isLowercase == true && words(p.last!).count == 1 ? p.last : nil }
        if let tail = tails.first(where: { t in tails.count { $0 == t } > 1 }) { let which = at.filter { name($0).hasSuffix(", " + tail) }; return ask(which, "“\(name(which[0]))”: does “\(tail)” belong to the song?") }
        // "Sharon > Tallboy, Junior, One Arm, Rock": the songs of half a set
        let lists = at.filter { i in name(i).utf8.count(where: { $0 == 44 }) > 2 && name(i).contains(" > ") || name(i).utf8.count(where: { $0 == 44 }) > 4 }
        if let i = lists.first { return ask(lists, "“\(name(i))” looks like several songs. Which are in this file?") }
        let asides = at.filter { Self.isAside(name($0)) }
        if let i = asides.first { ask(asides, "Is “\(name(i))” a song, or a remark?") }
        // "Ladder Club 12.m4a", 46 minutes
        let long = at.filter { i in
            if Self.isFileName(name(i)) { return true }
            guard show.tracks[i].title.evidence == ["file names"], let f = unit.files.first(where: { $0.path == show.tracks[i].file }) else { return false }
            return unit.files.count < 4 && (f.seconds ?? 0) >= 900 && (name(i).utf8.contains(where: \.isDigit) || words(name(i)).count > 3)
        }
        if let i = long.first { ask(long, "Is “\(name(i))” a song, or only what the file is called?") }
    }

    /// "Oktava 012 > UA5 > H120", "two mics in a hat, Edirol R-09"
    static func isGearLine(_ t: String) -> Bool {
        let w = words(t), gear = w.count(where: NameParser.isGear)
        let chain = splitOn(">", t).map { trim($0) }.filter { !$0.isEmpty }
        if chain.count > 2, chain.count(where: { p in p.utf8.contains(where: \.isDigit) && p.utf8.contains(where: \.isLetter) }) * 2 > chain.count { return true }
        return gear > 1 && gear * 3 >= w.count || gear > 0 && w.count > 3 && t.contains(",") && w.contains { ["mic", "mics", "micros", "micro", "mikes", "mikrofon", "microphone", "microfono", "microfone", "mikrofoner", "recorder", "deck", "preamp"].contains($0) }
    }

    /// "kazetta B oldal", "lado A", "An78a1", "IMG audio 0708", "whole thing", "23rd"
    static func isFileName(_ t: String) -> Bool {
        let w = words(t)
        guard let first = w.first else { return false }
        if (w.count < 4 ? zip(w, w.dropFirst()).map { ($0, $1) } : []).contains(where: { a, b in sideWords.contains(a) && a != "part" && ["a", "b", "c", "d"].contains(b) || sideWords.contains(b) && a.utf8.count == 1 && a.utf8.first!.isLetter && a != "a" }) { return true }
        if ["img", "vid", "aud", "ptt", "rec", "dsc", "mov", "zoom"].contains(first), t.utf8.contains(where: \.isDigit) { return true }
        let k = " " + w.joined(separator: " ") + " "
        if w.count < 7, [" whole thing ", " full set ", " full show ", " whole show ", " whole set ", " entire show ", " entire set ", " full concert ", " set completo ", " show completo ", " concierto completo ", " ganzes konzert ", " hele concert ", " concert complet "].contains(where: k.hasPrefix) { return true }
        if w.count == 1, DateScanner.ordinalValue(first) != nil, first.utf8.first!.isDigit { return true }
        // Letters and figures in turns
        var turns = 0, last: Bool?
        for c in first.utf8 { if last != c.isDigit { turns += 1; last = c.isDigit } }
        return w.count == 1 && turns > 2 && first.utf8.count(where: \.isDigit) > 2
    }

    /// "last one, ask Joe", "slow one, no idea"
    static func isAside(_ t: String) -> Bool {
        guard let c = t.utf8.lastIndex(of: 44) else { return false }
        let w = words(String(t[c...]))
        return w.count > 1 && w.count < 6 && (w[0] == "ask" || [["no", "idea"], ["not", "sure"], ["dont", "know"], ["don", "t"], ["need", "to"], ["check", "with"], ["geen", "idee"], ["keine", "ahnung"], ["ni", "idea"], ["sais", "pas"]].contains(Array(w.prefix(2))))
    }

    static func saysUnlisted(_ text: String) -> Bool {
        let k = " " + foldKey(String(decoding: Bytes(text.utf8.prefix(4000)), as: UTF8.self)) + " "
        return [" isn t on the list ", " isnt on the list ", " isnt on the setlist ", " isnt listed ", " is not on the list ", " not on the list ", " isn t on the setlist ", " isn t listed ", " missing from the list ", " steht nicht auf der liste ", " staat niet op de lijst ", " n est pas sur la liste ", " no esta en la lista ", " nao esta na lista "].contains(where: k.contains)
    }

    private static let fields: Set<String> = [
        "artist", "artista", "artiste", "kunstler", "interpret", "esiintyja", "band", "gruppe", "groupe", "grupo", "gruppo", "venue", "location", "place", "city", "date", "source", "lineage", "taper", "notes", "quality", "genre", "year",
        "paikka", "kaupunki", "pvm", "keikka", "lahde", "polvi", "datum", "ort", "stadt", "quelle", "plats", "stad", "kalla", "sted", "by", "dato", "kilde", "plaats", "bron", "lieu", "ville", "salle", "lugar", "ciudad", "fecha", "fuente", "local", "cidade", "fonte", "luogo", "citta", "miejsce", "miasto", "zrodlo", "misto", "mesto", "zdroj", "helyszin", "varos", "forras",
    ]
}
