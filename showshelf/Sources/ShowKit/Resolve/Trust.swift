/// How far to believe an answer: the same few signals for every fact, and a table of which combinations have proved right.
/// The resolvers pick the best value; only here is it settled whether to state it or to ask.
enum Trust {
    /// Names (folders and files), texts and tags each count once, however often they repeat themselves.
    struct Sources {
        var names = "", texts = "", tags = ""

        /// How many kinds of source hold the value in their own words
        func naming(_ value: String) -> Int {
            let k = foldKey(value), dense = k.split(separator: " ").joined()
            guard !k.isEmpty else { return 0 }
            return [names, texts, tags].count { s in s.contains(" " + k + " ") || dense.utf8.count > 5 && s.split(separator: " ").joined().contains(dense) }
        }
    }

    typealias Signals = [(name: String, value: String)]

    static func band(_ v: Finding<String>, _ s: Sources, against: Int, isGuess: Bool, leftover: Int) -> Signals {
        guard let name = v.value else { return [] }
        return [("prior", "\(v.certainty.rawValue)"), ("agree", "\(min(2, s.naming(name)))"), ("known", Gazetteer.band(name) != nil ? "y" : "n"), ("against", "\(min(1, against))"),
                ("odd", oddName(name) ? "y" : "n"), ("guess", isGuess ? "y" : "n"), ("left", "\(min(1, leftover))")]
    }

    static func place(_ v: Finding<Place>, _ s: Sources, votes: [PlaceVote], leftover: Int) -> Signals {
        guard let p = v.value, let room = p.venue else { return [] }
        let known = Gazetteer.venue(room) != nil, word = Gazetteer.hasVenueWord(words(room))
        let town = p.city.map { c in Gazetteer.isCity(c) ? "k" : p.region != nil || p.country != nil ? "r" : "u" } ?? "n"
        let rival = votes.contains { v in
            v.place.place.venue.map { !PlaceResolver.sameVenue($0, room) } ?? false || !v.place.cityFilled && v.place.place.city.map { c in p.city.map { !PlaceResolver.sameCity(c, $0) } ?? false } ?? false
        }
        return [("prior", "\(v.certainty.rawValue)"), ("agree", "\(min(2, s.naming(splitOn(",", room)[0])))"), ("known", known ? "y" : word ? "w" : "n"), ("against", rival ? "1" : "0"),
                ("odd", oddRoom(room) ? "y" : "n"), ("town", town), ("left", "\(min(1, leftover))")]
    }

    static func date(_ v: Finding<ShowDate>, votes: [DateVote]) -> Signals {
        guard let d = v.value, d.isComplete else { return [] }
        func kind(_ l: String) -> Int { l.hasPrefix("folder") || l.hasPrefix("file names") ? 0 : l == "tags" || l == "comment tag" ? 2 : 1 }
        let mine = votes.filter { $0.dates.contains(d) }
        return [("prior", "\(v.certainty.rawValue)"), ("agree", "\(min(2, Set(mine.map { kind($0.label) }).count))"), ("known", mine.contains { !$0.isAmbiguous } ? "y" : "n"), ("against", votes.count > mine.count ? "1" : "0")]
    }

    static func songs(_ t: [SortedTrack], lists: [TrackList], files: Int, asked: Bool) -> Signals {
        let named = t.filter { $0.title.value != nil }
        guard !named.isEmpty else { return [] }
        let backed = named.count { $0.title.evidence.count > 1 }, titles = named.compactMap(\.title.value)
        let odd = titles.count(where: oddTitle), long = titles.contains { words($0).count > 7 }
        func from(_ l: String) -> Bool { named.count { $0.title.evidence.first == l } * 2 > named.count }
        return [("prior", "\(named.map(\.title.certainty.rawValue).min()!)\(asked ? "q" : "")"), ("agree", backed == named.count ? "2" : backed * 2 > named.count ? "1" : "0"),
                ("source", from("text file") ? "text" : from("tags") ? "tags" : "names"), ("count", lists.isEmpty ? "-" : lists.contains { $0.tracks.count == files } ? "=" : "x"),
                ("odd", odd == 0 ? "0" : odd * 3 < titles.count ? "1" : "2"), ("long", long ? "y" : "n"), ("whole", named.count == t.count ? "y" : "n")]
    }

    // MARK: Deciding

    /// Percent of the time this combination proved right; a rare one takes after the shorter one it begins with.
    static func rate(_ t: Question.Topic, _ s: Signals) -> Int {
        var key = t.rawValue, best = rates[key] ?? 90
        for name in order[t] ?? [] {
            key += " \(name)=\(s.first { $0.name == name }?.value ?? "None")"
            guard let r = rates[key] else { break }
            best = r
        }
        return best
    }

    /// Two answers stand against each other, or songs have no names: no table settles that. scripts/trust.py follows the same rule.
    private static func isHeld(_ t: Question.Topic, _ s: Signals) -> Bool {
        func has(_ n: String) -> String { s.first { $0.name == n }?.value ?? "" }
        if t == .songs { return has("prior").hasPrefix("0") || has("prior").hasSuffix("q") || has("whole") == "n" }
        return has("prior") == "0" && (t == .date || has("against") == "1")
    }

    /// States what has earned it and asks about the rest.
    static func settle(_ show: inout SortedShow, _ signals: [Question.Topic: Signals]) {
        func verdict(_ t: Question.Topic) -> Bool? {
            guard let s = signals[t], !s.isEmpty, !isHeld(t, s) else { return nil }
            return rate(t, s) >= floors[t] ?? 100
        }
        func apply<V>(_ t: Question.Topic, _ f: inout Finding<V>, _ ask: Question) {
            guard let earned = verdict(t) else { return }
            if earned { if f.certainty == .unsure { f.certainty = .likely; show.questions.removeAll { $0.topic == t } } }
            else if f.certainty > .unsure { f.certainty = .unsure; if !show.questions.contains(where: { $0.topic == t }) { show.questions.append(ask) } }
        }
        if let b = show.band.value { var f = show.band; apply(.band, &f, Question(.band, "Is “\(b)” who played?", choices: [b])); show.band = f }
        if let d = show.date.value { var f = show.date; apply(.date, &f, Question(.date, "Is \(Facts.spoken(d)) right?", choices: [d.text])); show.date = f }
        if let v = show.place.value?.venue {
            var f = show.place
            apply(.venue, &f, show.place.value?.city == nil ? Question(.venue, "Which town is \(v) in?") : Question(.venue, "Is “\(v)” where this show was?", choices: [v])); show.place = f
        }
        if verdict(.songs) == false {
            // The titles that look wrong are the ones to check; when none does, all of them.
            let odd = show.tracks.indices.filter { show.tracks[$0].title.value.map(oddTitle) ?? false }
            for i in odd.isEmpty ? Array(show.tracks.indices) : odd { show.tracks[i].title.certainty = .unsure }
            show.questions.append(Question(.songs, odd.count == 1 ? "Is “\(show.tracks[odd[0]].title.value!)” the right name for that song?" : "Are these songs named right?"))
        }
    }

    // MARK: What a value looks like

    private static let talk: Set<String> = ["from", "live", "show", "shows", "night", "nights", "set", "tape", "tapes", "disc", "disk", "cd", "this", "is", "was", "filler", "tour", "run", "recorded", "recording", "source", "folder", "list", "unknown", "not", "my", "our", "his", "last", "first", "songs", "tracks", "weekend", "at", "are", "it", "i", "festival", "fest", "concert", "bootleg", "music", "stuff", "misc"]
    private static let roomTalk: Set<String> = ["from", "live", "show", "tape", "disc", "this", "is", "was", "filler", "recorded", "folder", "unknown", "not", "my", "last", "first", "it", "i", "with", "same", "set"]
    private static let joiners: Set<String> = ["the", "at", "and", "in", "of", "live", "with", "on", "to", "disc", "disk", "cd", "set", "from", "show", "early", "late", "vol", "part", "usa", "uk", "tour", "side"]

    /// = : ; > ? _ | [ "
    private static func isMarked(_ s: String) -> Bool { s.utf8.contains { [61, 58, 59, 62, 63, 95, 124, 91, 34].contains($0) } }
    static func oddName(_ s: String) -> Bool {
        if Gazetteer.band(s) != nil { return false }
        let w = words(s)
        return w.count > 5 || isMarked(s) || s.utf8.contains { $0.isDigit || $0 == 44 || $0 == 40 } || !talk.isDisjoint(with: w) || w.count == 1 && s.utf8.count < 4
    }
    static func oddRoom(_ s: String) -> Bool {
        if Gazetteer.venue(s) != nil { return false }
        let w = words(s)
        return w.count > 5 || isMarked(s) || s.utf8.contains { $0 == 44 || $0 == 40 } || !roomTalk.isDisjoint(with: w)
    }
    /// A number, a label or a remark still stuck to it
    static func oddTitle(_ s: String) -> Bool {
        let b = Bytes(s.utf8), n = b.prefix(while: \.isDigit).count
        if n > 0, n < b.count, [46, 41, 58, 45, 61].contains(b[n]) { return true }
        return b.contains { [61, 58, 59, 95, 124, 91, 42, 62, 40, 64].contains($0) } || !b.contains { $0.isLetter || $0 > 127 }
    }

    /// Words of the folder's name that neither an answer nor any known talk accounts for
    static func leftover(_ folder: String, _ facts: [String?]) -> Int {
        let said = Set(facts.compactMap { $0 }.flatMap(words)), dense = said.joined(separator: " ")
        return words(folder).count { w in
            !said.contains(w) && !w.utf8.contains(where: \.isDigit) && w.utf8.count > 1 && DateScanner.monthNumber(w) == nil && !DateScanner.isDayName(w) && !joiners.contains(w)
                && !(w.utf8.count > 3 && find(w, in: Bytes(dense.utf8)) != nil) && Gazetteer.region(w) == nil && !NameParser.isAboutCopy([w])
        }
    }
}
