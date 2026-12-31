import Foundation
import ShowKit

/// One show as the Mac hands it over: the answer as shown on the shelf, and where its files are.
struct SyncSource: Sendable {
    struct File: Sendable {
        /// As `SortedShow` names it.
        var path: String
        /// Only ever opened for reading.
        var url: URL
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
    /// The corrections by themselves, for keeping them editable.
    var edit: ShowEdit?
    /// Local paths, relative to the folder of copies.
    var files: [SyncFile]
    var copiedAt: Date
}

/// What copying needs from the library.
@MainActor protocol SyncLibrary: AnyObject {
    /// Mac. Throws when the show is gone or its drive is not connected.
    func syncSource(showID: String) throws -> SyncSource
    /// iPhone. The copies in `folder` changed: `shows` is everything there now. `folder` is app-owned.
    func copiesChanged(in folder: URL, shows: [CopiedShow]) async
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
                if let url = try? url(for: extra), FileManager.default.isReadableFile(atPath: url.path) { files.append(.init(path: path, url: url)) }
            }
        }
        guard !files.isEmpty else { throw SyncProblem.show("Its files could not be found.") }
        return SyncSource(show: shelf.show, edit: edit(for: showID), files: files)
    }

    func copiesChanged(in folder: URL, shows copies: [CopiedShow]) async {
        // Other folders can be app-owned too (the sample shows), so ask for this one. Adding it again reads it again.
        let isKnown = folders.contains { $0.isAppOwned && $0.name == folder.lastPathComponent }
        if isKnown || !copies.isEmpty { try? await addFolder(folder, isAppOwned: true) }
        for copy in copies {
            if let edit = copy.edit, self.edit(for: copy.id) == nil { apply(edit, to: copy.id) }
        }
    }
}
