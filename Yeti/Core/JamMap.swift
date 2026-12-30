import Foundation

// Goose Index's jam maps: where, in seconds, the band leaves a song's written
// form, measured from an audience recording of the same night. Everything here
// is pure (decoding, matching, the length gate, the landing time) and compiled
// into YetiTests; `JamMapStore` does the asking and the caching.
//
// A map only ever adds one button. Every "don't know" below is a nil, and a
// nil means no button.

/// Where a queued track sits in its show — what it takes to find its map and
/// to tell two plays of one song apart. Captured when the queue is built, since
/// the queue itself may hold a single track of the show.
struct ShowSlot: Codable, Hashable, Sendable {
    /// "yyyy-MM-dd".
    var date: String
    /// The nugs set number of every play of this title in the show, in
    /// performance order. One entry for nearly every song.
    var playSets: [Int]
    /// Which of those plays this track is.
    var play: Int

    var setNum: Int? { playSets.indices.contains(play) ? playSets[play] : nil }

    /// One slot per track, lined up with `tracks`. All nil without a date (a
    /// studio release).
    static func slots(date: String?, tracks: [TrackEntry]) -> [ShowSlot?] {
        guard let date else { return tracks.map { _ in nil } }
        let titles = tracks.map { DeepLinkMatch.normalize($0.title) }
        return tracks.indices.map { i in
            let plays = tracks.indices.filter { titles[$0] == titles[i] }
            return ShowSlot(date: date, playSets: plays.map { tracks[$0].setNum },
                            play: plays.firstIndex(of: i) ?? 0)
        }
    }
}

/// One measured jam. Only the fields the button needs; the endpoint sends more.
struct JamMap: Decodable, Equatable, Sendable {
    var song: String
    /// The setlist's name for the set: "1", "2", "3", "e", "e2".
    var set: String?
    /// Place in the whole show's running order.
    var position: Int?
    /// Which show of the date, when a band played two.
    var order: Int?
    /// Length of the song on the audience recording.
    var durationSec: Double
    var jamStartSec: Double
    /// The early end of the start's likely range.
    var low: Double
    var confidence: Double

    /// Below this the start is withheld. The endpoint already filters; this is
    /// the same rule held on our side.
    static let confidenceFloor = 0.5

    private var isUsable: Bool {
        confidence >= Self.confidenceFloor
            && low >= 0 && low <= jamStartSec && jamStartSec < durationSec
    }

    /// The usable maps in an endpoint answer. A malformed entry is dropped on
    /// its own; a malformed answer, or one for another date, is no maps.
    static func maps(from data: Data, date: String) -> [JamMap] {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.date == date else { return [] }
        return payload.maps.compactMap(\.map).filter(\.isUsable)
    }

    private struct Payload: Decodable {
        let date: String
        let maps: [Entry]
    }

    private struct Entry: Decodable {
        let map: JamMap?
        init(from decoder: Decoder) throws { map = try? JamMap(from: decoder) }
    }
}

/// Which map, if any, belongs to the track that is playing.
enum JamMatch {
    /// A tape's track boundaries aren't the stream's. A time crosses from one
    /// to the other only when the two lengths agree this closely (seconds).
    static let lengthTolerance: Double = 12

    /// Goose Index covers one band; nobody else's shows are asked about.
    static func covers(artist: String?) -> Bool {
        artist.map(DeepLinkMatch.normalize) == "goose"
    }

    /// Where the button lands, in seconds into the stream's track, or nil for
    /// no button. It is the EARLY end of the likely range: a few seconds early
    /// still hears the turn, late misses it.
    static func landing(artist: String?, title: String?, slot: ShowSlot?,
                        duration: Double, maps: [JamMap]) -> Double? {
        guard covers(artist: artist), let title, let slot, duration > 0,
              let map = Self.map(title: title, slot: slot, in: maps),
              abs(duration - map.durationSec) <= lengthTolerance,
              map.low < duration
        else { return nil }
        return map.low
    }

    /// The one map for this track, among its date's maps. Titles decide, with
    /// `DeepLinkMatch`'s normalizing and precedence (equal, then containing);
    /// set, position and order only separate repeats, which Goose plays often.
    /// Maps are missing for plays whose start was withheld, so one map and two
    /// plays is NOT a match by default.
    static func map(title: String, slot: ShowSlot, in maps: [JamMap]) -> JamMap? {
        let target = DeepLinkMatch.normalize(title)
        guard !target.isEmpty else { return nil }

        let sameSong = maps.filter { DeepLinkMatch.normalize($0.song) == target }
        guard !sameSong.isEmpty else {
            // Titles that only contain each other: take it when there is
            // nothing to choose between.
            let close = maps.filter { contains(DeepLinkMatch.normalize($0.song), target) }
            return close.count == 1 && slot.playSets.count == 1 ? close.first : nil
        }

        // Two shows that day: nugs doesn't say which one this is, so neither a
        // lone map nor the running order is enough by itself.
        let oneShow = maps.allSatisfy { ($0.order ?? 1) == 1 }
        if oneShow, sameSong.count == slot.playSets.count {
            if sameSong.count == 1 { return sameSong[0] }
            // Every play is mapped: pair them off in running order.
            let positions = sameSong.compactMap(\.position)
            if Set(positions).count == sameSong.count, sameSong.indices.contains(slot.play) {
                return sameSong.sorted { ($0.position ?? 0) < ($1.position ?? 0) }[slot.play]
            }
        }

        // Otherwise the set has to settle it: one play and one map in it.
        guard let set = slot.setNum, slot.playSets.filter({ $0 == set }).count == 1 else { return nil }
        let sameSet = sameSong.filter { nugsSet($0.set) == set }
        return sameSet.count == 1 ? sameSet.first : nil
    }

    /// The setlist's set name as nugs's `setNum` (see `TrackEntry.setLabel`):
    /// sets are 1–3 and encores start at 4. nil for anything nugs can't express.
    static func nugsSet(_ name: String?) -> Int? {
        switch name?.lowercased() {
        case "1": return 1
        case "2": return 2
        case "3": return 3
        case "e", "e1": return 4
        case "e2": return 5
        default: return nil
        }
    }

    /// Whole-word containment either way, for names of four characters up.
    private static func contains(_ a: String, _ b: String) -> Bool {
        guard min(a.count, b.count) >= 4 else { return false }
        return " \(a) ".contains(" \(b) ") || " \(b) ".contains(" \(a) ")
    }
}

/// The app's one request to Goose Index. Everything in it is the show's date
/// and the app's own name: no account, no track, no identifier, no cookies.
enum JamMapRequest {
    static func make(date: String, version: String) -> URLRequest? {
        guard date.range(of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z"#, options: .regularExpression) != nil,
              let url = URL(string: "https://www.gooseindex.com/api/jam-maps/\(date)")
        else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // URLSession fills these in from the device otherwise: the listener's
        // languages, and the OS build in the default user agent.
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        request.setValue(NugsIdentity.honestUserAgent(version: version, platform: ""),
                         forHTTPHeaderField: "User-Agent")
        return request
    }
}
