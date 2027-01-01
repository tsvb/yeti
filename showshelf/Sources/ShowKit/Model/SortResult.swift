public enum Certainty: Int, Sendable, Hashable, Codable, Comparable {
    case unsure = 0, likely = 1, sure = 2
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

/// A value with how sure we are and why. `value == nil` means unknown, and is always `.unsure`.
public struct Finding<Value: Sendable & Hashable & Codable>: Sendable, Hashable, Codable {
    public var value: Value?
    public var certainty: Certainty
    /// Plain words for the listener: "text file", "folder name", "tags on 21 of 23 files".
    public var evidence: [String]
    public init(_ value: Value?, _ certainty: Certainty, evidence: [String] = []) {
        self.value = value; self.certainty = value == nil ? .unsure : certainty; self.evidence = evidence
    }
    public static var unknown: Self { .init(nil, .unsure) }
}

/// A calendar date, possibly partial ("1984-??-??"). Never a `Date`: a show has no time zone.
public struct ShowDate: Sendable, Hashable, Codable, Comparable {
    public var year: Int, month: Int?, day: Int?
    public init(_ year: Int, _ month: Int? = nil, _ day: Int? = nil) { self.year = year; self.month = month; self.day = day }
    public var isComplete: Bool { month != nil && day != nil }
    /// "1977-05-08", with "??" for unknown parts.
    public var text: String {
        func two(_ n: Int?) -> String { n.map { $0 < 10 ? "0\($0)" : "\($0)" } ?? "??" }
        return "\(year)-\(two(month))-\(two(day))"
    }
    public static func < (a: Self, b: Self) -> Bool {
        (a.year, a.month ?? 0, a.day ?? 0) < (b.year, b.month ?? 0, b.day ?? 0)
    }
}

public struct Place: Sendable, Hashable, Codable {
    public var venue: String?, city: String?, region: String?, country: String?
    public init(venue: String? = nil, city: String? = nil, region: String? = nil, country: String? = nil) {
        self.venue = venue; self.city = city; self.region = region; self.country = country
    }
}

public enum SetName: Sendable, Hashable, Codable {
    case soundcheck, set(Int), encore(Int)
}

public struct SortedTrack: Sendable, Hashable, Codable {
    /// 1-based position in the show.
    public var number: Int
    public var set: SetName?
    public var title: Finding<String>
    /// Runs into the next song (">" or "->").
    public var segue: Bool
    /// Path of the file to play.
    public var file: String
    /// When one file holds several songs, where this one starts and how long it is. nil = whole file.
    public var startSeconds: Double?
    public var seconds: Double?
    /// "with Branford Marsalis", "tease", "tape flip": anything after the title that isn't the title.
    public var note: String?
    public init(number: Int, set: SetName? = nil, title: Finding<String>, segue: Bool = false, file: String,
                startSeconds: Double? = nil, seconds: Double? = nil, note: String? = nil) {
        self.number = number; self.set = set; self.title = title; self.segue = segue; self.file = file
        self.startSeconds = startSeconds; self.seconds = seconds; self.note = note
    }
}

public enum SourceKind: String, Sendable, Hashable, Codable { case soundboard, audience, matrix, broadcast, official, unknown }

public struct SourceInfo: Sendable, Hashable, Codable {
    public var kind: SourceKind = .unknown
    public var taper: String?, lineage: String?
    /// Trading-community id found in a folder name or text file, digits only.
    public var shnid: String?
    public init() {}
}

/// Something only a person can settle, in plain words.
public struct Question: Sendable, Hashable, Codable {
    public enum Topic: String, Sendable, Hashable, Codable { case band, date, venue, songs, order, duplicate, grouping }
    public var topic: Topic
    public var text: String
    /// Suggested answers, best first. May be empty.
    public var choices: [String]
    public init(_ topic: Topic, _ text: String, choices: [String] = []) { self.topic = topic; self.text = text; self.choices = choices }
}

/// A second copy of the SAME recording (same source), left out of the shelf. Not another taper's tape of the night.
public struct DuplicateCopy: Sendable, Hashable, Codable {
    public enum Match: String, Sendable, Hashable, Codable { case identicalAudio, sameRecordingOtherFormat, partialCopy }
    public var folder: String
    public var files: [String]
    public var match: Match
    public var reason: String
    public init(folder: String, files: [String], match: Match, reason: String) {
        self.folder = folder; self.files = files; self.match = match; self.reason = reason
    }
}

/// What a show was made of, or made from, so that the listener can undo it.
public struct ShowOrigin: Sendable, Hashable, Codable {
    public enum Kind: String, Sendable, Hashable, Codable { case joined, divided }
    public var kind: Kind
    /// Audio paths. Joined: the parts that are one show now. Divided: every show that came of the whole, this one among them.
    public var parts: [[String]]
    public init(_ kind: Kind, parts: [[String]]) { self.kind = kind; self.parts = parts }
}

public struct SortedShow: Sendable, Hashable, Codable, Identifiable {
    /// Stable for the same files: derived from audio hashes, or paths and sizes without them.
    public var id: String
    public var band: Finding<String>
    public var date: Finding<ShowDate>
    /// "early" / "late" when one date holds two shows.
    public var showOfDay: String?
    public var place: Finding<Place>
    public var tracks: [SortedTrack]
    /// Certainty of the running order as a whole.
    public var order: Certainty
    public var source: SourceInfo
    /// Folders this copy came from (a show may span "CD1"/"CD2").
    public var folders: [String]
    public var textFile: String?
    public var artwork: String?
    public var duplicates: [DuplicateCopy]
    /// Ids of other recordings (another taper, SBD vs AUD) of the same performance. All are kept.
    public var otherSources: [String]
    public var questions: [Question]
    /// Set when several folders or runs of files became this show, or when it came out of a folder with others.
    public var origin: ShowOrigin?

    /// Sorted without help. See docs/DESIGN.md.
    public var isSorted: Bool {
        questions.isEmpty && band.certainty > .unsure && date.certainty > .unsure && place.certainty > .unsure
            && order > .unsure && !tracks.isEmpty && tracks.allSatisfy { $0.title.certainty > .unsure }
    }
    public init(id: String, band: Finding<String>, date: Finding<ShowDate>, showOfDay: String? = nil, place: Finding<Place>,
                tracks: [SortedTrack], order: Certainty, source: SourceInfo = .init(), folders: [String],
                textFile: String? = nil, artwork: String? = nil, duplicates: [DuplicateCopy] = [],
                otherSources: [String] = [], questions: [Question] = [], origin: ShowOrigin? = nil) {
        self.id = id; self.band = band; self.date = date; self.showOfDay = showOfDay; self.place = place
        self.tracks = tracks; self.order = order; self.source = source; self.folders = folders
        self.textFile = textFile; self.artwork = artwork; self.duplicates = duplicates
        self.otherSources = otherSources; self.questions = questions; self.origin = origin
    }
}

public struct SortResult: Sendable, Hashable, Codable {
    public var shows: [SortedShow]
    /// Audio that belongs to no show we can name (studio albums, stray files). Shown, never hidden.
    public var loose: [String]
    public init(shows: [SortedShow] = [], loose: [String] = []) { self.shows = shows; self.loose = loose }
}
