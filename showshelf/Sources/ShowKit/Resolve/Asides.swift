/// Dates that a note gives in passing rather than on a line of their own.
enum Asides {
    private static let notTheShow = ["transfer", "upload", "posted", "sent", "seed", "burn", "rip", "copied", "copy", "convert", "chang", "modif", "updat", "nderung", "version", "born", "birthday", "died", "release", "broadcast", "aired", "mailed", "joined", "date:", "created", "downloaded", "encoded", "got this", "received", "not ", "shown", "repeat", "screened", "first shown", "best show", "second best", "wrong"]

    /// "Date: Sun, 23 Apr 2006 …" over "It's up. Last night, the Great American Music Hall."
    static func lastNight(_ text: String) -> ShowDate? {
        guard text.utf8.count < 20_000 else { return nil }
        let lines = splitLines(text).prefix(200).map { trim($0) }
        guard lines.contains(where: { let k = " " + foldKey($0) + " "; return k.contains(" last night ") && !k.contains(" last night of ") && !k.contains(" last night s ") }) else { return nil }
        for l in lines {
            let k = l.lowercased()
            guard ["date:", "posted:", "posted ", "sent:", "gesendet:", "enviado:", "datum:"].contains(where: k.hasPrefix), let h = DateScanner.scan(tidy(l)).first(where: \.isComplete), h.dates.count == 1 else { continue }
            return DateScanner.before(h.dates[0], 1)
        }
        return nil
    }

    /// "Free show downtown, Aug. 9, 2002. Joyful Noise -> …": the only date in the note, and nothing beside it says it is about the tape.
    static func only(_ text: String) -> DateHit? {
        guard text.utf8.count < 4000 else { return nil }
        var found: DateHit?
        for l in splitLines(text).prefix(60) where l.utf8.contains(where: \.isDigit) {
            for h in DateScanner.scan(tidy(l)) where h.isComplete {
                let k = l.lowercased()
                if notTheShow.contains(where: { k.contains($0) }) { return nil }
                if let f = found, f.dates != h.dates { return nil }
                // "20 e 21 de julho de 1969"
                let before = words(string(Bytes(tidy(l).utf8)[..<h.range.lowerBound])).suffix(2)
                if h.isRange || before.count == 2 && Int(before.first!).map({ (1...31).contains($0) }) == true && before.last!.utf8.count < 4 && !before.last!.utf8.contains(where: \.isDigit) { return nil }
                found = h
            }
        }
        return found
    }

    /// "tags say lounge ax the night before. nope", "IGNORE TAGS!!"
    static func distrustsTags(_ text: String) -> Bool {
        let k = " " + foldKey(String(decoding: Array(text.utf8.prefix(3000)), as: UTF8.self)) + " "
        return [" ignore tags ", " ignore the tags ", " ignore all tags ", " tags are wrong ", " tags wrong ", " wrong tags ", " tags say ", " tag says ", " tags lie ", " bad tags ", " don t trust the tags ", " tags are from "].contains { k.contains($0) }
    }

    /// "ignore ALL the song names, they are wrong", "the titles are from another CD"
    static func distrustsTitles(_ text: String) -> Bool {
        let w = words(String(decoding: Array(text.utf8.prefix(3000)), as: UTF8.self))
        for i in w.indices where ["titles", "names", "tracklist"].contains(w[i]) {
            guard w[i] != "names" || i > 0 && ["song", "track", "tag"].contains(w[i - 1]) else { continue }
            let before = w[max(0, i - 5)..<i], after = w[(i + 1)...].prefix(4)
            if let v = before.lastIndex(where: { $0 == "ignore" || $0 == "disregard" }), before[(v + 1)...].allSatisfy({ ["the", "all", "of", "these", "those", "any", "song", "track", "tag", "file"].contains($0) }) { return true }
            if let v = after.firstIndex(where: { ["are", "were"].contains($0) }), !after.contains("not"), w[(v + 1)...].prefix(2).contains(where: { ["wrong", "bogus", "garbage", "nonsense"].contains($0) }) { return true }
        }
        return false
    }

    /// "Estirnated Prophet": scanned paper turns an m into r and n, and nothing here can tell which it was.
    static func isMisread(_ title: String) -> Bool {
        let b = Bytes(title.utf8)
        guard let i = find("rn", in: b), i > 0, b[i - 1].isLetter, i + 2 < b.count, b[i + 2].isLetter else { return false }
        return true
    }

    static func isNewYearsEve(_ s: String) -> Bool {
        let k = " " + foldKey(splitPath(s).last ?? s) + " "
        return [" nye ", " new year s eve ", " new years eve ", " new yrs eve ", " new yr s eve ", " silvester ", " nochevieja "].contains { k.contains($0) }
    }

    /// "shark smile rock the garden 6/22/19", "masterpiece rock the garden 6/22/19": what every title ends with is about the show.
    static func untail(_ files: inout [AudioFile]) {
        guard files.count > 2, files.count < 200, let first = files[0].info.tags.title.map(tidy), DateScanner.scan(first).contains(where: \.isComplete) else { return }
        let all = files.map { ($0.info.tags.title.map(tidy) ?? "").split(separator: " ").map(String.init) }
        var n = 0
        while all.allSatisfy({ $0.count > n + 1 && $0[$0.count - 1 - n] == all[0][all[0].count - 1 - n] }) { n += 1 }
        let tail = all[0].suffix(n).joined(separator: " ")
        guard n > 0, let h = DateScanner.scan(tail).first(where: \.isComplete), DateScanner.scan(first).first(where: \.isComplete)?.dates == h.dates else { return }
        for i in files.indices {
            files[i].info.tags.title = trim(all[i].dropLast(n).joined(separator: " "), " -,(@|")
            if files[i].info.tags.comment == nil, files[i].info.tags.album == nil { files[i].info.tags.album = trim(tail, " -,()@|") }
        }
    }
}

extension Draft {
    /// Songs read off scanned paper, where some letters can't be right: the customer looks at the list.
    func doubtScan() {
        let odd = show.tracks.indices.filter { i in show.tracks[i].title.certainty > .unsure && (show.tracks[i].title.value.map(Asides.isMisread) ?? false) }
        guard let first = odd.first, unit.texts.contains(where: { t in
            guard !t.isSidecar, t.bytes.count < 20_000 else { return false }
            let page = TextFileDecoding.decode(t.bytes, ext: t.ext)
            return Repair.scanned(page) != page
        }) else { return }
        for i in odd { show.tracks[i].title.certainty = .unsure }
        guard !show.questions.contains(where: { $0.topic == .songs }) else { return }
        show.questions.append(Question(.songs, "The note looks scanned, and some letters may be wrong. Is “\(show.tracks[first].title.value ?? "")” right?"))
    }
}
