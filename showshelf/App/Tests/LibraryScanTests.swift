import Foundation
import ShowKit
import Testing
@testable import ShowShelf

@MainActor struct LibraryScanTests {
    struct Item: Equatable { var path: String; var bytes: Data?; var modified: Date?; var size: Int? }

    func snapshot(_ root: URL) throws -> [Item] {
        try FileManager.default.subpathsOfDirectory(atPath: root.path).sorted().map { path in
            let full = root.appendingPathComponent(path).path
            let info = try FileManager.default.attributesOfItem(atPath: full)
            return Item(path: path, bytes: FileManager.default.contents(atPath: full), modified: info[.modificationDate] as? Date, size: info[.size] as? Int)
        }
    }

    @Test func aScanLeavesEveryFileExactlyAsItWas() async throws {
        let folder = try TestFolder()
        try folder.addShow("Band A", songs: ["One", "Two"])
        try folder.write("Band A/info.txt", "Band A\n5/8/77")
        try folder.write("Band A/.DS_Store", "x")
        try folder.write("Band A/cover.jpg", "not a picture")
        try folder.writeWAV("Lamplighters 1977-05-08/01 Opener.wav", seed: 1)
        try folder.writeWAV("Lamplighters 1977-05-08/02 Closer.wav", seed: 2)
        let past = Date(timeIntervalSince1970: 1_000_000_000)
        for path in try FileManager.default.subpathsOfDirectory(atPath: folder.root.path) {
            try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: folder.root.appendingPathComponent(path).path)
        }
        let before = try snapshot(folder.root)
        // The real reader and engine, then every action that could be tempted to write.
        let store = folder.store(FolderScanner())
        try await store.addFolder(folder.root)
        await store.rescan()
        for show in store.shows {
            store.apply(ShowEdit(band: "Someone", titles: [1: "New"]), to: show.id)
            _ = store.artworkData(for: show.id)
        }
        let other = TestFolder.self
        let second = LibraryStore(directory: folder.base.appendingPathComponent("Other"), bookmarks: other.plainBookmarks, scanner: .fake())
        try await second.addFolder(folder.root)
        #expect(second.shows.count == 2)
        second.apply(ShowEdit(band: "Someone", titles: [1: "New"], order: [2, 1]), to: second.shows[0].id)
        _ = second.artworkData(for: second.shows[0].id)
        second.removeFolder(second.folders[0].id)
        #expect(try snapshot(folder.root) == before)
    }

    @Test func theRealReaderAndEngineAccountForEveryAudioFile() async throws {
        let folder = try TestFolder()
        try folder.writeWAV("Lamplighters 1977-05-08/01 Opener.wav", seed: 1)
        try folder.writeWAV("Lamplighters 1977-05-08/02 Closer.wav", seed: 2)
        let store = folder.store(FolderScanner())
        try await store.addFolder(folder.root)
        #expect(store.loose.count + store.shows.flatMap(\.show.tracks).count == 2)
        #expect(store.scan == .idle && store.reports[store.folders[0].id] == ScanReport())
    }

    @Test func walkSkipsHiddenFilesLinksAndSystemFolders() throws {
        let folder = try TestFolder()
        try folder.write("A/1.flac", "x")
        try folder.write("A/._1.flac", "x")
        try folder.write(".Trashes/2.flac", "x")
        try folder.write("__MACOSX/3.flac", "x")
        try folder.write("A/.4.flac.icloud", "x")
        try FileManager.default.createSymbolicLink(at: folder.root.appendingPathComponent("loop"), withDestinationURL: folder.root)
        let listing = try FolderWalker.list(folder.root)
        #expect(listing.files.map(\.path) == ["A/1.flac", "A/4.flac"])
        #expect(listing.files.map(\.isPlaceholder) == [false, true])
    }

    @Test func cloudOnlyFilesAreReportedAndNotOpened() async throws {
        let folder = try TestFolder()
        try folder.write("A/1.flac", "A|One")
        try folder.write("A/.2.flac.icloud", "x")
        let reads = Counter()
        let store = folder.store(.fake(reads: reads))
        try await store.addFolder(folder.root)
        #expect(reads.value == 1)
        #expect(store.reports[store.folders[0].id]?.notDownloaded == ["A/2.flac"])
    }

    @Test func anUnchangedFolderIsNeitherReadNorSortedAgain() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One", "Two"])
        try folder.write("A/notes.txt", "hello")
        let reads = Counter(), sorts = Counter()
        let store = folder.store(.fake(reads: reads, sorts: sorts))
        try await store.addFolder(folder.root)
        await store.rescan()
        #expect(reads.value == 2 && sorts.value == 1)
        try folder.write("A/3.flac", "A|Three")
        await store.rescan()
        #expect(reads.value == 3 && sorts.value == 2)
        #expect(store.shows.first?.show.tracks.count == 3)
        // A new build of the app sorts again without opening the audio.
        let updated = folder.store(.fake(reads: reads, sorts: sorts, engine: "newer"))
        await updated.rescan()
        #expect(reads.value == 3 && sorts.value == 3)
    }

    @Test func textReachesTheEngineOnEveryScan() async throws {
        let folder = try TestFolder()
        try folder.write("A/1.flac", "A|One")
        try folder.write("A/notes.txt", "hello")
        let seen = Counter()
        var scanner = FolderScanner.fake()
        scanner.sort = { files in
            if files.contains(where: { $0.text == Array("hello".utf8) }) { seen.add() }
            return SortResult()
        }
        let store = folder.store(scanner)
        try await store.addFolder(folder.root)
        try folder.write("A/2.flac", "A|Two")
        await store.rescan()
        #expect(seen.value == 2)
    }

    @Test func aMissingDriveKeepsShowsAndCorrections() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One", "Two"])
        let store = folder.store()
        try await store.addFolder(folder.root)
        let id = store.shows[0].id
        store.apply(ShowEdit(band: "Right Name"), to: id)
        store.setFavorite(true, showID: id)

        let away = folder.base.appendingPathComponent("Away")
        try FileManager.default.moveItem(at: folder.root, to: away)
        await store.rescan()
        #expect(store.shows.map(\.isAvailable) == [false])
        #expect(store.shows[0].show.band.value == "Right Name")
        #expect(throws: LibraryError.notConnected("Shows")) { try store.url(for: store.queueItems(for: store.shows[0])[0]) }
        guard case .failed = store.scan else { Issue.record("The listener should be told"); return }

        // Still true after a relaunch without the drive.
        let relaunched = folder.store()
        await relaunched.load()
        #expect(relaunched.shows.map(\.isAvailable) == [false])
        #expect(relaunched.shows[0].isFavorite && relaunched.shows[0].isEdited)

        try FileManager.default.moveItem(at: away, to: folder.root)
        await relaunched.refreshAvailability()
        #expect(relaunched.shows.map(\.isAvailable) == [true])
        #expect(try Data(contentsOf: relaunched.url(for: relaunched.queueItems(for: relaunched.shows[0])[0])) == Data("A|One".utf8))
    }

    @Test func anEmptiedMountPointDoesNotClearTheShelf() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One"])
        let store = folder.store()
        try await store.addFolder(folder.root)
        try folder.remove("A")
        await store.rescan()
        #expect(store.shows.map(\.isAvailable) == [false])
    }

    @Test func aSubfolderThatWillNotOpenKeepsItsShow() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One"])
        try folder.addShow("B", songs: ["Two"])
        let store = folder.store()
        try await store.addFolder(folder.root)
        let path = folder.root.appendingPathComponent("B").path
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path) }
        guard (try? FileManager.default.contentsOfDirectory(atPath: path)) == nil else { return }  // running as root
        await store.rescan()
        #expect(store.shows.count == 2)
        #expect(store.reports[store.folders[0].id]?.unreadable == ["B"])
    }

    @Test func aDeletedShowLeavesTheShelf() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One"])
        try folder.addShow("B", songs: ["Two"])
        let store = folder.store()
        try await store.addFolder(folder.root)
        try folder.remove("B")
        await store.rescan()
        #expect(store.shows.map(\.show.band.value) == ["A"])
    }

    @Test func aCancelledScanKeepsWhatItRead() async throws {
        let folder = try TestFolder()
        for i in 0..<200 { try folder.write("A/\(i).flac", "A|\(i)") }
        let reads = Counter()
        var slow = FolderScanner.fake(reads: reads)
        let read = slow.readTags
        slow.readTags = { url, path in Thread.sleep(forTimeInterval: 0.01); return try read(url, path) }
        let store = folder.store(slow)
        let adding = Task { try await store.addFolder(folder.root) }
        while reads.value < 20 { try await Task.sleep(for: .milliseconds(5)) }
        store.cancelScan()
        try await adding.value
        #expect(store.scan == .idle)
        #expect(store.shows.isEmpty)
        #expect(reads.value < 200)
        await store.rescan()
        #expect(store.shows.first?.show.tracks.count == 200)
        // Only the few in flight when it stopped are read twice.
        #expect(reads.value < 220)
    }

    @Test func removingAFolderDuringItsScanForgetsIt() async throws {
        let folder = try TestFolder()
        for i in 0..<200 { try folder.write("A/\(i).flac", "A|\(i)") }
        let reads = Counter()
        var slow = FolderScanner.fake(reads: reads)
        let read = slow.readTags
        slow.readTags = { url, path in Thread.sleep(forTimeInterval: 0.01); return try read(url, path) }
        let store = folder.store(slow)
        let adding = Task { try await store.addFolder(folder.root) }
        while reads.value < 20 { try await Task.sleep(for: .milliseconds(5)) }
        store.removeFolder(store.folders[0].id)
        try await adding.value
        #expect(store.folders.isEmpty && store.shows.isEmpty)
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.records.path)
        #expect(!left.contains { $0.hasPrefix("files-") || $0.hasPrefix("shelf-") })
    }

    @Test func theSameFolderIsNotAddedTwiceAndAParentTakesOver() async throws {
        let folder = try TestFolder()
        try folder.addShow("Inner/A", songs: ["One", "Two"])
        try folder.addShow("B", songs: ["Three"])
        let store = folder.store()
        let inner = folder.root.appendingPathComponent("Inner")
        try await store.addFolder(inner)
        await #expect(throws: LibraryError.alreadyAdded("Inner")) { try await store.addFolder(inner) }
        store.apply(ShowEdit(titles: [2: "Second"]), to: store.shows[0].id)
        let added = store.shows[0].addedAt
        try await store.addFolder(folder.root)
        #expect(store.folders.map(\.name) == ["Shows"])
        #expect(store.shows.count == 2)
        let show = try #require(store.shows.first { $0.isEdited })
        #expect(show.show.tracks.map(\.title.value) == ["One", "Second"])
        #expect(show.addedAt == added && show.show.duplicates.isEmpty)
        await #expect(throws: LibraryError.alreadyAdded("Inner")) { try await store.addFolder(inner) }
    }

    @Test func aHiddenFolderChosenByItselfOutlivesItsParent() async throws {
        let folder = try TestFolder()
        try folder.addShow(".Vault/A", songs: ["One"])
        try folder.addShow("B", songs: ["Two"])
        let store = folder.store()
        try await store.addFolder(folder.root.appendingPathComponent(".Vault"))
        store.apply(ShowEdit(band: "Mine"), to: store.shows[0].id)
        try await store.addFolder(folder.root)
        #expect(store.folders.count == 2)
        #expect(Set(store.shows.map(\.show.band.value)) == ["Mine", "B"])
    }

    @Test func theAppsOwnFolderIsNotListedTwiceAfterItWasMissing() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One"])
        try await folder.store().addFolder(folder.root, isAppOwned: true)
        let away = folder.base.appendingPathComponent("Away")
        try FileManager.default.moveItem(at: folder.root, to: away)
        let store = folder.store()
        await store.load()
        #expect(store.shows.map(\.isAvailable) == [false])
        try FileManager.default.moveItem(at: away, to: folder.root)
        try await store.addFolder(folder.root, isAppOwned: true)
        #expect(store.folders.count == 1 && store.shows.map(\.isAvailable) == [true])
    }

    @Test func anUpdateThatReadsMoreForgetsNothingItCannotReadToday() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One", "Two"])
        let reads = Counter()
        let store = folder.store(.fake(reads: reads))
        try await store.addFolder(folder.root)
        // As if an older version had written it; meanwhile one file went to the cloud.
        let record = folder.records.appendingPathComponent(LibraryStore.cacheName(store.folders[0].id) + ".json")
        let old = try String(contentsOf: record, encoding: .utf8).replacingOccurrences(of: "\"reader\":\(ScanCache.currentReader)", with: "\"reader\":0")
        #expect(old.contains("\"reader\":0"))
        try Data(old.utf8).write(to: record)
        try folder.remove("A/2.flac")
        try folder.write("A/.2.flac.icloud", "x")
        await store.rescan()
        #expect(reads.value == 3)
        #expect(store.shows.map { $0.show.tracks.map(\.title.value) } == [["One", "Two"]])
        // Back again: now it is read by the new reader.
        try folder.remove("A/.2.flac.icloud")
        try folder.write("A/2.flac", "A|Two")
        await store.rescan()
        #expect(reads.value == 4)
    }

    @Test func theSystemsOwnBookmarksWork() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One"])
        let store = LibraryStore(directory: folder.records, scanner: .fake())
        try await store.addFolder(folder.root)
        let relaunched = LibraryStore(directory: folder.records, scanner: .fake())
        await relaunched.load()
        #expect(relaunched.shows.map(\.isAvailable) == [true])
        #expect(try Data(contentsOf: relaunched.url(for: relaunched.queueItems(for: relaunched.shows[0])[0])) == Data("A|One".utf8))
    }

    @Test func fileSourceReadsAnyRange() throws {
        let folder = try TestFolder()
        let bytes = (0..<200_000).map { UInt8(truncatingIfNeeded: $0 &* 31) }
        let url = folder.root.appendingPathComponent("x")
        try Data(bytes).write(to: url)
        let source = try FileSource(url)
        #expect(source.count == 200_000)
        for (offset, length) in [(0, 4), (65_530, 20), (3, 10), (199_990, 100), (1000, 150_000), (0, 200_000)] {
            #expect(try source.read(at: Int64(offset), length: length) == Array(bytes[offset..<min(200_000, offset + length)]))
        }
        #expect(try source.read(at: 200_000, length: 1).isEmpty)
        #expect(try source.read(at: -1, length: 1).isEmpty)
        #expect(try source.read(at: .max, length: .max).isEmpty)
    }
}
