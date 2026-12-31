import Foundation
import ShowKit

enum ShelfSort: String, CaseIterable, Identifiable, Sendable {
    case band, date, venue
    var id: Self { self }
    var label: String {
        switch self {
        case .band: String(localized: "Band")
        case .date: String(localized: "Date")
        case .venue: String(localized: "Venue")
        }
    }
}

struct ShelfSection: Identifiable, Hashable {
    var id: String
    var title: String
    var shows: [ShelfShow]
}

/// How shows are laid out on the shelf. Unknown names and dates go last whichever way the shelf is sorted.
enum ShelfOrder {
    static func sections(_ shows: [ShelfShow], by sort: ShelfSort, newestFirst: Bool) -> [ShelfSection] {
        func key(_ item: ShelfShow) -> String? {
            switch sort {
            case .band: ShelfText.filled(item.show.band.value)
            case .date: item.show.date.value.map { String($0.year) }
            case .venue: ShelfText.filled(item.show.place.value?.venue)
            }
        }
        let unknown = switch sort {
        case .band: ShelfText.unknownBand
        case .date: ShelfText.unknownDate
        case .venue: ShelfText.unknownVenue
        }
        return Dictionary(grouping: shows, by: key)
            .sorted { a, b in
                guard let left = a.key else { return false }
                guard let right = b.key else { return true }
                if sort == .date { return newestFirst ? left > right : left < right }
                return left.localizedStandardCompare(right) == .orderedAscending
            }
            .map { name, members in
                ShelfSection(id: name ?? "", title: name ?? unknown, shows: members.sorted { precedes($0, $1, newestFirst: newestFirst) })
            }
    }

    static func precedes(_ a: ShelfShow, _ b: ShelfShow, newestFirst: Bool) -> Bool {
        switch (a.show.date.value, b.show.date.value) {
        case let (left?, right?) where left != right: return newestFirst ? left > right : left < right
        case (_?, nil): return true
        case (nil, _?): return false
        default:
            let left = (ShelfText.band(a.show), a.show.showOfDay ?? "", a.id), right = (ShelfText.band(b.show), b.show.showOfDay ?? "", b.id)
            return left < right
        }
    }

    enum Step { case left, right, up, down }

    /// Arrow keys in the grid. Rows restart at each heading, so up and down keep the column where they can.
    static func neighbor(of id: String?, step: Step, in sections: [[String]], columns: Int) -> String? {
        let columns = max(columns, 1)
        guard let id, let section = sections.firstIndex(where: { $0.contains(id) }), let place = sections[section].firstIndex(of: id)
        else { return sections.first { !$0.isEmpty }?.first }
        let flat = sections.flatMap(\.self), position = flat.firstIndex(of: id) ?? 0
        switch step {
        case .left: return position > 0 ? flat[position - 1] : id
        case .right: return position + 1 < flat.count ? flat[position + 1] : id
        case .down:
            let current = sections[section]
            if place + columns < current.count { return current[place + columns] }
            if place / columns < (current.count - 1) / columns { return current.last }
            guard let next = sections[(section + 1)...].first(where: { !$0.isEmpty }) else { return id }
            return next[min(place % columns, next.count - 1)]
        case .up:
            if place >= columns { return sections[section][place - columns] }
            guard let above = sections[..<section].last(where: { !$0.isEmpty }) else { return id }
            let lastRow = (above.count - 1) / columns * columns
            return above[min(lastRow + place % columns, above.count - 1)]
        }
    }
}
