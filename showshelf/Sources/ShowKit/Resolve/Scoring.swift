// Marks the sorter's work against a hand-written answer sheet. Kept apart from the engine on purpose: it shares no
// alias or name table with it, so a mistake in the engine can't also excuse itself here.

/// One show as a person described it. See `showsort answers`.
public struct AnswerShow: Sendable, Hashable, Codable {
    /// Folders that hold this copy's audio, relative to the chosen folder. "" is the chosen folder itself.
    public var folders: [String]
    /// nil: the folder does not reveal it, and "unknown" is the right result.
    public var band: String?, date: String?, venue: String?, city: String?, region: String?
    public var songs: [String?]?
    /// The first folder of the copy to keep, when this folder is a second copy of the same recording.
    public var duplicateOf: String?
    /// This show's files, when a folder holds more than one show.
    public var files: [String]?
    /// Other names just as right (a festival and its stage).
    public var venueAlso: [String]?, bandAlso: [String]?, cityAlso: [String]?, regionAlso: [String]?
    /// Other titles just as right, by the title in `songs`.
    public var songsAlso: [String: [String]]?
    /// Positions (from 0) of intros, banter and tuning. Their wording doesn't matter, but calling one a song from
    /// this show is still wrong.
    public var notSongs: [Int]?
    /// The copies are equally good, so keeping either is right.
    public var dupEither: Bool?
    public var partialDate: String?
    /// "early" or "late".
    public var day: String?
    /// Seconds at which each song begins, when one file holds the show.
    public var starts: [Double]?
    /// Optional, one per song: the file it is on. Checks that titles landed on the right files.
    public var songFiles: [String]?
    /// Required keys that were absent. A misspelled key must not pass for "unknown".
    public private(set) var missing: [String] = []
    /// Keys nobody reads. A misspelled "songFiles" must not quietly switch a check off.
    public private(set) var unread = 0

    private enum CodingKeys: String, CodingKey { case folders, band, date, venue, city, region, songs, duplicateOf, files, venueAlso, partialDate, day, starts, songFiles, bandAlso, cityAlso, regionAlso, songsAlso, notSongs, dupEither }

    public init(folders: [String], band: String? = nil, date: String? = nil, venue: String? = nil, city: String? = nil, region: String? = nil,
                songs: [String?]? = nil, duplicateOf: String? = nil, files: [String]? = nil, venueAlso: [String]? = nil,
                partialDate: String? = nil, day: String? = nil, starts: [Double]? = nil, songFiles: [String]? = nil) {
        self.folders = folders; self.band = band; self.date = date; self.venue = venue; self.city = city; self.region = region
        self.songs = songs; self.duplicateOf = duplicateOf; self.files = files; self.venueAlso = venueAlso
        self.partialDate = partialDate; self.day = day; self.starts = starts; self.songFiles = songFiles
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folders = try c.decode([String].self, forKey: .folders)
        band = try c.decodeIfPresent(String.self, forKey: .band); date = try c.decodeIfPresent(String.self, forKey: .date)
        venue = try c.decodeIfPresent(String.self, forKey: .venue); city = try c.decodeIfPresent(String.self, forKey: .city)
        region = try c.decodeIfPresent(String.self, forKey: .region); songs = try c.decodeIfPresent([String?].self, forKey: .songs)
        duplicateOf = try c.decodeIfPresent(String.self, forKey: .duplicateOf); files = try c.decodeIfPresent([String].self, forKey: .files)
        venueAlso = try c.decodeIfPresent([String].self, forKey: .venueAlso); partialDate = try c.decodeIfPresent(String.self, forKey: .partialDate)
        day = try c.decodeIfPresent(String.self, forKey: .day); starts = try c.decodeIfPresent([Double].self, forKey: .starts)
        songFiles = try c.decodeIfPresent([String].self, forKey: .songFiles); bandAlso = try c.decodeIfPresent([String].self, forKey: .bandAlso)
        cityAlso = try c.decodeIfPresent([String].self, forKey: .cityAlso); regionAlso = try c.decodeIfPresent([String].self, forKey: .regionAlso)
        songsAlso = try c.decodeIfPresent([String: [String]].self, forKey: .songsAlso)
        notSongs = try c.decodeIfPresent([Int].self, forKey: .notSongs); dupEither = try c.decodeIfPresent(Bool.self, forKey: .dupEither)
        let known = Set(c.allKeys.map(\.rawValue)).union(["repeatedFiles"])
        unread = try decoder.container(keyedBy: AnyKey.self).allKeys.count { !known.contains($0.stringValue) && !$0.stringValue.hasPrefix("_") }
        if duplicateOf == nil { missing = [CodingKeys.band, .date, .venue, .city, .songs].filter { !c.contains($0) }.map(\.rawValue) }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(folders, forKey: .folders)
        try c.encode(band, forKey: .band); try c.encode(date, forKey: .date); try c.encode(venue, forKey: .venue)
        try c.encode(city, forKey: .city); try c.encode(region, forKey: .region); try c.encode(songs, forKey: .songs)
        try c.encode(duplicateOf, forKey: .duplicateOf)
        try c.encodeIfPresent(files, forKey: .files); try c.encodeIfPresent(venueAlso, forKey: .venueAlso)
        try c.encodeIfPresent(partialDate, forKey: .partialDate); try c.encodeIfPresent(day, forKey: .day)
        try c.encodeIfPresent(starts, forKey: .starts); try c.encodeIfPresent(songFiles, forKey: .songFiles)
        try c.encodeIfPresent(bandAlso, forKey: .bandAlso); try c.encodeIfPresent(cityAlso, forKey: .cityAlso)
        try c.encodeIfPresent(regionAlso, forKey: .regionAlso); try c.encodeIfPresent(notSongs, forKey: .notSongs)
        try c.encodeIfPresent(songsAlso, forKey: .songsAlso); try c.encodeIfPresent(dupEither, forKey: .dupEither)
    }
}

private struct AnyKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

public struct AnswerSheet: Sendable, Hashable, Codable {
    public var shows: [AnswerShow]
    /// Folders or files that aren't concerts. Saying so is the only way to leave audio out without it being reported.
    public var notShows: [String]?
    public init(shows: [AnswerShow], notShows: [String]? = nil) { self.shows = shows; self.notShows = notShows }
}

public struct ShowScore: Sendable, Hashable {
    public enum Outcome: Sendable, Hashable, CaseIterable {
        /// Every fact right, nothing asked.
        case right
        /// Every fact the folder reveals is right, and the app admitted not knowing the ones it doesn't.
        case rightlyUnknown
        /// Not right, but the app said so.
        case askedForHelp
        /// Something false, missing or misfiled was presented as settled.
        case confidentlyWrong
    }
    public struct Problem: Sendable, Hashable {
        public var topic: Question.Topic
        public var confident: Bool
        /// What was expected and found. Names shows and songs, so only made-up cases may print it.
        public var detail: String
    }
    /// Position in the answer sheet; nil for a show the app made out of files the sheet doesn't call a show.
    public var answer: Int?
    /// The id of the app's show it was held against.
    public var show: String?
    public var outcome: Outcome
    public var problems: [Problem]
    /// Unrevealed facts the app rightly left open.
    public var admitted: Set<Question.Topic>
    /// Facts accepted only because the sheet lists another right answer (`bandAlso`, `notSongs`…).
    public var alternatives: Set<Question.Topic> = []
}

public struct ScoreReport: Sendable, Hashable {
    public var shows: [ShowScore] = []
    /// Second copies listed on the sheets, and how many were put away with the right show.
    public var copies = 0, copiesFound = 0
    /// Shows whose files play in another order than their names sort. Often right, worth an ear: a sheet lists songs,
    /// not files, so titles on the wrong files can't be seen otherwise.
    public var oddFileOrder = 0
    /// Audio files the sheet neither gives to a show nor lists as `notShows`, and the number it does list there.
    /// Either one makes the test smaller, so both are reported.
    public var uncovered = 0, setAside = 0
    /// Shows the app asked about though the sheet says their files are no concert.
    public var askedAboutNonShows = 0
    /// Shows whose titles couldn't be checked against their files, and whose state or country the sheet leaves out.
    public var untied = 0, regionUnchecked = 0
    /// Faults in the answer sheet itself. The score means nothing until there are none.
    public var sheetFaults: [String] = []

    public init() {}
    public var total: Int { shows.count }
    public func count(_ outcome: ShowScore.Outcome) -> Int { shows.count { $0.outcome == outcome } }
    /// Shows the app made of files that belong to no show on the sheet, and marked sorted. Included in the wrong ones.
    public var invented: Int { shows.count { $0.answer == nil } }
    /// Shows counted right, or rightly unknown, that the sheet's main answers alone would have failed.
    public var byAlternative: Int { shows.count { !$0.alternatives.isEmpty && ($0.outcome == .right || $0.outcome == .rightlyUnknown) } }
    /// Shows with at least one problem of this kind.
    public func count(_ topic: Question.Topic, confident: Bool) -> Int {
        shows.count { $0.problems.contains { $0.topic == topic && $0.confident == confident } }
    }
    public static func += (a: inout Self, b: Self) {
        a.shows += b.shows; a.copies += b.copies; a.copiesFound += b.copiesFound
        a.uncovered += b.uncovered; a.setAside += b.setAside; a.askedAboutNonShows += b.askedAboutNonShows
        a.untied += b.untied; a.regionUnchecked += b.regionUnchecked
        a.oddFileOrder += b.oddFileOrder; a.sheetFaults += b.sheetFaults
    }
}

public enum Scoring {
    /// Kinds the app doesn't open. A show in one of these is still a show the app failed to sort.
    static let otherAudio: Set<String> = ["wma", "tta", "tak", "mpc", "mp2", "mp+", "ra", "rm", "au", "snd", "caf", "ac3", "dts", "mka", "ofr", "la", "w64"]
    public static func isAudio(_ f: InputFile) -> Bool {
        if f.audio != nil { return true }
        let name = f.path.split(separator: "/").last ?? ""
        guard !name.hasPrefix("."), let dot = name.lastIndex(of: ".") else { return false }
        let ext = name[name.index(after: dot)...].lowercased()
        return TagReader.audioExtensions.contains(ext) || otherAudio.contains(ext)
    }

    /// `labels` names each entry in the sheet's faults, for sheets whose entries aren't simply counted.
    /// `fair` forgives three faults of the sheet's wording, never a wrong song: spaces and separators within a title, talk left out of
    /// or added to the joined list of a long file, and a file without a name beside files that hold several.
    public static func score(_ result: SortResult, files: [InputFile], answers: AnswerSheet, labels: [String]? = nil, fair: Bool = false) -> ScoreReport {
        var marker = Marker(result, files, answers, labels)
        marker.fair = fair
        return marker.run()
    }
}

private struct Marker {
    var fair = false
    typealias Topic = Question.Topic
    let app: [SortedShow], answers: [AnswerShow]
    let codec: [String: AudioInfo]
    /// Every audio file, whether or not it could be read.
    let audio: Set<String>
    let labels: [String]?
    var report = ScoreReport()
    /// Audio each answer owns, by its `files` or its folders.
    var owned: [Set<String>]
    /// For each answer, the entry it is a copy of (itself for a show).
    var kept: [Int]
    let trackFiles: [Set<String>]
    let loose: Set<String>

    init(_ result: SortResult, _ files: [InputFile], _ sheet: AnswerSheet, _ labels: [String]?) {
        app = result.shows; answers = sheet.shows; self.labels = labels
        audio = Set(files.filter(Scoring.isAudio).map(\.path))
        loose = Set(result.loose)
        trackFiles = result.shows.map { Set($0.tracks.map(\.file)) }
        codec = Dictionary(files.compactMap { f in f.audio.map { (f.path, $0) } }, uniquingKeysWith: { a, _ in a })
        owned = Array(repeating: [], count: answers.count)
        kept = Array(answers.indices)
        assignFiles(notShows: sheet.notShows ?? [])
        checkFacts()
        resolveCopies()
    }

    private static func tidy(_ folder: String) -> String {
        var s = Substring(folder)
        while s.hasPrefix("./") { s.removeFirst(2) }
        while s.hasPrefix("/") { s.removeFirst() }
        while s.hasSuffix("/") { s.removeLast() }
        return s == "." ? "" : String(s)
    }

    private mutating func fault(_ i: Int, _ text: String) { report.sheetFaults.append("\(labels?[i] ?? "Entry \(i + 1)"): \(text)") }

    private mutating func assignFiles(notShows: [String]) {
        func under(_ name: String) -> Set<String> { audio.contains(name) ? [name] : audio.filter { $0 == name || name.isEmpty || $0.hasPrefix(name + "/") } }
        var setAside: Set<String> = []
        for (n, name) in notShows.map(Self.tidy).enumerated() {
            let found = under(name)
            if found.isEmpty { report.sheetFaults.append("notShows, item \(n + 1): no audio files there") }
            setAside.formUnion(found)
        }
        for a in answers { setAside.subtract((a.files ?? []).map(Self.tidy)) }
        var claimed = setAside
        for (i, a) in answers.enumerated() {
            guard let files = a.files else { continue }
            owned[i] = Set(files.map(Self.tidy)).intersection(audio)
            if owned[i].count < Set(files.map(Self.tidy)).count { fault(i, "\(Set(files.map(Self.tidy)).count - owned[i].count) of its files are not audio files in the folder") }
            claimed.formUnion(owned[i])
        }
        var byFolder: [String: [Int]] = [:]
        for (i, a) in answers.enumerated() where a.files == nil { for f in Set(a.folders.map(Self.tidy)) { byFolder[f, default: []].append(i) } }
        for (i, a) in answers.enumerated() where a.files == nil {
            let empty = Set(a.folders.map(Self.tidy)).count { under($0).isEmpty }
            if empty > 0, empty < a.folders.count { fault(i, "\(empty) of its folders hold no audio files") }
        }
        for path in audio where !claimed.contains(path) {
            // Its own folder's entry, or the nearest one above it. The chosen folder itself owns only what lies directly
            // in it, or it would claim everything the sheet left out.
            var folder = path.lastIndex(of: "/").map { path[..<$0] } ?? ""
            while true {
                if let owners = byFolder[String(folder)] { for i in owners { owned[i].insert(path) }; break }
                guard let cut = folder.lastIndex(of: "/") else { break }
                folder = folder[..<cut]
            }
        }
        report.setAside = setAside.count
        report.uncovered = audio.subtracting(setAside).subtracting(owned.reduce(into: []) { $0.formUnion($1) }).count
    }

    private static let placeholders: Set = ["unknown", "null", "nil", "none", "todo", "tbd", "n/a", "?", "??", "???"]
    private static func isBlank(_ s: String?) -> Bool { s?.allSatisfy(\.isWhitespace) == true }

    private mutating func checkFacts() {
        for (i, a) in answers.enumerated() {
            if a.unread > 0, a.missing.isEmpty { fault(i, "\(a.unread) keys are misspelled or not known") }
            guard a.duplicateOf == nil else { continue }
            let facts = [a.band, a.date, a.venue, a.city, a.region]
            if (facts + (a.songs ?? [])).contains(where: Self.isBlank) || a.songs?.isEmpty == true { fault(i, "has blanks; write null for what the folder doesn't reveal") }
            if facts.contains(where: { $0.map { Self.placeholders.contains($0.lowercased()) } == true }) { fault(i, "a stand-in such as ? or none; what the folder doesn't reveal is null in JSON, unknown in a spreadsheet") }
            if let d = a.date, !Self.isBlank(d), !Self.exists(d) { fault(i, "date is not a real date written YYYY-MM-DD") }
            if let d = a.partialDate, !Self.exists(d) { fault(i, "partialDate is not YYYY or YYYY-MM") }
            if let d = a.day, !["early", "late"].contains(d) { fault(i, "day is not early or late") }
            if let n = a.notSongs, n.contains(where: { !(0..<(a.songs?.count ?? 0)).contains($0) }) { fault(i, "notSongs counts past its songs") }
            if [a.bandAlso, a.venueAlso, a.cityAlso, a.regionAlso].contains(where: { $0?.contains(where: { Self.isBlank($0) }) == true }) { fault(i, "an alternative is blank") }
            if let also = a.songsAlso {
                if also.contains(where: { $0.value.contains(where: { Self.isBlank($0) }) }) { fault(i, "an alternative is blank") }
                if also.keys.contains(where: { a.songs?.contains($0) != true }) { fault(i, "songsAlso names a song that isn't in songs") }
            }
            if let f = a.songFiles, f.count != a.songs?.count { fault(i, "songFiles and songs differ in length") }
            if let f = a.songFiles, !Set(f.map(Self.tidy)).isSubset(of: owned[i]) { fault(i, "songFiles names files that aren't this show's") }
            if let t = a.starts, t.count != a.songs?.count { fault(i, "starts and songs differ in length") }
            // The same show pasted in twice would count twice.
            if let twin = answers.indices.first(where: { j in
                let b = answers[j]
                return j < i && b.duplicateOf == nil && owned[j] == owned[i] && !owned[i].isEmpty && b.date == a.date && b.day == a.day && b.songs == a.songs
            }) { fault(i, "the same show as \(labels?[twin] ?? "entry \(twin + 1)")") }
        }
    }

    private static func exists(_ text: String) -> Bool {
        guard let d = Names.date(text) else { return false }
        guard let m = d.month, let day = d.day else { return true }
        let leap = d.year % 4 == 0 && (d.year % 100 != 0 || d.year % 400 == 0)
        return day <= [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1]
    }

    private mutating func resolveCopies() {
        for (i, a) in answers.enumerated() {
            if owned[i].isEmpty { fault(i, "no audio files in its folders") }
            if !a.missing.isEmpty { fault(i, "missing \(a.missing.joined(separator: ", "))") }
            guard let of = a.duplicateOf else { continue }
            if Self.isBlank(of) { fault(i, "duplicateOf is blank; write null, or \".\" for the chosen folder itself"); continue }
            let name = Self.tidy(of), others = answers.indices.filter { $0 != i && answers[$0].duplicateOf == nil }
            // A file settles it where one folder holds several shows.
            let byFile = others.filter { owned[$0].contains(name) }
            let found = byFile.isEmpty ? others.filter { answers[$0].folders.contains { Self.tidy($0) == name } } : byFile
            guard let best = found.max(by: { overlap($0, i) < overlap($1, i) }) else { fault(i, "duplicateOf names no show on the sheet"); continue }
            if found.contains(where: { $0 != best && overlap($0, i) == overlap(best, i) }) { fault(i, "duplicateOf fits several shows; name one of the kept show's files instead") }
            kept[i] = best
        }
    }

    private func overlap(_ a: Int, _ b: Int) -> Int {
        Set((answers[a].songs ?? []).compactMap { $0 }.map(Names.song)).intersection((answers[b].songs ?? []).compactMap { $0 }.map(Names.song)).count
    }

    mutating func run() -> ScoreReport {
        let shows = answers.indices.filter { kept[$0] == $0 && answers[$0].duplicateOf == nil }
        // Which files stand for each show: its own, or an equally good copy the app preferred.
        var standing: [Int: Set<String>] = [:], putAway: [Int: [Set<String>]] = [:], eitherCopy: Set<Int> = [], standsFor: [Int: Int] = [:]
        for i in shows {
            let copies = answers.indices.filter { $0 != i && kept[$0] == i }
            standing[i] = owned[i]
            standsFor[i] = i
            report.copies += copies.count
            putAway[i] = copies.map { owned[$0] }
            if !trackFiles.contains(where: { !$0.isDisjoint(with: owned[i]) }) {
                for c in copies {
                    let equal = asGood(owned[c], as: owned[i])
                    guard equal || answers[i].dupEither == true || answers[c].dupEither == true else { continue }
                    if app.indices.contains(where: { s in !trackFiles[s].isDisjoint(with: owned[c]) && app[s].duplicates.contains { !owned[i].isDisjoint(with: $0.files) } }) {
                        standing[i] = owned[c]
                        standsFor[i] = c
                        if !equal { eitherCopy.insert(i) }
                        putAway[i] = copies.filter { $0 != c }.map { owned[$0] } + [owned[i]]
                        break
                    }
                }
            }
        }

        // Pair answers with app shows, strongest claims first, so two shows in one folder find their own.
        var pairs: [(answer: Int, show: Int, claim: Int)] = []
        for i in shows {
            for s in app.indices {
                let shared = trackFiles[s].intersection(standing[i]!).count
                if shared > 0 { pairs.append((i, s, claim(answers[i], app[s]) * 10_000 + shared)) }
            }
        }
        pairs.sort { ($0.claim, $1.answer, $1.show) > ($1.claim, $0.answer, $0.show) }
        var match: [Int: Int] = [:], taken: Set<Int> = []
        for p in pairs where match[p.answer] == nil && !taken.contains(p.show) { match[p.answer] = p.show; taken.insert(p.show) }
        var shared: Set<Int> = []
        for p in pairs where match[p.answer] == nil { match[p.answer] = p.show; shared.insert(p.answer) }

        for i in shows {
            var mark = Mark()
            if eitherCopy.contains(i) { mark.alternatives.insert(.duplicate) }
            if let s = match[i] {
                facts(answers[i], app[s], &mark)
                // The kept copy's files have their own names; the answer's say nothing about them.
                let tied = answers[standsFor[i]!].songFiles
                if answers[i].songs != nil, tied == nil { report.untied += 1 }
                let wrote = Names.region(answers[i].region, answers[i].city) ?? answers[i].regionAlso?.first
                if wrote == nil, app[s].place.value?.region != nil || app[s].place.value?.country != nil { report.regionUnchecked += 1 }
                songs(answers[i], app[s], untracked: (answers[i].songs?.count ?? 0) > standing[i]!.count, tied: tied, &mark)
                let sharers = Set(answers.indices.filter { $0 != i && !owned[$0].isDisjoint(with: standing[i]!) })
                grouping(s, standing[i]!, neighbors: Set(sharers.compactMap { match[$0] }).subtracting([s]), &mark)
                if shared.contains(i) { mark.add(.grouping, app[s].isSorted, "one show made of two") }
                if answers[i].songs == nil, app[s].duplicates.contains(where: { !standing[i]!.isDisjoint(with: $0.files) }) { mark.add(.duplicate, true, "put away part of the show") }
                copies(putAway[i]!, own: standing[i]!, s, &mark)
                for q in app[s].questions { question(q, answers[i], &mark) }
                if !app[s].isSorted, mark.problems.isEmpty, mark.admitted.isEmpty { mark.add(.grouping, false, "not marked sorted") }
                if namesOutOfOrder(app[s]) { report.oddFileOrder += 1 }
            } else if app.contains(where: { $0.duplicates.contains { !standing[i]!.isDisjoint(with: $0.files) } }) {
                mark.add(.duplicate, true, "put away as a copy of something else")
            } else if standing[i]!.isSubset(of: loose) {
                // Listed as loose files: the app admits it made no show of them.
                if answers[i].isUnknown { mark.admitted.insert(.grouping) } else { mark.add(.grouping, false, "left as loose files") }
            } else if standing[i]!.allSatisfy({ codec[$0] == nil }) {
                // The app lists files it can't open, so this is a failure it owns up to, but never one to leave out.
                mark.add(.grouping, false, "none of its files could be read")
            } else {
                mark.add(.grouping, true, "files missing from the result")
            }
            report.shows.append(ShowScore(answer: i, show: match[i].map { app[$0].id }, outcome: mark.outcome, problems: mark.problems, admitted: mark.admitted, alternatives: mark.alternatives))
        }

        let listed = owned.reduce(into: Set<String>()) { $0.formUnion($1) }
        report.askedAboutNonShows = app.indices.count { trackFiles[$0].isDisjoint(with: listed) && !app[$0].isSorted }
        for s in app.indices where trackFiles[s].isDisjoint(with: listed) && app[s].isSorted {
            report.shows.append(ShowScore(answer: nil, show: app[s].id, outcome: .confidentlyWrong, problems: [.init(topic: .grouping, confident: true, detail: "made a show of files that aren't one")], admitted: []))
        }
        return report
    }

    private struct Mark {
        var problems: [ShowScore.Problem] = []
        var admitted: Set<Topic> = [], alternatives: Set<Topic> = []
        /// Whether `v` equals the answer or a listed alternative, noting which.
        mutating func accept(_ t: Topic, _ main: String?, _ also: [String]?, _ same: (String) -> Bool) -> Bool {
            if let main, same(main) { return true }
            guard also?.contains(where: same) == true else { return false }
            alternatives.insert(t)
            return true
        }
        mutating func add(_ t: Topic, _ confident: Bool, _ detail: String) { problems.append(.init(topic: t, confident: confident, detail: detail)) }
        var outcome: ShowScore.Outcome {
            problems.contains(where: \.confident) ? .confidentlyWrong : !problems.isEmpty ? .askedForHelp : admitted.isEmpty ? .right : .rightlyUnknown
        }
    }

    /// No worse a copy: same kind of compression, at least the same depth and rate.
    private func asGood(_ a: Set<String>, as b: Set<String>) -> Bool {
        func worst(_ s: Set<String>) -> (Int, Int, Int) {
            let all = s.compactMap { codec[$0] }
            return (all.allSatisfy(\.codec.isLossless) ? 1 : 0, all.compactMap(\.bitDepth).min() ?? 0, all.compactMap(\.sampleRate).min() ?? 0)
        }
        let x = worst(a), y = worst(b)
        return a.count >= b.count && x.0 >= y.0 && x.1 >= y.1 && x.2 >= y.2
    }

    private func claim(_ a: AnswerShow, _ s: SortedShow) -> Int {
        let titles = Set(s.tracks.compactMap(\.title.value).map(Names.song))
        let songs = (a.songs ?? []).compactMap { $0 }.count { t in titles.contains(Names.song(t)) || a.songsAlso?[t]?.contains { titles.contains(Names.song($0)) } == true }
        let date = a.date.flatMap(Names.date)
        return songs + (date != nil && date == s.date.value ? 20 : 0) + (a.day != nil && a.day == s.showOfDay ? 10 : 0)
            + (a.band.map { b in s.band.value.map { Names.sameBand(b, $0) } ?? false } == true ? 5 : 0)
    }

    private func facts(_ a: AnswerShow, _ s: SortedShow, _ m: inout Mark) {
        // A fact the app left out without asking counts as wrong once the show is marked sorted.
        if let band = a.band {
            if let v = s.band.value {
                if !m.accept(.band, band, a.bandAlso, { Names.sameBand($0, v) }) { m.add(.band, s.band.certainty > .unsure, "wanted \(band), got \(v)") }
                else if s.band.certainty == .unsure { m.add(.band, false, "right but unsure") }
            } else { m.add(.band, s.isSorted, "unknown") }
        } else if s.band.certainty > .unsure { m.add(.band, true, "not revealed, got \(s.band.value ?? "")") } else { m.admitted.insert(.band) }

        let full = a.date.flatMap(Names.date), known = full ?? a.partialDate.flatMap(Names.date)
        if let v = s.date.value, s.date.certainty > .unsure {
            if let known, v == known { if !known.isComplete { m.admitted.insert(.date) } }
            else if let known, Names.narrows(known, v) { m.add(.date, s.isSorted, "only \(v.text), wanted \(known.text)") }
            else { m.add(.date, true, "wanted \(known?.text ?? "unknown"), got \(v.text)") }
        } else if let full, full.isComplete {
            m.add(.date, s.isSorted, s.date.value == full ? "right but unsure" : "wanted \(full.text), got \(s.date.value?.text ?? "unknown")")
        } else { m.admitted.insert(.date) }
        if let day = a.day, s.showOfDay != day {
            if s.showOfDay == nil { m.add(.date, s.isSorted, "didn't say which show of the day") } else { m.add(.date, true, "wrong show of the day") }
        } else if a.day == nil, s.showOfDay != nil { m.add(.date, s.date.certainty > .unsure, "one show that day, called \(s.showOfDay!)") }

        place(a, s, &m)
    }

    private func place(_ a: AnswerShow, _ s: SortedShow, _ m: inout Mark) {
        let p = s.place.value ?? Place(), sure = s.place.certainty > .unsure
        if let c = p.city {
            if !m.accept(.venue, a.city, a.cityAlso, { Names.sameCity($0, c) }) {
                // A listed alternative shows the city can be known, so only silence or a listed one is right.
                if let city = a.city { m.add(.venue, sure, "wanted city \(city), got \(c)") }
                else if sure { m.add(.venue, true, "city not revealed, got \(c)") } else { m.admitted.insert(.venue) }
            }
        } else if a.city != nil { m.add(.venue, s.isSorted, "no city") } else if !sure || p.venue == nil { m.admitted.insert(.venue) }
        if let venue = a.venue {
            if let v = p.venue {
                if !m.accept(.venue, venue, a.venueAlso, { Names.sameVenue($0, v, city: a.city, region: a.region) }) { m.add(.venue, sure, "wanted \(venue), got \(v)") }
            } else { m.add(.venue, s.isSorted, "no venue") }
        } else if p.venue != nil, sure { m.add(.venue, true, "venue not revealed, got \(p.venue ?? "")") } else { m.admitted.insert(.venue) }
        // "Portland, ME" in the city box names the state as well as the region box does.
        let wrote = Names.region(a.region, a.city)
        var given = p
        given.region = Names.region(p.region, p.city)
        if wrote != nil || a.regionAlso != nil, !m.accept(.venue, wrote, a.regionAlso, { !Names.regionsConflict($0, given) }) {
            m.add(.venue, sure, "wanted \(wrote ?? "another region"), got \(p.region ?? p.country ?? "")")
        }
        if !sure, !m.admitted.contains(.venue) { m.add(.venue, false, "unsure") }
    }

    /// Whether `words` are the songs one after another, each in any one of its spellings.
    private static func spells(_ words: [String], _ songs: [[String]]) -> Bool {
        // How far in the songs so far can end: one spelling may be the start of another.
        var ends: Set<Int> = [0]
        for spellings in songs {
            let all = spellings.map(Names.songWords).filter { !$0.isEmpty }
            ends = Set(ends.flatMap { e in all.filter { words[e...].starts(with: $0) }.map { e + $0.count } })
        }
        return ends.contains(words.count)
    }

    /// A title with its songs run together, letters only. A file whose song has no name stands as a sign of its own.
    private static let noName = "\u{1}"
    private static func pieces(_ title: String) -> [String] { title.split { ">/;→".contains($0) }.map { Names.songWords(String($0)).joined() }.filter { !$0.isEmpty } }

    /// Every song there, in order, under one of its spellings. Talk may be missing on either side.
    private static func holdsAll(_ tracks: [SortedTrack], _ a: AnswerShow, _ tied: [String]?) -> Bool {
        // Where the sheet says which song is on which file, each file is held to its own.
        if let files = tied?.map(tidy), tracks.count > 1, files.count == a.songs?.count, Set(files) == Set(tracks.map(\.file)), Set(files).count == tracks.count {
            return tracks.allSatisfy { t in
                let mine = files.indices.filter { files[$0] == t.file }
                var part = a
                part.songs = mine.map { a.songs![$0] }
                part.notSongs = mine.indices.filter { a.notSongs?.contains(mine[$0]) == true }
                return holdsAll([t], part, nil)
            }
        }
        let talk = Set(a.notSongs ?? [])
        func given(talk isKept: Bool) -> String {
            tracks.map { t in t.title.value.map { $0.split { ">/;→".contains($0) }.map(String.init).filter { isKept || !Names.isOnlyTalk($0) }.flatMap(pieces).joined() } ?? noName }.joined()
        }
        return [true, false].contains { isKept in
            let have = Array(given(talk: isKept).utf8)
            var ends: Set<Int> = [0]
            for (i, song) in (a.songs ?? []).enumerated() {
                let all = song.map { s in ([s] + (a.songsAlso?[s] ?? [])).map { pieces($0).joined() }.filter { !$0.isEmpty } } ?? [noName]
                let isOptional = talk.contains(i) || song.map(Names.isOnlyTalk) == true
                ends = Set(ends.flatMap { e in all.filter { have[e...].starts(with: $0.utf8) }.map { e + $0.utf8.count } + (isOptional ? [e] : []) })
            }
            return ends.contains(have.count)
        }
    }

    private func songs(_ a: AnswerShow, _ s: SortedShow, untracked: Bool, tied: [String]?, _ m: inout Mark) {
        var tracks = s.tracks.enumerated().sorted { ($0.element.number, $0.offset) < ($1.element.number, $1.offset) }.map(\.element)
        guard let wanted = a.songs else {
            if let t = tracks.first(where: { $0.title.certainty > .unsure }) { m.add(.songs, true, "not revealed, got \(t.title.value ?? "")") } else { m.admitted.insert(.songs) }
            return
        }
        let settled = s.order > .unsure && tracks.allSatisfy { $0.title.certainty > .unsure }
            && !s.questions.contains { [.songs, .order, .grouping].contains($0.topic) }
        if wanted.count != tracks.count {
            // One long file may carry its whole list in its title instead of being split.
            let given = tracks.flatMap { $0.title.value.map(Names.songWords) ?? [] }, isSame = given == wanted.flatMap { $0.map(Names.songWords) ?? [] }
            if untracked, !wanted.contains(nil), tracks.allSatisfy({ $0.title.value != nil }), isSame || Self.spells(given, wanted.map { [$0!] + (a.songsAlso?[$0!] ?? []) }) {
                if !isSame { m.alternatives.insert(.songs) }
                if !settled { m.add(.songs, false, "right but unsure") }
                return
            }
            if fair, untracked, Self.holdsAll(tracks, a, tied) {
                let named = tracks.filter { $0.title.value != nil }
                if named.count < tracks.count { m.admitted.insert(.songs) }
                if s.order == .unsure || named.contains(where: { $0.title.certainty == .unsure }) { m.add(.songs, false, "right but unsure") }
                return
            }
            m.add(.songs, settled, "wanted \(wanted.count) songs, got \(tracks.count)")
            return
        }
        if fair {
            for (i, w) in wanted.enumerated() { if let w, let v = tracks[i].title.value, Names.words(v).joined() == Names.words(w).joined(), !Names.words(w).isEmpty { tracks[i].title.value = w } }
        }
        var isByFile = false
        // A show that asks about its order claims none: each title is held against the song on its own file, not the one at its place.
        if s.order == .unsure, let files = tied?.map(Self.tidy), Set(files).count == files.count, Set(files) == Set(tracks.map(\.file)), files.count == tracks.count {
            let at = Dictionary(uniqueKeysWithValues: files.enumerated().map { ($1, $0) })
            tracks.sort { at[$0.file]! < at[$1.file]! }
            isByFile = true
        }
        // A title the sheet lists as just as right stands for the one in `songs`.
        if let also = a.songsAlso {
            func fits(_ w: String?, _ v: String) -> Bool { w.flatMap { also[$0] }?.contains { Names.sameSong($0, v) } ?? false }
            for (i, w) in wanted.enumerated() {
                guard let v = tracks[i].title.value, w.map({ Names.sameSong($0, v) }) != true else { continue }
                let at = fits(w, v) ? w : wanted.contains { $0.map { Names.sameSong($0, v) } ?? false } ? nil : wanted.first { fits($0, v) } ?? nil
                if let at { tracks[i].title.value = at; m.alternatives.insert(.songs) }
            }
        }
        var wrong: [(String?, String)] = [], unsure = 0
        let talk = Set(a.notSongs ?? []), real = Set(wanted.enumerated().compactMap { talk.contains($0.offset) ? nil : $0.element.map(Names.song) })
        for (i, (w, t)) in zip(wanted, tracks).enumerated() {
            if talk.contains(i), let v = t.title.value, t.title.certainty > .unsure, !real.contains(Names.song(v)), w.map({ Names.sameSong($0, v) }) != true, Names.isTalk(v) {
                m.alternatives.insert(.songs)
                continue
            }
            guard let w else {
                if t.title.certainty > .unsure { wrong.append((nil, t.title.value ?? "")) } else { m.admitted.insert(.songs) }
                continue
            }
            if let v = t.title.value, Names.sameSong(w, v) { if t.title.certainty == .unsure { unsure += 1 } }
            else if t.title.certainty > .unsure { wrong.append((w, t.title.value ?? "")) }
            else { unsure += 1 }
        }
        if !wrong.isEmpty {
            let sameSongs = !isByFile && !wanted.contains(nil) && wanted.map { Names.song($0!) }.sorted() == tracks.map { Names.song($0.title.value ?? "") }.sorted()
            if sameSongs { m.add(.order, s.order > .unsure, "right songs, wrong order") }
            else { m.add(.songs, true, wrong.map { "wanted \($0.0 ?? "unknown"), got \($0.1)" }.joined(separator: "; ")) }
        }
        if unsure > 0 { m.add(.songs, false, "\(unsure) titles unsure") }
        if s.order == .unsure { m.add(.order, false, "order unsure") }

        if let files = tied?.map(Self.tidy), files.count == tracks.count, zip(files, tracks).contains(where: { $0 != $1.file }) {
            let on = Dictionary(zip(files, wanted).map { ($0, [$1]) }, uniquingKeysWith: +)
            let misnamed = tracks.contains { t in
                guard t.title.certainty > .unsure, let v = t.title.value, let names = on[t.file] else { return false }
                return !names.contains { $0.map { Names.sameSong($0, v) } ?? true }
            }
            if misnamed { m.add(.songs, true, "titles on the wrong files") } else { m.add(.order, s.order > .unsure, "files in the wrong order") }
        }
        for (x, y) in zip(tracks, tracks.dropFirst()) where x.file == y.file && tracks.contains(where: { $0.file == x.file && ($0.startSeconds ?? 0) > 0 }) {
            if (y.startSeconds ?? 0) <= x.startSeconds ?? 0 { m.add(.order, s.order > .unsure, "song starts out of order"); break }
        }
        if let starts = a.starts, starts.count == tracks.count, tracks.contains(where: { $0.startSeconds != nil }),
           zip(starts, tracks).contains(where: { abs($0 - ($1.startSeconds ?? 0)) > 5 }) {
            m.add(.songs, settled, "songs start at the wrong times")
        }
    }

    private func grouping(_ s: Int, _ own: Set<String>, neighbors: Set<Int>, _ m: inout Mark) {
        let show = app[s], hedged = !show.isSorted
        if !trackFiles[s].isSubset(of: own) { m.add(.grouping, !hedged, "holds files of something else") }
        // Shows sharing this folder have their own answers; anything else holding our files is a split.
        for other in app.indices where other != s && !trackFiles[other].isDisjoint(with: own) {
            if neighbors.contains(other) { continue }
            m.add(.grouping, !(hedged && !app[other].isSorted), "split in two")
            break
        }
        let putAway = Set(show.duplicates.flatMap(\.files))
        let left = own.subtracting(app.indices.reduce(into: Set<String>()) { $0.formUnion(trackFiles[$1]) }).subtracting(putAway)
        if !left.isEmpty {
            let elsewhere = left.subtracting(loose).filter { codec[$0] != nil }
            m.add(.grouping, !elsewhere.isEmpty || !hedged, elsewhere.isEmpty ? "\(left.count) files left loose or unread" : "\(elsewhere.count) files lost")
        }
    }

    private mutating func copies(_ copies: [Set<String>], own: Set<String>, _ s: Int, _ m: inout Mark) {
        let putAway = Set(app[s].duplicates.flatMap(\.files))
        for c in copies {
            if c.isSubset(of: putAway), !trackFiles.contains(where: { !$0.isDisjoint(with: c) }) { report.copiesFound += 1; continue }
            let rest = c.subtracting(putAway)
            let holders = app.indices.filter { !trackFiles[$0].isDisjoint(with: rest) }
            let asked = ([s] + holders).contains { app[$0].questions.contains { $0.topic == .duplicate } }
            m.add(.duplicate, !(asked || (holders.isEmpty && rest.isSubset(of: loose))), "missed a second copy")
        }
        let allowed = copies.reduce(own) { $0.union($1) }
        if !putAway.isSubset(of: allowed) { m.add(.duplicate, true, "put away files that are not a copy") }
        if !putAway.isDisjoint(with: trackFiles[s]) { m.add(.duplicate, true, "the same file is kept and put away") }
    }

    /// Asking about something the folder never says is right; asking about anything else is asking for help.
    private func question(_ q: Question, _ a: AnswerShow, _ m: inout Mark) {
        let open = switch q.topic {
        case .band: a.band == nil
        case .date: a.date == nil || a.date.flatMap(Names.date)?.isComplete == false
        case .venue: a.venue == nil || a.city == nil
        case .songs: a.songs == nil || a.songs!.contains(nil)
        case .order: a.songs == nil
        case .duplicate, .grouping: false
        }
        if open { m.admitted.insert(q.topic) } else { m.add(q.topic, false, "asked: \(q.text)") }
    }

    private func namesOutOfOrder(_ s: SortedShow) -> Bool {
        var last: [String: String] = [:]
        for t in s.tracks.sorted(by: { $0.number < $1.number }) {
            let cut = t.file.lastIndex(of: "/"), folder = cut.map { String(t.file[..<$0]) } ?? ""
            let name = String(cut.map { t.file[t.file.index(after: $0)...] } ?? t.file[...])
            if let before = last[folder], before != name, !Names.naturallyBefore(before, name) { return true }
            last[folder] = name
        }
        return false
    }
}

private extension AnswerShow {
    var isUnknown: Bool { band == nil && date == nil && partialDate == nil && venue == nil && city == nil && songs == nil }
}

/// When two spellings mean the same thing. Everything not listed here is a difference.
enum Names {
    // MARK: Words

    private static let folds: [Unicode.Scalar: String] = {
        var out: [Unicode.Scalar: String] = [:]
        for (base, marked) in [("a", "àáâãäåāăą"), ("c", "çćĉċč"), ("d", "ďđð"), ("e", "èéêëēĕėęě"), ("g", "ĝğġģ"), ("h", "ĥħ"), ("i", "ìíîïĩīĭįı"),
                               ("j", "ĵ"), ("k", "ķ"), ("l", "ĺļľŀł"), ("n", "ñńņňŉ"), ("o", "òóôõöøōŏő"), ("r", "ŕŗř"), ("s", "śŝşšș"), ("t", "ţťŧț"),
                               ("u", "ùúûüũūŭůűų"), ("w", "ŵ"), ("y", "ýÿŷ"), ("z", "źżž"), ("ss", "ß"), ("ae", "æ"), ("oe", "œ"), ("th", "þ")] {
            for u in marked.unicodeScalars { out[u] = base }
        }
        return out
    }()

    /// Lowercase words without accents or punctuation. Apostrophes vanish; other marks part words; "&" is "and".
    static func words(_ text: String) -> [String] {
        var out: [String] = [], word = ""
        func end() { if !word.isEmpty { out.append(word); word = "" } }
        for u in text.lowercased().unicodeScalars {
            switch u.value {
            case 0x30...0x39, 0x61...0x7A: word.unicodeScalars.append(u)
            case 0x27, 0x60, 0xB4, 0x2018, 0x2019, 0x02BC, 0x0300...0x036F: break
            case 0x26, 0x2B: end(); out.append("and")
            default:
                if let f = folds[u] { word += f } else if u.value > 0x7F, u.properties.isAlphabetic || u.properties.numericType != nil || (0x3040...0x30FF).contains(u.value) {
                    word.unicodeScalars.append(u)
                } else { end() }
            }
        }
        end()
        return out
    }

    // MARK: Songs

    private static let songWord = ["thru": "through", "drumz": "drums", "pt": "part", "w": "with", "mr": "mister", "vs": "versus", "n": "and", "st": "saint"]
    private static let songShort = [
        "gdtrfb": "goin down the road feelin bad", "nfa": "not fade away", "fotd": "friend of the devil", "omsn": "one more saturday night",
        "pitb": "playin in the band", "ikyr": "i know you rider", "fotm": "fire on the mountain", "sugar mag": "sugar magnolia", "rocknroll": "rock and roll"]

    static func songWords(_ title: String) -> [String] {
        // "Copper Wire > The Ferry" and "Copper Wire > Ferry": each song of a joined title may leave out its "The".
        let parts = title.split { ">/;→".contains($0) }.map { words(String($0)) }.filter { !$0.isEmpty }
        let all = parts.enumerated().flatMap { n, p in n > 0 && p.count > 1 && p[0] == "the" ? Array(p.dropFirst()) : p }
        var w = all.map { x -> String in
            // "Truckin'" and "Trucking".
            if x.count > 4, x.hasSuffix("ing") { return String(x.dropLast()) }
            return songWord[x] ?? x
        }
        // "Part II", "Pt. 2" and "Part Two".
        for i in w.indices.dropFirst() where w[i - 1] == "part" { w[i] = ["i": "1", "ii": "2", "iii": "3", "iv": "4", "one": "1", "two": "2", "three": "3", "four": "4"][w[i]] ?? w[i] }
        if w.count > 1, ["the", "a", "an"].contains(w[0]) { w.removeFirst() }
        return songShort[w.joined(separator: " ")].map { $0.split(separator: " ").map(String.init) } ?? w
    }

    /// Spaces don't count: "Good Lovin'" and "Goodlovin". A title of only symbols stands for itself.
    static func song(_ title: String) -> String {
        let w = songWords(title)
        return w.isEmpty ? "=" + TextDecoding.clean(title) : w.joined()
    }
    static func sameSong(_ a: String, _ b: String) -> Bool { song(a) == song(b) }

    private static let talk: Set = [
        "intro", "intros", "introduction", "introductions", "outro", "banter", "tuning", "talk", "talking", "crowd", "audience", "applause", "noise", "chatter", "announcement",
        "announcements", "announcer", "interview", "speech", "soundcheck", "intermission", "setbreak", "silence", "ansage", "countdown", "commentary", "dialogue", "monologue", "tune", "tuneup"]
    /// Wording that can't pass for a song. "Bertha" on a tuning track is a false song, whatever the sheet allows.
    static func isTalk(_ title: String) -> Bool { !talk.isDisjoint(with: words(title)) }

    /// "crowd noise", "tuning and banter": nothing else in it, unlike "Crowd Surfing".
    static func isOnlyTalk(_ title: String) -> Bool {
        isTalk(title) && words(title).allSatisfy { talk.contains($0) || ["and", "the", "a", "of", "with", "stage", "band", "between", "songs", "more"].contains($0) }
    }

    // MARK: Bands

    private static let bands = [
        "gd": "grateful dead", "jgb": "jerry garcia band", "dmb": "dave matthews band", "wsp": "widespread panic",
        "sci": "string cheese incident", "abb": "allman brothers band", "allman brothers": "allman brothers band", "ph": "phish",
        "um": "umphreys mcgee", "umphreys": "umphreys mcgee", "ymsb": "yonder mountain string band", "sts9": "sound tribe sector 9", "sound tribe sector nine": "sound tribe sector 9",
        "bob weir and ratdog": "ratdog", "phil and friends": "phil lesh and friends", "phil lesh and phriends": "phil lesh and friends",
        "dso": "dark star orchestra", "jrad": "joe russos almost dead", "mmw": "medeski martin and wood", "dead and co": "dead and company",
        "bruce springsteen and the e street band": "bruce springsteen", "kgatlw": "king gizzard and the lizard wizard", "king gizzard": "king gizzard and the lizard wizard",
        "tom petty and the heartbreakers": "tom petty", "nrps": "new riders of the purple sage", "dbt": "drive by truckers",
        "ratm": "rage against the machine", "rhcp": "red hot chili peppers", "nin": "nine inch nails", "mmj": "my morning jacket"]

    static func sameBand(_ a: String, _ b: String) -> Bool {
        func key(_ s: String) -> String {
            var w = words(s)
            if w.count > 1, w[0] == "the" { w.removeFirst() }
            if w.count > 1, w.last == "the" { w.removeLast() }
            let k = w.joined(separator: " ")
            return bands[k] ?? (k.isEmpty ? "=" + s : k)
        }
        let x = key(a), y = key(b)
        func isSame(_ x: String, _ y: String) -> Bool {
            // "Rat Dog" and "RatDog", but only when nothing else differs.
            x == y || x.split(separator: " ").joined() == y.split(separator: " ").joined()
        }
        // "Los Faros" and "Faros", but "La Sombra" isn't "El Sombra".
        func bare(_ k: String) -> String? {
            guard let i = k.firstIndex(of: " "), articles.contains(String(k[..<i])) else { return nil }
            return String(k[k.index(after: i)...])
        }
        return isSame(x, y) || bare(x).map { isSame($0, y) } == true || bare(y).map { isSame(x, $0) } == true
    }
    private static let articles: Set = ["el", "la", "los", "las", "le", "les", "die", "der", "das", "il", "gli", "os", "het"]

    // MARK: Dates

    /// "1977-05-08", "1977-05", "1977", "1977-05-??".
    static func date(_ text: String) -> ShowDate? {
        let p = text.split(separator: "-", omittingEmptySubsequences: false)
        guard (1...3).contains(p.count), p[0].count == 4, let y = RawTags.digits(p[0]) else { return nil }
        func part(_ i: Int, _ top: Int) -> Int?? {
            guard p.count > i, p[i] != "??" else { return .some(nil) }
            guard p[i].count == 2, let n = RawTags.digits(p[i]), (1...top).contains(n) else { return nil }
            return n
        }
        guard let m = part(1, 12), let d = part(2, 31), m != nil || d == nil else { return nil }
        return ShowDate(y, m, d)
    }

    /// `v` says less than `known` and nothing against it.
    static func narrows(_ known: ShowDate, _ v: ShowDate) -> Bool {
        v.year == known.year && (v.month == nil || v.month == known.month) && (v.day == nil || v.day == known.day)
    }

    // MARK: Places

    private static let cities = ["nyc": "new york", "new york city": "new york", "manhattan": "new york", "philly": "philadelphia", "la": "los angeles", "sf": "san francisco", "slc": "salt lake city", "washington dc": "washington", "washington d c": "washington"]

    /// "milano" → "milan", from the engine's own list of translations. Nicknames are kept elsewhere and don't count.
    private static let translations: [String: String] = {
        var out: [String: String] = [:]
        for row in townLanguageRows.split(whereSeparator: { $0 == "|" || $0 == "\n" }) {
            let p = row.split(separator: ",").map { words(String($0)).joined(separator: " ") }
            for n in p where !n.isEmpty { out[n] = p[0] }
        }
        return out
    }()

    static func sameCity(_ a: String, _ b: String) -> Bool {
        func key(_ s: String) -> String {
            let head = s.split(separator: ",").first.map(String.init) ?? s
            let plain = words(head).joined(separator: " ")
            // "Milano" on the tape, "Milan" on the sheet
            if let english = translations[plain] { return cities[english] ?? english }
            let k = words(head).map { ["st": "saint", "ft": "fort", "mt": "mount"][$0] ?? $0 }.joined(separator: " ")
            return cities[k] ?? k
        }
        let x = key(a)
        return !x.isEmpty && x == key(b)
    }

    private static let regions: [String: String] = {
        let list = "al alabama|ak alaska|az arizona|ar arkansas|ca california|co colorado|ct connecticut|de delaware|fl florida|ga georgia|hi hawaii|id idaho|il illinois|in indiana|ia iowa|ks kansas|ky kentucky|la louisiana|me maine|md maryland|ma massachusetts|mi michigan|mn minnesota|ms mississippi|mo missouri|mt montana|ne nebraska|nv nevada|nh new hampshire|nj new jersey|nm new mexico|ny new york|nc north carolina|nd north dakota|oh ohio|ok oklahoma|or oregon|pa pennsylvania|ri rhode island|sc south carolina|sd south dakota|tn tennessee|tx texas|ut utah|vt vermont|va virginia|wa washington|wv west virginia|wi wisconsin|wy wyoming|dc district of columbia|on ontario|qc quebec|bc british columbia|ab alberta|mb manitoba|sk saskatchewan|ns nova scotia|nb new brunswick|nl newfoundland and labrador|pe prince edward island|nsw new south wales|vic victoria|qld queensland|tas tasmania|act australian capital territory"
        var out: [String: String] = [:]
        for row in list.split(separator: "|") {
            let cut = row.firstIndex(of: " ")!, code = String(row[..<cut])
            out[code] = code; out[String(row[row.index(after: cut)...])] = code
        }
        out["d c"] = "dc"; out["pq"] = "qc"; out["western australia"] = "wa"
        return out
    }()
    private static let countries = [
        "uk": "uk", "united kingdom": "uk", "great britain": "uk", "england": "uk", "scotland": "uk", "wales": "uk", "holland": "netherlands", "the netherlands": "netherlands",
        "deutschland": "germany", "de": "germany", "usa": "us", "united states": "us", "united states of america": "us", "america": "us"]

    private static let elsewhere: Set = [
        "germany", "france", "netherlands", "belgium", "spain", "portugal", "italy", "switzerland", "austria", "denmark", "sweden", "norway", "finland", "iceland", "ireland", "poland",
        "czech republic", "hungary", "greece", "israel", "egypt", "jamaica", "mexico", "brazil", "argentina", "japan", "new zealand", "canada", "australia", "uk", "us"]
    /// Where a state or province code can be. "WA" is two places.
    private static func home(_ state: String) -> Set<String> {
        if state == "wa" { return ["us", "australia"] }
        if ["on", "qc", "bc", "ab", "mb", "sk", "ns", "nb", "nl", "pe"].contains(state) { return ["canada"] }
        return ["nsw", "vic", "qld", "tas", "act"].contains(state) ? ["australia"] : ["us"]
    }

    /// The region, or the state or country written after the city.
    static func region(_ region: String?, _ city: String?) -> String? {
        if let region, !region.isEmpty { return region }
        guard let city, let comma = city.firstIndex(of: ",") else { return nil }
        let tail = city[city.index(after: comma)...].split(separator: ",").first.map(String.init) ?? "", k = words(tail).joined(separator: " ")
        return regions[k] != nil || countries[k] != nil || elsewhere.contains(k) ? tail : nil
    }

    /// Only a contradiction counts. Leaving the region out, or writing it another way, does not.
    static func regionsConflict(_ wanted: String, _ place: Place) -> Bool {
        let w = words(wanted).joined(separator: " ")
        func country(_ s: String) -> String { countries[s] ?? s }
        if let state = regions[w] {
            let homes = home(state)
            if let r = place.region.map({ words($0).joined(separator: " ") }), !r.isEmpty {
                if let s = regions[r] { if s != state { return true } } else if !homes.contains(country(r)) { return true }
            }
            if let c = place.country.map({ words($0).joined(separator: " ") }), !c.isEmpty { return !homes.contains(country(c)) }
            return false
        }
        if let c = place.country.map({ words($0).joined(separator: " ") }), !c.isEmpty { return country(c) != country(w) }
        guard let r = place.region.map({ words($0).joined(separator: " ") }), !r.isEmpty else { return false }
        if countries[r] != nil || regions[r] != nil || elsewhere.contains(r) { return country(r) != country(w) }
        // "Bavaria" says nothing against "Germany".
        if countries[w] != nil || elsewhere.contains(w) { return false }
        return r != w
    }

    private static let venueWord = [
        "aud": "auditorium", "theatre": "theater", "thtr": "theater", "th": "theater", "ctr": "center", "cntr": "center", "centre": "center", "amph": "amphitheater",
        "amphitheatre": "amphitheater", "ampitheater": "amphitheater", "ampitheatre": "amphitheater", "colosseum": "coliseum", "gym": "gymnasium", "univ": "university", "u": "university",
        "coll": "college", "mem": "memorial", "pk": "park", "pav": "pavilion", "sq": "square", "hse": "house", "stad": "stadium", "st": "saint", "ft": "fort", "mt": "mount",
        "fieldhouse": "field house", "uc": "university california", "gardens": "garden", "studios": "studio", "vets": "veterans", "bldg": "building", "sf": "san francisco"]
    private static let kinds: Set = ["theater", "auditorium", "arena", "hall", "amphitheater", "center", "coliseum", "stadium", "ballroom", "club", "park", "pavilion", "garden",
                                     "gymnasium", "field", "house", "fairgrounds", "festival", "music", "opera", "lounge", "tavern", "bar", "room", "studio", "building"]
    /// Words often left out of a building's full name.
    private static let filler: Set = ["veterans", "memorial", "war", "civic", "municipal", "community"]
    private static let campus: Set = ["university", "college", "campus", "school", "institute"]
    private static let venues = ["msg": "madison square garden", "spac": "saratoga performing arts center", "cbgbs": "cbgb"]

    private static let bigCities = [
        "new york": "ny", "los angeles": "ca", "san francisco": "ca", "oakland": "ca", "berkeley": "ca", "san diego": "ca", "boston": "ma", "chicago": "il", "philadelphia": "pa",
        "pittsburgh": "pa", "denver": "co", "seattle": "wa", "atlanta": "ga", "miami": "fl", "dallas": "tx", "houston": "tx", "austin": "tx", "detroit": "mi", "cleveland": "oh",
        "cincinnati": "oh", "minneapolis": "mn", "milwaukee": "wi", "saint louis": "mo", "new orleans": "la", "nashville": "tn", "memphis": "tn", "baltimore": "md",
        "las vegas": "nv", "phoenix": "az", "salt lake city": "ut", "toronto": "on", "montreal": "qc"]

    private static func venueWords(_ s: String) -> [String] {
        let w = words(s).filter { !["the", "of", "at", "and", "in", "a"].contains($0) }
        let long = venues[w.joined(separator: " ")].map { $0.split(separator: " ").map(String.init) } ?? w
        return long.flatMap { (venueWord[$0] ?? $0).split(separator: " ").map(String.init) }
    }

    /// The same building, allowing abbreviations, a dropped "Theater", and an added campus, complex or town.
    /// "Fillmore East" and "Fillmore West" stay apart, and so does a bare city or university name.
    static func sameVenue(_ a: String, _ b: String, city: String?, region: String? = nil) -> Bool {
        let town = Set(venueWords(city ?? ""))
        func parts(_ s: String) -> [[String]] {
            var out: [String] = [""]
            var rest = Substring(s)
            while let c = rest.first {
                if ",();@/[]".contains(c) { out.append(""); rest.removeFirst(); continue }
                if let cut = [" - ", " – ", " — ", " at "].first(where: { rest.lowercased().hasPrefix($0) }) { out.append(""); rest.removeFirst(cut.count); continue }
                out[out.count - 1].append(c); rest.removeFirst()
            }
            let all = out.map(venueWords).filter { !$0.isEmpty }
            let named = all.filter { p in Set(p) != town && regions[p.joined(separator: " ")] == nil && countries[p.joined(separator: " ")] == nil }
            return named.isEmpty ? all : named
        }
        let whole = (venueWords(a), venueWords(b))
        guard !whole.0.isEmpty, !whole.1.isEmpty else { return false }
        if whole.0.joined() == whole.1.joined() { return true }
        let x = parts(a), y = parts(b)
        if x == y { return true }
        // "Orpheum Theatre, Los Angeles" is not the Orpheum in Boston, even with Boston in the city box.
        let state = region.flatMap { regions[words($0).joined(separator: " ")] } ?? bigCities[venueWords(city ?? "").joined(separator: " ")]
        if let state, y.dropFirst().contains(where: { p in !x.contains(p) && bigCities[p.joined(separator: " ")].map { $0 != state } == true }) { return false }
        func related(_ p: ArraySlice<[String]>, _ q: ArraySlice<[String]>) -> Bool {
            // With the town known, two halls of one name are told apart by it. Without it, the details must agree.
            if city != nil || p.isEmpty || q.isEmpty { return true }
            let plain = kinds.union(campus)
            return !Set(p.joined()).subtracting(plain).isDisjoint(with: Set(q.joined()).subtracting(plain))
        }
        for (i, p) in x.enumerated() where sameBuilding(p, y[0], town) && related(x[..<i] + x[(i + 1)...], y[1...]) { return true }
        for (i, q) in y.enumerated() where sameBuilding(x[0], q, town) && related(x[1...], y[..<i] + y[(i + 1)...]) { return true }
        return false
    }

    private static func sameBuilding(_ a: [String], _ b: [String], _ town: Set<String>) -> Bool {
        // "Hartford Civic Center" and "Civic Center", in Hartford. "New York State Theater" is no State Theater.
        func core(_ w: [String]) -> [String] {
            var s = w[...]
            while let f = s.first, town.contains(f) { s.removeFirst() }
            while let l = s.last, town.contains(l) { s.removeLast() }
            return s.first == "state" && s.count < w.count ? w : Array(s)
        }
        let p = core(a), q = core(b)
        if p == q, p.count > 1, !Set(p).isDisjoint(with: kinds) { return true }
        let (small, large) = a.count <= b.count ? (Set(a), Set(b)) : (Set(b), Set(a))
        let names = small.subtracting(kinds).subtracting(filler)
        // A shared university alone doesn't say which hall.
        let hasBuilding = small.isDisjoint(with: campus) || !small.isDisjoint(with: kinds)
        if a.joined() == b.joined() { return hasBuilding }
        guard hasBuilding, small.isSubset(of: large) else { return false }
        // What's left must still name a building, not just its town or university.
        guard !names.subtracting(town).subtracting(campus).isEmpty else { return false }
        let extra = large.subtracting(small)
        if !extra.isDisjoint(with: campus) {
            // The name must stand whole beside its campus: the State Theater isn't Penn State University's theater.
            let (s, l) = p.count <= q.count ? (p, q) : (q, p)
            return !s.isEmpty && l.indices.contains { l[$0...].starts(with: s) }
        }
        if extra.isSubset(of: filler) { return true }
        return small.isDisjoint(with: kinds) && extra.isSubset(of: kinds.union(filler))
    }

    // MARK: File names

    /// Digit runs compare as numbers, so "t2" comes before "t10".
    static func naturallyBefore(_ a: String, _ b: String) -> Bool {
        let x = Array(a.lowercased().utf8), y = Array(b.lowercased().utf8)
        func isDigit(_ c: UInt8) -> Bool { (48...57).contains(c) }
        var i = 0, j = 0
        while i < x.count, j < y.count {
            if isDigit(x[i]), isDigit(y[j]) {
                while i < x.count, x[i] == 48 { i += 1 }
                while j < y.count, y[j] == 48 { j += 1 }
                let m = x[i...].prefix(while: isDigit), n = y[j...].prefix(while: isDigit)
                if m.count != n.count { return m.count < n.count }
                if !m.elementsEqual(n) { return m.lexicographicallyPrecedes(n) }
                i += m.count; j += n.count
            } else if x[i] != y[j] { return x[i] < y[j] } else { i += 1; j += 1 }
        }
        return x.count - i < y.count - j
    }
}
