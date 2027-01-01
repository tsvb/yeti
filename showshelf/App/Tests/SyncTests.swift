import Foundation
import ShowKit
import Testing
@testable import ShowShelf

/// Two ends in one process, over real encrypted loopback connections on the Mac runner.
@MainActor @Suite(.serialized) struct SyncTests {
    @Test(arguments: [false, true]) func pairsAndCopies(typed: Bool) async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        let before = try p.macLibrary.bytes("one")
        try await p.pair(typed: typed)
        #expect(p.mac.paired.count == 1 && p.phone.paired.count == 1)
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.phone.onPhone == ["one"] && p.mac.onPhone == ["one"] && p.mac.isConnected && p.phone.isConnected }
        try p.expectWholeCopy("one")
        #expect(try p.macLibrary.bytes("one") == before, "the originals are untouched")
        #expect(p.staging.isEmpty)
        #expect(p.phoneUnlock.freeShowIDs == ["one"] && p.macUnlock.freeShowIDs == ["one"])
    }

    @Test func aCodeWorksOnceAndIsReplacedByAFreshKey() async throws {
        let p = try Pair()
        defer { p.stop() }
        p.mac.beginPairing()
        let payload = try #require(p.mac.pairingPayload)
        p.phone.pair(scanned: payload)
        try await until("paired") { p.mac.pairingPayload == nil && p.phone.isConnected }
        guard case .scanned(let mac, let key)? = PairingCode.parse(payload) else { Issue.record("unreadable"); return }
        #expect(p.phoneSecrets.key(for: mac) != nil && p.phoneSecrets.key(for: mac)?.secret != key)

        let folder = try TempFolder()
        let thief = SyncModel(role: .phone, base: folder.url, secrets: MemorySecrets(), transport: p.transport)
        thief.patience = 0.05
        thief.pair(scanned: payload)
        try await until("refused") { thief.failure != nil }
        #expect(p.mac.paired.count == 1)
        thief.stop()
    }

    @Test func wrongCodesAreRefused() async throws {
        let p = try Pair()
        defer { p.stop() }
        p.mac.beginPairing()
        guard case .scanned(let mac, _)? = PairingCode.parse(try #require(p.mac.pairingPayload)) else { Issue.record("unreadable"); return }
        p.phone.pair(scanned: PairingCode.payload(macID: mac, key: [UInt8](repeating: 1, count: 32)))
        try await until("refused") { p.phone.failure != nil }
        p.phone.pair(scanned: "https://example.com")
        #expect(p.phone.failure != nil)
        #expect(p.mac.paired.isEmpty && p.phone.paired.isEmpty && p.phoneSecrets.count == 0)
    }

    @Test(arguments: [true, false]) func aPairingThatCannotBeSavedSaysSo(onMac: Bool) async throws {
        let p = try Pair()
        defer { p.stop() }
        (onMac ? p.macSecrets : p.phoneSecrets).isBroken = true
        p.mac.beginPairing()
        p.phone.pair(scanned: try #require(p.mac.pairingPayload))
        try await until("told") { (onMac ? p.mac : p.phone).failure?.contains("couldn't be saved") == true }
        #expect(p.phone.paired.isEmpty)
    }

    @Test func resumesInTheMiddleOfAFile() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one", tracks: 3, bytes: 3_000_000)
        try await p.pair()
        p.transport.received = 0
        p.transport.dropAfter = 16 // the second file is under way
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.phone.onPhone == ["one"] }
        try p.expectWholeCopy("one")
        #expect(p.transport.connections == 2)
        // The chunk lost with the connection comes again; nothing else does.
        #expect(p.transport.received <= 9_000_000 + Int64(SyncLimit.chunk))
    }

    @Test func resumesAfterBothAppsQuit() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one", tracks: 3, bytes: 3_000_000)
        try await p.pair()
        p.transport.received = 0
        p.mac.setWanted(true, showID: "one")
        try await until("half way") { p.transport.received > 4_000_000 }
        p.relaunch()
        #expect(p.phone.onPhone.isEmpty, "half a show is not on the shelf")
        try await until("copied") { p.phone.onPhone == ["one"] }
        try p.expectWholeCopy("one")
        #expect(p.transport.received < 9_000_000 + 8 * Int64(SyncLimit.chunk))
    }

    /// Quitting at any moment of the handshake must not look like being forgotten.
    @Test func quittingAgainAndAgainNeverLosesThePairing() async throws {
        let p = try Pair()
        defer { p.stop() }
        try await p.pair()
        for n in 0..<25 {
            p.relaunch()
            if n % 3 != 0 { try await Task.sleep(for: .milliseconds(n * 2)); continue }
            try await until("back, time \(n): \(p.mac.state), \(p.phone.state)") { p.mac.isConnected && p.phone.isConnected }
        }
    }

    @Test func damagedBytesNeverReachTheShelf() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        try await p.pair()
        p.transport.spoil = 1
        p.mac.setWanted(true, showID: "one")
        try await until("copied on the second try") { p.phone.onPhone == ["one"] }
        try p.expectWholeCopy("one")

        try p.macLibrary.add("two")
        p.transport.spoil = .max
        p.mac.setWanted(true, showID: "two")
        try await until("given up") { p.phone.problems["two"] != nil && p.phone.isConnected }
        #expect(p.phone.onPhone == ["one"] && p.phoneLibrary.copies.map(\.id) == ["one"])
        #expect(!p.staging.contains { $0.hasSuffix(".ok") && $0.contains(SyncNames.key(for: "two")) && !$0.hasPrefix("e3b0c442") } )
        #expect(p.phone.notice != nil)
    }

    @Test func aShowTakenApartIsStillChosen() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("whole")
        try await p.pair()
        p.mac.setWanted(true, showID: "whole")
        try await until("copied") { p.phone.onPhone == ["whole"] && p.mac.onPhone == ["whole"] }
        p.macLibrary.shows["whole"] = nil
        try p.macLibrary.add("left"); try p.macLibrary.add("right")
        p.macLibrary.became["whole"] = ["left", "right"]
        p.macLibrary.changed()
        try await until("its parts instead") { p.phone.onPhone == ["left", "right"] && p.mac.wanted == ["left", "right"] }
        try p.expectWholeCopy("left")
    }

    @Test func removingOnThePhoneSticks() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one"); try p.macLibrary.add("two")
        let before = try p.macLibrary.bytes("one")
        try await p.pair()
        p.mac.setWanted(true, showID: "one"); p.mac.setWanted(true, showID: "two")
        try await until("copied") { p.mac.onPhone == ["one", "two"] }
        p.phone.removeFromPhone(showID: "one")
        try await until("the Mac knows") { p.mac.onPhone == ["two"] && p.mac.wanted == ["two"] }
        try await until("gone") { p.phoneLibrary.copies.map(\.id) == ["two"] }
        #expect(!FileManager.default.fileExists(atPath: p.phoneFolder.url.appending(path: "Copied Shows/" + SyncNames.key(for: "one")).path))
        #expect(try p.macLibrary.bytes("one") == before)
        p.relaunch()
        try await until("back: \(p.mac.state), \(p.phone.state), \(p.transport.connections)") { p.phone.isConnected && p.mac.isConnected }
        #expect(p.phone.onPhone == ["two"])
        // Chosen again on the Mac, it comes back.
        p.mac.setWanted(true, showID: "one")
        try await until("copied again") { p.phone.onPhone == ["one", "two"] }
        try p.expectWholeCopy("one")
    }

    @Test func removedWhileOutOfReachIsNotSentBack() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        try await p.pair()
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.mac.onPhone == ["one"] }
        p.phone.stop()
        p.phone.removeFromPhone(showID: "one")
        p.phone.syncNow()
        try await until("the Mac knows") { p.mac.onPhone.isEmpty && p.mac.wanted.isEmpty }
        #expect(p.phone.onPhone.isEmpty)
    }

    @Test func uncheckingOnTheMacRemovesTheCopyOnly() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        let before = try p.macLibrary.bytes("one")
        try await p.pair()
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.mac.onPhone == ["one"] }
        p.mac.setWanted(false, showID: "one")
        try await until("gone") { p.phone.onPhone.isEmpty && p.mac.onPhone.isEmpty && p.phoneLibrary.copies.isEmpty }
        #expect(try p.macLibrary.bytes("one") == before)
    }

    @Test func anUnpluggedDriveRemovesNothing() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        try await p.pair()
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.mac.onPhone == ["one"] }
        let source = p.macLibrary.shows.removeValue(forKey: "one")
        p.macLibrary.changed()
        p.relaunch()
        try await until("back: \(p.mac.state), \(p.phone.state), \(p.transport.connections)") { p.phone.isConnected && p.mac.isConnected }
        try await Task.sleep(for: .milliseconds(200))
        #expect(p.phone.onPhone == ["one"])
        p.macLibrary.shows["one"] = source
        p.macLibrary.changed()
        p.macLibrary.shows["one"]!.show.tracks[0].title = .init("After the drive came back", .sure)
        p.macLibrary.changed()
        try await until("in step again") { p.phoneLibrary.copies.first?.show.tracks[0].title.value == "After the drive came back" }
        try p.expectWholeCopy("one")
    }

    @Test func correctionsTravelWithoutTheFiles() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        try await p.pair()
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.mac.onPhone == ["one"] && p.mac.isConnected }
        p.transport.received = 0
        p.macLibrary.shows["one"]!.show.tracks[0].title = .init("Better Title", .sure)
        p.macLibrary.shows["one"]!.edit = ShowEdit(titles: [1: "Better Title"])
        p.macLibrary.changed()
        try await until("corrected") { p.phoneLibrary.copies.first?.show.tracks[0].title.value == "Better Title" }
        #expect(p.phoneLibrary.copies.first?.edit?.titles == [1: "Better Title"])
        #expect(p.transport.received == 0)
        try p.expectWholeCopy("one")
    }

    @Test func aChangedFileTravelsAlone() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one", tracks: 3, bytes: 500_000)
        try await p.pair()
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.mac.onPhone == ["one"] && p.mac.isConnected }
        p.transport.received = 0
        let changed = p.macLibrary.shows["one"]!.files[1].url
        try Data(repeating: 5, count: 123_456).write(to: changed)
        p.macLibrary.changed()
        try await until("changed") { p.phoneLibrary.copies.first?.bytes == 500_000 * 2 + 123_456 }
        #expect(p.transport.received == 123_456)
        try p.expectWholeCopy("one")
    }

    @Test func theFreeAllowanceAppliesToCopies() async throws {
        let p = try Pair()
        defer { p.stop() }
        for id in ["a", "b", "c", "d"] { try p.macLibrary.add(id, tracks: 1, bytes: 1_000) }
        p.phoneUnlock.use(showID: "x"); p.phoneUnlock.use(showID: "y")
        try await p.pair()
        for id in ["a", "b", "c", "d"] { p.mac.setWanted(true, showID: id) }
        #expect(p.mac.wanted == ["a", "b", "c"], "the fourth needs the full version")
        #expect(p.mac.notice != nil)
        try await until("one fits") { p.phone.onPhone.count == 1 && p.phone.needUnlock.count == 2 && p.phone.isConnected }
        #expect(p.phone.onPhone == ["a"])
        #expect(!p.phoneUnlock.isUnlocked && !p.macUnlock.isUnlocked, "pairing buys nothing")
    }

    @Test func askingAgainRetriesAShowThatFailed() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        try await p.pair()
        p.transport.spoil = .max
        p.mac.setWanted(true, showID: "one")
        try await until("given up") { p.phone.problems["one"] != nil && p.phone.isConnected }
        p.transport.spoil = 0
        p.phone.syncNow()
        try await until("copied") { p.phone.onPhone == ["one"] }
        #expect(p.phone.problems.isEmpty)
    }

    @Test func aFullPhoneSaysSo() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        p.phone.freeSpace = SyncPlanner.margin + 1_000_000
        try await p.pair()
        p.mac.setWanted(true, showID: "one")
        try await until("told") { p.phone.noRoom == ["one"] }
        #expect(p.phone.onPhone.isEmpty && p.phone.notice != nil)
    }

    /// The disk refuses in the middle of a file. The show is given up once, the rest go on, and nothing loops.
    @Test func aWriteThatFailsStopsOneShowOnly() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("bad", tracks: 1, bytes: 4_000_000); try p.macLibrary.add("good")
        try await p.pair()
        let before = p.transport.connections
        p.phone.failWrites = { $0 == "bad" }
        p.mac.setWanted(true, showID: "bad"); p.mac.setWanted(true, showID: "good")
        try await until("the good one is here: \(p.phone.state), \(p.phone.problems)") { p.phone.onPhone == ["good"] && p.phone.isConnected }
        #expect(p.phone.problems["bad"] != nil)
        try await Task.sleep(for: .milliseconds(500))
        #expect(p.transport.connections <= before + 1 && p.phone.isConnected)
    }

    @Test func anotherMacsShowsCostNothingHere() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        try await p.pair()
        p.mac.setWanted(true, showID: "one")
        try await until("copied") { p.mac.onPhone == ["one"] }

        let temp = try TempFolder(), library = try FakeLibrary(), unlock = UnlockStore.locked(temp.url), transport = testTransport()
        let second = SyncModel(role: .mac, base: temp.url, secrets: MemorySecrets(), transport: transport)
        second.connect(library: library, unlock: unlock)
        second.beginPairing()
        p.phone.stop()
        let phone = SyncModel(role: .phone, base: p.phoneFolder.url, secrets: p.phoneSecrets, transport: transport)
        phone.patience = 0.05
        phone.pair(scanned: try #require(second.pairingPayload))
        try await until("the second Mac heard") { second.onPhone == ["one"] }
        #expect(unlock.freeShowIDs.isEmpty)
        phone.stop(); second.stop()
    }

    @Test func aRestoredPhoneAsksToPairAgain() async throws {
        let p = try Pair()
        defer { p.stop() }
        try await p.pair()
        p.phone.stop()
        let restored = SyncModel(role: .phone, base: p.phoneFolder.url, secrets: MemorySecrets(), transport: p.transport)
        restored.syncNow()
        try await until("told") { restored.failure?.contains("again") == true }
        restored.stop()
    }

    @Test func aForgottenPhoneIsShutOut() async throws {
        let p = try Pair()
        defer { p.stop() }
        try await p.pair()
        // A second phone keeps the Mac listening.
        let folder = try TempFolder(), library = try FakeLibrary()
        let other = SyncModel(role: .phone, base: folder.url, secrets: MemorySecrets(), transport: p.transport)
        other.patience = 0.05
        other.connect(library: library, unlock: .locked(folder.url))
        p.mac.beginPairing()
        other.pair(scanned: try #require(p.mac.pairingCode))
        try await until("second") { other.isConnected && p.mac.paired.count == 2 }
        #expect(Set(p.mac.paired).count == 2, "told apart by name")
        defer { other.stop() }

        p.mac.forget(device: p.mac.paired[1]) // most recent first, so this is the first phone
        #expect(p.macSecrets.count == 1)
        try await until("shut out") { p.phone.failure != nil }
        #expect(other.isConnected)
    }

    @Test func aFileChangedWhileCopyingIsNotMixed() async throws {
        let p = try Pair()
        defer { p.stop() }
        try p.macLibrary.add("one")
        let source = try p.macLibrary.syncSource(showID: "one"), offer = try SyncOffer(source)
        try Data(repeating: 1, count: 700_000).write(to: source.files[0].url)
        await #expect(throws: SyncProblem.self) { try await offer.send(0, from: 0, to: Silent()) { _ in } }
    }

    private final class Silent: SyncLink {
        func send(_ message: SyncMessage) async throws {}
        func receive() async throws -> SyncMessage { throw SyncProblem.dropped }
        func close() {}
    }
}

/// The shipping library on both ends, over files it reads itself.
@MainActor @Suite(.serialized) struct SyncLibraryTests {
    private func library(_ temp: TempFolder, _ sort: @escaping @Sendable ([InputFile]) -> SortResult) -> LibraryStore {
        let scanner = FolderScanner(readTags: { _, _ in AudioInfo() }, sort: sort, engine: "test")
        return LibraryStore(directory: temp.url.appending(path: "library"), scanner: scanner)
    }

    @Test func theMacsAnswerAndCorrectionsArriveInThePhonesLibrary() async throws {
        let macTemp = try TempFolder(), phoneTemp = try TempFolder(), music = try TempFolder(), transport = testTransport()
        let show = music.url.appending(path: "tape 7")
        try FileManager.default.createDirectory(at: show, withIntermediateDirectories: true)
        for n in 1...2 { try Data(repeating: UInt8(n), count: 5_000).write(to: show.appending(path: "\(n).flac")) }

        // The Mac knows the show; the phone's own sorting would make nothing of it.
        let macLibrary = library(macTemp) { files in
            let tracks = files.enumerated().map { SortedTrack(number: $0 + 1, title: .init("Song \($0 + 1)", .sure), file: $1.path) }
            return SortResult(shows: [SortedShow(id: "tape", band: .init("The Invented", .likely), date: .init(ShowDate(2001, 2, 3), .sure), place: .unknown,
                                                 tracks: tracks, order: .sure, folders: ["tape 7"])])
        }
        let phoneLibrary = library(phoneTemp) { SortResult(loose: $0.map(\.path)) }
        try await macLibrary.addFolder(music.url, isAppOwned: true)
        macLibrary.apply(ShowEdit(band: "The Corrected", titles: [2: "Finale"], order: [2, 1], isConfirmed: true), to: "tape")

        let mac = SyncModel(role: .mac, base: macTemp.url, secrets: MemorySecrets(), transport: transport)
        let phone = SyncModel(role: .phone, base: phoneTemp.url, secrets: MemorySecrets(), transport: transport)
        mac.patience = 0.05; phone.patience = 0.05
        let unlocks = (UnlockStore.locked(macTemp.url), UnlockStore.locked(phoneTemp.url))
        mac.connect(library: macLibrary, unlock: unlocks.0); phone.connect(library: phoneLibrary, unlock: unlocks.1)
        defer { mac.stop(); phone.stop() }
        mac.beginPairing()
        phone.pair(scanned: try #require(mac.pairingPayload))
        try await until("paired") { phone.isConnected && mac.isConnected }
        mac.setWanted(true, showID: "tape")
        try await until("on the phone's shelf") { phoneLibrary.show(id: "tape")?.isConfirmed == true }

        let copy = try #require(phoneLibrary.show(id: "tape"))
        #expect(copy.show.band.value == "The Corrected" && copy.show.tracks.map(\.title.value) == ["Finale", "Song 1"])
        #expect(phoneLibrary.loose.isEmpty && phoneLibrary.folders.map(\.isAppOwned) == [true])
        let first = try #require(phoneLibrary.queueItems(for: copy).first)
        #expect(try Data(contentsOf: phoneLibrary.url(for: first)) == Data(repeating: 2, count: 5_000))

        // A later correction on the Mac arrives by itself, with no file changed.
        macLibrary.apply(ShowEdit(band: "Third Time", titles: [2: "Finale"], order: [2, 1], isConfirmed: true), to: "tape")
        try await until("corrected again") { phoneLibrary.show(id: "tape")?.show.band.value == "Third Time" }

        phone.removeFromPhone(showID: "tape")
        try await until("off the shelf") { phoneLibrary.shows.isEmpty && phoneLibrary.folders.isEmpty && mac.wanted.isEmpty }
        #expect(try FileManager.default.contentsOfDirectory(atPath: show.path).sorted() == ["1.flac", "2.flac"])
    }
}

@Suite struct SyncFolderTests {
    private let hash = [UInt8](repeating: 3, count: 32)

    @Test func partsHashWhatWasThereBefore() throws {
        let temp = try TempFolder(), url = temp.url.appending(path: "x.part")
        let whole = Data((0..<100_000).map { UInt8($0 & 255) })
        let first = try SyncPart(url, from: 0)
        try first.append([UInt8](whole.prefix(60_000)))
        let second = try SyncPart(url, from: 50_000)
        #expect(second.size == 50_000)
        try second.append([UInt8](whole.dropFirst(50_000)))
        let digest = try second.finish()
        #expect(try Data(contentsOf: url) == whole)
        let again = try SyncPart(url, from: 100_000)
        #expect(try again.finish() == digest)
    }

    @Test func onlyCopiesCanBeRemoved() throws {
        let temp = try TempFolder(), folder = SyncFolder(base: temp.url.appending(path: "base"))
        try folder.prepare()
        let mine = temp.url.appending(path: "mine.flac")
        try Data([1]).write(to: mine)
        for id in ["../../mine.flac", "../mine.flac", "", "/", mine.path] { folder.remove(id) }
        #expect(FileManager.default.fileExists(atPath: mine.path))
        #expect(FileManager.default.fileExists(atPath: folder.copies.path))
    }

    @Test func settingsSurviveAndNamesDiffer() throws {
        let temp = try TempFolder(), url = temp.url.appending(path: "a/devices.json")
        var settings = SyncSettings()
        settings.devices = [.init(id: "1", name: settings.freeName("iPhone", for: "1"), lastSeen: .now)]
        settings.devices.append(.init(id: "2", name: settings.freeName("iPhone", for: "2"), lastSeen: .now))
        try settings.save(url)
        let back = try SyncSettings.load(url)?.settings
        #expect(back?.deviceID == settings.deviceID && back?.devices.map(\.name) == ["iPhone", "iPhone (2)"])
    }

    @Test func aDamagedListIsKeptAndAnOlderOneIsRead() throws {
        let temp = try TempFolder(), url = temp.url.appending(path: "devices.json")
        #expect(try SyncSettings.load(url) == nil)
        try Data(#"{"deviceID":"X","devices":[{"id":"1","name":"iPhone"}],"later":3}"#.utf8).write(to: url)
        let old = try #require(try SyncSettings.load(url))
        #expect(old.settings.deviceID == "X" && old.settings.devices.count == 1 && !old.isDamaged)
        try Data("{ not json".utf8).write(to: url)
        #expect(try SyncSettings.load(url)?.isDamaged == true)
        #expect(try Data(contentsOf: temp.url.appending(path: "devices.damaged.json")) == Data("{ not json".utf8))
    }

    @Test func aCopyLeftAsideByACrashComesBack() throws {
        let temp = try TempFolder(), folder = SyncFolder(base: temp.url), key = SyncNames.key(for: "one")
        try folder.prepare()
        let aside = folder.copying.appending(path: key).appending(path: "old")
        try FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
        try Data([1]).write(to: aside.appending(path: "1.flac"))
        folder.recover()
        #expect(try Data(contentsOf: folder.copies.appending(path: key).appending(path: "1.flac")) == Data([1]))
        // With a newer copy in place, the old one goes.
        try FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
        folder.recover()
        #expect(!FileManager.default.fileExists(atPath: aside.path))
        #expect(FileManager.default.fileExists(atPath: folder.copies.appending(path: key).appending(path: "1.flac").path))
    }

    @Test func proofsBelongToOneKeyAndOneDevice() {
        let key = SyncKey.random(), proof = key.proof(nonce: hash, macID: "m", deviceID: "p")
        #expect(key.accepts(proof, nonce: hash, macID: "m", deviceID: "p"))
        #expect(!key.accepts(proof, nonce: hash, macID: "m", deviceID: "q"))
        #expect(!key.accepts(proof, nonce: [1], macID: "m", deviceID: "p"))
        #expect(!SyncKey.random().accepts(proof, nonce: hash, macID: "m", deviceID: "p"))
        #expect(!key.accepts([], nonce: hash, macID: "m", deviceID: "p"))
    }
}
