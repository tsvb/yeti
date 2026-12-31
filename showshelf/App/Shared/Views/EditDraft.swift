import Foundation
import ShowKit

/// The edit sheet's working copy. Only what the listener changed is saved, so a later rescan can still
/// improve everything they left alone.
struct EditDraft: Equatable {
    struct Song: Identifiable, Equatable {
        /// The track number the engine gave it. Corrections are stored against this, not its place on screen.
        var id: Int
        var title: String
    }

    var band: String
    var year: String
    var month: Int?
    var day: Int?
    var venue: String, city: String, region: String, country: String
    var songs: [Song]
    /// Answered with "I don’t know". Emptying a field that had something in it means the same.
    var unknown: Set<ShowEdit.Field>

    init(show: SortedShow, saved: ShowEdit?) {
        band = show.band.value ?? ""
        year = show.date.value.map { String($0.year) } ?? ""
        month = show.date.value?.month
        day = show.date.value?.day
        venue = show.place.value?.venue ?? ""
        city = show.place.value?.city ?? ""
        region = show.place.value?.region ?? ""
        country = show.place.value?.country ?? ""
        unknown = saved?.unknown ?? []
        let order = saved?.order.flatMap { $0.count == show.tracks.count ? $0 : nil }
        songs = show.tracks.enumerated().map { index, track in
            Song(id: order?[index] ?? track.number, title: track.title.value ?? "")
        }
    }

    /// Nil when what is typed is not a date. An empty year means the date is unknown.
    var date: ShowDate?? {
        let typed = year.trimmingCharacters(in: .whitespaces)
        if typed.isEmpty { return .some(nil) }
        guard let number = Int(typed), (1900...2100).contains(number) else { return nil }
        return ShowDate(number, month, month == nil ? nil : day.map { min($0, Self.days(in: month, year: number)) })
    }

    /// Turning it on empties the field; turning it off brings back what was there.
    mutating func set(_ field: ShowEdit.Field, unknown isUnknown: Bool, original: EditDraft) {
        if isUnknown { unknown.insert(field) } else { unknown.remove(field) }
        switch field {
        case .band: band = isUnknown ? "" : original.band
        case .date: (year, month, day) = isUnknown ? ("", nil, nil) : (original.year, original.month, original.day)
        case .venue: venue = isUnknown ? "" : original.venue
        case .place: (venue, city, region, country) = isUnknown ? ("", "", "", "") : (original.venue, original.city, original.region, original.country)
        }
        if field == .place, isUnknown { unknown.remove(.venue) }
    }

    // MARK: Back to what was there before the online lookup

    mutating func putBack(_ date: ShowDate) {
        unknown.remove(.date)
        (year, month, day) = (String(date.year), date.month, date.day)
    }

    mutating func putBack(_ place: Place) {
        unknown.subtract([.place, .venue])
        (venue, city, region, country) = (place.venue ?? "", place.city ?? "", place.region ?? "", place.country ?? "")
    }

    func isAt(_ place: Place) -> Bool { [venue, city, region, country] == [place.venue ?? "", place.city ?? "", place.region ?? "", place.country ?? ""] }

    /// By the engine's own track numbers, so songs moved meanwhile keep their titles.
    mutating func putBack(_ titles: [Int: String]) {
        for index in songs.indices { if let title = titles[songs[index].id] { songs[index].title = title } }
    }

    func differs(from titles: [Int: String]) -> Bool { songs.contains { song in titles[song.id].map { $0 != song.title } ?? false } }

    static func days(in month: Int?, year: Int?) -> Int {
        switch month {
        case 2: year.map { $0 % 4 == 0 && ($0 % 100 != 0 || $0 % 400 == 0) } ?? true ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    var isValid: Bool { date != nil }

    /// The saved corrections plus what changed since `original`.
    func edit(from original: EditDraft, saved: ShowEdit?) -> ShowEdit {
        var edit = saved ?? ShowEdit()
        var nobodyKnows = unknown
        if band != original.band {
            edit.band = ShelfText.filled(band)
            if edit.band == nil { nobodyKnows.insert(.band) }
        }
        if let new = date, new != original.date {
            edit.date = new
            if new == nil { nobodyKnows.insert(.date) }
        }
        let place = Place(venue: ShelfText.filled(venue), city: ShelfText.filled(city), region: ShelfText.filled(region), country: ShelfText.filled(country))
        if [venue, city, region, country] != [original.venue, original.city, original.region, original.country] {
            if place == Place() {
                edit.place = nil
                nobodyKnows.insert(.place)
            } else if [city, region, country] == [original.city, original.region, original.country], place.venue == nil {
                // Only the venue was taken away, so a later scan may still improve the rest.
                edit.place?.venue = nil
                nobodyKnows.insert(.venue)
            } else {
                edit.place = place
            }
        }
        // "I don’t know" may be chosen for a field that was empty already.
        if nobodyKnows.contains(.band) { edit.band = nil }
        if nobodyKnows.contains(.date) { edit.date = nil }
        if nobodyKnows.contains(.place) { edit.place = nil; nobodyKnows.remove(.venue) }
        edit.unknown = nobodyKnows.isEmpty ? nil : nobodyKnows
        let before = Dictionary(original.songs.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        for song in songs where song.title != before[song.id] { edit.titles[song.id] = ShelfText.filled(song.title) }
        if songs.map(\.id) != original.songs.map(\.id) { edit.order = songs.map(\.id) }
        return edit
    }
}
