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

    static func band(_ v: Finding<String>, _ s: Sources, against: Int, isGuess: Bool, leftover: Int, nights: Int, opening: String, town: String?) -> Signals {
        guard let name = v.value else { return [] }
        return [("prior", "\(v.certainty.rawValue)"), ("agree", "\(min(2, s.naming(name)))"), ("known", Gazetteer.band(name).map { !$0.isCommonWord || opening == "b" || s.naming(name) > 1 } ?? isLeader(name) ? "y" : "n"), ("against", "\(min(1, against))"),
                ("odd", oddName(name, town: town, isRepeated: s.naming(name) > 1) ? "y" : "n"), ("guess", isGuess ? "y" : "n"), ("left", "\(min(1, leftover))"), ("nights", "\(nights)"), ("opens", opening)]
    }

    static func place(_ v: Finding<Place>, _ s: Sources, votes: [PlaceVote], leftover: Int, nights: Int) -> Signals {
        guard let p = v.value, let room = p.venue else { return [] }
        let known = Gazetteer.venue(room) != nil, word = Gazetteer.hasVenueWord(words(room))
        let town = p.city.map { c in Gazetteer.isCity(c) ? "k" : p.region != nil || p.country != nil ? "r" : "u" } ?? "n"
        let rival = votes.contains { v in
            v.place.place.venue.map { !PlaceResolver.sameVenue($0, room) } ?? false || !v.place.cityFilled && v.place.place.city.map { c in p.city.map { !PlaceResolver.sameCity(c, $0) } ?? false } ?? false
        }
        return [("prior", "\(v.certainty.rawValue)"), ("agree", "\(min(2, s.naming(splitOn(",", room)[0])))"), ("known", known ? "y" : word ? "w" : "n"), ("against", rival ? "1" : "0"),
                ("odd", oddRoom(room) ? "y" : "n"), ("town", town), ("left", "\(min(1, leftover))"), ("nights", "\(nights)"),
                ("filled", votes.contains { $0.place.place.city != nil && !$0.place.cityFilled } ? "n" : "y")]
    }

    static func date(_ v: Finding<ShowDate>, votes: [DateVote], nights: Int, folder: String) -> Signals {
        guard let d = v.value, d.isComplete else { return [] }
        func kind(_ l: String) -> Int { l.hasPrefix("folder") || l.hasPrefix("file names") ? 0 : l == "tags" || l == "comment tag" ? 2 : 1 }
        let mine = votes.filter { $0.dates.contains(d) }
        return [("prior", "\(v.certainty.rawValue)"), ("agree", "\(min(2, Set(mine.map { kind($0.label) }).count))"), ("known", mine.contains { !$0.isAmbiguous } ? "y" : "n"), ("against", votes.count > mine.count ? "1" : "0"), ("nights", "\(nights)"), ("loose", looseDigits(folder, d) ? "y" : "n"),
                ("alone", mine.allSatisfy { kind($0.label) == 1 } ? "y" : "n")]
    }

    static func songs(_ t: [SortedTrack], lists: [TrackList], files: Int, asked: Bool, nights: Int) -> Signals {
        let named = t.filter { $0.title.value != nil }
        guard !named.isEmpty else { return [] }
        let backed = named.count { $0.title.evidence.count > 1 }, titles = named.compactMap(\.title.value)
        let odd = titles.count(where: oddTitle), long = titles.contains { words($0).count > 7 }
        func from(_ l: String) -> Bool { named.count { $0.title.evidence.first == l } * 2 > named.count }
        return [("prior", "\(named.map(\.title.certainty.rawValue).min()!)\(asked ? "q" : "")"), ("agree", backed == named.count ? "2" : backed * 2 > named.count ? "1" : "0"),
                ("source", from("text file") ? "text" : from("tags") ? "tags" : "names"), ("count", lists.isEmpty ? "-" : lists.contains { $0.tracks.count == files } ? "=" : "x"),
                ("odd", odd == 0 ? "0" : odd * 3 < titles.count ? "1" : "2"), ("long", long ? "y" : "n"), ("whole", named.count == t.count ? "y" : "n"), ("nights", "\(nights)"),
                ("alike", alike(titles) ? "y" : "n"), ("few", named.count < 4 ? "y" : "n")]
    }

    /// How many other full dates the names and pages hold: 0, 1 or 2 for more. A page about several nights is easily read for the wrong one.
    static func otherNights(_ names: String, _ page: String, _ mine: ShowDate?) -> Int {
        var seen: Set<String> = []
        for l in [names] + splitLines(page).prefix(200) where l.utf8.count < 300 {
            for h in DateScanner.scan(l) {
                if h.isComplete { if let d = h.dates.first, !(mine.map(h.dates.contains) ?? false) { seen.insert(d.text) } }
                // "4/18 The Pageant": a night all the same, though the year stands elsewhere.
                else if let md = h.monthDay.first, !h.monthDay.contains(where: { $0.0 == mine?.month && $0.1 == mine?.day }) { seen.insert("\(md.0)/\(md.1)") }
            }
        }
        return min(2, seen.count)
    }

    /// Numbers or a lone letter in the folder's name that the date doesn't account for: "0418", "Mar 23 L"
    static func looseDigits(_ folder: String, _ d: ShowDate) -> Bool {
        var b = Bytes(folder.utf8)
        for h in DateScanner.scan(folder).reversed() where h.dates.contains(d) { b.replaceSubrange(h.range, with: [32]) }
        let w = words(string(b))
        return w.contains { $0.utf8.count > 2 && $0.utf8.count < 9 && $0.utf8.allSatisfy(\.isDigit) && $0 != "\(d.year)" } || ["e", "l"].contains(w.last ?? "")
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
        return has("prior") == "0" && (t == .date || t == .band || has("against") == "1")
    }

    /// "Keith Jarrett Trio", "Ralph Stanley & the Clinch Mountain Boys": somebody we know and tonight's players
    private static func isLeader(_ s: String) -> Bool {
        let w = foldKey(s).split(separator: " ").map(String.init)
        guard let (b, n) = Gazetteer.bandPrefix(w), !b.isCommonWord, n > 1, n < w.count else { return false }
        return w[n] == "and" && w.count > n + 2 && ["the", "his", "her"].contains(w[n + 1]) || w.count == n + 1 && ["band", "trio", "quartet", "quintet", "sextet", "septet", "octet", "group", "orchestra", "ensemble", "duo"].contains(w[n])
    }

    /// A band is stated when it is a name we know, or when something proves an unknown one and nothing in it speaks against it. Proof is a second kind of source,
    /// the collector's other folders, or a source that reads whole: band, date and place, each where it belongs.
    /// A rule, not the table: practice folders the code was fixed against make every unknown name look right. scripts/trust.py follows it too.
    private static func hasEarnedBand(_ s: Signals) -> Bool {
        func has(_ n: String, _ v: String) -> Bool { s.contains { $0.name == n && $0.value == v } }
        return has("known", "y") || has("odd", "n") && (!has("reads", "n") || (has("agree", "2") || has("slot", "y")) && !has("opens", "x"))
    }

    /// States what has earned it and asks about the rest. Every question names the doubt and offers the best guess first.
    static func settle(_ show: inout SortedShow, _ signals: [Question.Topic: Signals]) {
        func has(_ t: Question.Topic, _ n: String) -> String { signals[t]?.first { $0.name == n }?.value ?? "" }
        func verdict(_ t: Question.Topic) -> Bool? {
            guard let s = signals[t], !s.isEmpty, !isHeld(t, s) else { return nil }
            if t == .band { return hasEarnedBand(s) }
            return rate(t, s) >= floors[t] ?? 100
        }
        func apply<V>(_ t: Question.Topic, _ f: inout Finding<V>, _ guess: String?, _ ask: String) {
            if let earned = verdict(t) {
                if earned { if f.certainty == .unsure { f.certainty = .likely; show.questions.removeAll { $0.topic == t } } } else { f.certainty = .unsure }
            }
            guard f.certainty == .unsure else { return }
            guard let i = show.questions.firstIndex(where: { $0.topic == t }) else { show.questions.append(Question(t, ask, choices: guess.map { [$0] } ?? [])); return }
            if show.questions[i].choices.isEmpty, let guess { show.questions[i].choices = [guess] }
        }
        if let b = show.band.value {
            let why = has(.band, "odd") == "y" ? "“\(b)” may hold more than the band's name. Is that who played?"
                : has(.band, "known") == "n" ? "“\(b)” isn't a band this app knows. Is that who played?" : "Is “\(b)” who played? Little here says so."
            var f = show.band; apply(.band, &f, b, why); show.band = f
        }
        if let d = show.date.value, d.isComplete {
            let day = Facts.spoken(d)
            let why = has(.date, "nights") != "0" ? "Other nights are named here too. Is \(day) this one?"
                : has(.date, "loose") == "y" ? "The folder's name holds a number that doesn't fit \(day). Is that the right date?" : "Is \(day) right? Only one thing here says so."
            var f = show.date; apply(.date, &f, d.text, why); show.date = f
        }
        if let v = show.place.value?.venue {
            let noTown = show.place.value?.city == nil
            let why = noTown ? "Which town is \(v) in?" : has(.venue, "odd") == "y" ? "“\(v)” may hold more than the venue's name. Was the show there?"
                : has(.venue, "nights") != "0" ? "Other nights are named here too. Was this one at “\(v)”?" : "Is “\(v)” where this show was? Little here says so."
            var f = show.place; apply(.venue, &f, noTown ? nil : v, why); show.place = f
        }
        if verdict(.songs) == false {
            let stuck = has(.songs, "alike") == "y"
            // The titles that look wrong are the ones to check; when none does, or all share a fault, all of them.
            let odd = stuck ? [] : show.tracks.indices.filter { show.tracks[$0].title.value.map(oddTitle) ?? false }
            for i in odd.isEmpty ? Array(show.tracks.indices) : odd { show.tracks[i].title.certainty = .unsure }
            let sample = (odd.first.map { show.tracks[$0] } ?? show.tracks.first { $0.title.value != nil })?.title.value ?? ""
            show.questions.append(Question(.songs, stuck ? "Something extra may be stuck to the song names, as in “\(sample)”. Are they right?"
                : odd.count == 1 ? "Is “\(sample)” the right name for that song?" : !odd.isEmpty ? "Some song names look odd, as in “\(sample)”. Are they right?"
                : has(.songs, "count") == "x" ? "The song list and the files don't match in number. Are these songs named right?" : "Are these songs named right? Only one thing here names them."))
        }
    }

    // MARK: What a value looks like

    private static let talk: Set<String> = ["from", "live", "show", "shows", "night", "nights", "set", "tape", "tapes", "disc", "disk", "cd", "this", "is", "was", "filler", "tour", "run", "recorded", "recording", "source", "folder", "list", "unknown", "not", "my", "our", "his", "last", "first", "songs", "tracks", "weekend", "at", "are", "it", "i", "festival", "fest", "concert", "bootleg", "music", "stuff", "misc"]
    private static let roomTalk: Set<String> = ["from", "live", "show", "tape", "disc", "this", "is", "was", "filler", "recorded", "folder", "unknown", "not", "my", "last", "first", "it", "i", "with", "same", "set"]
    private static let joiners: Set<String> = ["the", "at", "and", "in", "of", "live", "with", "on", "to", "disc", "disk", "cd", "set", "from", "show", "early", "late", "vol", "part", "usa", "uk", "tour", "side"]

    /// = : ; > ? _ | [ "
    private static func isMarked(_ s: String) -> Bool { s.utf8.contains { [61, 58, 59, 62, 63, 95, 124, 91, 34].contains($0) } }
    static func oddName(_ s: String, town: String? = nil, isRepeated: Bool = false) -> Bool {
        if Gazetteer.band(s) != nil { return false }
        let w = words(s)
        // "Voivod Mtl Spectrum": a name we know with a place or a remark still stuck to it
        if let (b, n) = Gazetteer.bandPrefix(foldKey(s).split(separator: " ").map(String.init)), n < w.count, !b.isCommonWord, !["and", "with", "featuring"].contains(w[n]), !NameParser.groupWords.contains(w[w.count - 1]) { return true }
        // Not "Legião Urbana" in Brasília: a show has one town.
        if w.count > 1, Gazetteer.isCity(w[w.count - 1]), town.map({ foldKey($0).hasSuffix(w[w.count - 1]) || !Gazetteer.isCity($0) }) ?? true { return true }
        return w.count { !["and", "the", "his", "her", "of"].contains($0) } > 5 || isMarked(s) || s.utf8.contains { $0.isDigit || $0 == 44 || $0 == 40 || $0 == 42 || $0 == 43 } || !talk.isDisjoint(with: w) || w.count == 1 && s.utf8.count < 4 && !isRepeated
    }
    static func oddRoom(_ s: String) -> Bool {
        if Gazetteer.venue(s) != nil { return false }
        let w = words(s)
        return w.count > 5 || isMarked(s) || s.utf8.contains { $0 == 44 || $0 == 40 } || !roomTalk.isDisjoint(with: w)
    }
    /// Most of them begin with the same word or with the count: a label nobody read ("slayer - …", "Pista 1: …", "One: …").
    static func alike(_ titles: [String]) -> Bool {
        guard titles.count > 2 else { return false }
        var first: [String: Int] = [:], counted = 0
        for (i, t) in titles.enumerated() {
            guard let w = words(t).first else { continue }
            let stem = String(w.prefix { !$0.isNumber })
            // "goldrush1", "010707t01": what stays when the count is taken off
            first[stem.utf8.count > 1 ? stem : w.utf8.count > 4 ? String(w.dropLast(2)) : "\u{1}\(i)", default: 0] += 1
            if Int(w) != nil || ["i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x", "one", "two", "three", "four", "five", "six", "seven", "eight"].contains(w) { counted += 1 }
        }
        first["the"] = nil
        return counted * 2 > titles.count || first.values.contains { $0 > 2 && $0 * 2 > titles.count }
    }

    /// "(they made us sing it)": three words or more that nobody wrote as a name
    private static func hasRemark(_ s: String) -> Bool {
        guard let a = s.firstIndex(of: "("), let z = s[a...].firstIndex(of: ")") else { return false }
        let w = s[s.index(after: a)..<z].split(separator: " ")
        return w.count > 2 && w.count { $0.first!.isLowercase } * 2 > w.count
    }

    /// A number, a label or a remark still stuck to it
    static func oddTitle(_ s: String) -> Bool {
        if hasRemark(s) || s.split(separator: ">").count > 4 || s.contains(" / ") { return true }
        let b = Bytes(s.utf8), n = b.prefix(while: \.isDigit).count
        if n > 4 || n > 0 && n < b.count && [46, 41, 58, 45, 61].contains(b[n]) { return true }
        return b.contains { [61, 58, 59, 95, 124, 91, 42, 64].contains($0) } || !b.contains { $0.isLetter || $0 > 127 }
    }

    /// What the folder's own name opens with: the band ("b"), a word no answer accounts for ("x"), or a date, a place or nothing of note ("-").
    static func opening(_ folder: String, band: String, _ facts: [String?]) -> String {
        let who = foldKey(band), dense = who.split(separator: " ").joined(), initials = string(who.split(separator: " ").compactMap(\.utf8.first))
        func holds(_ all: String, _ w: String) -> Bool { find(w, in: Bytes(all.utf8)) != nil }
        let rest = foldKey(facts.compactMap { $0 }.joined(separator: " ")).split(separator: " ").map(String.init), run = rest.joined()
        for w in words(folder) {
            if w.utf8.allSatisfy(\.isDigit) || joiners.contains(w) || DateScanner.monthNumber(w) != nil || DateScanner.isDayName(w) { continue }
            let l = string(w.utf8.prefix { !$0.isDigit })
            if l.isEmpty || ["r", "cdr", "reel", "tape", "tapes", "c", "dat", "md", "box", "no", "track"].contains(l) { continue }
            if l == initials || l.utf8.count > 1 && (holds(dense, l) || l.hasPrefix(dense)) || who.split(separator: " ").contains(Substring(l)) { return "b" }
            return rest.contains(l) || l.utf8.count > 3 && holds(run, l) || Gazetteer.region(l) != nil || NameParser.isAboutCopy([l]) ? "-" : "x"
        }
        return "-"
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
