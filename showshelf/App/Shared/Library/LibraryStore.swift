import Foundation
import Observation
import ShowKit
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

/// The shelf. An index over folders the listener chose; the files themselves are only ever read.
@MainActor @Observable
final class LibraryStore {
    enum ScanState: Equatable, Sendable { case idle, reading(done: Int, total: Int), sorting, failed(String) }

    private(set) var folders: [LibraryFolder] = []
    private(set) var shows: [ShelfShow] = []
    /// Audio that belongs to no show: (folder, path).
    private(set) var loose: [String] = []
    private(set) var looseFiles: [LooseFile] = []
    private(set) var scan: ScanState = .idle
    /// Folders that can't be read right now. Their shows stay on the shelf.
    private(set) var unavailable: Set<UUID> = []
    /// What the last scan of each folder could not read.
    private(set) var reports: [UUID: ScanReport] = [:]
    /// Set when one of the app's own records would not load. The file was kept, not replaced.
    private(set) var recordsProblem: String?
    private(set) var isLoaded = false

    @ObservationIgnored private let files: LibraryFiles
    @ObservationIgnored private let bookmarks: FolderBookmarks
    @ObservationIgnored private let scanner: FolderScanner
    @ObservationIgnored private var open: [UUID: OpenFolder] = [:]
    @ObservationIgnored private var shelves: [UUID: FolderShelf] = [:]
    @ObservationIgnored private var bases: [String: ShelfBuilder.Base] = [:]
    @ObservationIgnored private var listener: [String: ListenerEntry] = [:]
    /// Bumped by every change to what the shelf is built from, so a rebuild that started earlier can't undo it.
    @ObservationIgnored private var revision = 0
    @ObservationIgnored private var index = ShowSearch()
    @ObservationIgnored private var currentID: [String: String] = [:]
    @ObservationIgnored private let covers = NSCache<NSString, NSData>()
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var pending: [UUID] = []
    @ObservationIgnored private var runner: Task<Void, Never>?
    @ObservationIgnored private var reading: (id: UUID, task: Task<FolderShelf, Error>)?
    /// Set at launch, and only in an app that offers the online lookup.
    @ObservationIgnored var lookups: LookupArchive?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(directory: URL = LibraryFiles.standardDirectory, bookmarks: FolderBookmarks = .system, scanner: FolderScanner = FolderScanner()) {
        files = LibraryFiles(directory: directory)
        self.bookmarks = bookmarks
        self.scanner = scanner
        covers.totalCostLimit = 64_000_000
    }

    var sorted: [ShelfShow] { shows.filter(\.isSettled) }
    var needsALook: [ShelfShow] { shows.filter { !$0.isSettled } }
    /// Band names, sorted, with their show counts.
    var bands: [(name: String, count: Int)] {
        Dictionary(grouping: shows, by: { $0.show.band.value ?? "" }).map { ($0.key, $0.value.count) }
            .sorted { $0.0.localizedStandardCompare($1.0) == .orderedAscending }
    }

    // MARK: Loading

    func load() async {
        // Everyone waits for the same load: saving before the old records are in would write over them.
        if loading == nil { loading = Task { await readRecords() } }
        await loading?.value
    }

    private func readRecords() async {
        let files = files
        let stored = await Self.offMain { () -> (folders: [LibraryFolder], listener: [String: ListenerEntry], shelves: [UUID: FolderShelf]) in
            let folders = files.load([LibraryFolder].self, "folders", keepsSpare: true) ?? []
            let listener = files.load([String: ListenerEntry].self, "listener", keepsSpare: true) ?? [:]
            var shelves: [UUID: FolderShelf] = [:]
            for folder in folders { shelves[folder.id] = files.load(FolderShelf.self, Self.shelfName(folder.id)) }
            return (folders, listener, shelves)
        }
        folders = stored.folders
        shelves = stored.shelves
        listener = stored.listener
        revision += 1
        reports = shelves.mapValues(\.report)
        noteProblems()
        await rebuild()
        isLoaded = true
        watchForDrives()
        await refreshAvailability()
    }

    private func noteProblems() {
        let names = files.problems
        guard !names.isEmpty else { return }
        recordsProblem = files.usedSpare("listener")
            ? "Your corrections were damaged, so the copy from the last launch was used. Check the newest ones."
            : names.contains("listener")
            ? "Your corrections couldn’t be loaded. The file was kept, so they can still be recovered."
            : "Part of the library couldn’t be loaded and will be read again."
    }

    /// Checks which folders can be read now, and picks up drives that were plugged in or out.
    func refreshAvailability() async {
        var isChanged = false
        for folder in folders {
            let held = open[folder.id], bookmarks = bookmarks
            let opened = await Self.offMain { () -> (OpenFolder, Data?)? in
                if let held, held.isReachable { return (held, nil) }
                return try? OpenFolder.open(folder, with: bookmarks)
            }
            guard folders.contains(where: { $0.id == folder.id }) else { continue }
            isChanged = note(opened, for: folder.id) || isChanged
        }
        if isChanged { await rebuild() }
    }

    /// Returns true when the folder came or went.
    @discardableResult
    private func note(_ opened: (folder: OpenFolder, refreshed: Data?)?, for id: UUID) -> Bool {
        open[id] = opened?.folder
        if let opened, let index = folders.firstIndex(where: { $0.id == id }) {
            let name = opened.folder.url.lastPathComponent
            if let bookmark = opened.refreshed { folders[index].bookmark = bookmark }
            let isRenamed = !folders[index].isAppOwned && folders[index].name != name
            if isRenamed { folders[index].name = name }
            if isRenamed || opened.refreshed != nil { saveFolders() }
        }
        let isChanged = opened == nil ? unavailable.insert(id).inserted : unavailable.remove(id) != nil
        if isChanged { revision += 1 }
        return isChanged
    }

    private func watchForDrives() {
        #if os(macOS)
        let center = NSWorkspace.shared.notificationCenter
        let names = [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification]
        #elseif os(iOS)
        let center = NotificationCenter.default
        let names = [UIApplication.willEnterForegroundNotification]
        #endif
        #if os(macOS) || os(iOS)
        for name in names {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in await self?.refreshAvailability() }
            })
        }
        #endif
    }

    // MARK: Folders

    func addFolder(_ url: URL) async throws { try await addFolder(url, isAppOwned: false) }

    /// `isAppOwned`: a folder inside the app's own container, such as shows copied to this phone.
    func addFolder(_ url: URL, isAppOwned: Bool) async throws {
        await load()
        let folder = OpenFolder(url), bookmarks = bookmarks
        let bookmark = try await Self.offMainThrowing { () -> Data in
            guard folder.isReachable else { throw LibraryError.cannotOpen(url.lastPathComponent) }
            return isAppOwned ? OpenFolder.appOwnedBookmark(url) : try bookmarks.make(url)
        }
        // The app's own folder may have been missing until now, as after restoring a phone, and so not open.
        if isAppOwned, let known = folders.first(where: { $0.isAppOwned && $0.bookmark == bookmark }) { return await scanFolders([known.id]) }
        let path = Self.comparablePath(url)
        for known in folders {
            guard let other = open[known.id].map({ Self.comparablePath($0.url) }) else { continue }
            if path == other || path.hasPrefix(other + "/") {
                // Choosing it again is a reasonable way to say "look again".
                if path == other, isAppOwned { await scanFolders([known.id]); return }
                throw LibraryError.alreadyAdded(url.lastPathComponent)
            }
        }
        let added = LibraryFolder(name: url.lastPathComponent, bookmark: bookmark, isAppOwned: isAppOwned)
        folders.append(added)
        open[added.id] = folder
        saveFolders()
        await scanFolders([added.id])
    }

    private static func comparablePath(_ url: URL) -> String { url.resolvingSymlinksInPath().standardizedFileURL.path }

    /// Forgets the folder. Never touches the files.
    func removeFolder(_ id: UUID) {
        guard folders.contains(where: { $0.id == id }) else { return }
        folders.removeAll { $0.id == id }
        pending.removeAll { $0 == id }
        if reading?.id == id { reading?.task.cancel() }
        open[id] = nil
        shelves[id] = nil
        reports[id] = nil
        unavailable.remove(id)
        revision += 1
        files.remove(Self.shelfName(id))
        files.remove(Self.cacheName(id))
        lookups?.forget(folderID: id)
        saveFolders()
        shows.removeAll { $0.folderID == id }
        looseFiles.removeAll { $0.folderID == id }
        loose = looseFiles.map(\.path)
        // A second copy in another folder may take this one's place.
        Task { await rebuild() }
    }

    func folderURL(_ id: UUID) -> URL? { open[id]?.url }

    private func saveFolders() { save(folders, "folders") }
    private func saveListener() { save(listener, "listener") }

    private func save<Content: Codable>(_ content: Content, _ name: String) {
        do { try files.save(content, name) } catch {
            recordsProblem = "Your changes couldn’t be saved: \(error.localizedDescription)"
        }
    }

    // MARK: Scanning

    func rescan() async {
        await load()
        await scanFolders(folders.map(\.id))
    }

    func rescan(folderID: UUID) async { await scanFolders([folderID]) }

    func cancelScan() {
        pending.removeAll()
        reading?.task.cancel()
    }

    /// One scan runs at a time. Asking again while one runs adds to it and waits for the end.
    private func scanFolders(_ ids: [UUID]) async {
        pending += ids.filter { !pending.contains($0) }
        if runner == nil { runner = Task { await self.runScans() } }
        await runner?.value
    }

    private func runScans() async {
        var failure: String?
        while !pending.isEmpty {
            let id = pending.removeFirst()
            guard let folder = folders.first(where: { $0.id == id }) else { continue }
            do { try await scanOne(folder) } catch is CancellationError {} catch {
                failure = (error as? LibraryError)?.errorDescription ?? error.localizedDescription
            }
            reading = nil
        }
        scan = failure.map { .failed($0) } ?? .idle
        runner = nil
    }

    private func scanOne(_ folder: LibraryFolder) async throws {
        let id = folder.id, held = open[id], bookmarks = bookmarks, files = files, scanner = scanner
        let previous = shelves[id]
        scan = .reading(done: 0, total: 0)
        let opened: (folder: OpenFolder, refreshed: Data?)
        do {
            opened = try await Self.offMainThrowing {
                if let held, held.isReachable { return (held, nil) }
                return try OpenFolder.open(folder, with: bookmarks)
            }
        } catch {
            guard folders.contains(where: { $0.id == id }) else { return }
            if note(nil, for: id) { await rebuild() }
            throw LibraryError.notConnected(folder.name)
        }
        guard folders.contains(where: { $0.id == id }) else { return }
        let isBack = note(opened, for: id)
        let task = Task.detached(priority: .userInitiated) {
            var shelf = try await scanner.scan(opened.folder, id: id, files: files, previous: previous) { progress in
                self.show(progress, for: id)
            }
            if folder.isAppOwned { shelf.useCopiedAnswers(in: opened.folder.url) }
            if shelf.engine != previous?.engine || shelf.result != previous?.result || shelf.report != previous?.report {
                try files.save(shelf, LibraryStore.shelfName(id))
            }
            return shelf
        }
        reading = (id, task)
        do {
            // The scan's own task outlives whoever asked for it; only `cancelScan` stops it.
            let shelf = try await task.value
            guard folders.contains(where: { $0.id == id }) else { forgetFiles(of: id); return }
            shelves[id] = shelf
            reports[id] = shelf.report
            absorbFolders(inside: id)
            await divideShows(in: id)
            await markOldAnswers(in: id)
            revision += 1
            await rebuild()
        } catch {
            guard folders.contains(where: { $0.id == id }) else { forgetFiles(of: id); return }
            if case LibraryError.notConnected = error { _ = note(nil, for: id); await rebuild() } else if isBack { await rebuild() }
            throw error
        }
    }

    private func forgetFiles(of id: UUID) {
        files.remove(Self.shelfName(id))
        files.remove(Self.cacheName(id))
    }

    private func show(_ progress: FolderScanner.Progress, for id: UUID) {
        guard reading?.id == id, reading?.task.isCancelled == false else { return }
        switch progress {
        case .reading(let done, let total): scan = .reading(done: done, total: total)
        case .sorting: scan = .sorting
        }
    }

    /// Once a parent folder has been read, a folder inside it would only repeat the same files.
    private func absorbFolders(inside id: UUID) {
        guard let parent = open[id].map({ Self.comparablePath($0.url) }) else { return }
        for other in folders where other.id != id {
            guard let path = open[other.id].map({ Self.comparablePath($0.url) }), path.hasPrefix(parent + "/") else { continue }
            let inside = String(path.dropFirst(parent.count + 1))
            // A hidden folder or a package chosen by itself is not read as part of its parent. Then both stay.
            if let inner = shelves[other.id], shelves[id]?.covers(inner, at: inside) == false { continue }
            if let shelf = shelves[other.id] { shelves[id]?.adopt(shelf, from: inside, folderID: id) }
            for (showID, entry) in listener where entry.folderID == other.id { listener[showID] = entry.moved(under: inside, folderID: id) }
            lookups?.move(from: other.id, under: inside, to: id)
            folders.removeAll { $0.id == other.id }
            pending.removeAll { $0 == other.id }
            open[other.id] = nil
            shelves[other.id] = nil
            reports[other.id] = nil
            unavailable.remove(other.id)
            forgetFiles(of: other.id)
            saveListener()
            if let shelf = shelves[id] { save(shelf, Self.shelfName(id)) }
            saveFolders()
        }
    }

    /// Asks the system to fetch files that are only in iCloud. Call only when the listener says so; scan again once they arrive.
    func downloadMissing(in folderID: UUID) throws {
        guard let root = open[folderID]?.url else { throw LibraryError.notConnected(folders.first { $0.id == folderID }?.name ?? "") }
        #if canImport(Darwin)
        for path in reports[folderID]?.notDownloaded ?? [] {
            try FileManager.default.startDownloadingUbiquitousItem(at: root.appendingPathComponent(path))
        }
        #endif
    }

    // MARK: Building the shelf

    private func rebuild() async {
        while true {
            let started = revision
            let sources = folders.compactMap { folder in
                shelves[folder.id].map { ShelfBuilder.Source(folder: folder, shelf: $0, isAvailable: !unavailable.contains(folder.id)) }
            }
            let listener = listener, lookups = lookups, search = index
            let shelf = await Self.offMain { ShelfBuilder(sources: sources, listener: listener, lookups: lookups).build(reusing: search) }
            // Something changed meanwhile: this answer is already old.
            guard started == revision else { continue }
            bases = shelf.bases
            shows = shelf.shows
            looseFiles = shelf.loose
            loose = shelf.loose.map(\.path)
            index = shelf.search
            currentID = [:]
            for base in shelf.bases.values { for id in base.formerIDs { currentID[id] = base.show.id } }
            if shelf.listener != listener { self.listener = shelf.listener; saveListener() }
            covers.removeAllObjects()
            return
        }
    }

    /// The id a show has now, for one remembered from before its files changed.
    func currentID(for showID: String) -> String { bases[showID] == nil ? currentID[showID] ?? showID : showID }

    /// Every id this recording has had, so a show already opened is never counted twice.
    func knownIDs(for showID: String) -> Set<String> {
        let id = currentID(for: showID)
        return (bases[id]?.formerIDs ?? []).union([id, showID])
    }

    func show(id: String) -> ShelfShow? {
        let id = currentID(for: id)
        return shows.first { $0.id == id }
    }

    // MARK: Corrections

    func apply(_ edit: ShowEdit, to showID: String) {
        change(showID) { entry, base in entry.set(edit, for: base.show, tracks: base.tracks, folderID: base.folderID) }
    }

    func edit(for showID: String) -> ShowEdit? {
        let id = currentID(for: showID)
        guard let base = bases[id], let entry = listener[id], entry.hasEdit else { return nil }
        return entry.edit(for: base.show, tracks: base.tracks)
    }

    /// The engine's answer before corrections.
    func original(for showID: String) -> SortedShow? { bases[currentID(for: showID)]?.show }

    func clearEdit(for showID: String) { change(showID) { entry, _ in entry.clearEdit() } }

    func setFavorite(_ on: Bool, showID: String) { change(showID) { entry, _ in entry.isFavorite = on } }

    private func change(_ showID: String, _ body: (inout ListenerEntry, ShelfBuilder.Base) -> Void) {
        let id = currentID(for: showID)
        guard let base = bases[id] else { return }
        var entry = listener[id] ?? ListenerEntry(folderID: base.folderID, tracks: base.tracks)
        body(&entry, base)
        listener[id] = entry.hasEdit || entry.isFavorite ? entry : nil
        revision += 1
        saveListener()
        let updated = base.shelfShow(listener[id])
        shows.removeAll { $0.id == id }
        shows.insert(updated, at: shows.firstIndex { ShelfBuilder.isBefore(updated, $0) } ?? shows.count)
        index.update(updated)
    }

    // MARK: Online lookup

    /// Open shows with no answer yet. Copies from the Mac are left out: they already hold the listener's corrections made there,
    /// which a reply must never question.
    var waitingForLookup: [ShelfShow] {
        let copies = Set(folders.filter(\.isAppOwned).map(\.id))
        return needsALook.filter { !$0.isLookedUp && !copies.contains($0.folderID) }
    }

    /// What the lookup would be asked about this show: the engine's own open questions, never the listener's corrections.
    /// Made from what the last scan remembered, so the drive need not be connected. nil when there is nothing to ask.
    func lookupRequest(for showID: String) async -> (folderID: UUID, request: LookupRequest)? {
        let id = currentID(for: showID)
        guard let folderID = bases[id]?.folderID, let show = shelves[folderID]?.result.shows.first(where: { $0.id == id }) else { return nil }
        let files = files
        let request = await Self.offMain { Lookup.request(for: show, in: Self.readBefore(in: folderID, files)) }
        return request.map { (folderID, $0) }
    }

    /// Saves an answer. `showLookupAnswers` puts it on the shelf.
    func keep(_ answer: LookupAnswer) {
        guard folders.contains(where: { $0.id == answer.folderID }) else { return }
        do { try lookups?.keep(answer) } catch { recordsProblem = "Your changes couldn’t be saved: \(error.localizedDescription)" }
    }

    func showLookupAnswers() async {
        for id in folders.map(\.id) { await divideShows(in: id) }
        revision += 1
        await rebuild()
    }

    /// A folder that an answer calls several shows becomes those shows. Each part keeps its share of the answer, so nothing is asked twice.
    private func divideShows(in folderID: UUID) async {
        guard let lookups, let before = shelves[folderID] else { return }
        // What the listener has corrected or confirmed stays as it is.
        let files = files, settled = Set(listener.filter { $0.value.hasEdit }.keys)
        let after = await Self.offMain { () -> FolderShelf? in
            let answers = lookups.answers.filter { $0.key.folderID == folderID && $0.value.reply.contains == .severalShows && $0.value.isOneShow != true }
            guard !answers.isEmpty else { return nil }
            var shelf = before, inputs: [InputFile]?
            let known = Set(lookups.answers.keys)
            for show in before.result.shows where !show.isSorted && !settled.contains(show.id) {
                guard let answer = answers[.init(folderID: folderID, paths: Set(show.tracks.map(\.file)))] else { continue }
                let found = inputs ?? Self.readBefore(in: folderID, files)
                inputs = found
                guard let parts = Lookup.split(answer.reply, show, request: answer.request, in: found) else { continue }
                shelf.divide(show, into: parts.map(\.show))
                for part in parts {
                    let own = LookupAnswer(folderID: folderID, request: part.request, reply: part.reply)
                    // A part asked about again since has a newer answer of its own.
                    if !known.contains(own.place) { try? lookups.keep(own) }
                }
            }
            guard shelf.result != before.result else { return nil }
            try? files.save(shelf, Self.shelfName(folderID))
            return shelf
        }
        if let after, shelves[folderID]?.result == before.result { shelves[folderID] = after }
    }

    /// Whether this show is a part of a folder that the online lookup divided.
    func isDivided(_ showID: String) -> Bool {
        let id = currentID(for: showID)
        return bases[id].flatMap { shelves[$0.folderID]?.divided }?.contains { $0.parts.contains(id) } ?? false
    }

    /// The listener says that a divided folder is one show after all. It stays one, also after a new scan.
    func putBackAsOne(_ showID: String) async {
        let id = currentID(for: showID)
        guard let folderID = bases[id]?.folderID, var shelf = shelves[folderID], let division = shelf.divided?.first(where: { $0.parts.contains(id) }) else { return }
        if var answer = lookups?.answers[.init(folderID: folderID, paths: Set(division.whole.tracks.map(\.file)))] {
            answer.isOneShow = true
            keep(answer)
        }
        shelf.putBack(division)
        shelves[folderID] = shelf
        do { try files.save(shelf, Self.shelfName(folderID)) } catch { recordsProblem = "Your changes couldn’t be saved: \(error.localizedDescription)" }
        revision += 1
        await rebuild()
    }

    /// How many sides or discs the online lookup joined into this show. 0 for any other show.
    func joinedParts(_ showID: String) -> Int { bases[currentID(for: showID)]?.parts.count ?? 0 }

    /// The listener says that a joined show is several after all. They stay apart, also after a new scan, and nothing is asked again.
    func separate(_ showID: String) async {
        let id = currentID(for: showID)
        guard let parts = bases[id]?.parts, !parts.isEmpty else { return }
        var own: [(id: String, folderID: UUID, tracks: [TrackKey])] = []
        // The same recording may stand in two folders; then it is joined in both.
        for (folderID, var shelf) in shelves {
            let shows = parts.compactMap { part in shelf.result.shows.first { $0.id == part } }
            guard shows.count == parts.count else { continue }
            for show in shows {
                if var answer = lookups?.answers[.init(folderID: folderID, paths: Set(show.tracks.map(\.file)))] {
                    answer.staysApart = true
                    keep(answer)
                }
                if !own.contains(where: { $0.id == show.id }) { own.append((show.id, folderID, shelf.tracks(of: show))) }
            }
            // Whoever still knows the joined show finds the first part.
            shelf.formerIDs[parts[0]] = Set((shelf.formerIDs[parts[0]] ?? []) + [id]).sorted()
            shelves[folderID] = shelf
            do { try files.save(shelf, Self.shelfName(folderID)) } catch { recordsProblem = "Your changes couldn’t be saved: \(error.localizedDescription)" }
        }
        if let entry = listener[id] {
            listener[id] = nil
            for part in own where listener[part.id] == nil {
                listener[part.id] = entry.share(of: part.tracks, folderID: part.folderID)
            }
            saveListener()
        }
        revision += 1
        await rebuild()
    }

    /// A show may be asked about again only when what would be sent has changed.
    private func markOldAnswers(in folderID: UUID) async {
        guard let lookups, let shows = shelves[folderID]?.result.shows else { return }
        let files = files
        await Self.offMain {
            let answers = lookups.answers.filter { $0.key.folderID == folderID }
            guard !answers.isEmpty else { return }
            let inputs = Self.readBefore(in: folderID, files)
            for show in shows where !show.isSorted {
                guard var answer = answers[.init(folderID: folderID, paths: Set(show.tracks.map(\.file)))],
                      var now = Lookup.request(for: show, in: inputs) else { continue }
                // A newer engine may ask less or more about the same text.
                now.asking = answer.request.asking
                guard answer.isOld != (now != answer.request) else { continue }
                answer.isOld.toggle()
                try? lookups.keep(answer)
            }
        }
    }

    nonisolated private static func readBefore(in folderID: UUID, _ files: LibraryFiles) -> [InputFile] {
        (files.load(ScanCache.self, cacheName(folderID))?.files ?? [:]).map { path, entry in
            InputFile(path: path, size: entry.size, audio: entry.audio, text: entry.text.map { [UInt8]($0) })
        }.sorted { $0.path < $1.path }
    }

    // MARK: Finding and playing

    func search(_ text: String) -> [ShelfShow] { index.matches(text, in: shows) }

    /// The whole show, in the listener's order.
    func queueItems(for show: ShelfShow) -> [QueueItem] {
        let line = ShowText.line(show.show)
        return show.show.tracks.enumerated().map { position, track in
            QueueItem(showID: show.id, trackNumber: track.number, title: track.title.value ?? "Track \(position + 1)",
                      band: show.show.band.value ?? "Unknown band", showLine: line, file: track.file,
                      startSeconds: track.startSeconds, seconds: track.seconds, runsIntoNext: track.segue)
        }
    }

    /// From the track with this number to the end.
    func queueItems(for show: ShelfShow, from track: Int) -> [QueueItem] {
        let items = queueItems(for: show)
        return Array(items.drop { $0.trackNumber < track })
    }

    private static let loosePrefix = "loose:"

    func queueItem(for file: LooseFile) -> QueueItem {
        let name = ((file.path as NSString).lastPathComponent as NSString).deletingPathExtension
        return QueueItem(showID: Self.loosePrefix + file.folderID.uuidString, trackNumber: 1, title: name, band: "",
                         showLine: (file.path as NSString).deletingLastPathComponent, file: file.path)
    }

    /// The folder stays open for as long as it is on the shelf, so this URL is readable until then.
    func url(for item: QueueItem) throws -> URL {
        if item.showID.hasPrefix(Self.loosePrefix) {
            guard let id = UUID(uuidString: String(item.showID.dropFirst(Self.loosePrefix.count))) else { throw LibraryError.unknownShow }
            return try url(forFile: item.file, in: id)
        }
        guard let base = bases[currentID(for: item.showID)] else { throw LibraryError.unknownShow }
        return try url(forFile: item.file, in: base.folderID)
    }

    func url(forFile path: String, in folderID: UUID) throws -> URL {
        guard let folder = folders.first(where: { $0.id == folderID }) else { throw LibraryError.unknownShow }
        // Paths come from the engine. One that climbs out of the folder is a bug, never a request.
        guard !path.split(separator: "/").contains("..") else { throw LibraryError.unknownShow }
        if open[folderID] == nil {
            guard let opened = try? OpenFolder.open(folder, with: bookmarks) else { throw LibraryError.notConnected(folder.name) }
            if note(opened, for: folderID) { Task { await rebuild() } }
        }
        guard let root = open[folderID]?.url else { throw LibraryError.notConnected(folder.name) }
        return root.appendingPathComponent(path)
    }

    // MARK: Covers

    private func coverReader(for id: String) -> ArtworkReader? {
        guard let base = bases[id], let root = open[base.folderID]?.url else { return nil }
        var tracks: [String] = []
        for track in base.show.tracks where !tracks.contains(track.file) && tracks.count < 3 { tracks.append(track.file) }
        return ArtworkReader(root: root, image: base.show.artwork, tracks: tracks)
    }

    private func remember(_ data: Data?, for id: String) {
        // An empty entry means "looked, found none", so rows without a cover don't reread the disk.
        covers.setObject((data ?? Data()) as NSData, forKey: id as NSString, cost: data?.count ?? 0)
    }

    private func cachedCover(_ id: String) -> Data?? {
        covers.object(forKey: id as NSString).map { $0.length == 0 ? nil : $0 as Data }
    }

    /// Reads the disk when the cover isn't cached. Lists should use `artwork(for:)`.
    func artworkData(for showID: String) -> Data? {
        let id = currentID(for: showID)
        if let cached = cachedCover(id) { return cached }
        guard let reader = coverReader(for: id) else { return nil }
        let data = reader.read()
        remember(data, for: id)
        return data
    }

    func artwork(for showID: String) async -> Data? {
        let id = currentID(for: showID)
        if let cached = cachedCover(id) { return cached }
        guard let reader = coverReader(for: id) else { return nil }
        let data = await Self.offMain { reader.read() }
        remember(data, for: id)
        return data
    }

    // MARK: Helpers

    nonisolated static func shelfName(_ id: UUID) -> String { "shelf-\(id.uuidString)" }
    nonisolated static func cacheName(_ id: UUID) -> String { "files-\(id.uuidString)" }

    private static func offMain<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await Task.detached(priority: .userInitiated, operation: work).value
    }

    private static func offMainThrowing<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await Task.detached(priority: .userInitiated, operation: work).value
    }
}
