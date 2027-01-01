/// What the online reader made of a show. Any fact may be missing: the text doesn't say.
public struct LookupReply: Sendable, Hashable, Codable {
    public enum Basis: String, Sendable, Hashable, Codable {
        /// `known` is for a place alone: the text states the venue, and the reader knows its town.
        case stated, known, guess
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
    /// The evidence of a band that rests on a guess alone.
    public static let guessLabel = "online lookup's guess"

    /// The reply is evidence to be checked, never the truth: docs/LOOKUP.md, "What the engine does with a reply". `show` comes from the
    /// sorter; the customer's corrections are laid over the result, so they always win. Merging the same reply again changes nothing.
    public static func merge(_ reply: LookupReply, into show: SortedShow, request: LookupRequest) -> SortedShow {
        merge(reply, into: show, request: request, disagreement: .readerLeads)
    }

    /// What a checked statement does to a likely fact it disagrees with. In the app the reader leads; the others are there to be measured against.
    package enum Disagreement: Sendable { case ask, replaceWeaker, readerLeads }

    package static func merge(_ reply: LookupReply, into show: SortedShow, request: LookupRequest, disagreement: Disagreement) -> SortedShow {
        // A show whose files have changed since it was sent is another question.
        guard reply.version == 1, Set(request.files.map(\.path)) == Set(show.tracks.map(\.file)) else { return show }
        if disagreement == .readerLeads { return lead(reply, show, request) }
        var out = show
        switch reply.contains {
        case .notAShow: return show
        case .severalShows:
            if !out.questions.contains(where: { $0.topic == .grouping }) {
                out.questions.append(severalQuestion)
            }
            return out
        case .oneShow: break
        }
        let sent = SentText(request), rival = disagreement == .ask ? nil : Rival(show, request)
        mergeBand(reply.band, sent, rival, &out)
        mergeDate(reply.date, sent, rival, &out)
        mergePlace(reply.place, sent, rival, &out)
        mergeSongs(reply.songs, sent, rival, request, &out)
        mergeOrder(reply.order, request, &out)
        return out
    }

    static let severalQuestion = Question(.grouping, "Is there more than one show here? The online lookup thinks so.")

    // MARK: Facts

    private static func mergeBand(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival?, _ s: inout SortedShow) {
        guard !isDisputed(.band, s) else { return }
        guard let f, let name = clean(f.value, 120) else {
            if f?.value == nil, isDoubted(s.band) { s.band.certainty = .unsure; doubt(.band, s.band.value ?? "", &s) }
            return
        }
        if s.band.certainty > .unsure, let old = s.band.value, !Facts.related(old, name) {
            if isReworded(old, name, f.quote) { return }
            guard f.basis == .stated, sent.holds(f.quote), rival?.beats(s.band, f.quote) == true else {
                s.band.certainty = .unsure
                return dispute(.band, old, name, &s)
            }
            s.band = .unknown
        }
        guard f.basis == .stated, sent.holds(f.quote) else { return suggest(.band, name, "Is this band “\(name)”?", s.band.certainty, &s) }
        if s.band.certainty == .unsure {
            let isSame = s.band.value.map { Gazetteer.bandKey($0) == Gazetteer.bandKey(name) } ?? false
            s.band = Finding(name, .likely, evidence: evidence(s.band, keep: isSame))
        }
        s.questions.removeAll { $0.topic == .band }
    }

    private static func mergeDate(_ f: LookupReply.Fact?, _ sent: SentText, _ rival: Rival?, _ s: inout SortedShow) {
        guard !isDisputed(.date, s) else { return }
        guard let f, let d = f.value.flatMap(day) else {
            if f?.value == nil, isDoubted(s.date) { s.date.certainty = .unsure; doubt(.date, s.date.value?.text ?? "", &s) }
            return
        }
        let old = s.date.value
        if s.date.certainty > .unsure, let old, !covers(old, d), !covers(d, old) {
            guard f.basis == .stated, d.isComplete, sent.holds(f.quote, date: d), rival?.beats(s.date, f.quote, with: d) == true else {
                s.date.certainty = .unsure
                return dispute(.date, old.text, d.text, &s)
            }
            s.date = .unknown
        }
        guard f.basis == .stated, sent.holds(f.quote, date: d) else { return suggest(.date, d.text, Facts.asked(d), s.date.certainty, &s) }
        // "Some time in 1977" doesn't answer which day it was.
        guard d.isComplete else {
            if s.date.certainty == .unsure, old.map({ !$0.isComplete && covers($0, d) }) ?? true { s.date = Finding(d, .unsure, evidence: evidence(s.date, keep: old == d)) }
            if old == d { return }
            return suggest(.date, d.text, "Which day was this show? All we can tell: \(Facts.spoken(d)).", s.date.certainty, &s)
        }
        if s.date.certainty == .unsure || old?.isComplete == false { s.date = Finding(d, .likely, evidence: evidence(s.date, keep: old.map { covers($0, d) } ?? false)) }
        s.questions.removeAll { $0.topic == .date }
    }

    static func place(_ f: LookupReply.Location?) -> Place? {
        guard let f else { return nil }
        let p = Place(venue: clean(f.venue, 160), city: clean(f.city, 80), region: clean(f.region, 80), country: clean(f.country, 80))
        return p.venue == nil && p.city == nil ? nil : p
    }

    private static func mergePlace(_ f: LookupReply.Location?, _ sent: SentText, _ rival: Rival?, _ s: inout SortedShow) {
        guard !isDisputed(.venue, s) else { return }
        guard let f, var p = place(f) else {
            if f?.venue == nil, f?.city == nil, isDoubted(s.place) { s.place.certainty = .unsure; doubt(.venue, s.place.value.map(written) ?? "", &s) }
            return
        }
        if p.venue != nil, differ(s.place.value ?? Place(), p), f.basis == .stated, sent.holds(f.quote), rival?.beats(s.place, f.quote) == true { s.place = .unknown }
        let old = s.place.value ?? Place(), isSame = !differ(old, p), isOpen = s.place.certainty == .unsure
        if !isOpen, !isSame {
            if let x = old.venue, let y = p.venue, !differ(Place(city: old.city, region: old.region), Place(city: p.city, region: p.region)), isReworded(x, y, f.quote) { return }
            s.place.certainty = .unsure
            return dispute(.venue, written(old), written(p), &s)
        }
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

    typealias SaidTitle = (title: String, basis: LookupReply.Basis?, quote: String?)
    /// One entry for each track, nil for a song the text has no name for; nil when a file is missing or listed twice, or no song has a name.
    static func titles(_ songs: [LookupReply.Song]?, _ request: LookupRequest, _ s: SortedShow) -> [SaidTitle?]? {
        guard let songs, isEveryFile(songs.map(\.file), request) else { return nil }
        var out = [SaidTitle?](repeating: nil, count: s.tracks.count)
        for song in songs {
            // One file with several songs: their names joined, for one track or for just as many.
            let on = s.tracks.indices.filter { s.tracks[$0].file == request.files[song.file - 1].path }
            let names = (song.title.map { $0.utf8.count > 8000 ? [] : splitOn(" > ", $0) } ?? []).compactMap { clean($0, 200) }.filter { n in
                // "X" says nothing by itself, but a name both have read is one.
                !Songs.isUnnamed(n) && (!TitleCleaner.isGeneric(n) || isCalled(n, request.files[song.file - 1]) || on.contains { s.tracks[$0].title.certainty > .unsure && s.tracks[$0].title.value == n })
            }
            if names.isEmpty { continue }
            guard on.count == 1 || on.count == names.count else { return nil }
            for (k, i) in on.enumerated() { out[i] = (on.count == 1 ? names.joined(separator: " > ") : names[k], song.basis, song.quote) }
        }
        return out.contains { $0 != nil } ? out : nil
    }

    /// "Encore" on a short file whose own name or title says so: the crowd between the set and the encore
    private static func isCalled(_ n: String, _ f: LookupRequest.File) -> Bool {
        Songs.isEncoreCall(n, f.seconds.map(Double.init)) && ([Grouping.dirName(f.path).1] + (f.tags.map { Array($0.values) } ?? [])).contains { words($0).contains(where: ["encore", "encores", "enc"].contains) }
    }

    private struct Said { var title: String, isChecked: Bool, quote: String? }

    /// Tags alone named every song, and the reader, who saw the same tags, wouldn't.
    private static func isDoubted(_ t: [SortedTrack]) -> Bool { !t.isEmpty && t.allSatisfy { isDoubted($0.title) } }
    private static func isDoubted<V>(_ f: Finding<V>) -> Bool { f.certainty == .likely && !f.evidence.isEmpty && f.evidence.allSatisfy { $0 == "tags" || $0 == "comment tag" } }

    /// `quote` is the line both read. A name the tables know for this band stays as it is.
    private static func isSlip(_ old: String, _ new: String, _ quote: String?, band: String?) -> Bool {
        let a = foldKey(old), b = foldKey(new)
        guard let quote, a != b, Facts.editDistance(foldKey(quote), a, limit: 2) <= 2, a.utf8.filter(\.isDigit) == b.utf8.filter(\.isDigit) else { return false }
        if let band, NameLookup.isKnown(song: old, band: band) { return false }
        // The oldest mp3 tags end after 30 letters.
        if (28...30).contains(old.utf8.count), b.hasPrefix(a) { return true }
        let n = min(a.utf8.count, b.utf8.count), limit = n >= 8 ? 2 : n >= 5 ? 1 : 0
        return limit > 0 && Facts.editDistance(a, b, limit: limit) <= limit
    }

    static func isForeign(_ s: String) -> Bool { s.unicodeScalars.contains { $0.value >= 0x370 && $0.properties.isAlphabetic } }

    /// The reply quotes the app's own words and only writes them another way: in another alphabet, or initials spelled out.
    static func isReworded(_ old: String, _ new: String, _ quote: String?) -> Bool {
        guard let quote, SentText.text(quote, holds: old), !SentText.text(quote, holds: new) else { return false }
        if isForeign(old) != isForeign(new) { return true }
        let short = foldKey(old).split(separator: " ").joined(), w = words(new)
        guard (2...6).contains(short.utf8.count), w.count > 1 else { return false }
        func initials(_ w: [String]) -> String { String(w.compactMap(\.first)) }
        return short == initials(w) || short == initials(w.filter { !["the", "of", "and", "a", "an", "in", "on", "for", "to"].contains($0) })
    }

    static func played(_ order: [Int], _ request: LookupRequest, _ s: SortedShow) -> [SortedTrack] {
        let now = s.tracks.sorted { $0.number < $1.number }
        return order.flatMap { n in now.filter { $0.file == request.files[n - 1].path } }
    }

    private static func mergeSongs(_ songs: [LookupReply.Song]?, _ sent: SentText, _ rival: Rival?, _ request: LookupRequest, _ s: inout SortedShow) {
        guard !s.questions.contains(where: { $0.topic == .songs && $0.text.contains(disagree) }) else { return }
        if songs == nil, isDoubted(s.tracks) {
            for i in s.tracks.indices { s.tracks[i].title.certainty = .unsure }
            return doubt(.songs, list(s.tracks.compactMap(\.title.value)), &s)
        }
        guard let all = titles(songs, request, s), case let named = all.compactMap(\.self), named.count == all.count else { return }
        let said = named.map { Said(title: $0.title, isChecked: $0.basis == .stated && sent.holds($0.quote), quote: $0.quote) }
        // One wrong title often means a list that has slipped, so then none of it is used.
        // One misread letter, or a name cut short by its tag: the same line read better.
        let slips = Set(s.tracks.indices.filter { i in s.tracks[i].title.certainty == .likely && said[i].isChecked && isSlip(s.tracks[i].title.value ?? "", said[i].title, said[i].quote, band: s.band.value) })
        func clash(_ t: SortedTrack, _ n: Said) -> Bool {
            guard t.title.certainty > .unsure, let old = t.title.value, Songs.similar(foldKey(old), foldKey(n.title)) < 0.7 else { return false }
            return !isSlip(old, n.title, n.isChecked && t.title.certainty == .likely ? n.quote : nil, band: s.band.value) && !isReworded(old, n.title, n.quote)
        }
        if let rival, zip(s.tracks, said).allSatisfy({ t, n in !clash(t, n) || n.isChecked && rival.beats(t.title, n.quote) }) {
            for i in s.tracks.indices where clash(s.tracks[i], said[i]) { s.tracks[i].title = .unknown }
        }
        let clashes = zip(s.tracks, said).filter { clash($0, $1) }
        if let (track, n) = clashes.first, let old = track.title.value {
            for i in s.tracks.indices where clash(s.tracks[i], said[i]) { s.tracks[i].title.certainty = .unsure }
            let more = clashes.count == 1 ? "" : " It read \(clashes.count) songs differently."
            return ask(Question(.songs, "Is this song “\(old)” or “\(n.title)”? \(disagree)\(more)", choices: [old, n.title]), &s)
        }
        for i in slips { s.tracks[i].title = Finding(said[i].title, .likely, evidence: s.tracks[i].title.evidence.filter { $0 != label } + [label]) }
        for i in s.tracks.indices where said[i].isChecked && s.tracks[i].title.certainty == .unsure {
            s.tracks[i].title = Finding(said[i].title, .likely, evidence: evidence(s.tracks[i].title, keep: s.tracks[i].title.value == said[i].title))
        }
        if s.tracks.contains(where: { $0.title.certainty == .unsure }) { suggest(.songs, list(said.map(\.title)), "Are these the songs?", .unsure, &s) }
        else if said.allSatisfy(\.isChecked) { s.questions.removeAll { $0.topic == .songs } }
    }

    /// Nothing is quoted for the order, so it is only ever a suggestion.
    static func mergeOrder(_ order: [Int]?, _ request: LookupRequest, _ s: inout SortedShow) {
        guard let order, isEveryFile(order, request), !isDisputed(.order, s) else { return }
        let now = s.tracks.sorted { $0.number < $1.number }, new = played(order, request, s)
        func names(_ t: [SortedTrack]) -> String { list(t.map { $0.title.value ?? Grouping.dirName($0.file).1 }) }
        if s.order == .unsure { suggest(.order, names(new), "Are the songs in the right order?", .unsure, &s) }
        else if new.map(\.number) != now.map(\.number) {
            s.order = .unsure
            ask(Question(.order, "In which order were these played? \(disagree)", choices: [names(now), names(new)]), &s)
        }
    }

    static func isEveryFile(_ n: [Int], _ request: LookupRequest) -> Bool { n.count == request.files.count && Set(n) == Set(request.files.indices.map { $0 + 1 }) }
    static func list(_ s: [String]) -> String { s.joined(separator: " / ") }

    // MARK: Questions

    /// The first suggested answer to the open question. A fact nobody asked about stays as it is.
    static func suggest(_ topic: Question.Topic, _ choice: String, _ text: String, _ certainty: Certainty, _ s: inout SortedShow) {
        if let i = s.questions.firstIndex(where: { $0.topic == topic }) { s.questions[i].choices = [choice] + s.questions[i].choices.filter { $0 != choice } }
        else if certainty == .unsure { ask(Question(topic, text, choices: [choice]), &s) }
    }

    static func dispute(_ topic: Question.Topic, _ old: String, _ new: String, _ s: inout SortedShow) {
        func say(_ t: String) -> String { topic == .date ? day(t).map(Facts.spoken) ?? t : "“\(t)”" }
        let more = s.questions.first { $0.topic == topic }?.choices.filter { $0 != old && $0 != new } ?? []
        let q = Question(topic, "Is this \(say(old)) or \(say(new))? \(disagree)", choices: [old, new] + more)
        if let i = s.questions.firstIndex(where: { $0.topic == topic }) { s.questions[i] = q } else { s.questions.append(q) }
    }

    /// A disputed fact keeps its value but no longer counts as known, and only the customer settles it: not the same reply merged again.
    static let disagree = "The online lookup and the files disagree."
    static func isDisputed(_ topic: Question.Topic, _ s: SortedShow) -> Bool { s.questions.contains { $0.topic == topic && $0.text.contains(disagree) } }

    private static func doubt(_ topic: Question.Topic, _ value: String, _ s: inout SortedShow) {
        suggest(topic, value, "Is this right? Only the tags say so, and the online lookup found nothing to support them.", .unsure, &s)
    }

    static func ask(_ q: Question, _ s: inout SortedShow) { if !s.questions.contains(q) { s.questions.append(q) } }

    static func evidence<V>(_ f: Finding<V>, keep: Bool) -> [String] { (keep ? f.evidence.filter { $0 != label } : []) + [label] }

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

/// Whether a quote is better evidence than what a likely fact rests on. A note about this show counts most, then the folders'
/// names, the files' names, and last the tags, which programs fill in and copying leaves behind.
struct Rival {
    /// The note that was read may be another show's.
    var isShaky = false
    fileprivate(set) var places: [(text: SentText, rank: Int)] = []

    init(_ show: SortedShow, _ r: LookupRequest) {
        func add(_ rank: Int, folders: [String] = [], files: [String] = [], tags: [String: String]? = nil, notes: [LookupRequest.Note] = []) {
            places.append((SentText(LookupRequest(folders: folders, nearby: [], sharedTags: tags, files: files.map { .init(n: 1, path: $0) }, notes: notes, asking: [])), rank))
        }
        add(3, folders: r.folders)
        add(2, files: r.files.map { Grouping.dirName($0.path).1 })
        for t in [r.sharedTags] + r.files.map(\.tags) { if let t { add(1, tags: t) } }
        let homes = Set(r.folders + r.folders.map { Grouping.home($0).folder })
        let night = show.date.certainty > .unsure ? show.date.value.flatMap { $0.isComplete ? $0 : nil } : nil
        for n in r.notes {
            let (dir, name) = Grouping.dirName(n.path)
            // A checksum list only repeats the files' names, and a list from the folder above may be about other shows.
            if Lookup.sidecars.contains(string(name.utf8.split(separator: 46).last.map { $0.map(\.lower) } ?? [])) { continue }
            guard n.path == show.textFile || homes.contains(dir) || homes.contains(Grouping.home(dir).folder) else { continue }
            // So is one with dates but not this one: left behind by another show.
            let dates = DateScanner.scan(n.text).filter { $0.dates.contains(where: \.isComplete) }
            let isOurs = night == nil || dates.isEmpty || dates.contains { $0.dates.contains(night!) }
            var note = n
            note.path = ""
            add(isOurs ? 5 : 4, notes: [note])
        }
    }

    static func isCustom(_ e: String) -> Bool { ["how the other folders write dates", "an American venue", "the country it was played in"].contains(e) }

    private func rank<V>(_ f: Finding<V>) -> Int {
        f.evidence.map { e in
            switch e {
            case "tags", "comment tag", "tags in the folders beside it": 1
            case "file names": 2
            case "folder name", "folder names": 3
            case "how the other folders write dates", "an American venue", "the country it was played in": 0
            // The text file, a cue sheet, the customer's own list and what we don't know can't be beaten.
            default: 9
            }
        }.max() ?? 9
    }

    func beats<V>(_ f: Finding<V>, _ quote: String?) -> Bool {
        f.certainty == .likely && (places.filter { $0.rank != 4 && $0.text.holds(quote) }.map(\.rank).max() ?? 0) > rank(f)
    }

    func beats(_ f: Finding<ShowDate>, _ quote: String?, with d: ShowDate) -> Bool {
        guard f.certainty == .likely, let old = f.value else { return false }
        // Day and month were only told apart by custom, and the quote says which is which.
        if f.evidence.contains(where: Self.isCustom), d.year == old.year, d.month == old.day, d.day == old.month { return true }
        return (places.filter { $0.text.holds(quote, date: d) }.map { $0.rank == 4 ? 5 : $0.rank }.max() ?? 0) > rank(f)
    }
}

/// Everything that was sent, ready for looking up quotes.
struct SentText {
    /// Small letters, with one space at a time and with none.
    private var spaced: [Bytes] = [], packed: [Bytes] = []
    /// The show's own folders, file names, tags and notes as written; not its neighbors'.
    private var own: [String] = [], all: [String] = []
    /// What the show itself is called: its folders, album and artist.
    private(set) var titled: [String] = [], artists: [String] = []

    init(_ r: LookupRequest) {
        let tags = ([r.sharedTags] + r.files.map(\.tags)).flatMap { ($0 ?? [:]).values }
        for s in r.folders + r.nearby + r.files.map(\.path) + r.notes.flatMap({ [$0.path, $0.text] }) + tags {
            let (a, b) = Self.fold(s)
            spaced.append(a); packed.append(b)
        }
        own = r.folders + r.files.prefix(40).map(\.path) + (r.sharedTags.map { Array($0.values) } ?? []) + r.notes.flatMap { [$0.path] + splitLines($0.text).prefix(200).filter { $0.utf8.count < 300 } }
        all = own + r.nearby
        artists = ["artist", "albumArtist"].compactMap { r.sharedTags?[$0] }
        titled = r.folders.compactMap { splitPath($0).last } + (r.sharedTags.map { t in ["album", "venue", "location"].compactMap { t[$0] } } ?? [])
    }

    /// The quote gives the day, and the rest of what was sent the part it lacks: the year in the show's own names, the weekday or
    /// the other dates that tell day from month, the day of a festival whose dates are given.
    func settles(_ quote: String?, date d: ShowDate) -> Bool {
        guard let quote, d.isComplete, holds(quote), quote.utf8.count < 300 else { return false }
        let hits = DateScanner.scan(tidy(quote)), day = DateScanner.weekday(d)
        let around = own.flatMap { DateScanner.scan(tidy($0)) }
        if let h = hits.first(where: { $0.isComplete && $0.dates.count > 1 }) {
            guard hits.count == 1, !h.isRange, h.dates.contains(d), let style = h.readings.first(where: { $0.date == d })?.style, let q = Self.readable(quote), spaced.contains(where: { Self.stands(q.0, $0) }) else { return false }
            let named = Set(own.filter { $0.utf8.count < 60 }.flatMap { words($0).filter(DateScanner.isFullDayName).compactMap(DateScanner.dayNumber) })
            if named.count == 1, h.dates.filter({ DateScanner.weekday($0) == named.first }) == [d] { return true }
            // Written out once, that night needs no other proof.
            if around.contains(where: { $0.isComplete && !$0.isRange && $0.dates == [d] }) { return true }
            if named.count == 1, let w = named.first, h.dates.contains(where: { DateScanner.weekday($0) == w }) { return false }
            if around.contains(where: { a in a.isComplete && !a.isRange && a.dates.count == 1 && h.dates.contains(a.dates[0]) }) { return false }
            let possible = h.readings.map(\.style)
            let kinds = Set(all.flatMap { DateScanner.scan(tidy($0)) }.filter { $0.isComplete && !$0.isRange && $0.dates.count == 1 }.compactMap { $0.readings.first?.style }.filter { possible.contains($0) })
            // The reader says which it is, and nothing here is written the other way round.
            return kinds.isSubset(of: [style])
        }
        guard !hits.contains(where: \.isComplete) else { return false }
        let days = hits.flatMap(\.monthDay)
        if !days.isEmpty {
            // One year in the show's own names and notes, and no other
            let years = Set(around.filter { !$0.dates.isEmpty }.flatMap { $0.dates.map(\.year) })
            return years == [d.year] && days.allSatisfy { $0.0 == d.month && $0.1 == d.day }
        }
        // "Saturday" beside "June 10-12, 1994"
        guard hits.isEmpty, let day, words(quote).compactMap(DateScanner.dayNumber) == [day] else { return false }
        return around.contains { h in
            guard h.isRange, let from = h.dates.first, let a = from.day, let last = h.lastDay, last - a < 7 else { return false }
            return from.year == d.year && from.month == d.month && (a...max(a, last)).contains(d.day!)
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

    /// Every line of the show's own that has the quote is in doubt itself: "Fox Theatre??", "I think it was the Fox".
    func isDoubted(_ quote: String?) -> Bool {
        guard let quote, let q = Self.readable(quote) else { return false }
        let text = string(q.1), lines = own.filter { find(text, in: Self.fold($0).1) != nil }
        // "ville de Québec, 1975 (summer? fall?)": the marks stand beside the day, not the town.
        func isOpen(_ line: String) -> Bool {
            // "Fox Theatre?? no, Orpheum": the second name is no guess. The first one is worse than that.
            let l = AirDates.withoutSlip(line)
            if l != line { return find(text, in: Self.fold(l).1) == nil }
            guard PlaceParser.isHedged(l) else { return false }
            let bits = splitOn("(", l).flatMap { splitOn(",", $0) }, asked = bits.filter { $0.utf8.contains(63) }
            return PlaceParser.isHedged(splitOn("?", l).joined(separator: " ")) || !bits.contains { !$0.utf8.contains(63) && find(text, in: Self.fold($0).1) != nil } || asked.contains { let w = words($0); return w.count < 2 || w[0] == "or" }
        }
        if !lines.isEmpty, lines.allSatisfy({ isOpen(Self.withoutDoubtedYear($0)) }) { return true }
        return own.contains { l in
            let k = " " + foldKey(l) + " "
            return l.utf8.count < 300 && [" venue ", " location ", " where "].contains(where: k.contains) && [" not sure ", " unsure ", " no idea ", " don t know ", " dont know ", " may be wrong ", " might be wrong "].contains(where: k.contains)
        }
    }

    /// "Fox Theatre, Boston, 1975 (?)": what follows the year is about the date.
    static func withoutDoubtedYear(_ l: String) -> String {
        var b = Bytes(l.utf8), i = 0
        while i + 4 < b.count {
            guard b[i].isDigit, i == 0 || !b[i - 1].isDigit, b[i..<(i + 4)].allSatisfy(\.isDigit), !b[i + 4].isDigit, b[i] == 49 && b[i + 1] == 57 || b[i] == 50 && b[i + 1] == 48 else { i += 1; continue }
            i += 4
            var e = i
            while e < b.count, b[e] == 32 { e += 1 }
            guard e < b.count else { break }
            if b[e] == 63 { while e < b.count, b[e] == 63 { b[e] = 32; e += 1 } }
            else if b[e] == 40, let z = b[e...].firstIndex(of: 41), case let inside = string(Bytes(b[e...z])), PlaceParser.isHedged(inside), PlaceParser.parse(string(Bytes(b[(e + 1)..<z]))).strength == 0 { b.removeSubrange(e...z) }
        }
        return string(b)
    }

    /// The town stands somewhere in the text, or the quote has it in a short form.
    func names(_ city: String, _ quote: String?) -> Bool {
        holds(city) || quote.flatMap { PlaceParser.parse($0) }.map { !$0.cityFilled && $0.place.city.map { PlaceResolver.sameCity($0, city) } ?? false } ?? false
    }

    /// The show's own folders and tags name a town, and it is another one.
    func isElsewhere(_ p: Place) -> Bool {
        guard let city = p.city else { return false }
        let towns = titled.map { NameParser.parse($0).place }.compactMap { $0 }.filter { $0.knownCity && !$0.cityFilled && !$0.hedged }.compactMap(\.place.city)
            .filter { c in !(p.venue.map { Lookup.isNamedAfter($0, c) } ?? false) || namesTownBeside(c) }
        return !towns.isEmpty && !towns.contains { PlaceResolver.sameCity($0, city) || PlaceResolver.sameArea($0, city) }
    }

    /// "Boulder Theater, Boulder", "Fillmore, CA": the word is a town here, whatever room is called after it.
    func namesTownBeside(_ city: String) -> Bool {
        let k = " " + words(city).joined(separator: " ") + " "
        return titled.contains { l in
            let t = " " + words(l).joined(separator: " ") + " "
            guard let i = find(k, in: Bytes(t.utf8)) else { return false }
            return find(k, in: Bytes(t.utf8), from: i + k.utf8.count - 1) != nil || NameParser.parse(l).place.map { $0.place.region != nil && !$0.cityFilled && $0.place.city.map { PlaceResolver.sameCity($0, city) } ?? false } ?? false
        }
    }

    static func text(_ quote: String, holds value: String) -> Bool {
        guard let q = readable(quote), let v = readable(value) else { return false }
        return find(string(v.1), in: q.1) != nil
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

    /// "Friday, July 16" in a page that says 2004 elsewhere, and "june 96. the 22nd": the day and month in the quote, the year beside it.
    func holdsInPieces(_ quote: String?, date d: ShowDate) -> Bool {
        guard let quote, let day = d.day, let month = d.month, let q = Self.readable(quote) else { return false }
        let hits = DateScanner.scan(tidy(quote))
        guard !hits.contains(where: \.isComplete) else { return false }
        let days = hits.flatMap(\.monthDay), months = hits.flatMap(\.dates).filter { $0.month != nil }
        let isDay = !days.isEmpty && days.allSatisfy { $0.0 == month && $0.1 == day }
        let isMonth = !months.isEmpty && months.allSatisfy { $0 == ShowDate(d.year, month) } && Self.stands(Bytes("\(day)".utf8), q.0)
        guard isDay || isMonth else { return false }
        return spaced.contains { Self.stands(q.0, $0) && (isMonth || Self.stands(Bytes("\(d.year)".utf8), $0)) }
    }

    /// The quote must also mean that day and no other. "5/8/77" cut out of "15/8/77" isn't what was written.
    func holds(_ quote: String?, date d: ShowDate) -> Bool {
        guard let quote, let q = Self.readable(quote) else { return false }
        guard spaced.contains(where: { Self.stands(q.0, $0) }) || packed.contains(where: { Self.stands(q.1, $0) }) else { return false }
        let hits = DateScanner.scan(tidy(quote)) + [NameParser.parse(quote).date].compactMap(\.self)
        return hits.contains { h in !h.dates.isEmpty && h.dates.allSatisfy { Lookup.covers(d, $0) } }
    }
}
