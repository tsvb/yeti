import CryptoKit
import Foundation
import ShowKit

/// The Mac's side of one show, fixed at one moment. Files are opened for reading only, and only these files.
struct SyncOffer: Sendable {
    struct File: Sendable, Hashable { var path: String, url: URL, size: Int64, modified: Date }
    var entry: SyncEntry
    var answer: [UInt8]
    var edit: [UInt8]
    var files: [File]

    init(_ source: SyncSource) throws {
        files = try source.files.compactMap { file in
            do { return try Self.look(file.url, path: file.path) } catch { if file.isOptional { return nil }; throw error }
        }
        let coder = JSONEncoder()
        coder.outputFormatting = [.sortedKeys]
        answer = [UInt8](try coder.encode(source.show))
        edit = try source.edit.map { [UInt8](try coder.encode($0)) } ?? []
        let facts = files.map { "\($0.path)\u{0}\($0.size)\u{0}\($0.modified.timeIntervalSince1970)\u{0}" }.sorted().joined()
        let title = [source.show.band.value, source.show.date.value?.text].compactMap { $0 }.joined(separator: ", ")
        entry = SyncEntry(id: source.show.id, title: (title.isEmpty ? "Unknown show" : title).clipped(utf8: SyncLimit.title),
                          bytes: files.reduce(0) { $0 + $1.size }, filesStamp: Self.stamp(Array(facts.utf8)), answerStamp: Self.stamp(answer + [0] + edit))
        guard files.count <= SyncLimit.filesPerShow, answer.count <= SyncLimit.answer, edit.count <= SyncLimit.edit,
              entry.id.utf8.count <= SyncLimit.id else { throw SyncProblem.show("This show is too large to copy.") }
    }

    private static func stamp(_ bytes: [UInt8]) -> String { SyncNames.hex(Array(SHA256.hash(data: bytes).prefix(16))) }

    private static func look(_ url: URL, path: String) throws -> File {
        // Asked of the disk each time: URL remembers old answers.
        var url = url
        url.removeAllCachedResourceValues()
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey])
        guard values.isRegularFile == true, let size = values.fileSize else { throw SyncProblem.show("\(url.lastPathComponent) could not be read.") }
        return File(path: path, url: url, size: Int64(size), modified: values.contentModificationDate ?? .distantPast)
    }

    /// Reads every file once. `tick` runs every couple of seconds, so the phone knows we're alive.
    func detail(_ hashes: SyncHashes, tick: @Sendable () async throws -> Void) async throws -> SyncDetail {
        var out: [SyncFile] = [], last = ContinuousClock.now
        for file in files {
            if let known = await hashes[file] { out.append(SyncFile(path: file.path, size: file.size, hash: known)); continue }
            let handle = try FileHandle(forReadingFrom: file.url)
            defer { try? handle.close() }
            var hash = SHA256(), size: Int64 = 0
            while let data = try handle.read(upToCount: 1 << 20), !data.isEmpty {
                try Task.checkCancellation()
                hash.update(data: data)
                size += Int64(data.count)
                if last.duration(to: .now) > .seconds(2) { last = .now; try await tick() }
            }
            guard size == file.size else { throw SyncProblem.show("\(file.url.lastPathComponent) changed while it was being read.") }
            let digest = Array(hash.finalize())
            await hashes.remember(digest, for: file)
            out.append(SyncFile(path: file.path, size: size, hash: digest))
        }
        return SyncDetail(entry: entry, answer: answer, edit: edit, files: out)
    }

    /// Sends one file from `offset` to its end.
    func send(_ index: Int, from offset: Int64, to link: any SyncLink, progress: @Sendable (Int64) -> Void) async throws {
        let file = files[index]
        guard offset <= file.size, try Self.look(file.url, path: file.path) == file else {
            throw SyncProblem.show("\(file.url.lastPathComponent) changed while it was being copied.")
        }
        let handle = try FileHandle(forReadingFrom: file.url)
        defer { try? handle.close() }
        try handle.seek(toOffset: UInt64(offset))
        var at = offset
        while at < file.size {
            try Task.checkCancellation()
            guard let data = try handle.read(upToCount: Int(min(Int64(SyncLimit.chunk), file.size - at))), !data.isEmpty else {
                throw SyncProblem.show("\(file.url.lastPathComponent) could not be read to its end.")
            }
            try await link.send(.chunk(offset: at, bytes: [UInt8](data)))
            at += Int64(data.count)
            progress(at)
        }
    }
}

/// Hashes already worked out, good while a file's size and date stay the same.
actor SyncHashes {
    private var known: [SyncOffer.File: [UInt8]] = [:]
    subscript(file: SyncOffer.File) -> [UInt8]? { known[file] }
    func remember(_ hash: [UInt8], for file: SyncOffer.File) { known[file] = hash }
}
