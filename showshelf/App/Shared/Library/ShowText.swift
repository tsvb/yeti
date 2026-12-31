import Foundation
import ShowKit

/// Dates and places in words, in the listener's own language and order.
enum ShowText {
    static func date(_ date: ShowDate, locale: Locale = .current) -> String {
        guard let month = date.month, (1...12).contains(month) else { return "\(date.year)" }
        var calendar = Calendar(identifier: .gregorian)
        // A show has no time zone. Noon in a fixed one keeps the day from sliding.
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        guard let instant = calendar.date(from: DateComponents(year: date.year, month: month, day: date.day ?? 1, hour: 12)) else { return date.text }
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year().month(.wide)
        if date.day != nil { style = style.day() }
        return instant.formatted(style)
    }

    static func place(_ place: Place) -> String {
        [place.venue, place.city, place.region ?? place.country].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// "May 8, 1977 · Barton Hall, Ithaca, NY"
    static func line(_ show: SortedShow, locale: Locale = .current) -> String {
        [show.date.value.map { date($0, locale: locale) }, show.place.value.map(place)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
