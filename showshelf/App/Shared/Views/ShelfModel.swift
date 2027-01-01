import Foundation
import Observation
import ShowKit
import SwiftUI

/// The one object the screens talk to. It joins the library, player, purchase and sync, holds what is on
/// screen, and is the only place that decides whether a show may play.
@MainActor @Observable
final class ShelfModel {
    /// The app's one model. Views read it from here, not from the environment: the menu bar, toolbars and pushed pages do not
    /// all get the window's environment, and a view that misses it there stops the whole app. `-demo YES` and tests set `demo`.
    static let main = ShelfModel()

    enum Section: Hashable { case shows, needsALook, favorites, band(String), folders, phone }
    enum Route: Hashable { case show(String), band(String), needsALook, folders, copyFromMac }
    enum PhoneTab: Hashable { case shows, bands, search, settings }
    enum Sheet: Identifiable, Hashable {
        case unlock, edit(String), nowPlaying
        var id: Self { self }
    }

    let library: LibraryStore
    let player: PlayerModel
    let unlock: UnlockStore
    let sync: SyncModel
    /// nil in an app without the online lookup. Everything about it is hidden then.
    private(set) var lookup: LookupModel?

    private(set) var isReady = false
    var sheet: Sheet? { didSet { sheetRequests += 1 } }
    /// Counts every request, also one for the sheet already asked for. Asking again is how a listener gets a sheet that
    /// failed to open, so it must not go unnoticed.
    private(set) var sheetRequests = 0
    #if DEBUG
    /// How often the mini player was pressed, so a test can tell a lost touch from a sheet that did not open.
    var playerPresses = 0
    /// The same for Up Next: one flip with the list closed again means the sheet was rebuilt.
    var queueFlips = 0
    /// How often anything asked to open a show, so a lost touch differs from a page that did not open.
    var showRequests = 0
    var pages: String {
        #if os(macOS)
        "\(path)"
        #else
        "\(tab) \(tabPaths[tab] ?? [])"
        #endif
    }
    var playerOpenings = 0
    #endif
    /// Plain words for an alert.
    var problem: String?
    var isChoosingFolder = false

    // Mac
    var section: Section? = .shows { didSet { if section != oldValue { path = [] } } }
    var path: [Route] = []
    var isQueueShown = false
    var isSearching = false
    /// Set by Find a Show. The Shows page answers once its search field is there, which may be after a change of page.
    var wantsSearch = false

    // iPhone and iPad
    var tab: PhoneTab = .shows
    var tabPaths: [PhoneTab: [Route]] = [:]

    #if DEBUG
    /// Only tests change this while the app is running.
    var demo: DemoShelf?
    #endif

    private init() {
        library = LibraryStore()
        unlock = UnlockStore()
        sync = SyncModel()
        #if DEBUG
        let demo = DemoShelf.fromLaunchArguments()
        self.demo = demo
        // The demo must not disturb what was really playing.
        player = demo == nil ? PlayerModel() : PlayerModel(store: PlaybackStateStore(fileURL: nil))
        #else
        player = PlayerModel()
        #endif
        player.resolveURL = { [weak self] item in
            guard let self else { throw CocoaError(.fileNoSuchFile) }
            return try self.url(for: item)
        }
        player.artwork = { [weak self] id in await self?.artwork(for: id) }
        #if DEBUG
        if let demo {
            lookup = demo.lookup()
            return
        }
        #endif
        guard let address = AppInfo.lookupURL else { return }
        library.lookups = LookupArchive()
        lookup = LookupModel(service: .online(address), shelf: .init(library: library, unlock: unlock))
    }

    func start() async {
        guard !isReady else { return }
        #if DEBUG
        if let demo {
            isReady = true
            demo.open(in: self)
            return
        }
        #endif
        unlock.knownIDs = { [weak library] id in library?.knownIDs(for: id) ?? [] }
        await library.load()
        isReady = true
        player.refreshArtwork()
        sync.connect(library: library, unlock: unlock)
        await unlock.load()
    }

    // MARK: Library

    var shows: [ShelfShow] {
        #if DEBUG
        if let demo { return demo.shows }
        #endif
        return library.shows
    }
    var folders: [LibraryFolder] {
        #if DEBUG
        if let demo { return demo.folders }
        #endif
        return library.folders
    }
    var loose: [LooseFile] {
        #if DEBUG
        if let demo { return demo.loose }
        #endif
        return library.looseFiles
    }
    var scan: LibraryStore.ScanState {
        #if DEBUG
        if let demo { return demo.scan }
        #endif
        return library.scan
    }
    var needsALook: [ShelfShow] {
        #if DEBUG
        if let demo { return demo.shows.filter { !$0.isSettled } }
        #endif
        return library.needsALook
    }
    var favorites: [ShelfShow] { shows.filter(\.isFavorite) }
    /// Named bands only. Shows with no known band are under Needs a Look.
    var bands: [(name: String, count: Int)] {
        let named = shows.compactMap { ShelfText.filled($0.show.band.value) }
        return Dictionary(grouping: named, by: \.self).map { (name: $0.key, count: $0.value.count) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    var isEmpty: Bool { folders.isEmpty && shows.isEmpty }

    func show(_ id: String) -> ShelfShow? {
        #if DEBUG
        if let demo { return demo.shows.first { $0.id == id } }
        #endif
        return library.show(id: id)
    }
    func shows(by band: String) -> [ShelfShow] { shows.filter { $0.show.band.value == band } }

    func search(_ text: String) -> [ShelfShow] {
        guard let text = ShelfText.filled(text) else { return shows }
        #if DEBUG
        if let demo { return demo.search(text) }
        #endif
        return library.search(text)
    }

    func addFolders(_ urls: [URL]) {
        Task {
            for url in urls {
                let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? url.hasDirectoryPath
                guard isFolder else {
                    problem = String(localized: "“\(url.lastPathComponent)” is a file. Add the folder it is in.")
                    continue
                }
                do { try await library.addFolder(url) } catch {
                    problem = String(localized: "“\(url.lastPathComponent)” could not be added. \(error.localizedDescription)")
                }
            }
        }
    }

    func removeFolder(_ id: UUID) {
        if id == sampleFolder?.id { return removeSamples() }
        library.removeFolder(id)
    }

    /// The folder the sample shows are in, once the listener asks for them.
    var sampleFolder: LibraryFolder? { folders.first(where: SampleShows.isSampleFolder) }
    func isSample(_ show: ShelfShow) -> Bool { show.folderID == sampleFolder?.id }

    func addSamples() {
        Task {
            do { try await library.addFolder(try await SampleShows.unpack(), isAppOwned: true) } catch {
                problem = String(localized: "The sample shows could not be added. \(error.localizedDescription)")
            }
        }
    }

    func removeSamples() {
        guard let folder = sampleFolder else { return }
        let ids = Set(shows.filter { $0.folderID == folder.id }.map(\.id))
        if let playing = player.current, ids.contains(playing.showID) { player.clear() }
        library.removeFolder(folder.id)
        Task { await SampleShows.delete() }
    }

    /// Files a cloud drive has not brought to this device yet, by folder.
    func waitingInCloud(_ id: UUID) -> Int { library.reports[id]?.notDownloaded.count ?? 0 }
    func unreadable(_ id: UUID) -> Int { library.reports[id]?.unreadable.count ?? 0 }
    func downloadMissing(_ id: UUID) {
        do { try library.downloadMissing(in: id) } catch { problem = error.localizedDescription }
    }
    func rescan() { Task { await library.rescan() } }
    func cancelScan() { library.cancelScan() }

    func savedEdit(for id: String) -> ShowEdit? {
        #if DEBUG
        if let demo { return demo.edits[id] }
        #endif
        return library.edit(for: id)
    }
    func apply(_ edit: ShowEdit, to id: String) {
        #if DEBUG
        if let demo { return demo.apply(edit, to: id) }
        #endif
        library.apply(edit, to: id)
    }
    func clearEdit(for id: String) {
        #if DEBUG
        if let demo { return demo.clearEdit(for: id) }
        #endif
        library.clearEdit(for: id)
    }
    func setFavorite(_ on: Bool, _ id: String) {
        #if DEBUG
        if let demo { return demo.setFavorite(on, id) }
        #endif
        library.setFavorite(on, showID: id)
    }
    /// A part of a folder that the online lookup took for several shows.
    func isDivided(_ id: String) -> Bool {
        #if DEBUG
        if demo != nil { return false }
        #endif
        return library.isDivided(id)
    }
    func putBackAsOne(_ id: String) { Task { await library.putBackAsOne(id) } }
    /// How many shows the online lookup joined into this one. 0 for any other show.
    func joinedParts(_ id: String) -> Int {
        #if DEBUG
        if demo != nil { return 0 }
        #endif
        return library.joinedParts(id)
    }
    func separate(_ id: String) { Task { await library.separate(id) } }
    /// Read off the main thread: the picture may be on a sleeping or network drive.
    func artwork(for id: String) async -> Data? {
        #if DEBUG
        if demo != nil { return nil }
        #endif
        return await library.artwork(for: id)
    }
    /// The files behind a show, in the engine's own order. Corrections are stored against these numbers.
    func engineFiles(for id: String) -> [String]? {
        #if DEBUG
        if demo != nil { return show(id)?.show.tracks.map(\.file) }
        #endif
        return library.original(for: id)?.tracks.map(\.file)
    }
    private func url(for item: QueueItem) throws -> URL {
        #if DEBUG
        if demo != nil { return try DemoShelf.silence(seconds: item.seconds ?? 300) }
        #endif
        return try library.url(for: item)
    }
    private func queueItems(for show: ShelfShow) -> [QueueItem] {
        #if DEBUG
        if demo != nil { return DemoShelf.queueItems(for: show) }
        #endif
        return library.queueItems(for: show)
    }

    // MARK: Playing

    enum QueuePlace { case next, last }

    func play(_ show: ShelfShow, track: Int = 1) {
        guard let items = playable(show) else { return }
        player.play(items, startAt: items.firstIndex { $0.trackNumber == track } ?? 0)
    }

    func play(_ file: LooseFile) {
        #if DEBUG
        if demo != nil { return player.play([QueueItem(showID: "loose", trackNumber: 1, title: file.path, band: "", showLine: "", file: file.path, seconds: 60)]) }
        #endif
        player.play([library.queueItem(for: file)])
    }

    func queue(_ show: ShelfShow, _ place: QueuePlace) {
        guard player.current != nil else { return play(show) }
        guard let items = playable(show) else { return }
        switch place {
        case .next: player.playNext(items)
        case .last: player.enqueue(items)
        }
    }

    /// Nil, with the reason on screen, when the show can't play.
    private func playable(_ show: ShelfShow) -> [QueueItem]? {
        guard show.isAvailable else {
            problem = String(localized: "The folder or drive holding this show isn’t connected. Connect it and try again.")
            return nil
        }
        let isSample = isSample(show)
        guard isSample || mayUse(show.id) else {
            sheet = .unlock
            return nil
        }
        let items = queueItems(for: show)
        guard !items.isEmpty else {
            problem = String(localized: "There is nothing to play in this show.")
            return nil
        }
        if !isSample { use(show.id) }
        return items
    }

    // MARK: Purchase

    var isUnlocked: Bool {
        #if DEBUG
        if let demo { return demo.isUnlocked }
        #endif
        return unlock.isUnlocked
    }
    var price: String? {
        #if DEBUG
        if let demo { return demo.price }
        #endif
        return unlock.price
    }
    var freeShowsLeft: Int {
        #if DEBUG
        if let demo { return max(0, UnlockStore.freeShows - demo.freeShowIDs.count) }
        #endif
        return unlock.freeShowsLeft
    }
    /// True when playing this show would not need the purchase.
    func mayUse(_ id: String) -> Bool {
        #if DEBUG
        if let demo { return demo.isUnlocked || demo.freeShowIDs.contains(id) || demo.freeShowIDs.count < UnlockStore.freeShows }
        #endif
        return unlock.canPlay(showID: id)
    }
    private func use(_ id: String) {
        #if DEBUG
        if let demo { if !demo.isUnlocked { demo.freeShowIDs.insert(id) }; return }
        #endif
        unlock.use(showID: id)
    }
    func buy() {
        #if DEBUG
        if let demo { demo.isUnlocked = true; return }
        #endif
        Task { await unlock.buy() }
    }
    func restore() {
        #if DEBUG
        if demo != nil { return }
        #endif
        Task { await unlock.restore() }
    }

    // MARK: Phone

    var syncState: SyncModel.State {
        #if DEBUG
        if let demo { return demo.syncState }
        #endif
        return sync.state
    }
    var pairedDevices: [String] {
        #if DEBUG
        if let demo { return demo.paired }
        #endif
        return sync.paired
    }
    var pairingPayload: String? {
        #if DEBUG
        if let demo { return demo.pairingPayload }
        #endif
        return sync.pairingPayload
    }
    var wantedOnPhone: Set<String> {
        #if DEBUG
        if let demo { return demo.wanted }
        #endif
        return sync.wanted
    }
    var onPhone: Set<String> {
        #if DEBUG
        if let demo { return demo.onPhone }
        #endif
        return sync.onPhone
    }
    func beginPairing() {
        #if DEBUG
        if let demo { return demo.beginPairing() }
        #endif
        sync.beginPairing()
    }
    /// The code to type when there is no camera.
    var pairingCode: String? {
        #if DEBUG
        if let demo { return demo.pairingPayload }
        #endif
        return sync.pairingCode
    }
    /// The sync work counts chosen shows against the free allowance and refuses the ones that don't fit.
    func setWanted(_ on: Bool, _ id: String) {
        #if DEBUG
        if let demo {
            if on { demo.wanted.insert(id) } else { demo.wanted.remove(id) }
            return
        }
        #endif
        sync.setWanted(on, showID: id)
        if on, !sync.wanted.contains(id) { sheet = .unlock }
    }

    // MARK: Getting around

    func open(show id: String) {
        #if DEBUG
        showRequests += 1
        #endif
        guard show(id) != nil else { return }
        #if os(macOS)
        if path.last != .show(id) { path.append(.show(id)) }
        #else
        if sheet == .nowPlaying { sheet = nil }
        let here = tab == .settings ? PhoneTab.shows : tab
        tab = here
        if tabPaths[here]?.last != .show(id) { tabPaths[here, default: []].append(.show(id)) }
        #endif
    }

    func open(band: String) {
        #if os(macOS)
        section = .band(band)
        #else
        if sheet == .nowPlaying { sheet = nil }
        let here = tab == .settings ? PhoneTab.shows : tab
        tab = here
        if tabPaths[here]?.last != .band(band) { tabPaths[here, default: []].append(.band(band)) }
        #endif
    }

    /// The show page on screen, for the menu bar.
    var frontShow: ShelfShow? {
        guard case .show(let id) = path.last else { return nil }
        return show(id)
    }
}

extension LookupModel.Shelf {
    init(library: LibraryStore, unlock: UnlockStore) {
        self.init(waiting: { library.waitingForLookup.map(\.id) }, request: { await library.lookupRequest(for: $0) }, keep: { library.keep($0) },
                  show: { await library.showLookupAnswers() }, isUnlocked: { unlock.isUnlocked }, proof: { await unlock.proof() })
    }
}
