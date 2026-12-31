/// What the online reader made of a show. Any fact may be missing: the text doesn't say.
public struct LookupReply: Sendable, Hashable, Codable {
    public enum Basis: String, Sendable, Hashable, Codable {
        case stated, guess
        /// A word we don't know is no statement.
        public init(from decoder: any Decoder) throws { self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .guess }
    }
    public enum Contains: String, Sendable, Hashable, Codable { case oneShow, severalShows, notAShow }
    public struct Fact: Sendable, Hashable, Codable {
        public var value: String?, basis: Basis?, quote: String?
        public init(_ value: String?, _ basis: Basis?, quote: String?) { self.value = value; self.basis = basis; self.quote = quote }
    }
    public struct Location: Sendable, Hashable, Codable {
        public var venue: String?, city: String?, region: String?, country: String?, basis: Basis?, quote: String?
        public init(venue: String? = nil, city: String? = nil, region: String? = nil, country: String? = nil, _ basis: Basis?, quote: String?) {
            self.venue = venue; self.city = city; self.region = region; self.country = country; self.basis = basis; self.quote = quote
        }
    }
    public struct Song: Sendable, Hashable, Codable {
        public var file: Int, title: String?, basis: Basis?, quote: String?
        public init(file: Int, _ title: String?, _ basis: Basis?, quote: String?) { self.file = file; self.title = title; self.basis = basis; self.quote = quote }
    }
    public struct Allowance: Sendable, Hashable, Codable {
        public var left: Int
        public init(left: Int) { self.left = left }
    }

    public var version = 1
    public var band: Fact?, date: Fact?, place: Location?, songs: [Song]?
    /// File numbers in playing order.
    public var order: [Int]?
    public var contains: Contains
    public var allowance: Allowance?

    public init(band: Fact? = nil, date: Fact? = nil, place: Location? = nil, songs: [Song]? = nil, order: [Int]? = nil,
                contains: Contains = .oneShow, allowance: Allowance? = nil) {
        self.band = band; self.date = date; self.place = place; self.songs = songs; self.order = order
        self.contains = contains; self.allowance = allowance
    }
}

extension Lookup {
    static let label = "online lookup"

    /// The reply is evidence to be checked, never the truth: docs/LOOKUP.md, "What the engine does with a reply". `show` comes from the
    /// sorter; the customer's corrections are laid over the result, so they always win. Merging the same reply again changes nothing.
    public static func merge(_ reply: LookupReply, into show: SortedShow, request: LookupRequest) -> SortedShow {
        // A show whose files have changed since it was sent is another question.
        guard reply.version == 1, Set(request.files.map(\.path)) == Set(show.tracks.map(\.file)) else { return show }
        var out = show
        switch reply.contains {
        case .notAShow: return show
        case .severalShows:
            if !out.questions.contains(where: { $0.topic == .grouping }) {
                out.questions.append(Question(.grouping, "Is there more than one show here? The online lookup thinks so."))
            }
            return out
        case .oneShow: break
        }
        let sent = SentText(request)
        mergeBand(reply.band, sent, &out)
        mergeDate(reply.date, sent, &out)
        mergePlace(reply.place, sent, &out)
        mergeSongs(reply.songs, sent, request, &out)
        mergeOrder(reply.order, request, &out)
        return out
    }

    // MARK: Facts

    private static func mergeBand(_ f: LookupReply.Fact?, _ sent: SentText, _ s: inout SortedShow) {
        guard let f, let name = clean(f.value, 120) else { return }
        if s.band.certainty > .unsure, let old = s.band.value, !Facts.related(old, name) { return dispute(.band, old, name, &s) }
        guard f.basis == .stated, sent.holds(f.quote) else { return suggest(.band, name, "Is this band “\(name)”?", s.band.certainty, &s) }
        if s.band.certainty == .unsure {
            let isSame = s.band.value.map { Gazetteer.bandKey($0) == Gazetteer.bandKey(name) } ?? false
            s.band = Finding(name, .likely, evidence: evidence(s.band, keep: isSame))
        }
        s.questions.removeAll { $0.topic == .band }
    }

    private static func mergeDate(_ f: LookupReply.Fact?, _ sent: SentText, _ s: inout SortedShow) {
        guard let f, let d = f.value.flatMap(day) else { return }
        let old = s.date.value
        if s.date.certainty > .unsure, let old, !covers(old, d), !covers(d, old) { return dispute(.date, old.text, d.text, &s) }
        guard f.basis == .stated, sent.holds(f.quote, date: d) else { return suggest(.date, d.text, "Is \(Facts.spoken(d)) right?", s.date.certainty, &s) }
        // "Some time in 1977" doesn't answer which day it was.
        guard d.isComplete else {
            if s.date.certainty == .unsure, old.map({ !$0.isComplete && covers($0, d) }) ?? true { s.date = Finding(d, .unsure, evidence: evidence(s.date, keep: old == d)) }
            return suggest(.date, d.text, "Which day was this show? All we can tell is \(d.text).", s.date.certainty, &s)
        }
        if s.date.certainty == .unsure || old?.isComplete == false { s.date = Finding(d, .likely, evidence: evidence(s.date, keep: old.map { covers($0, d) } ?? false)) }
        s.questions.removeAll { $0.topic == .date }
    }

    private static func mergePlace(_ f: LookupReply.Location?, _ sent: SentText, _ s: inout SortedShow) {
        guard let f else { return }
        var p = Place(venue: clean(f.venue, 160), city: clean(f.city, 80), region: clean(f.region, 80), country: clean(f.country, 80))
        guard p.venue != nil || p.city != nil else { return }
        let old = s.place.value ?? Place(), isSame = !differ(old, p), isOpen = s.place.certainty == .unsure
        if !isOpen, !isSame { return dispute(.venue, written(old), written(p), &s) }
        // What was already read about the town belongs to the same room.
        if isSame, old.city != nil || p.city == nil { p.city = p.city ?? old.city; p.region = p.region ?? old.region; p.country = p.country ?? old.country }
        let isChecked = f.basis == .stated && sent.holds(f.quote)
        guard p.venue != nil else {
            // A town alone doesn't answer which venue it was.
            if isChecked, isOpen, old.venue == nil, old.city == nil { s.place = Finding(p, .unsure, evidence: evidence(s.place, keep: false)) }
            return
        }
        guard isChecked else { return suggest(.venue, written(p), "Was this at \(written(p))?", s.place.certainty, &s) }
        if isOpen { s.place = Finding(p, .likely, evidence: evidence(s.place, keep: isSame && old.venue != nil)) }
        s.questions.removeAll { $0.topic == .venue }
    }

    // MARK: Songs

    private static func mergeSongs(_ songs: [LookupReply.Song]?, _ sent: SentText, _ request: LookupRequest, _ s: inout SortedShow) {
        guard let songs, isEveryFile(songs.map(\.file), request) else { return }
        var new = [(title: String, isChecked: Bool)?](repeating: nil, count: s.tracks.count)
        for song in songs {
            // One file with several songs: their names joined, for one track or for just as many.
            let on = s.tracks.indices.filter { s.tracks[$0].file == request.files[song.file - 1].path }
            let names = (song.title.map { $0.utf8.count > 8000 ? [] : splitOn(" > ", $0) } ?? []).compactMap { clean($0, 200) }.filter { !TitleCleaner.isGeneric($0) }
            guard !names.isEmpty, on.count == 1 || on.count == names.count else { return }
            let isChecked = song.basis == .stated && sent.holds(song.quote)
            for (k, i) in on.enumerated() { new[i] = (on.count == 1 ? names.joined(separator: " > ") : names[k], isChecked) }
        }
        let said = new.compactMap(\.self)
        guard said.count == s.tracks.count else { return }
        // One wrong title often means a list that has slipped, so then none of it is used.
        let clashes = zip(s.tracks, said).filter { t, n in t.title.certainty > .unsure && t.title.value.map { Songs.similar(foldKey($0), foldKey(n.title)) < 0.7 } ?? false }
        if let (track, n) = clashes.first, let old = track.title.value {
            let more = clashes.count == 1 ? "" : " It read \(clashes.count) songs differently."
            return ask(Question(.songs, "Is this song “\(old)” or “\(n.title)”? The online lookup and the files disagree.\(more)", choices: [old, n.title]), &s)
        }
        for i in s.tracks.indices where said[i].isChecked && s.tracks[i].title.certainty == .unsure {
            s.tracks[i].title = Finding(said[i].title, .likely, evidence: evidence(s.tracks[i].title, keep: s.tracks[i].title.value == said[i].title))
        }
        if s.tracks.contains(where: { $0.title.certainty == .unsure }) { suggest(.songs, list(said.map(\.title)), "Are these the songs?", .unsure, &s) }
        else if said.allSatisfy(\.isChecked) { s.questions.removeAll { $0.topic == .songs } }
    }

    /// Nothing is quoted for the order, so it is only ever a suggestion.
    private static func mergeOrder(_ order: [Int]?, _ request: LookupRequest, _ s: inout SortedShow) {
        guard let order, isEveryFile(order, request) else { return }
        let now = s.tracks.sorted { $0.number < $1.number }, new = order.flatMap { n in now.filter { $0.file == request.files[n - 1].path } }
        func names(_ t: [SortedTrack]) -> String { list(t.map { $0.title.value ?? Grouping.dirName($0.file).1 }) }
        if s.order == .unsure { suggest(.order, names(new), "Are the songs in the right order?", .unsure, &s) }
        else if new.map(\.number) != now.map(\.number) {
            ask(Question(.order, "In which order were these played? The online lookup and the files disagree.", choices: [names(now), names(new)]), &s)
        }
    }

    private static func isEveryFile(_ n: [Int], _ request: LookupRequest) -> Bool { n.count == request.files.count && Set(n) == Set(request.files.indices.map { $0 + 1 }) }
    private static func list(_ s: [String]) -> String { s.joined(separator: " / ") }

    // MARK: Questions

    /// The first suggested answer to the open question. A fact nobody asked about stays as it is.
    private static func suggest(_ topic: Question.Topic, _ choice: String, _ text: String, _ certainty: Certainty, _ s: inout SortedShow) {
        if let i = s.questions.firstIndex(where: { $0.topic == topic }) { s.questions[i].choices = [choice] + s.questions[i].choices.filter { $0 != choice } }
        else if certainty == .unsure { ask(Question(topic, text, choices: [choice]), &s) }
    }

    private static func dispute(_ topic: Question.Topic, _ old: String, _ new: String, _ s: inout SortedShow) {
        if let i = s.questions.firstIndex(where: { $0.topic == topic }) { s.questions[i].choices = [old, new] + s.questions[i].choices.filter { $0 != old && $0 != new }; return }
        func say(_ t: String) -> String { topic == .date ? day(t).map(Facts.spoken) ?? t : "“\(t)”" }
        ask(Question(topic, "Is this \(say(old)) or \(say(new))? The online lookup and the files disagree.", choices: [old, new]), &s)
    }

    private static func ask(_ q: Question, _ s: inout SortedShow) { if !s.questions.contains(q) { s.questions.append(q) } }

    private static func evidence<V>(_ f: Finding<V>, keep: Bool) -> [String] { (keep ? f.evidence.filter { $0 != label } : []) + [label] }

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

    private static func differ(_ a: Place, _ b: Place) -> Bool {
        if let x = a.venue, let y = b.venue, !PlaceResolver.sameVenue(x, y) { return true }
        if let x = a.city, let y = b.city, !PlaceResolver.sameCity(x, y) { return true }
        if let x = a.region.flatMap(Gazetteer.region), let y = b.region.flatMap(Gazetteer.region), x.code != y.code { return true }
        return false
    }

    /// "Barton Hall, Ithaca, NY", the way the choices of a venue question are read.
    private static func written(_ p: Place) -> String { [p.venue, p.city, p.city == nil ? nil : p.region ?? p.country].compactMap(\.self).joined(separator: ", ") }
}

/// Everything that was sent, ready for looking up quotes.
struct SentText {
    /// Small letters, with one space at a time and with none.
    private var spaced: [Bytes] = [], packed: [Bytes] = []

    init(_ r: LookupRequest) {
        let tags = ([r.sharedTags] + r.files.map(\.tags)).flatMap { ($0 ?? [:]).values }
        for s in r.folders + r.nearby + r.files.map(\.path) + r.notes.flatMap({ [$0.path, $0.text] }) + tags {
            let (a, b) = Self.fold(s)
            spaced.append(a); packed.append(b)
        }
    }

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

    /// The quote must also mean that day and no other. "5/8/77" cut out of "15/8/77" isn't what was written.
    func holds(_ quote: String?, date d: ShowDate) -> Bool {
        guard let quote, let q = Self.readable(quote) else { return false }
        func stands(_ needle: Bytes, _ hay: Bytes) -> Bool {
            let text = string(needle)
            var from = 0
            while let i = find(text, in: hay, from: from) {
                let end = i + needle.count
                if !(needle[0].isDigit && i > 0 && hay[i - 1].isDigit), !(needle.last!.isDigit && end < hay.count && hay[end].isDigit) { return true }
                from = i + 1
            }
            return false
        }
        guard spaced.contains(where: { stands(q.0, $0) }) || packed.contains(where: { stands(q.1, $0) }) else { return false }
        let hits = DateScanner.scan(tidy(quote)) + [NameParser.parse(quote).date].compactMap(\.self)
        return hits.contains { h in !h.dates.isEmpty && h.dates.allSatisfy { Lookup.covers(d, $0) } }
    }
}
