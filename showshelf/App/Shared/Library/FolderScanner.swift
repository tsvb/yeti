import Foundation
import ShowKit

/// What is remembered about each file, so an unchanged file is never opened twice.
struct ScanCache: Codable, Sendable {
    struct Entry: Codable, Sendable { var size: Int64; var modified: Int64; var audio: AudioInfo?; var text: Data?; var isFromOldReader: Bool? }
    /// Raise when `TagReader` starts returning something new for the same file; every file is then read again.
    static let currentReader = 1
    var reader = currentReader
    var files: [String: Entry] = [:]
}

/// One folder's last sorted answer, enough to draw the shelf with the drive unplugged.
struct FolderShelf: Codable, Sendable {
    var result = SortResult()
    /// Path to audio hash, for recognizing a show whose files moved.
    var hashes: [String: String] = [:]
    var addedAt: [String: Date] = [:]
    /// Show id to the ids the same recording had before files were added or removed.
    var formerIDs: [String: [String]] = [:]
    var report = ScanReport()
    /// Which build of the app sorted this. A new build sorts again.
    var engine = ""
    /// What the online lookup divided, so the listener can put it back. nil in shelves saved before this existed.
    var divided: [Division]?
    struct Division: Codable, Hashable, Sendable { var whole: SortedShow; var parts: [String] }
}

/// Reads a folder. Runs off the main actor, opens files for reading only.
struct FolderScanner: Sendable {
    var readTags: @Sendable (URL, String) throws -> AudioInfo? = { url, path in try TagReader.read(try FileSource(url), path: path) }
    var sort: @Sendable ([InputFile]) -> SortResult = { Sorter.sort($0) }
    var engine = Self.appBuild

    static let textLimit = 1_000_000
    private static let cachedTextLimit = 64 * 1024

    enum Progress: Sendable { case reading(done: Int, total: Int), sorting }

    /// The executable's own date, so development builds that share a version number still sort again.
    static let appBuild: String = {
        let info = Bundle.main.infoDictionary
        let date = Bundle.main.executableURL.flatMap { FileStat(path: $0.path)?.modified } ?? 0
        return "\(info?["CFBundleShortVersionString"] ?? "") \(info?["CFBundleVersion"] ?? "") \(date)"
    }()

    private struct Job: Sendable { var file: FolderListing.File; var url: URL }
    private struct Read: Sendable { var path: String; var entry: ScanCache.Entry; var fullText: [UInt8]?; var failed = false }

    func scan(_ folder: OpenFolder, id: UUID, files store: LibraryFiles, previous: FolderShelf?,
              progress: @escaping @MainActor @Sendable (Progress) -> Void) async throws -> FolderShelf {
        let cacheName = LibraryStore.cacheName(id)
        var cache = store.load(ScanCache.self, cacheName) ?? ScanCache()
        if cache.reader != ScanCache.currentReader { cache.markOld() }
        let listing = try FolderWalker.list(folder.url)
        // An unmounted share can leave an empty folder behind. Believing it would clear the shelf.
        if listing.files.isEmpty, !cache.files.isEmpty || previous?.result.shows.isEmpty == false { throw LibraryError.notConnected(folder.url.lastPathComponent) }

        var inputs: [InputFile] = []
        var fresh = ScanCache()
        var report = ScanReport(unreadable: listing.unreadable)
        var jobs: [Job] = []
        var isChanged = false

        func keep(_ path: String, _ entry: ScanCache.Entry) {
            fresh.files[path] = entry
            inputs.append(InputFile(path: path, size: entry.size, audio: entry.audio, text: entry.text.map { [UInt8]($0) }))
        }

        for file in listing.files {
            let known = cache.files[file.path]
            let ext = Self.fileExtension(file.path)
            let isAudio = TagReader.audioExtensions.contains(ext)
            let isText = TagReader.textExtensions.contains(ext) && file.size < Self.textLimit
            if file.isPlaceholder {
                // Evicted after it was read: what we know still holds.
                if let known, known.audio != nil || known.text != nil || !(isAudio || isText) { keep(file.path, known); continue }
                if isAudio || isText { report.notDownloaded.append(file.path) }
                if known == nil { isChanged = true }
                keep(file.path, known ?? .init(size: file.size, modified: file.modified))
                continue
            }
            let isSame = known.map { $0.isFromOldReader != true && $0.size == file.size && $0.modified == file.modified } ?? false
            if !isSame { isChanged = true }
            if isSame, let known, !(isAudio && known.audio == nil), !(isText && known.text == nil) {
                keep(file.path, known)
            } else if isAudio || isText {
                jobs.append(Job(file: file, url: folder.url.appendingPathComponent(file.path)))
            } else {
                keep(file.path, .init(size: file.size, modified: file.modified))
            }
        }
        // A subfolder that won't open today still holds the shows it held yesterday.
        if !listing.unreadable.isEmpty {
            for (path, entry) in cache.files where fresh.files[path] == nil {
                if listing.unreadable.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) { keep(path, entry) }
            }
        }

        let total = jobs.count
        if total > 0 { await progress(.reading(done: 0, total: total)) }
        var lastProgress = Date(), lastCheckpoint = Date()
        let readTags = readTags
        do {
            try await withThrowingTaskGroup(of: Read.self) { group in
                var next = 0, done = 0
                func start() {
                    guard next < jobs.count else { return }
                    let job = jobs[next]
                    next += 1
                    group.addTask { try Task.checkCancellation(); return Self.read(job, with: readTags) }
                }
                for _ in 0..<min(6, max(2, ProcessInfo.processInfo.activeProcessorCount)) { start() }
                while let read = try await group.next() {
                    start()
                    done += 1
                    var entry = read.entry
                    let known = cache.files[read.path]
                    if read.failed {
                        report.unreadable.append(read.path)
                        if let known { entry = known }
                    }
                    // Named like audio but not audio: damaged, or something else entirely. Say so.
                    if !read.failed, entry.audio == nil, TagReader.audioExtensions.contains(Self.fileExtension(read.path)) {
                        report.unreadable.append(read.path)
                    }
                    if known?.audio != entry.audio || (known?.text != entry.text) { isChanged = true }
                    keep(read.path, entry)
                    if let text = read.fullText { inputs[inputs.count - 1].text = text }
                    let now = Date()
                    if now.timeIntervalSince(lastProgress) > 0.15 {
                        lastProgress = now
                        await progress(.reading(done: done, total: total))
                    }
                    if now.timeIntervalSince(lastCheckpoint) > 60 {
                        lastCheckpoint = now
                        try? store.save(cache.merging(fresh), cacheName)
                    }
                }
            }
            try Task.checkCancellation()
        } catch {
            // Stopping keeps what was read, so the next scan carries on from here.
            try? store.save(cache.merging(fresh), cacheName)
            throw error
        }

        // Unplugged half way: every later read failed. Nothing learned from that is true.
        guard folder.isReachable else { throw LibraryError.notConnected(folder.url.lastPathComponent) }

        if fresh.files.count != cache.files.count { isChanged = true }
        report.notDownloaded.sort()
        report.unreadable.sort()
        if !isChanged, var previous, previous.engine == engine {
            previous.report = report
            return previous
        }

        await progress(.sorting)
        inputs.sort { $0.path < $1.path }
        let result = sort(inputs)
        try Task.checkCancellation()
        try store.save(fresh, cacheName)
        var shelf = FolderShelf(result: result, report: report, engine: engine)
        shelf.hashes = fresh.files.compactMapValues { $0.audio?.audioHash }
        shelf.inherit(from: previous, folderID: id, now: Date())
        return shelf
    }

    private static func read(_ job: Job, with readTags: @Sendable (URL, String) throws -> AudioInfo?) -> Read {
        var read = Read(path: job.file.path, entry: .init(size: job.file.size, modified: job.file.modified))
        do {
            if TagReader.audioExtensions.contains(fileExtension(job.file.path)) {
                read.entry.audio = try readTags(job.url, job.file.path)
            } else {
                let data = try Data(contentsOf: job.url)
                if data.count <= cachedTextLimit { read.entry.text = data } else { read.fullText = [UInt8](data) }
            }
        } catch { read.failed = true }
        return read
    }

    static func fileExtension(_ path: String) -> String { (path as NSString).pathExtension.lowercased() }
}

extension ScanCache {
    /// Everything is due to be read again, but until then it is all we know about files that can't be read today.
    mutating func markOld() {
        reader = Self.currentReader
        files = files.mapValues { entry in var entry = entry; entry.isFromOldReader = true; return entry }
    }

    func merging(_ newer: ScanCache) -> ScanCache {
        var merged = self
        merged.files.merge(newer.files) { $1 }
        return merged
    }
}

extension FolderShelf {
    func tracks(of show: SortedShow) -> [TrackKey] {
        show.tracks.map { TrackKey(hash: hashes[$0.file], path: $0.file, start: $0.startSeconds) }
    }

    /// Carries "added on" dates and earlier ids over from the last scan, matching changed shows by their files.
    mutating func inherit(from old: FolderShelf?, folderID: UUID, now: Date) {
        for show in result.shows { addedAt[show.id] = now }
        guard let old else { return }
        let newIDs = Set(result.shows.map(\.id)), oldIDs = Set(old.result.shows.map(\.id))
        let gone = ShowMatcher(old.result.shows.filter { !newIDs.contains($0.id) }.map { ($0.id, folderID, old.tracks(of: $0)) })
        for show in result.shows {
            guard let match = oldIDs.contains(show.id) ? show.id : gone.best(for: tracks(of: show), folderID: folderID) else { continue }
            addedAt[show.id] = min(old.addedAt[match] ?? now, now)
            let former = Set((formerIDs[show.id] ?? []) + (old.formerIDs[match] ?? []) + [match]).subtracting([show.id])
            formerIDs[show.id] = former.isEmpty ? nil : former.sorted()
        }
    }

    /// Puts the shows a folder held in the place of the one it was taken for. What the listener did to that one stays with the first.
    mutating func divide(_ whole: SortedShow, into parts: [SortedShow]) {
        guard let index = result.shows.firstIndex(where: { $0.id == whole.id }), let first = parts.first else { return }
        let ids = Set(parts.map(\.id)), added = addedAt[whole.id], former = Set((formerIDs[whole.id] ?? []) + [whole.id]).subtracting(ids)
        result.shows.replaceSubrange(index...index, with: parts)
        addedAt[whole.id] = nil
        formerIDs[whole.id] = nil
        for id in ids { addedAt[id] = added }
        formerIDs[first.id] = former.sorted()
        divided = (divided ?? []) + [Division(whole: whole, parts: parts.map(\.id))]
    }

    mutating func putBack(_ division: Division) {
        let ids = Set(division.parts), id = division.whole.id
        guard let index = result.shows.firstIndex(where: { ids.contains($0.id) }) else { return }
        result.shows.removeAll { ids.contains($0.id) }
        result.shows.insert(division.whole, at: min(index, result.shows.count))
        addedAt[id] = ids.compactMap { addedAt[$0] }.min()
        formerIDs[id] = ids.union(ids.flatMap { formerIDs[$0] ?? [] }).subtracting([id]).sorted()
        for part in ids { addedAt[part] = nil; formerIDs[part] = nil }
        divided?.removeAll { $0 == division }
    }

    /// Whether this scan reached the folder at `prefix`, whose own scan found `inner`.
    func covers(_ inner: FolderShelf, at prefix: String) -> Bool {
        guard !inner.result.shows.isEmpty || !inner.result.loose.isEmpty else { return true }
        let inside = prefix + "/"
        func isInside(_ path: String) -> Bool { path.hasPrefix(inside) }
        return result.loose.contains(where: isInside) || hashes.keys.contains(where: isInside) || report.notDownloaded.contains(where: isInside)
            || result.shows.contains { $0.tracks.contains { isInside($0.file) } || $0.duplicates.contains { $0.files.contains(where: isInside) } }
    }

    /// Takes over the history of a folder that lies inside this one.
    mutating func adopt(_ inner: FolderShelf, from prefix: String, folderID: UUID) {
        var moved = inner
        moved.hashes = Dictionary(uniqueKeysWithValues: inner.hashes.map { (prefix + "/" + $0.key, $0.value) })
        for i in moved.result.shows.indices {
            for j in moved.result.shows[i].tracks.indices { moved.result.shows[i].tracks[j].file = prefix + "/" + moved.result.shows[i].tracks[j].file }
        }
        let mine = addedAt
        inherit(from: moved, folderID: folderID, now: Date())
        addedAt.merge(mine) { min($0, $1) }
    }
}
