import Foundation
import ShowKit
import Testing
@testable import ShowShelf

/// A folder that deletes itself.
final class TempFolder: Sendable {
    let url: URL
    init() throws {
        url = FileManager.default.temporaryDirectory.appending(path: "sync-test-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: url) }
}

final class MemorySecrets: SyncSecrets, @unchecked Sendable {
    private let lock = NSLock()
    private var keys: [String: SyncKey] = [:]
    /// A Keychain that won't take anything.
    var isBroken = false
    var count: Int { lock.withLock { keys.count } }
    func key(for device: String) -> SyncKey? { lock.withLock { keys[device] } }
    func save(_ key: SyncKey, for device: String) throws { if isBroken { throw CocoaError(.fileWriteNoPermission) }; lock.withLock { keys[device] = key } }
    func remove(_ device: String) { lock.withLock { keys[device] = nil } }
}

/// Invented shows made of real files on disk.
@MainActor final class FakeLibrary: SyncLibrary {
    let folder: TempFolder
    var shows: [String: SyncSource] = [:]
    private(set) var copies: [CopiedShow] = []
    private var tell: (@MainActor @Sendable () -> Void)?
    init() throws { folder = try TempFolder() }

    func syncSource(showID: String) throws -> SyncSource {
        guard let show = shows[showID] else { throw SyncProblem.show("Not here.") }
        return show
    }
    /// What a show that is gone has become
    var became: [String: [String]] = [:]
    func currentIDs(for showID: String) -> [String] { shows[showID] == nil ? became[showID] ?? [] : [showID] }
    func copiesChanged(in folder: URL, shows: [CopiedShow]) async { copies = shows }
    func whenShowsChange(_ tell: @escaping @MainActor @Sendable () -> Void) { self.tell = tell }
    func changed() { tell?() }

    /// Files named to need care: a deep folder, a repeated name, an accent, an empty file.
    func add(_ id: String, tracks: Int = 3, bytes: Int = 700_000) throws {
        var files: [SyncSource.File] = [], songs: [SortedTrack] = []
        var random = SystemRandomNumberGenerator()
        func write(_ path: String, _ data: Data) throws {
            let url = folder.url.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
            files.append(.init(path: path, url: url))
        }
        for n in 1...tracks {
            let path = "Live/\(id)/CD\(n % 2 + 1)/0\((n + 1) / 2) Café.flac"
            var data = Data(capacity: bytes)
            while data.count < bytes { withUnsafeBytes(of: random.next()) { data.append(contentsOf: $0) } }
            try write(path, data)
            songs.append(SortedTrack(number: n, title: .init("Song \(n)", .sure), file: path))
        }
        try write("Live/\(id)/info.txt", Data())
        let show = SortedShow(id: id, band: .init("The Invented \(id)", .sure), date: .init(ShowDate(1999, 7, 4), .sure), place: .init(Place(venue: "Hall"), .sure),
                              tracks: songs, order: .sure, folders: ["Live/\(id)"], textFile: "Live/\(id)/info.txt")
        shows[id] = SyncSource(show: show, edit: nil, files: files)
    }

    func bytes(_ id: String) throws -> [String: Data] {
        try Dictionary(uniqueKeysWithValues: shows[id]!.files.map { ($0.path, try Data(contentsOf: $0.url)) })
    }
}

/// Passes everything on, except where a test wants trouble.
final class Meddler: SyncTransport, @unchecked Sendable {
    let base: any SyncTransport
    private let lock = NSLock()
    private var _dropAfter: Int?, _spoil = 0, _received: Int64 = 0, _connections = 0
    init(_ base: any SyncTransport) { self.base = base }
    /// Cut the line after this many more file chunks.
    var dropAfter: Int? { get { lock.withLock { _dropAfter } } set { lock.withLock { _dropAfter = newValue } } }
    /// Damage this many of the next chunks.
    var spoil: Int { get { lock.withLock { _spoil } } set { lock.withLock { _spoil = newValue } } }
    var received: Int64 { get { lock.withLock { _received } } set { lock.withLock { _received = newValue } } }
    var connections: Int { lock.withLock { _connections } }

    func listen(macID: String, keys: [SyncKey], accept: @escaping @Sendable (any SyncLink) -> Void,
                failed: @escaping @Sendable (SyncProblem) -> Void) throws -> any SyncListening {
        try base.listen(macID: macID, keys: keys, accept: accept, failed: failed)
    }
    func browse() -> AsyncThrowingStream<[SyncSpot], any Error> { base.browse() }
    func connect(to spot: SyncSpot, key: SyncKey) async throws -> any SyncLink {
        let link = try await base.connect(to: spot, key: key)
        lock.withLock { _connections += 1 }
        return Link(link, self)
    }

    final class Link: SyncLink {
        let base: any SyncLink, meddler: Meddler
        init(_ base: any SyncLink, _ meddler: Meddler) { self.base = base; self.meddler = meddler }
        func send(_ message: SyncMessage) async throws { try await base.send(message) }
        func close() { base.close() }
        func receive() async throws -> SyncMessage {
            let message = try await base.receive()
            guard case .chunk(let offset, var bytes) = message else { return message }
            let (drop, spoil) = meddler.lock.withLock { () -> (Bool, Bool) in
                meddler._received += Int64(bytes.count)
                if let left = meddler._dropAfter { meddler._dropAfter = left > 0 ? left - 1 : nil; if left == 0 { return (true, false) } }
                guard meddler._spoil > 0 else { return (false, false) }
                meddler._spoil -= 1
                return (false, true)
            }
            if drop { close(); throw SyncProblem.dropped }
            if spoil { bytes[bytes.count / 2] ^= 1 }
            return .chunk(offset: offset, bytes: bytes)
        }
    }
}

/// A Mac and a phone in one process.
@MainActor final class Pair {
    let macLibrary: FakeLibrary, phoneLibrary: FakeLibrary
    let macFolder: TempFolder, phoneFolder: TempFolder
    let macSecrets = MemorySecrets(), phoneSecrets = MemorySecrets()
    let macUnlock: UnlockStore, phoneUnlock: UnlockStore
    let transport: Meddler
    var mac: SyncModel, phone: SyncModel

    init(_ transport: any SyncTransport = testTransport()) throws {
        self.transport = Meddler(transport)
        macLibrary = try FakeLibrary(); phoneLibrary = try FakeLibrary()
        macFolder = try TempFolder(); phoneFolder = try TempFolder()
        macUnlock = .locked(macFolder.url); phoneUnlock = .locked(phoneFolder.url)
        mac = SyncModel(role: .mac, base: macFolder.url, secrets: macSecrets, transport: self.transport)
        phone = SyncModel(role: .phone, base: phoneFolder.url, secrets: phoneSecrets, transport: self.transport)
        start()
    }
    private func start() {
        phone.patience = 0.05; mac.patience = 0.05
        mac.connect(library: macLibrary, unlock: macUnlock)
        phone.connect(library: phoneLibrary, unlock: phoneUnlock)
    }
    /// Both apps quit and are opened again.
    func relaunch() {
        mac.stop(); phone.stop()
        mac = SyncModel(role: .mac, base: macFolder.url, secrets: macSecrets, transport: transport)
        phone = SyncModel(role: .phone, base: phoneFolder.url, secrets: phoneSecrets, transport: transport)
        start()
    }
    func pair(typed: Bool = false) async throws {
        mac.beginPairing()
        phone.pair(scanned: try #require(typed ? mac.pairingCode : mac.pairingPayload))
        try await until("paired") { mac.isConnected && phone.isConnected && mac.pairingPayload == nil }
    }
    func stop() { mac.stop(); phone.stop() }
    var staging: [String] { (try? FileManager.default.subpathsOfDirectory(atPath: phoneFolder.url.appending(path: "Copying").path)) ?? [] }

    /// The copy on the phone has every byte of the original, under names the answer points at.
    func expectWholeCopy(_ id: String) throws {
        let copy = try #require(phoneLibrary.copies.first { $0.id == id }), source = macLibrary.shows[id]!
        let root = phoneFolder.url.appending(path: "Copied Shows")
        #expect(copy.show.tracks.map(\.title) == source.show.tracks.map(\.title))
        let originals = try macLibrary.bytes(id)
        for (track, original) in zip(copy.show.tracks, source.show.tracks) {
            #expect(try Data(contentsOf: root.appending(path: track.file)) == originals[original.file])
        }
        #expect(try Data(contentsOf: root.appending(path: try #require(copy.show.textFile))).isEmpty)
    }
}

extension UnlockStore {
    /// Nothing bought, no store to ask, its records in a folder of its own.
    static func locked(_ folder: URL) -> UnlockStore {
        UnlockStore(service: PurchaseService(price: { nil }, standing: { .unknown }, buy: { .cancelled }, sync: {}, changes: { AsyncStream { $0.finish() } }),
                    directory: folder.appending(path: "store"))
    }
}

extension SyncModel {
    var isConnected: Bool { if case .connected = state { true } else { false } }
    var failure: String? { if case .failed(let text) = state { text } else { nil } }
}

struct TookTooLong: Error { var what: String }

@MainActor func until(_ what: @autoclosure () -> String, seconds: Double = 30, _ isTrue: () throws -> Bool) async throws {
    let end = ContinuousClock.now + .seconds(seconds)
    while try !isTrue() {
        guard ContinuousClock.now < end else { throw TookTooLong(what: what()) }
        try await Task.sleep(for: .milliseconds(5))
    }
}
