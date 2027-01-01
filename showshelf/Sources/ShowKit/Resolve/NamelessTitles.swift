/// A title that says, in whatever language, that its writer didn't know the name.
enum NamelessTitles {
    enum Reading { case nameless, doubted }

    /// "Titel unbekannt", "new one, no clue", "sans titre (rappel)": nameless. "blue boat, not sure": a name somebody doubts.
    static func read(_ s: String) -> Reading? {
        let parts = clauses(s)
        guard !parts.isEmpty else { return nil }
        let isNote = s.first { !"([ ?¿;.-".contains($0) }?.isLowercase == true || "([".contains(s.first ?? " ")
        var said = false, isOnlyKinds = true
        for p in parts {
            if says(p, isNote: isNote, isAlone: parts.count == 1) { said = true }
            else if !p.allSatisfy(isKind) { isOnlyKinds = false }
        }
        guard said else { return nil }
        // What is said first is about the song: "don't know, tape ran out". So is "one of Andy's, never got the name".
        return isOnlyKinds || says(parts[0], isNote: isNote, isAlone: parts.count == 1) || isNote && mentionsName(parts[parts.count - 1]) ? .nameless : .doubted
    }

    /// "reels" in the file's name beside "reels, names unknown" in the notes: no name either.
    static func isNone(_ own: String, beside note: String) -> Bool {
        let w = words(own)
        return read(note) != nil && (w.allSatisfy(isKind) || Set(w).isSubset(of: words(note)))
    }

    private static func clauses(_ s: String) -> [[String]] {
        s.split { ",;()[]:–—、,。".contains($0) }.flatMap { splitOn(" - ", String($0)) }.map(words).filter { !$0.isEmpty }
    }

    private static func isKind(_ w: String) -> Bool { kinds.contains(w) || w.utf8.allSatisfy(\.isDigit) }

    private static func says(_ w: [String], isNote: Bool, isAlone: Bool) -> Bool {
        let k = " " + w.joined(separator: " ") + " "
        func rest(_ phrase: String) -> [String]? {
            guard let r = find(" " + phrase + " ", in: k) else { return nil }
            return words(r)
        }
        for p in plain { if let r = rest(p), r.allSatisfy(isKind) { return true } }
        if wide.contains(where: { w.joined().contains($0) }), w.joined().utf8.count < 40 { return true }
        if mentionsName(w) { return true }
        // "No Sé", "Nevím" and "I Don't Know" are songs; written small, or beside a remark, they aren't.
        guard isNote || !isAlone else { return false }
        for p in small { if let r = rest(p), r.allSatisfy({ isKind($0) || $0.utf8.count < 3 }) { return true } }
        return false
    }

    /// "names not known", "never got the title", "forgot what it's called"
    private static func mentionsName(_ w: [String]) -> Bool {
        guard w.count > 2, w.contains(where: ["name", "names", "title", "titles", "called"].contains) else { return false }
        if w.contains(where: ["forgot", "forgotten", "forget"].contains) { return true }
        return w.contains(where: ["not", "never", "didnt", "didn", "dont", "don", "couldnt", "couldn", "cant", "no"].contains)
            && w.contains(where: ["known", "know", "got", "get", "caught", "catch", "heard", "hear", "sure", "given", "remember", "idea", "clue", "announced"].contains)
    }

    /// `k` without the phrase, or nil where it isn't there.
    private static func find(_ phrase: String, in k: String) -> String? {
        let a = Bytes(k.utf8), p = Bytes(phrase.utf8)
        guard a.count >= p.count else { return nil }
        for i in 0...(a.count - p.count) where a[i..<(i + p.count)].elementsEqual(p) { return string(Bytes(a[..<i])) + " " + string(Bytes(a[(i + p.count)...])) }
        return nil
    }

    // No song is called this, whatever its letters.
    private static let plain: [String] = [
        "title unknown", "name unknown", "titles unknown", "names unknown", "unknown title", "unknown name", "title not known", "name not known", "no title given",
        "titel unbekannt", "unbekannter titel", "name unbekannt", "ohne titel", "kein titel",
        "sans titre", "titre inconnu", "titre inconnue", "morceau inconnu", "chanson inconnue",
        "sin titulo", "titulo desconocido", "tema desconocido", "cancion desconocida",
        "senza titolo", "titolo sconosciuto", "titolo ignoto", "brano sconosciuto",
        "sem titulo", "titulo desconhecido", "musica desconhecida",
        "zonder titel", "titel onbekend", "onbekend nummer", "onbekende titel",
        "utan titel", "okand titel", "okand lat", "titel okand", "uten tittel", "ukjent lat", "ukjent tittel", "uden titel", "ukendt titel", "ukendt nummer",
        "tuntematon", "tuntematon kappale", "nimi puuttuu", "nimi tuntematon",
        "bez nazvu", "neznamy nazev", "neznama skladba", "neznama pisen", "neznamy nazov",
        "bez tytulu", "brak tytulu", "tytul nieznany", "nieznany tytul", "utwor nieznany", "nieznany utwor",
        "cim nelkul", "ismeretlen cim", "ismeretlen dal", "ismeretlen szam", "fara titlu", "titlu necunoscut",
        "bez naziva", "nepoznat naziv", "nepoznata pjesma", "nepoznata pesma",
        "isimsiz", "adi bilinmiyor", "bilinmeyen sarki",
        "без названия", "название неизвестно", "неизвестная песня", "неизвестно", "без назви", "назва невідома", "невідомо",
        "χωρις τιτλο", "αγνωστο", "αγνωστος τιτλος", "αγνωστο τραγουδι",
    ]
    // Found inside a run of letters, in scripts that leave no spaces
    private static let wide: [String] = ["제목모름", "제목미상", "제목을모름", "곡명모름", "곡명미상", "曲名不明", "タイトル不明", "題名不明", "曲名未知", "歌名未知", "未知曲目", "歌名不详", "曲名不详"]
    private static let small: [String] = [
        "dont know", "don t know", "i dont know", "didnt know it", "dont know it", "dont know this one", "didnt recognize it", "didnt recognise it", "no idea", "no clue", "not sure", "dunno", "idk", "unknown", "unidentified",
        "unbekannt", "weiss nicht", "weiß nicht", "keine ahnung", "kenne ich nicht", "kenn ich nicht",
        "inconnu", "inconnue", "sais pas", "je sais pas", "je ne sais pas", "connais pas", "je ne connais pas", "aucune idee",
        "desconocido", "desconocida", "no se", "no lo se", "no la conozco", "no la se", "ni idea", "desconhecido", "desconhecida", "nao sei", "nao conheco",
        "sconosciuto", "sconosciuta", "non so", "non lo so", "non la conosco", "boh",
        "onbekend", "geen idee", "weet niet", "weet ik niet", "ken ik niet",
        "okand", "vet ej", "vet inte", "ingen aning", "ukjent", "vet ikke", "ukendt", "ved ikke", "en tieda", "en tiia", "en tunne",
        "nevim", "neznam", "nezname", "neznama", "neznamy", "neviem", "nepoznam", "nie wiem", "nie znam", "nieznany", "nieznana",
        "ismeretlen", "nem ismerem", "nem tudom", "necunoscut", "nu stiu", "ne znam", "nepoznato", "nepoznata", "bilmiyorum", "bilinmiyor",
        "не знаю", "неизвестная", "неизвестный", "не помню", "не знам",
        "δεν ξερω", "δεν το ξερω", "δεν το ηξερα", "δεν το ξερουμε", "모름", "미상", "不明", "不知道", "わからない",
    ]
    /// What kind of thing it was, when, or whose: nothing that names it
    private static let kinds: Set<String> = [
        "a", "an", "the", "some", "one", "it", "this", "what", "song", "songs", "tune", "tunes", "track", "title", "name", "number", "piece", "reel", "reels", "jig", "jigs", "set", "jam", "blues", "ballad", "slow", "fast", "new", "old", "newer", "cover", "original", "instrumental", "encore", "maybe", "perhaps", "possibly", "probably", "or", "and", "sorry", "another", "other",
        "lied", "neu", "neues", "neuer", "vielleicht", "zugabe", "stuck", "titel", "chanson", "morceau", "nouveau", "nouvelle", "rappel", "peut", "etre", "cancion", "tema", "nuevo", "nueva", "instrumental", "quiza", "quizas", "bis", "titulo",
        "titre", "titolo", "tittel", "tytul", "tytulu", "nazev", "nazov", "cim", "cime", "cimet", "nome", "nom", "nombre", "naam", "namn", "navn",
        "canzone", "brano", "pezzo", "nuovo", "nuova", "strumentale", "forse", "musica", "nova", "novo", "talvez", "nummer", "liedje", "nieuw", "nieuwe", "misschien", "toegift", "lat", "ny", "nytt", "kanske", "extranummer", "kappale", "uusi", "ehka",
        "pisen", "pisnicka", "skladba", "nova", "novy", "asi", "mozna", "pridavek", "piosenka", "utwor", "nowy", "nowa", "moze", "chyba", "dal", "szam", "uj", "talan", "raadas", "pjesma", "pesma", "sarki", "yeni", "belki",
        "песня", "новая", "инструментал", "бис", "может", "быть", "τραγουδι", "καινουργιο", "νεο", "ισως", "신곡", "앵콜", "앙코르", "연주곡", "新曲", "アンコール",
    ]
}
