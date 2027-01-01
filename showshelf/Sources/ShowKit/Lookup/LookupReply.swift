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
    /// One of several shows among the files, each file in exactly one.
    public struct Show: Sendable, Hashable, Codable {
        public var files: [Int], band: Fact?, date: Fact?, place: Location?
        /// "early" or "late", when that tells it from another show of the day.
        public var showOfDay: String?
        public init(files: [Int], band: Fact? = nil, date: Fact? = nil, place: Location? = nil, showOfDay: String? = nil) {
            self.files = files; self.band = band; self.date = date; self.place = place; self.showOfDay = showOfDay
        }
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
    /// Which files are whose, with `severalShows`. `band`, `date` and `place` above then hold for every file.
    public var shows: [Show]?
    public var allowance: Allowance?

    public init(band: Fact? = nil, date: Fact? = nil, place: Location? = nil, songs: [Song]? = nil, order: [Int]? = nil,
                contains: Contains = .oneShow, shows: [Show]? = nil, allowance: Allowance? = nil) {
        self.band = band; self.date = date; self.place = place; self.songs = songs; self.order = order
        self.contains = contains; self.shows = shows; self.allowance = allowance
    }
}
