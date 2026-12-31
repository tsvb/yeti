import Foundation
import ShowKit
import Testing
@testable import ShowShelf

@MainActor struct LibraryEditTests {
    @Test func aCorrectionAnswersItsOwnQuestionOnly() {
        var show = SortedShow.sample(band: nil, date: nil)
        show.questions = [Question(.band, "Who is this?"), Question(.date, "When was this?")]
        let fixed = ShowEdit(band: "The Lamplighters").applied(to: show)
        #expect(fixed.band == Finding("The Lamplighters", .sure, evidence: [ShowEdit.evidence]))
        #expect(fixed.questions.map(\.topic) == [.date])
        #expect(!fixed.isSorted)
        let done = ShowEdit(band: "The Lamplighters", date: ShowDate(1977, 5, 8)).applied(to: show)
        #expect(done.isSorted)
    }

    @Test func confirmingSettlesAShowEvenWithAnUnknownDate() async throws {
        let folder = try TestFolder()
        try folder.write("A/1.flac", "A|One")
        var scanner = FolderScanner.fake()
        scanner.sort = { _ in SortResult(shows: [.sample(date: nil, songs: ["One"])]) }
        let store = folder.store(scanner)
        try await store.addFolder(folder.root)
        #expect(store.needsALook.count == 1)
        store.apply(ShowEdit(isConfirmed: true), to: "s1")
        #expect(store.sorted.count == 1 && store.needsALook.isEmpty)
        #expect(store.shows[0].show.date.value == nil)
        store.clearEdit(for: "s1")
        #expect(store.needsALook.count == 1 && store.edit(for: "s1") == nil)
    }

    @Test func correctionsAfterANewOrderLandOnTheRightSong() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One", "Two", "Three"])
        let store = folder.store()
        try await store.addFolder(folder.root)
        let id = store.shows[0].id
        store.apply(ShowEdit(order: [3, 1]), to: id)
        #expect(store.shows[0].show.tracks.map(\.title.value) == ["Three", "One", "Two"])
        #expect(store.shows[0].show.tracks.map(\.number) == [1, 2, 3])
        #expect(store.edit(for: id)?.order == [3, 1, 2])
        var edit = try #require(store.edit(for: id))
        edit.titles[3] = "Third"
        store.apply(edit, to: id)
        #expect(store.shows[0].show.tracks.map(\.title.value) == ["Third", "One", "Two"])
        #expect(store.queueItems(for: store.shows[0]).map(\.title) == ["Third", "One", "Two"])
        #expect(store.queueItems(for: store.shows[0], from: 2).map(\.title) == ["One", "Two"])
    }

    @Test func correctionsFollowAShowWhoseFilesChanged() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One", "Two", "Three"])
        let store = folder.store()
        try await store.addFolder(folder.root)
        let old = store.shows[0]
        store.apply(ShowEdit(date: ShowDate(1980, 1, 2), titles: [2: "Second", 3: "Third"]), to: old.id)
        store.setFavorite(true, showID: old.id)

        // A song appears at the front, so every number shifts; another is gone for now.
        try folder.write("A/0.flac", "A|Zero")
        try folder.remove("A/3.flac")
        await store.rescan()
        let new = store.shows[0]
        #expect(store.shows.count == 1 && new.id != old.id)
        #expect(new.show.tracks.map(\.title.value) == ["Zero", "One", "Second"])
        #expect(new.show.date.value == ShowDate(1980, 1, 2) && new.isFavorite && new.addedAt == old.addedAt)
        #expect(store.currentID(for: old.id) == new.id)
        #expect(store.knownIDs(for: new.id).contains(old.id))

        // A correction made meanwhile must not lose the one for the missing song.
        store.apply(ShowEdit(date: ShowDate(1980, 1, 3), titles: [3: "Second again"]), to: new.id)
        try folder.write("A/3.flac", "A|Three")
        await store.rescan()
        #expect(store.shows[0].show.tracks.map(\.title.value) == ["Zero", "One", "Second again", "Third"])
        #expect(store.shows[0].show.date.value == ShowDate(1980, 1, 3))
        #expect(store.knownIDs(for: store.shows[0].id).isSuperset(of: [old.id, new.id]))
    }

    @Test func correctionsWaitForAShowThatIsGoneAndFindItInAnotherFolder() async throws {
        let folder = try TestFolder()
        try folder.addShow("Old/A", songs: ["One", "Two"])
        try folder.addShow("Old/B", songs: ["Other"])
        let store = folder.store()
        try await store.addFolder(folder.root.appendingPathComponent("Old"))
        store.apply(ShowEdit(band: "Mine"), to: try #require(store.shows.first { $0.show.tracks.count == 2 }).id)
        store.removeFolder(store.folders[0].id)
        #expect(store.shows.isEmpty)
        try FileManager.default.moveItem(at: folder.root.appendingPathComponent("Old"), to: folder.root.appendingPathComponent("New"))
        try folder.write("New/A/9.flac", "Old/A|Nine")
        try await store.addFolder(folder.root.appendingPathComponent("New"))
        #expect(store.shows.filter(\.isEdited).map(\.show.band.value) == ["Mine"])
        #expect(store.shows.first(where: \.isEdited)?.show.tracks.count == 3)
    }

    @Test func thePathAloneNeverMatchesAcrossFolders() {
        let here = UUID(), there = UUID()
        let matcher = ShowMatcher([(id: "x", folderID: here, tracks: [TrackKey(path: "CD1/01.shn"), TrackKey(path: "CD1/02.shn")])])
        #expect(matcher.best(for: [TrackKey(path: "CD1/01.shn")], folderID: here) == "x")
        #expect(matcher.best(for: [TrackKey(path: "CD1/01.shn")], folderID: there) == nil)
    }

    @Test func aSharedFillerTrackIsNotTheSameShow() {
        let folder = UUID()
        let old = (0..<10).map { TrackKey(hash: "a\($0)", path: "a/\($0)") } + [TrackKey(hash: "blank", path: "a/z")]
        let new = (0..<10).map { TrackKey(hash: "b\($0)", path: "b/\($0)") } + [TrackKey(hash: "blank", path: "b/z")]
        #expect(ShowMatcher([(id: "x", folderID: folder, tracks: old)]).best(for: new, folderID: folder) == nil)
    }

    @Test func theSameRecordingInTwoFoldersIsOneShow() async throws {
        let folder = try TestFolder()
        try folder.addShow("Mac/A", songs: ["One", "Two"])
        try FileManager.default.copyItem(at: folder.root.appendingPathComponent("Mac"), to: folder.root.appendingPathComponent("Backup"))
        let store = folder.store()
        try await store.addFolder(folder.root.appendingPathComponent("Mac"))
        try await store.addFolder(folder.root.appendingPathComponent("Backup"))
        #expect(store.shows.count == 1)
        #expect(store.shows[0].show.duplicates.map(\.folder) == ["Backup/A"])
        #expect(store.shows[0].folderID == store.folders[0].id)
        // With the first drive away, the copy plays.
        try FileManager.default.moveItem(at: folder.root.appendingPathComponent("Mac"), to: folder.root.appendingPathComponent("Gone"))
        await store.refreshAvailability()
        #expect(store.shows.count == 1 && store.shows[0].isAvailable && store.shows[0].folderID == store.folders[1].id)
    }

    @Test func damagedRecordsAreSetAsideNotReplaced() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One"])
        let first = folder.store()
        try await first.addFolder(folder.root)
        let listener = folder.records.appendingPathComponent("listener.json")
        try Data("{\"version\":1,\"content\":{\"half".utf8).write(to: listener)
        let store = folder.store()
        await store.load()
        #expect(store.recordsProblem != nil && store.shows.count == 1)
        store.setFavorite(true, showID: store.shows[0].id)
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder.records.path).filter { $0.hasPrefix("listener.unreadable") }
        #expect(kept.count == 1)
        #expect(try String(contentsOf: folder.records.appendingPathComponent(kept[0]), encoding: .utf8).hasSuffix("half"))
        let again = folder.store()
        await again.load()
        #expect(again.shows[0].isFavorite)
    }

    @Test func damagedCorrectionsComeBackFromTheSpareCopy() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One"])
        let first = folder.store()
        try await first.addFolder(folder.root)
        first.apply(ShowEdit(band: "Mine"), to: first.shows[0].id)
        await folder.store().load()
        for name in ["listener", "folders"] { try Data("{\"ver".utf8).write(to: folder.records.appendingPathComponent(name + ".json")) }
        // Twice: what came from the spare has to be a real file again.
        for launch in 1...2 {
            let store = folder.store()
            await store.load()
            #expect(store.folders.count == 1 && store.shows.map(\.show.band.value) == ["Mine"])
            #expect((store.recordsProblem != nil) == (launch == 1))
        }
    }

    /// What version 1 wrote has to load in every later version. Never edit this text to make the test pass.
    @Test func correctionsSavedByVersionOneStillLoad() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One", "Two"])
        try FileManager.default.createDirectory(at: folder.records, withIntermediateDirectories: true)
        let saved = """
        {"version":1,"content":{"old-id":{"folderID":"6F0B2E1C-3A7D-4B52-9C1E-0D5A8E7F4B21","isFavorite":true,"isConfirmed":false,
        "band":"Mine","date":{"year":1980,"month":1,"day":2},"place":{"venue":"Hall","city":"Town"},
        "tracks":[{"hash":"A|One","path":"A/1.flac"},{"hash":"A|Two","path":"A/2.flac","start":0}],
        "titles":[{"track":{"hash":"A|Two","path":"A/2.flac"},"text":"Second"}],
        "order":[{"hash":"A|Two","path":"A/2.flac"},{"hash":"A|One","path":"A/1.flac"}]}}}
        """
        try Data(saved.utf8).write(to: folder.records.appendingPathComponent("listener.json"))
        let store = folder.store()
        try await store.addFolder(folder.root)
        let item = try #require(store.shows.first)
        #expect(store.recordsProblem == nil && item.isFavorite && item.show.band.value == "Mine")
        #expect(item.show.date.value == ShowDate(1980, 1, 2) && item.show.place.value == Place(venue: "Hall", city: "Town"))
        #expect(item.show.tracks.map(\.title.value) == ["Second", "One"])
    }

    @Test func recordsFromANewerVersionAreKept() throws {
        let folder = try TestFolder()
        let files = LibraryFiles(directory: folder.records)
        try FileManager.default.createDirectory(at: folder.records, withIntermediateDirectories: true)
        try Data("{\"version\":99,\"content\":[1]}".utf8).write(to: folder.records.appendingPathComponent("folders.json"))
        #expect(files.load([Int].self, "folders") == nil)
        #expect(files.problems == ["folders"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.records.path).count == 1)
    }

    @Test func queueLineReadsLikeATicket() async throws {
        #expect(ShowText.line(.sample(), locale: Locale(identifier: "en_US")) == "May 8, 1977 · Barton Hall, Ithaca, NY")
        #expect(ShowText.date(ShowDate(1977, 5), locale: Locale(identifier: "en_US")) == "May 1977")
        #expect(ShowText.date(ShowDate(1977)) == "1977")
        #expect(ShowText.line(.sample(date: nil, place: nil)) == "")
    }
}
