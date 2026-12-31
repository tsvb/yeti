import Foundation
import ShowKit

/// A folder the listener added. Files inside it are only ever read.
struct LibraryFolder: Identifiable, Hashable, Codable, Sendable {
    var id = UUID()
    var name: String
    var bookmark: Data
    /// True for the app's own container (shows copied to this device).
    var isAppOwned = false
}

/// A show on the shelf: the engine's answer plus the listener's corrections, already applied.
///
/// `show.tracks` is in the order to display and play, numbered from 1. `ShowEdit` speaks of the engine's own
/// numbers instead: once a show is reordered, `edit(for:).order[i]` is the engine's number for `show.tracks[i]`.
struct ShelfShow: Identifiable, Hashable, Sendable {
    var id: String { show.id }
    var folderID: UUID
    var show: SortedShow
    var isEdited: Bool
    var addedAt: Date
    var isFavorite: Bool
    /// False when the drive or folder is not reachable right now.
    var isAvailable: Bool
    /// The listener said "yes, this is right".
    var isConfirmed = false
    /// The online lookup has answered about these files.
    var isLookedUp = false
    /// What the online lookup put something else in place of, so the listener can put it back.
    var replaced: ReplacedFacts?

    var isSettled: Bool { show.isSorted || isConfirmed }
}

/// The sorter's own values where the online lookup's took their place. Never empty: nil then.
struct ReplacedFacts: Hashable, Sendable {
    var band: String?, date: ShowDate?, place: Place?
    /// Track number to title, only those that differ.
    var titles: [Int: String] = [:]

    init?(before: SortedShow, after: SortedShow) {
        for change in Lookup.alternatives(before: before, after: after) {
            switch change.topic {
            case .band: band = before.band.value
            case .date: date = before.date.value
            case .venue: place = before.place.value
            case .songs:
                let now = Dictionary(after.tracks.map { ($0.number, $0.title.value) }, uniquingKeysWith: { first, _ in first })
                for track in before.tracks { if let title = track.title.value, now[track.number] != title { titles[track.number] = title } }
            case .order, .duplicate, .grouping: break
            }
        }
        if isEmpty { return nil }
    }

    init(band: String) { self.band = band }

    private var isEmpty: Bool { band == nil && date == nil && place == nil && titles.isEmpty }

    /// What the listener has not settled already.
    func left(by edit: ShowEdit) -> ReplacedFacts? {
        if edit.isConfirmed { return nil }
        var left = self
        let unknown = edit.unknown ?? []
        if edit.band != nil || unknown.contains(.band) { left.band = nil }
        if edit.date != nil || unknown.contains(.date) { left.date = nil }
        if edit.place != nil || !unknown.isDisjoint(with: [.place, .venue]) { left.place = nil }
        if !edit.titles.isEmpty { left.titles = [:] }
        return left.isEmpty ? nil : left
    }
}

/// The listener's corrections, kept apart from the engine's answer so a rescan never loses them. nil = unchanged.
struct ShowEdit: Codable, Hashable, Sendable {
    var band: String?, date: ShowDate?, place: Place?
    /// Track number to title.
    var titles: [Int: String] = [:]
    /// New running order, as original track numbers.
    var order: [Int]?
    /// "Yes, this is right": settles open questions without changing anything.
    var isConfirmed = false
    /// What the listener says nobody knows. It empties the field and answers its question, whatever a later scan finds.
    /// nil, never empty, when there is none; corrections saved before this existed don't have it.
    var unknown: Set<Field>?
    enum Field: String, Codable, Sendable { case band, date, place, venue }

    var isEmpty: Bool { self == ShowEdit() }
}

/// An audio file that belongs to no show.
struct LooseFile: Hashable, Sendable, Identifiable {
    var folderID: UUID
    var path: String
    var id: String { "\(folderID.uuidString)/\(path)" }
}

/// What a scan could not read, so the interface can say so. Paths are relative to the folder.
struct ScanReport: Codable, Hashable, Sendable {
    /// Still in iCloud (or another cloud drive). Never fetched without asking.
    var notDownloaded: [String] = []
    var unreadable: [String] = []
}

enum LibraryError: LocalizedError, Equatable {
    case cannotOpen(String), alreadyAdded(String), notConnected(String), unknownShow

    var errorDescription: String? {
        switch self {
        case .cannotOpen(let name): "“\(name)” couldn’t be opened."
        case .alreadyAdded(let name): "“\(name)” is already on the shelf."
        case .notConnected(let name): "“\(name)” isn’t available right now. Connect the drive and try again."
        case .unknownShow: "This show is no longer on the shelf."
        }
    }
}
