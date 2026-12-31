import Foundation
import Observation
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
struct ShelfShow: Identifiable, Hashable, Sendable {
    var id: String { show.id }
    var folderID: UUID
    var show: SortedShow
    var isEdited: Bool
    var addedAt: Date
    var isFavorite: Bool
    /// False when the drive or folder is not reachable right now.
    var isAvailable: Bool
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
}

/// STUB: the shape the interface builds against. The library work replaces the body, not the signatures.
@MainActor @Observable
final class LibraryStore {
    enum ScanState: Equatable, Sendable { case idle, reading(done: Int, total: Int), sorting, failed(String) }

    private(set) var folders: [LibraryFolder] = []
    private(set) var shows: [ShelfShow] = []
    /// Audio that belongs to no show: (folder, path).
    private(set) var loose: [String] = []
    private(set) var scan: ScanState = .idle

    var sorted: [ShelfShow] { shows.filter { $0.show.isSorted || $0.isEdited } }
    var needsALook: [ShelfShow] { shows.filter { !($0.show.isSorted || $0.isEdited) } }
    /// Band names, sorted, with their show counts.
    var bands: [(name: String, count: Int)] {
        Dictionary(grouping: shows, by: { $0.show.band.value ?? "" }).map { ($0.key, $0.value.count) }
            .sorted { $0.0.localizedStandardCompare($1.0) == .orderedAscending }
    }

    func load() async {}
    func addFolder(_ url: URL) async throws {}
    /// Forgets the folder. Never touches the files.
    func removeFolder(_ id: UUID) {}
    func rescan() async {}
    func cancelScan() {}
    func apply(_ edit: ShowEdit, to showID: String) {}
    func edit(for showID: String) -> ShowEdit? { nil }
    func clearEdit(for showID: String) {}
    func setFavorite(_ on: Bool, showID: String) {}
    func search(_ text: String) -> [ShelfShow] { [] }
    func queueItems(for show: ShelfShow, from track: Int = 1) -> [QueueItem] { [] }
    func url(for item: QueueItem) throws -> URL { throw CocoaError(.fileNoSuchFile) }
    func artworkData(for showID: String) -> Data? { nil }
}
