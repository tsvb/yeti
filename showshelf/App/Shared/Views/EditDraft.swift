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

    init(show: SortedShow, saved: ShowEdit?) {
        band = show.band.value ?? ""
        year = show.date.value.map { String($0.year) } ?? ""
        month = show.date.value?.month
        day = show.date.value?.day
        venue = show.place.value?.venue ?? ""
        city = show.place.value?.city ?? ""
        region = show.place.value?.region ?? ""
        country = show.place.value?.country ?? ""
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
        if band != original.band { edit.band = ShelfText.filled(band) }
        if let new = date, new != original.date { edit.date = new }
        if [venue, city, region, country] != [original.venue, original.city, original.region, original.country] {
            edit.place = Place(venue: ShelfText.filled(venue), city: ShelfText.filled(city),
                               region: ShelfText.filled(region), country: ShelfText.filled(country))
        }
        let before = Dictionary(original.songs.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        for song in songs where song.title != before[song.id] { edit.titles[song.id] = ShelfText.filled(song.title) }
        if songs.map(\.id) != original.songs.map(\.id) { edit.order = songs.map(\.id) }
        return edit
    }
}
