import Foundation
import Observation
import ShowKit

/// One show as the Mac hands it over: the answer as shown on the shelf, and where its files are.
struct SyncSource: Sendable {
    struct File: Sendable {
        /// As `SortedShow` names it.
        var path: String
        /// Only ever opened for reading.
        var url: URL
        /// Notes and pictures: left out when they can't be read, where a missing song stops the show.
        var isOptional = false
    }
    var show: SortedShow
    var edit: ShowEdit?
    var files: [File]
}

/// A finished copy on this device. Paths in `show` are relative to the folder of copies.
struct CopiedShow: Codable, Hashable, Sendable {
    var id: String
    var filesStamp: String
    var answerStamp: String
    var bytes: Int64
    /// The Mac's answer, with the listener's corrections in it. More faithful than sorting the copy again, since the
    /// folders around the show stayed behind.
    var show: SortedShow
    /// The corrections by themselves. Already in `show`; kept for "yes, this is right".
    var edit: ShowEdit?
    /// Local paths, relative to the folder of copies.
    var files: [SyncFile]
    var copiedAt: Date
}

/// What copying needs from the library.
@MainActor protocol SyncLibrary: AnyObject {
    /// Mac. Runs on the main actor for every chosen show, so it must not touch the disk. Throws when the show is gone or its drive is not connected.
    func syncSource(showID: String) throws -> SyncSource
    /// iPhone. The copies in `folder` changed: `shows` is everything there now. `folder` is app-owned.
    func copiesChanged(in folder: URL, shows: [CopiedShow]) async
    /// Mac. The shows that a chosen one has become: itself as a rule, its parts once it was taken apart. Empty when it is not on the shelf.
    func currentIDs(for showID: String) -> [String]
    /// Mac. Calls back after any change to the shelf: a correction, a scan, a drive that came or went.
    func whenShowsChange(_ tell: @escaping @MainActor @Sendable () -> Void)
}

/// The shipping library, through its published API.
extension LibraryStore: SyncLibrary {
    func syncSource(showID: String) throws -> SyncSource {
        guard let shelf = shows.first(where: { $0.id == showID }) else { throw SyncProblem.show("This show is no longer in your library.") }
        guard shelf.isAvailable else { throw SyncProblem.show("The drive or folder it lives on isn't connected.") }
        var files: [SyncSource.File] = [], seen = Set<String>()
        var item: QueueItem?
        for next in queueItems(for: shelf) where seen.insert(next.file).inserted {
            files.append(.init(path: next.file, url: try url(for: next)))
            item = next
        }
        // The notes and the picture are welcome, not needed.
        if var extra = item {
            for path in [shelf.show.textFile, shelf.show.artwork].compactMap({ $0 }) where seen.insert(path).inserted {
                extra.file = path
                if let url = try? url(for: extra) { files.append(.init(path: path, url: url, isOptional: true)) }
            }
        }
        guard !files.isEmpty else { throw SyncProblem.show("Its files could not be found.") }
        var show = shelf.show
        // Only the Mac has the whole folder, so only the Mac can take a show apart or put it back.
        show.origin = nil
        return SyncSource(show: show, edit: edit(for: showID), files: files)
    }

    func copiesChanged(in folder: URL, shows copies: [CopiedShow]) async {
        await load()
        if copies.isEmpty {
            // An emptied folder looks like an unplugged drive to a scan, which would keep the shows on the shelf.
            for known in folders where known.isAppOwned && folderURL(known.id)?.standardizedFileURL.path == folder.standardizedFileURL.path { removeFolder(known.id) }
            return
        }
        // Adding it again just reads it again.
        try? await addFolder(folder, isAppOwned: true)
        for copy in copies where copy.edit?.isConfirmed == true && edit(for: copy.id) == nil { apply(ShowEdit(isConfirmed: true), to: copy.id) }
    }

    func whenShowsChange(_ tell: @escaping @MainActor @Sendable () -> Void) {
        withObservationTracking { _ = shows } onChange: { [weak self] in
            // Fires just before the change, once. By the time this runs, the change is in.
            Task { @MainActor in
                tell()
                self?.whenShowsChange(tell)
            }
        }
    }
}

extension FolderShelf {
    /// In the folder of copies, the Mac's answer stands: it was sorted with folders around it that stayed behind, and
    /// it holds the listener's corrections. Corrections made on this device still go on top.
    mutating func useCopiedAnswers(in root: URL) {
        for copy in SyncFolder.records(in: root) {
            let home = SyncNames.key(for: copy.id) + "/"
            let inside = result.shows.filter { $0.tracks.allSatisfy { $0.file.hasPrefix(home) } }.map(\.id)
            result.shows.removeAll { inside.contains($0.id) }
            result.loose.removeAll { $0.hasPrefix(home) }
            result.shows.append(copy.show)
            addedAt[copy.id] = copy.copiedAt
        }
    }
}
