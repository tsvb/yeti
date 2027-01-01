/// What becomes of a reply: docs/LOOKUP.md, "What the engine does with a reply". The reader saw everything the sorter saw and understood more of it,
/// so what it states is the answer, once its quote is found in what was sent. All the checks here are against invention.
extension Lookup {
    static let label = "online lookup"

    /// `show` comes from the sorter; the customer's corrections are laid over the result, so they always win. Merging the same reply again changes nothing.
    public static func merge(_ reply: LookupReply, into show: SortedShow, request: LookupRequest) -> SortedShow {
        // A show whose files have changed since it was sent is another question.
        guard reply.version == 1, reply.contains != .notAShow, Set(request.files.map(\.path)) == Set(show.tracks.map(\.file)) else { return show }
        var s = show
        let sent = SentText(request)
        takeBand(reply.band, sent, &s)
        takeDate(reply.date, sent, &s)
        takePlace(reply.place, sent, &s)
        takeSongs(reply.songs, sent, request, &s)
        takeOrder(reply.order, request, &s)
        if reply.contains == .severalShows, !s.questions.contains(where: { $0.topic == .grouping }) { ask(Question(.grouping, "Is there more than one show here? The online lookup thinks so."), &s) }
        return s
    }

    /// What the reader replaced, for offering the sorter's answer beside it: at most one for each topic, `choices` [value now, sorter's value],
    /// no text. `before` is the sorter's show, `after` what `merge` made of it. Not in it: a fact that has a question, and one the reader only completed.
    public static func alternatives(before: SortedShow, after: SortedShow) -> [Question] {
        [Question.Topic.band, .date, .venue, .songs].compactMap { t in
            guard !after.questions.contains(where: { $0.topic == t }) else { return nil }
            switch t {
            case .date: if let a = before.date.value, let b = after.date.value, covers(a, b) { return nil }
            case .venue: if before.place.value?.venue == nil || after.place.value?.venue == nil { return nil }
            case .songs: if (before.tracks + after.tracks).contains(where: { $0.title.value == nil }) { return nil }
            default: break
            }
            let old = value(before, t), new = value(after, t)
            return old.isEmpty || new.isEmpty || foldKey(old) == foldKey(new) ? nil : Question(t, "", choices: [new, old])
        }
    }

    // MARK: Facts

    /// Stated and checked. Two readings that agree are worth more than one; the same reply merged again is no third one.
    private static func taken<V>(_ f: Finding<V>, _ value: V, isSame: Bool) -> Finding<V> {
        guard isSame, f.value != nil else { return Finding(value, .likely, evidence: [label]) }
        if f.evidence.contains(label) { return Finding(value, f.certainty, evidence: f.evidence) }
        return Finding(value, f.certainty == .unsure ? .likely : .sure, evidence: f.evidence + [label])
    }

    /// The reader found nothing, or has only a guess. What we had stands when it was sure and somebody wrote it down as a name of its own,
    /// or when the guess is the same; a guess settles nothing and is a choice of the question.
    private static func leftOpen<V>(_ f: inout Finding<V>, isWritten: Bool, guess: String?, isSame: Bool, ours: String?, _ topic: Question.Topic, _ questions: inout [Question]) {
        if guess == nil ? f.certainty == .unsure || f.certainty == .sure && isWritten : isSame && f.certainty > .unsure { return }
        f.certainty = .unsure
        let text = guess == nil ? "Is this right? The online lookup found nothing to support it." : "Is this right? It is the online lookup’s best guess."
        suggest(topic, [guess, ours].compactMap(\.self), text, &questions)
    }

    private static func takeBand(_ f: LookupReply.Fact?, _ sent: SentText, _ s: inout SortedShow) {
        let name = clean(f?.value, 120), old = s.band.value
        let isSame = old.map { o in name.map { Gazetteer.bandKey(o) == Gazetteer.bandKey($0) } ?? false } ?? false
        if let name, f?.basis == .stated, sent.holds(f?.quote) {
            s.band = taken(s.band, name, isSame: isSame)
            s.questions.removeAll { $0.topic == .band }
        } else {
            leftOpen(&s.band, isWritten: old.map(sent.hasField) ?? false, guess: name, isSame: isSame, ours: old, .band, &s.questions)
        }
    }

    static func takeDate(_ f: LookupReply.Fact?, _ sent: SentText, _ s: inout SortedShow) {
        let old = s.date.value, d = f?.value.flatMap(day)
        // Two readings that agree can't both be made up, even where the quote is hard to read: "Feb 23 l98O".
        let isSaid = d.map { f?.basis == .stated && (sent.holds(f?.quote, date: $0) || $0 == old && sent.holds(f?.quote)) } ?? false
        if let d, isSaid, d.isComplete {
            s.date = taken(s.date, d, isSame: old == d)
            s.questions.removeAll { $0.topic == .date }
        } else if let d, isSaid {
            // "Some time in 1977" doesn't answer which day it was.
            if let old, old.isComplete, covers(d, old), s.date.certainty == .sure, sent.hasDay(old) || s.date.evidence.contains(label) { return }
            if s.date.evidence == [label], s.date.certainty == .unsure { return }
            s.date = Finding(d, .unsure, evidence: [label])
            s.questions.removeAll { $0.topic == .date }
            ask(Question(.date, "Which day was this show? All we can tell: \(Facts.spoken(d)).", choices: old.flatMap { $0.isComplete ? [$0.text] : nil } ?? []), &s)
        } else {
            leftOpen(&s.date, isWritten: old.map(sent.hasDay) ?? false, guess: d?.text, isSame: d == old, ours: old?.text, .date, &s.questions)
        }
    }

    static func place(_ f: LookupReply.Location?) -> Place? {
        guard let f else { return nil }
        let p = Place(venue: clean(f.venue, 160), city: clean(f.city, 80), region: clean(f.region, 80), country: clean(f.country, 80))
        return p.venue == nil && p.city == nil ? nil : p
    }

    static func takePlace(_ f: LookupReply.Location?, _ sent: SentText, _ s: inout SortedShow) {
        let old = s.place.value, isOurs = s.place.certainty == .sure
        let isSame = old.map { o in place(f).map { !differ(o, $0) && (o.venue == nil) == ($0.venue == nil) } ?? false } ?? false
        guard let f, var p = place(f), f.basis == .stated || f.basis == .known && p.venue != nil, sent.holds(f.quote) else {
            return leftOpen(&s.place, isWritten: old?.venue.map(sent.hasField) ?? false, guess: place(f).map(written), isSame: isSame, ours: old.map(written), .venue, &s.questions)
        }
        // Said once and left open: only the customer answers it.
        if s.place.certainty == .unsure, s.place.evidence == [label] { return }
        // The town alone: the room somebody wrote down stands.
        if p.venue == nil, isOurs, let v = old?.venue, sent.hasField(v), !differ(Place(city: old?.city), p) { return }
        if let old, let a = old.city, !differ(Place(city: a, region: old.region), Place(city: p.city, region: p.region)) {
            if p.city == nil, isOurs, isSame, sent.hasField(a) { p.city = a }
            if p.city != nil { p.region = p.region ?? old.region; p.country = p.country ?? old.country }
        }
        s.questions.removeAll { $0.topic == .venue }
        let isSettled = isSame && old?.city == nil && s.place.certainty > .unsure
        guard p.venue != nil, p.city != nil || p.region != nil || isSettled else {
            // A town doesn't answer which room, nor a room which town: there is a Palace in every state.
            s.place = Finding(p, .unsure, evidence: [label])
            let text = p.venue.map { "Which town is \($0) in? Without one, the venue can stand alone." } ?? "Where in \(p.city ?? "") was this show?"
            return ask(Question(.venue, text, choices: ([p.venue == nil ? nil : p] + [old]).compactMap { $0.map(written) }.filter { !$0.isEmpty }), &s)
        }
        s.place = taken(s.place, p, isSame: isSame)
        // A town nobody wrote down is never sure.
        if f.basis == .known || !(p.city.map(sent.holds) ?? true), !(isSame && isOurs && old?.city != nil) { s.place.certainty = .likely }
    }

    // MARK: Songs

    typealias SaidTitle = (title: String, basis: LookupReply.Basis?, quote: String?)
    /// One entry for each track, nil for a song the text has no name for; nil when a file is missing or listed twice, or no song has a name.
    static func titles(_ songs: [LookupReply.Song]?, _ request: LookupRequest, _ s: SortedShow) -> [SaidTitle?]? {
        guard let songs, isEveryFile(songs.map(\.file), request) else { return nil }
        var out = [SaidTitle?](repeating: nil, count: s.tracks.count)
        for song in songs {
            // One file with several songs: their names joined, for one track or for just as many.
            let on = s.tracks.indices.filter { s.tracks[$0].file == request.files[song.file - 1].path }, names = names(song)
            if names.isEmpty { continue }
            guard on.count == 1 || on.count == names.count else { return nil }
            for (k, i) in on.enumerated() { out[i] = (on.count == 1 ? names.joined(separator: " > ") : names[k], song.basis, song.quote) }
        }
        return out.contains { $0 != nil } ? out : nil
    }
    private static func names(_ song: LookupReply.Song) -> [String] {
        (song.title.map { $0.utf8.count > 8000 ? [] : splitOn(" > ", $0) } ?? []).compactMap { clean($0, 200) }.filter {
            // "Track 2" is a number, not a name.
            !Songs.isUnnamed($0) && !(TitleCleaner.isGeneric($0) && $0.utf8.contains(where: \.isDigit))
        }
    }

    /// A file we took for six songs, in which the reader finds five: while our names for them are open and we don't know where they begin, its count stands.
    private static func count(_ songs: [LookupReply.Song]?, _ sent: SentText, _ request: LookupRequest, _ s: inout SortedShow) {
        guard let songs, isEveryFile(songs.map(\.file), request) else { return }
        var isOther = false
        for song in songs where song.basis == .stated && sent.holds(song.quote) {
            let file = request.files[song.file - 1].path, on = s.tracks.indices.filter { s.tracks[$0].file == file }, names = names(song)
            guard on.count > 1, !names.isEmpty, names.count != on.count, on.last! - on[0] == on.count - 1, on.contains(where: { s.tracks[$0].title.certainty == .unsure }), on.dropFirst().allSatisfy({ s.tracks[$0].startSeconds == nil }) else { continue }
            var first = s.tracks[on[0]]
            first.title = .unknown; first.note = nil; first.startSeconds = nil
            var more = [SortedTrack](repeating: first, count: names.count)
            for i in more.indices.dropFirst() { more[i].seconds = nil }
            s.tracks.replaceSubrange(on[0]...on.last!, with: more)
            isOther = true
        }
        if isOther { for i in s.tracks.indices { s.tracks[i].number = i + 1 } }
    }

    private static func takeSongs(_ songs: [LookupReply.Song]?, _ sent: SentText, _ request: LookupRequest, _ s: inout SortedShow) {
        count(songs, sent, request, &s)
        let said = titles(songs, request, s)
        // A list that doesn't fit the files says nothing about them.
        if said == nil, songs?.contains(where: { !names($0).isEmpty }) == true { return }
        var unnamed: [Int] = [], open = false
        for i in s.tracks.indices {
            if s.tracks[i].title.value.map(Songs.isUnnamed) == true { s.tracks[i].title = .unknown }
            let t = s.tracks[i].title, n = said?[i], isSame = n.map { n in t.value.map { foldKey($0) == foldKey(n.title) } ?? false } ?? false
            if let n, n.basis == .stated, sent.holds(n.quote) { s.tracks[i].title = taken(t, n.title, isSame: isSame); continue }
            if n == nil ? t.certainty == .sure && (t.evidence.contains(label) || t.value.map(sent.hasField) ?? false) : isSame && t.certainty > .unsure { continue }
            if n == nil, said != nil { s.tracks[i].title = .unknown; unnamed.append(i) }
            if s.tracks[i].title.certainty > .unsure { s.tracks[i].title.certainty = .unsure }
            open = true
        }
        guard open else { return s.questions.removeAll { $0.topic == .songs } }
        if said == nil {
            if s.tracks.contains(where: { $0.title.value != nil }) { suggest(.songs, [], "Are these the songs? The online lookup found nothing to support them.", &s.questions) }
            return
        }
        s.questions.removeAll { $0.topic == .songs }
        if let first = unnamed.first {
            let name = Grouping.dirName(s.tracks[first].file).1
            ask(Question(.songs, unnamed.count == 1 ? "What is the song in “\(name)” called?" : "\(unnamed.count) songs have no name yet, the first in “\(name)”. What are they called?"), &s)
        } else { ask(Question(.songs, "Are these the songs?", choices: [list(s.tracks.indices.map { said?[$0]?.title ?? s.tracks[$0].title.value ?? "" })]), &s) }
    }

    // MARK: Order

    static func played(_ order: [Int], _ request: LookupRequest, _ s: SortedShow) -> [SortedTrack] {
        let now = s.tracks.sorted { $0.number < $1.number }
        return order.flatMap { n in now.filter { $0.file == request.files[n - 1].path } }
    }

    /// Nothing is quoted for the order, so it only settles one that we couldn't tell.
    private static func takeOrder(_ order: [Int]?, _ request: LookupRequest, _ s: inout SortedShow) {
        guard s.order == .unsure, let order, isEveryFile(order, request) else { return }
        s.tracks = played(order, request, s)
        for i in s.tracks.indices { s.tracks[i].number = i + 1 }
        s.order = .likely
        s.questions.removeAll { $0.topic == .order }
    }

    static func isEveryFile(_ n: [Int], _ request: LookupRequest) -> Bool { n.count == request.files.count && Set(n) == Set(request.files.indices.map { $0 + 1 }) }
    static func list(_ s: [String]) -> String { s.joined(separator: " / ") }

    // MARK: Questions

    /// The first suggested answers to the open question.
    private static func suggest(_ topic: Question.Topic, _ choices: [String], _ text: String, _ questions: inout [Question]) {
        var all: [String] = []
        if let i = questions.firstIndex(where: { $0.topic == topic }) {
            for c in choices + questions[i].choices where !all.contains(c) { all.append(c) }
            questions[i].choices = all
        } else {
            for c in choices where !all.contains(c) { all.append(c) }
            questions.append(Question(topic, text, choices: all))
        }
    }

    static func ask(_ q: Question, _ s: inout SortedShow) { if !s.questions.contains(q) { s.questions.append(q) } }

    // MARK: Checking

    /// One line of readable text. One longer than a name can be isn't cut: it isn't a name.
    static func clean(_ s: String?, _ limit: Int) -> String? {
        guard let s, s.utf8.count <= limit * 4 else { return nil }
        // Marks that turn or hide text could make a button say something else.
        let t = tidy(String(String.UnicodeScalarView(s.unicodeScalars.map { SentText.isUnseen($0) ? " " : $0 })))
        return t.unicodeScalars.count <= limit && t.unicodeScalars.contains(where: SentText.isLetterOrDigit) ? t : nil
    }

    /// "1977-05-08", "1977-05-??", "1977-??-??", and only a day there is.
    static func day(_ s: String) -> ShowDate? {
        let p = s.split(separator: "-", omittingEmptySubsequences: false)
        func number(_ i: Int, _ digits: Int) -> Int? { p[i].utf8.count == digits && p[i].utf8.allSatisfy(\.isDigit) ? Int(p[i]) : nil }
        guard p.count == 3, let y = number(0, 4), (1890...2099).contains(y) else { return nil }
        if p[1] == "??" { return p[2] == "??" ? ShowDate(y) : nil }
        guard let m = number(1, 2), (1...12).contains(m) else { return nil }
        if p[2] == "??" { return ShowDate(y, m) }
        let long = m == 2 ? (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0) ? 29 : 28) : [4, 6, 9, 11].contains(m) ? 30 : 31
        guard let d = number(2, 2), (1...long).contains(d) else { return nil }
        return ShowDate(y, m, d)
    }

    /// Everything `d` says, `other` says too.
    static func covers(_ d: ShowDate, _ other: ShowDate) -> Bool { d.year == other.year && (d.month == nil || d.month == other.month) && (d.day == nil || d.day == other.day) }

    static func differ(_ a: Place, _ b: Place) -> Bool {
        if let x = a.venue, let y = b.venue, !PlaceResolver.sameVenue(x, y) { return true }
        if let x = a.city, let y = b.city, !PlaceResolver.sameCity(x, y) { return true }
        if let x = a.region.flatMap(Gazetteer.region), let y = b.region.flatMap(Gazetteer.region), x.code != y.code { return true }
        return false
    }

    /// "Barton Hall, Ithaca, NY", the way the choices of a venue question are read.
    static func written(_ p: Place) -> String { [p.venue, p.city, p.city == nil ? nil : p.region ?? p.country].compactMap(\.self).joined(separator: ", ") }
}

/// Everything that was sent, ready for looking up quotes.
struct SentText {
    /// Small letters, with one space at a time and with none.
    private var spaced: [Bytes] = [], packed: [Bytes] = []
    /// The show's own folders, files, tags and the lines of its notes as written; not its neighbors'.
    private var own: [String] = []
    private var fields: Set<String> = []

    init(_ r: LookupRequest) {
        let tags = ([r.sharedTags] + r.files.map(\.tags)).flatMap { ($0 ?? [:]).values }
        for s in r.folders + r.nearby + r.files.map(\.path) + r.notes.flatMap({ [$0.path, $0.text] }) + tags {
            let (a, b) = Self.fold(s)
            spaced.append(a); packed.append(b)
        }
        own = Set(r.folders + r.files.map(\.path)).flatMap(splitPath) + tags + r.notes.flatMap { splitLines($0.text).filter { $0.utf8.count < 300 } }
        for s in own {
            // "Venue: Barton Hall, Ithaca", "Band - 1977-05-08 - Barton Hall", "05 Wharf Rat.flac"
            let name = s.utf8.lastIndex(of: 46).map { s.utf8.distance(from: $0, to: s.utf8.endIndex) < 6 ? String(s[..<$0]) : s } ?? s
            let parts = [s, name] + [" - ", ",", ":", "(", ")", "[", "]"].reduce([name]) { all, mark in all.flatMap { splitOn(mark, $0) } }
            for p in parts { fields.insert(foldKey(p)); fields.insert(foldKey(string(Bytes(Bytes(p.utf8).drop { $0.isDigit || [32, 45, 46, 95].contains($0) })))) }
        }
    }

    /// Somebody wrote this name down as a name: it is a whole tag, line, file or folder name, or a part that is set off in one.
    func hasField(_ name: String) -> Bool { !foldKey(name).isEmpty && fields.contains(foldKey(name)) }
    func hasDay(_ d: ShowDate) -> Bool { own.contains { l in DateScanner.scan(tidy(l)).contains { !$0.isRange && $0.dates == [d] } } }

    /// The service shows the reader none of these, so a quote can't have them either.
    static func isUnseen(_ u: Unicode.Scalar) -> Bool {
        switch u.value {
        case 0..<32, 0x7F..<0xA0, 0x200B...0x200F, 0x2028...0x202E, 0x2060...0x206F, 0xFEFF, 0xFFF9...0xFFFB, 0xE0000...0xE0FFF: true
        default: false
        }
    }
    static func isLetterOrDigit(_ u: Unicode.Scalar) -> Bool { u.properties.isAlphabetic || u.properties.numericType != nil }

    private static func fold(_ s: String) -> (Bytes, Bytes) {
        var one = Bytes(), none = Bytes(), gap = false
        for u in s.lowercased().unicodeScalars {
            if u.properties.isWhitespace || isUnseen(u) { gap = true; continue }
            if gap, !one.isEmpty { one.append(32) }
            gap = false
            one += Bytes(u.utf8); none += Bytes(u.utf8)
        }
        return (one, none)
    }

    private static func readable(_ quote: String?) -> (Bytes, Bytes)? {
        guard let quote, quote.utf8.count <= 2000, quote.unicodeScalars.contains(where: isLetterOrDigit) else { return nil }
        return fold(quote)
    }

    func holds(_ quote: String?) -> Bool {
        guard let q = Self.readable(quote) else { return false }
        let text = string(q.1)
        return packed.contains { find(text, in: $0) != nil }
    }

    /// Not cut out of a longer number
    private static func stands(_ needle: Bytes, _ hay: Bytes) -> Bool {
        let text = string(needle)
        var from = 0
        while let i = find(text, in: hay, from: from) {
            let end = i + needle.count
            if !(needle[0].isDigit && i > 0 && hay[i - 1].isDigit), !(needle.last!.isDigit && end < hay.count && hay[end].isDigit) { return true }
            from = i + 1
        }
        return false
    }

    /// The quote was sent, and can mean that day. Where we can't read it as a date, the day's number must stand in it, and the year there or elsewhere in what was sent.
    /// "5/8/77" cut out of "15/8/77" isn't what was written.
    func holds(_ quote: String?, date d: ShowDate) -> Bool {
        guard let quote, let q = Self.readable(quote) else { return false }
        guard spaced.contains(where: { Self.stands(q.0, $0) }) || packed.contains(where: { Self.stands(q.1, $0) }) else { return false }
        let runs = quote.utf8.split { !$0.isDigit }.map { string(Bytes($0)) }
        func two(_ n: Int) -> String { n % 100 < 10 ? "0\(n % 100)" : "\(n % 100)" }
        // "041009"
        if let m = d.month, let day = d.day {
            let month = two(m), number = two(day)
            for year in ["\(d.year)", two(d.year)] {
                let ways: [String] = [year + month + number, month + number + year, number + month + year]
                if ways.contains(where: runs.contains) { return true }
            }
        }
        let hits = DateScanner.scan(tidy(quote)) + [NameParser.parse(quote).date].compactMap(\.self), read = hits.flatMap(\.dates)
        if read.contains(where: { Lookup.covers(d, $0) }) { return true }
        // Another date, unless the day is a number of its own beside it: "2, 3, 4 September 2011".
        if let other = hits.first(where: { $0.isComplete && !$0.isRange })?.dates.first {
            var rest = runs
            for n in [other.day!, other.month!, other.year] { if let i = rest.firstIndex(where: { Int($0) == n || Int($0) == n % 100 }) { rest.remove(at: i) } }
            return d.year == other.year && d.month == other.month && rest.contains { Int($0) == d.day }
        }
        func says(_ n: Int) -> Bool { runs.contains { Int($0) == n } }
        let isSaid = d.day.map(says) ?? true, isYear = says(d.year) || runs.contains(two(d.year))
        return isSaid && (isYear || d.day != nil && spaced.contains { Self.stands(Bytes("\(d.year)".utf8), $0) })
    }
}
