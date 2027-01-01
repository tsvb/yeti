import Foundation
import ShowKit

/// Everything the screens print about a show, in one place so it reads the same everywhere.
/// An unknown value is always said to be unknown.
enum ShelfText {
    static var unknownBand: String { String(localized: "Band unknown") }
    static var unknownDate: String { String(localized: "Date unknown") }
    static var unknownVenue: String { String(localized: "Venue unknown") }
    static var unknownTitle: String { String(localized: "Title unknown") }

    static func band(_ show: SortedShow) -> String { filled(show.band.value) ?? unknownBand }
    static func venue(_ show: SortedShow) -> String { filled(show.place.value?.venue) ?? unknownVenue }
    static func title(_ track: SortedTrack) -> String { filled(track.title.value) ?? unknownTitle }

    /// "Ithaca, NY". Nil when nothing is known, so callers can leave it out or say so.
    static func city(_ place: Place?) -> String? {
        let parts = [place?.city, place?.region, place?.country].compactMap(filled)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// "1977-05-08", the way tapes are labeled. Always ten characters, so dates line up down the shelf.
    static func spine(_ date: ShowDate?) -> String { date?.text ?? "????-??-??" }

    /// "May 8, 1977", "May 1977", "1977". Read aloud, and used wherever there is room.
    static func longDate(_ date: ShowDate?, locale: Locale = .current) -> String {
        guard let date else { return unknownDate }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard let month = date.month,
              let instant = calendar.date(from: DateComponents(year: date.year, month: month, day: date.day ?? 1))
        else { return String(date.year) }
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).year().month(.wide)
        if date.day != nil { style = style.day() }
        return instant.formatted(style)
    }

    /// "7:41" or "1:02:03". "–:––" when the length is not known.
    static func clock(_ seconds: Double?) -> String {
        guard let seconds, seconds.isFinite, seconds >= 0 else { return "–:––" }
        let total = Int(seconds.rounded(.down)), minutes = total / 60 % 60, rest = total % 60
        let tail = rest < 10 ? "0\(rest)" : "\(rest)"
        return total >= 3600 ? "\(total / 3600):\(minutes < 10 ? "0" : "")\(minutes):\(tail)" : "\(minutes):\(tail)"
    }

    /// "2 hr, 41 min". Nil unless every song's length is known: a partial total would be wrong.
    static func length(_ show: SortedShow) -> String? {
        guard let total = seconds(show) else { return nil }
        let style = Duration.UnitsFormatStyle(allowedUnits: total >= 60 ? [.hours, .minutes] : [.seconds], width: .abbreviated)
        return Duration.seconds(total).formatted(style)
    }

    static func seconds(_ show: SortedShow) -> Double? {
        let known = show.tracks.compactMap(\.seconds)
        return known.isEmpty || known.count < show.tracks.count ? nil : known.reduce(0, +)
    }

    /// "4 minutes, 5 seconds", for VoiceOver.
    static func spokenTime(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "" }
        return Duration.seconds(seconds.rounded(.down)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }

    static func source(_ kind: SourceKind) -> String {
        switch kind {
        case .soundboard: String(localized: "Soundboard")
        case .audience: String(localized: "Audience")
        case .matrix: String(localized: "Matrix")
        case .broadcast: String(localized: "Broadcast")
        case .official: String(localized: "Official release")
        case .unknown: String(localized: "Source unknown")
        }
    }

    static func showOfDay(_ word: String?) -> String? {
        switch word {
        case "early": String(localized: "Early show")
        case "late": String(localized: "Late show")
        case let other: filled(other)
        }
    }

    static func setName(_ set: SetName?, onlyEncore: Bool = true) -> String {
        switch set {
        case .soundcheck: String(localized: "Soundcheck")
        case .set(let n): String(localized: "Set \(n)")
        case .encore(let n): onlyEncore ? String(localized: "Encore") : String(localized: "Encore \(n)")
        case nil: String(localized: "Songs")
        }
    }

    /// The one thing that can be done about a show made of several, or cut from one.
    static func regroup(_ origin: ShowOrigin) -> String {
        origin.kind == .joined ? String(localized: "Separate into \(origin.parts.count) Shows") : String(localized: "Put Back as One Show")
    }

    /// A set of a show, in running order.
    struct TrackGroup: Identifiable, Hashable {
        var id: Int
        var title: String
        var tracks: [SortedTrack]
    }

    /// Splits where the set changes, so the running order is never rearranged to suit the headings.
    static func groups(_ tracks: [SortedTrack]) -> [TrackGroup] {
        let encores = Set(tracks.compactMap { track -> Int? in if case .encore(let n) = track.set { n } else { nil } })
        var groups: [TrackGroup] = []
        var last: SetName??
        for track in tracks {
            if let last, last == track.set {
                groups[groups.count - 1].tracks.append(track)
            } else {
                groups.append(TrackGroup(id: groups.count, title: setName(track.set, onlyEncore: encores.count < 2), tracks: [track]))
            }
            last = .some(track.set)
        }
        return groups
    }

    /// The whole show in one breath, for VoiceOver.
    static func spoken(_ show: SortedShow) -> String {
        [band(show), longDate(show.date.value), showOfDay(show.showOfDay), venue(show), city(show.place.value)]
            .compactMap(\.self).joined(separator: ", ")
    }

    static func filled(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}
