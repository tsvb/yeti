import Foundation
import ShowKit
import Testing
@testable import ShowShelf

/// Folders that the fake engine joins when they share a name ("Marsh 1", "Marsh 2") and keeps apart as the listener says.
private extension FolderScanner {
    static func joining(sorts: Counter? = nil) -> FolderScanner {
        @Sendable func sorted(_ files: [InputFile], _ grouping: FolderGrouping) -> SortResult {
            sorts?.add()
            let audio = files.filter { $0.audio != nil }
            func folder(_ path: String) -> String { path.split(separator: "/").dropLast().joined(separator: "/") }
            var byFolder: [String: [String]] = [:]
            for file in audio { byFolder[folder(file.path), default: []].append(file.path) }
            var groups: [(paths: [String], origin: ShowOrigin?)] = [], taken = Set<String>()
            for parts in grouping.together { groups.append((parts.flatMap { $0 }, ShowOrigin(.joined, parts: parts))); taken.formUnion(parts.joined()) }
            for parts in grouping.apart { for part in parts { groups.append((part, ShowOrigin(.divided, parts: parts))) }; taken.formUnion(parts.joined()) }
            let left = byFolder.mapValues { $0.filter { !taken.contains($0) } }.filter { !$0.value.isEmpty }
            for (_, list) in Dictionary(grouping: left, by: { String($0.key.split(separator: " ")[0]) }).sorted(by: { $0.key < $1.key }) {
                let parts = list.sorted { $0.key < $1.key }.map { $0.value.sorted() }
                groups.append((parts.flatMap { $0 }, parts.count > 1 ? ShowOrigin(.joined, parts: parts) : nil))
            }
            return SortResult(shows: groups.map { group in
                let infos = group.paths.map { path in audio.first { $0.path == path }!.audio! }
                // "3" in "Marsh 1977-5-3" would be too much for a fake: the day is the folder's last word.
                let day = folder(group.paths[0]).split(separator: " ").last.flatMap { Int($0) }
                var show = SortedShow.sample(id: infos.compactMap(\.audioHash).joined(separator: ","), date: day.map { ShowDate(1977, 5, $0) },
                                             songs: infos.map { $0.tags.title ?? "" }, files: group.paths, folder: folder(group.paths[0]))
                show.origin = group.origin
                return show
            })
        }
        var scanner = fake()
        scanner.sort = { sorted($0, FolderGrouping()) }
        scanner.sortGrouped = { sorted($0, $1) }
        return scanner
    }
}

@MainActor struct LibraryGroupingTests {
    private let folder: TestFolder
    init() throws { folder = try TestFolder() }

    private func marsh() async throws -> LibraryStore {
        try folder.addShow("Marsh 1", songs: ["One", "Two"])
        try folder.addShow("Marsh 2", songs: ["Three", "Four", "Five"])
        try folder.addShow("Other 9", songs: ["Else"])
        let store = folder.store(.joining())
        try await store.addFolder(folder.root)
        #expect(store.shows.map(\.show.tracks.count).sorted() == [1, 5])
        return store
    }
    private func whole(_ store: LibraryStore) throws -> ShelfShow { try #require(store.shows.first { $0.show.tracks.count == 5 }) }
    private func parts(_ store: LibraryStore) -> [ShelfShow] { store.shows.filter { $0.show.origin?.kind == .divided }.sorted { $0.show.tracks.count < $1.show.tracks.count } }

    @Test func aJoinedShowIsTakenApartAndPutBack() async throws {
        let store = try await marsh()
        let joined = try whole(store)
        await store.regroup(joined.id)
        #expect(parts(store).map(\.show.tracks.count) == [2, 3] && store.shows.count == 3)
        // Whoever still holds the old show finds its first part, and either part is known to have been it.
        #expect(store.show(id: joined.id)?.id == parts(store)[0].id)
        #expect(parts(store).allSatisfy { store.knownIDs(for: $0.id).contains(joined.id) && $0.addedAt == joined.addedAt })
        #expect(store.currentIDs(for: joined.id).sorted() == parts(store).map(\.id).sorted())
        // A song queued from the joined show still plays.
        #expect(try store.url(for: store.queueItems(for: joined)[4]).lastPathComponent == "3.flac")

        let halves = parts(store).map(\.id)
        await store.regroup(halves[1])
        #expect(try whole(store).id == joined.id && store.shows.count == 2)
        #expect(halves.allSatisfy { store.currentIDs(for: $0) == [joined.id] && store.knownIDs(for: joined.id).contains($0) })
        #expect(try FileManager.default.subpathsOfDirectory(atPath: folder.root.path).filter { $0.hasSuffix(".flac") }.count == 6)
    }

    @Test func theChoiceSurvivesAScanARestartAndANewFolderName() async throws {
        let store = try await marsh()
        await store.regroup(try whole(store).id)
        store.apply(ShowEdit(band: "Mine"), to: parts(store)[1].id)
        await store.rescan()
        #expect(parts(store).count == 2)
        try FileManager.default.moveItem(at: folder.root.appendingPathComponent("Marsh 2"), to: folder.root.appendingPathComponent("Marsh two"))
        try folder.write("Marsh 1/3.flac", "Marsh 1|Late")
        let sorts = Counter()
        let again = folder.store(.joining(sorts: sorts))
        await again.load()
        await again.rescan()
        #expect(sorts.value == 1)
        #expect(parts(again).contains { $0.show.tracks.count == 3 && $0.show.band.value == "Mine" && $0.show.folders == ["Marsh two"] })
        #expect(!again.shows.contains { $0.show.tracks.count > 4 })
        // Nothing has changed since: no second sorting.
        await again.rescan()
        #expect(sorts.value == 1)
    }

    @Test func correctionsGoWithTheirSongsAndComeBack() async throws {
        let store = try await marsh()
        let joined = try whole(store)
        store.apply(ShowEdit(band: "Mine", titles: [1: "First", 4: "Fourth"], order: [2, 1, 3, 5, 4], isConfirmed: true), to: joined.id)
        store.setFavorite(true, showID: joined.id)
        let before = store.edit(for: joined.id)

        await store.regroup(joined.id)
        let halves = parts(store)
        #expect(halves.map(\.show.band.value) == ["Mine", "Mine"] && halves.allSatisfy { $0.isFavorite && !$0.isConfirmed })
        #expect(halves.map { $0.show.tracks.map(\.title.value) } == [["Two", "First"], ["Three", "Five", "Fourth"]])

        await store.regroup(halves[0].id)
        #expect(store.edit(for: joined.id) == before)
        #expect(try whole(store).isFavorite && whole(store).isConfirmed)
    }

    @Test func aDateSaidOfTheWholeIsNotForcedOnAnotherNight() async throws {
        let store = try await marsh()
        let joined = try whole(store)
        // The folder says the 1st, and the listener knows better. Of the other folder's 2nd nothing was said.
        store.apply(ShowEdit(date: ShowDate(1978, 6, 7)), to: joined.id)
        await store.regroup(joined.id)
        #expect(parts(store).map(\.show.date.value) == [ShowDate(1978, 6, 7), ShowDate(1977, 5, 2)])
    }

    @Test func whatIsSaidOfThePartsReachesTheWhole() async throws {
        let store = try await marsh()
        await store.regroup(try whole(store).id)
        var halves = parts(store)
        store.apply(ShowEdit(band: "Mine", date: ShowDate(1979, 1, 1), titles: [2: "Second"]), to: halves[0].id)
        store.apply(ShowEdit(band: "Mine", date: ShowDate(1979, 1, 2), titles: [1: "Third"], order: [3, 1, 2]), to: halves[1].id)
        store.setFavorite(true, showID: halves[1].id)
        await store.regroup(halves[0].id)
        let joined = try whole(store)
        #expect(joined.show.band.value == "Mine" && joined.isFavorite)
        #expect(joined.show.tracks.map(\.title.value) == ["One", "Second", "Five", "Third", "Four"])
        // The whole is read as the first part's night, so that part's correction holds. Taken apart again, each has its own back.
        #expect(joined.show.date.value == ShowDate(1979, 1, 1))
        await store.regroup(joined.id)
        halves = parts(store)
        #expect(halves.map(\.show.date.value) == [ShowDate(1979, 1, 1), ShowDate(1979, 1, 2)] && halves.map(\.isFavorite) == [false, true])
    }

    @Test func aSecondCopyInAnotherFolderFollows() async throws {
        try folder.addShow("Mac/Marsh 1", songs: ["One", "Two"])
        try folder.addShow("Mac/Marsh 2", songs: ["Three", "Four", "Five"])
        try FileManager.default.copyItem(at: folder.root.appendingPathComponent("Mac"), to: folder.root.appendingPathComponent("Backup"))
        let store = folder.store(.joining())
        try await store.addFolder(folder.root.appendingPathComponent("Mac"))
        try await store.addFolder(folder.root.appendingPathComponent("Backup"))
        let joined = try whole(store)
        store.apply(ShowEdit(band: "Mine"), to: joined.id)
        await store.regroup(joined.id)
        #expect(store.shows.count == 2 && parts(store).allSatisfy { $0.show.band.value == "Mine" && $0.show.duplicates.count == 1 })
        await store.regroup(parts(store)[0].id)
        #expect(store.shows.count == 1)
        #expect(try whole(store).show.band.value == "Mine")
    }

    @Test func theChoiceOutlivesItsFolderAndMovesIntoALargerOne() async throws {
        try folder.addShow("In/Marsh 1", songs: ["One", "Two"])
        try folder.addShow("In/Marsh 2", songs: ["Three", "Four", "Five"])
        let store = folder.store(.joining())
        try await store.addFolder(folder.root.appendingPathComponent("In"))
        await store.regroup(try whole(store).id)
        try await store.addFolder(folder.root)
        #expect(store.folders.count == 1 && parts(store).count == 2)
        store.removeFolder(store.folders[0].id)
        try await store.addFolder(folder.root.appendingPathComponent("In"))
        #expect(parts(store).count == 2)
    }

    /// The real engine, on a folder of two discs.
    @Test func theRealEngineFollowsTheChoice() async throws {
        for (disc, songs) in [("CD1", 3), ("CD2", 4)] {
            for n in 1...songs { try folder.write("Harbor Lights 1998-07-11/\(disc)/0\(n).flac", "\(disc) \(n)") }
        }
        var scanner = FolderScanner.fake()
        scanner.sort = { Sorter.sort($0) }
        let store = folder.store(scanner)
        try await store.addFolder(folder.root)
        #expect(store.shows.map(\.show.tracks.count) == [7] && store.shows.first?.show.origin?.kind == .joined)
        await store.regroup(try #require(store.shows.first).id)
        #expect(store.shows.map(\.show.tracks.count).sorted() == [3, 4])
        await store.regroup(try #require(store.shows.first).id)
        #expect(store.shows.map(\.show.tracks.count) == [7])
    }
}

@Suite struct GroupingCorrections {
    private func entry(_ change: (inout ListenerEntry) -> Void) -> ListenerEntry {
        var entry = ListenerEntry(folderID: UUID(), tracks: [])
        change(&entry)
        return entry
    }

    @Test func correctionsThatDisagreeDoNotCount() {
        let shares = [entry { $0.band = "Mine"; $0.date = ShowDate(1979, 1, 1); $0.unknown = [.place] }, entry { $0.band = "Mine"; $0.date = ShowDate(1979, 1, 2); $0.unknown = [.place, .date] }]
        let one = ListenerEntry.merged(shares, areAll: true, isWhole: true, tracks: [])
        #expect(one?.band == "Mine" && one?.date == nil && one?.unknown == [.place])
        #expect(ListenerEntry.merged([], areAll: false, isWhole: true, tracks: []) == nil)
    }

    @Test func aWholeIsConfirmedOnlyWhenAllOfItWas() {
        let yes = entry { $0.isConfirmed = true }, no = entry { $0.isFavorite = true }
        #expect(ListenerEntry.merged([yes, yes], areAll: true, isWhole: true, tracks: [])?.isConfirmed == true)
        #expect(ListenerEntry.merged([yes, no], areAll: true, isWhole: true, tracks: [])?.isConfirmed == false)
        #expect(ListenerEntry.merged([yes], areAll: false, isWhole: true, tracks: []) == nil)
        #expect(ListenerEntry.merged([yes], areAll: true, isWhole: false, tracks: []) == nil)
    }
}
