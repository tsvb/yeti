import CryptoKit
import Foundation
import ShowKit

/// Where copies live on the phone. All of it was made by this app, so all of it may be deleted by this app.
///
///     <base>/Copied Shows/show-<key>/…           finished copies, each with a record of what it is
///     <base>/Copying/show-<key>/<hash>.part      half a file
///     <base>/Copying/show-<key>/<hash>.ok        a whole file whose hash was checked
///
/// A show appears under "Copied Shows" in one move, once every file has been checked.
struct SyncFolder: Sendable {
    let base: URL
    var copies: URL { base.appending(path: "Copied Shows", directoryHint: .isDirectory) }
    var copying: URL { base.appending(path: "Copying", directoryHint: .isDirectory) }
    static let recordName = ".copy.json"
    private var files: FileManager { .default }

    func prepare() throws {
        for var folder in [copies, copying] {
            #if os(iOS)
            // Readable while the phone is locked, once it has been unlocked after starting up. "Complete" protection
            // would stop the music at the next song; none at all would leave the files open on a stolen phone.
            let attributes: [FileAttributeKey: Any]? = [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            #else
            let attributes: [FileAttributeKey: Any]? = nil
            #endif
            try files.createDirectory(at: folder, withIntermediateDirectories: true, attributes: attributes)
            // The Mac has the originals; tens of gigabytes don't belong in an iCloud backup.
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try folder.setResourceValues(values)
        }
    }

    private func home(_ id: String) -> URL { copies.appending(path: SyncNames.key(for: id), directoryHint: .isDirectory) }
    private func desk(_ id: String) -> URL { copying.appending(path: SyncNames.key(for: id), directoryHint: .isDirectory) }

    // MARK: What is here

    func shows() -> [CopiedShow] { Self.records(in: copies) }

    static func records(in copies: URL) -> [CopiedShow] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: copies.path)) ?? []
        return names.sorted().compactMap { name in
            let folder = copies.appending(path: name, directoryHint: .isDirectory)
            guard let data = try? Data(contentsOf: folder.appending(path: recordName)),
                  let show = try? JSONDecoder().decode(CopiedShow.self, from: data), SyncNames.key(for: show.id) == name else { return nil }
            return show
        }
    }

    /// Bytes held for an unfinished show.
    func staged(_ id: String) -> Int64 {
        let held = staging(id)
        return held.verified.values.reduce(0, +) + held.partial.values.reduce(0, +)
    }

    func staging(_ id: String) -> (verified: [String: Int64], partial: [String: Int64]) {
        var verified: [String: Int64] = [:], partial: [String: Int64] = [:]
        let found = (try? files.contentsOfDirectory(at: desk(id), includingPropertiesForKeys: [.fileSizeKey])) ?? []
        for url in found {
            let size = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0), hash = url.deletingPathExtension().lastPathComponent
            switch url.pathExtension { case "ok": verified[hash] = size; case "part": partial[hash] = size; default: break }
        }
        return (verified, partial)
    }

    func freeSpace() -> Int64 {
        #if canImport(Darwin)
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey]
        if let free = try? base.resourceValues(forKeys: keys).volumeAvailableCapacityForImportantUsage, free > 0 { return free }
        #endif
        let values = try? files.attributesOfFileSystem(forPath: base.path)
        return (values?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
    }

    // MARK: Copying

    /// Files the finished copy already holds don't travel again when a show changes.
    func reuse(_ detail: SyncDetail) throws {
        try files.createDirectory(at: desk(detail.entry.id), withIntermediateDirectories: true)
        guard let old = shows().first(where: { $0.id == detail.entry.id }) else { return }
        let held = staging(detail.entry.id).verified
        let wanted = Set(detail.files.map(\.hashText))
        for file in old.files where wanted.contains(file.hashText) && held[file.hashText] == nil {
            let from = copies.appending(path: file.path)
            guard size(of: from) == file.size else { continue }
            try place(from, at: desk(old.id).appending(path: file.hashText + ".ok"))
        }
    }

    func part(_ file: SyncFile, of id: String, from offset: Int64) throws -> SyncPart {
        try SyncPart(desk(id).appending(path: file.hashText + ".part"), from: offset)
    }

    /// True when the bytes are what the Mac said they would be. Otherwise they are thrown away.
    func accept(_ part: SyncPart, as file: SyncFile, of id: String) throws -> Bool {
        guard try part.finish() == file.hash, part.size == file.size else {
            try? files.removeItem(at: part.url)
            return false
        }
        let done = desk(id).appending(path: file.hashText + ".ok")
        try? files.removeItem(at: done)
        try files.moveItem(at: part.url, to: done)
        return true
    }

    /// Every file is here and checked: put the show in place.
    func finish(_ detail: SyncDetail, show: SortedShow, edit: ShowEdit?, names: [String]) throws -> CopiedShow {
        let id = detail.entry.id, key = SyncNames.key(for: id)
        let tree = desk(id).appending(path: "tree", directoryHint: .isDirectory)
        try? files.removeItem(at: tree)
        try files.createDirectory(at: tree, withIntermediateDirectories: true)
        for (file, name) in zip(detail.files, names) {
            let target = tree.appending(path: name)
            // SyncNames promises this; it is cheap to insist.
            guard target.standardizedFileURL.path.hasPrefix(tree.standardizedFileURL.path + "/") else { throw SyncProblem.nonsense }
            try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try place(desk(id).appending(path: file.hashText + ".ok"), at: target)
        }
        let record = CopiedShow(id: id, filesStamp: detail.entry.filesStamp, answerStamp: detail.entry.answerStamp, bytes: detail.entry.bytes,
                                show: show, edit: edit,
                                files: zip(detail.files, names).map { SyncFile(path: "\(key)/\($1)", size: $0.size, hash: $0.hash) }, copiedAt: .now)
        try JSONEncoder().encode(record).write(to: tree.appending(path: Self.recordName))
        // The old copy steps aside, and comes back if the new one can't take its place. `recover` covers a crash here.
        let old = desk(id).appending(path: Self.asideName, directoryHint: .isDirectory)
        if files.fileExists(atPath: home(id).path) { try files.moveItem(at: home(id), to: old) }
        do { try files.moveItem(at: tree, to: home(id)) } catch {
            try? files.moveItem(at: old, to: home(id))
            throw error
        }
        try? files.removeItem(at: desk(id))
        return record
    }
    private static let asideName = "old"

    /// Puts back any copy that was aside when the app died. Call at launch, before looking at what is here.
    func recover() {
        for key in (try? files.contentsOfDirectory(atPath: copying.path)) ?? [] {
            let old = copying.appending(path: key).appending(path: Self.asideName), place = copies.appending(path: key)
            guard files.fileExists(atPath: old.path) else { continue }
            if files.fileExists(atPath: place.path) { try? files.removeItem(at: old) } else { try? files.moveItem(at: old, to: place) }
        }
    }

    /// New answer, same files.
    func refresh(_ record: CopiedShow) throws {
        try JSONEncoder().encode(record).write(to: home(record.id).appending(path: Self.recordName), options: .atomic)
    }

    /// Removes the copy this app made. Nothing outside the two folders above can be reached from here.
    func remove(_ id: String) {
        try? files.removeItem(at: home(id))
        try? files.removeItem(at: desk(id))
    }

    /// Half-copied shows nobody came back for.
    func sweep(olderThan days: Double = 30) {
        let found = (try? files.contentsOfDirectory(at: copying, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for url in found {
            guard let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  date.timeIntervalSinceNow < -days * 86_400 else { continue }
            try? files.removeItem(at: url)
        }
    }

    private func size(of url: URL) -> Int64? { (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) }

    /// A second name for the same bytes: no space, no time.
    private func place(_ from: URL, at target: URL) throws {
        do { try files.linkItem(at: from, to: target) } catch { try files.copyItem(at: from, to: target) }
    }
}

/// A file being received. Hashes as it writes; a resumed file is read back first, so the hash covers all of it.
final class SyncPart {
    let url: URL
    private(set) var size: Int64 = 0
    private let handle: FileHandle
    private var hash = SHA256()

    init(_ url: URL, from offset: Int64) throws {
        self.url = url
        if offset == 0 || !FileManager.default.fileExists(atPath: url.path) { try Data().write(to: url) }
        handle = try FileHandle(forUpdating: url)
        while size < offset, let data = try handle.read(upToCount: Int(min(offset - size, 1 << 20))), !data.isEmpty {
            hash.update(data: data)
            size += Int64(data.count)
        }
        try handle.truncate(atOffset: UInt64(size))
    }
    deinit { try? handle.close() }

    func append(_ bytes: [UInt8]) throws {
        try handle.write(contentsOf: Data(bytes))
        hash.update(data: bytes)
        size += Int64(bytes.count)
    }

    func finish() throws -> [UInt8] {
        // On disk before it is called whole: a power cut must not leave a checked name on missing bytes.
        try handle.synchronize()
        try handle.close()
        return Array(hash.finalize())
    }
}
