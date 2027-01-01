import Foundation
import ShowKit
import Testing
@testable import ShowShelf
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A pretend service. Says what it was sent, and answers as it is told.
private final class PretendLookup: @unchecked Sendable {
    typealias Answer = @Sendable (LookupRequest, Int) async throws -> LookupReply
    private let lock = NSLock()
    private var _sent: [LookupRequest] = []
    private var _proofs: Set<String> = []
    private var atOnce = 0, _most = 0
    private var _answer: Answer
    init(_ answer: @escaping Answer) { _answer = answer }

    var sent: [LookupRequest] { lock.withLock { _sent } }
    var proofs: Set<String> { lock.withLock { _proofs } }
    var most: Int { lock.withLock { _most } }
    var answer: Answer { get { lock.withLock { _answer } } set { lock.withLock { _answer = newValue } } }

    var service: LookupService {
        LookupService { request, proof in
            let (turn, answer) = self.lock.withLock {
                self._sent.append(request); self._proofs.insert(proof); self.atOnce += 1; self._most = max(self._most, self.atOnce)
                return (self._sent.count, self._answer)
            }
            defer { self.lock.withLock { self.atOnce -= 1 } }
            return try await answer(request, turn)
        }
    }

    /// Names the band in the folder's own words.
    static let band: Answer = { request, _ in
        let folder = request.folders[0]
        return LookupReply(band: .init("Band of " + folder, .stated, quote: folder),
                           songs: request.files.map { .init(file: $0.n, "Song \($0.n)", .stated, quote: $0.path) }, allowance: .init(left: 40))
    }
}

/// Real library, pretend everything else. Folders called "Open…" hold a show whose band is not known.
@MainActor private final class LookupRig {
    let folder: TestFolder
    let pretend: PretendLookup
    let library: LibraryStore
    let model: LookupModel
    let isUnlocked: Flag
    @MainActor final class Flag { var on = true }

    init(open: Int = 0, folder: TestFolder? = nil, isAllowed: Bool = true, answer: @escaping PretendLookup.Answer = PretendLookup.band) async throws {
        let made = try folder ?? TestFolder()
        for number in 0..<open { try made.addShow("Open \(number)", songs: ["a \(number)", "b"]) }
        self.folder = made
        pretend = PretendLookup(answer)
        library = made.store(Self.scanner)
        library.lookups = LookupArchive(directory: made.records.appendingPathComponent("Lookups"))
        let flag = Flag(), library = library
        isUnlocked = flag
        model = LookupModel(service: pretend.service, shelf: .init(
            waiting: { library.waitingForLookup.map(\.id) }, request: { await library.lookupRequest(for: $0) }, keep: { library.keep($0) },
            show: { await library.showLookupAnswers() }, isUnlocked: { flag.on }, proof: { "signed" }),
            directory: made.records.appendingPathComponent("Lookups"), secondTryAfter: 0.01)
        if folder == nil { try await library.addFolder(made.root) } else { await library.load() }
        if isAllowed { model.agree() }
    }

    private static var scanner: FolderScanner {
        var scanner = FolderScanner.fake()
        let sort = scanner.sort, readTags = scanner.readTags
        // The pretend sorter is sure of the date and the room, so the files say them: what nobody wrote down is asked about.
        scanner.readTags = { url, size in
            var info = try readTags(url, size)
            info?.tags.date = "1977-05-08"
            info?.tags.venue = "Barton Hall"
            return info
        }
        scanner.sort = { files in
            var result = sort(files)
            for index in result.shows.indices where result.shows[index].folders[0].hasPrefix("Open") {
                result.shows[index].band = .unknown
                result.shows[index].questions = [Question(.band, "Who is playing?")]
            }
            return result
        }
        return scanner
    }

    func finish() async throws { try await wait { !self.model.isRunning } }
    func wait(_ isDone: @MainActor () -> Bool) async throws {
        for _ in 0..<1000 where !isDone() { try await Task.sleep(for: .milliseconds(10)) }
        try #require(isDone())
    }
    func bands() -> [String?] { library.shows.map(\.show.band.value) }
}

@MainActor struct InterfaceLookupTests {
    private nonisolated static func halves(_ request: LookupRequest) -> [LookupReply.Show] {
        ["early", "late"].map { time in .init(files: request.files.filter { $0.path.contains(time) }.map(\.n), showOfDay: time) }
    }
    /// Seven files named for an early and a late show, in one folder.
    private func twoShows(_ contains: LookupReply.Contains = .severalShows) async throws -> (rig: LookupRig, whole: ShelfShow) {
        let folder = try TestFolder()
        for name in ["early_1", "early_2", "early_3", "late_1", "late_2", "late_3", "late_4"] { try folder.write("Open 0/\(name).flac", "Open 0|\(name)") }
        let rig = try await LookupRig(folder: folder) { request, _ in request.files.count == 7 ? LookupReply(contains: contains, shows: Self.halves(request)) : LookupReply() }
        try await rig.library.addFolder(folder.root)
        return (rig, try #require(rig.library.shows.first))
    }
    private func look(_ rig: LookupRig) async throws { rig.model.start(); try await rig.finish() }
    /// Every path under the folder with its content and its date.
    private func files(_ root: URL) throws -> [String: String] {
        var found: [String: String] = [:]
        for path in try FileManager.default.subpathsOfDirectory(atPath: root.path) {
            let file = root.appendingPathComponent(path).path, facts = try FileManager.default.attributesOfItem(atPath: file)
            found[path] = "\(facts[.modificationDate] ?? "") \(FileManager.default.contents(atPath: file)?.base64EncodedString() ?? "")"
        }
        return found
    }

    @Test func aFolderOfTwoShowsBecomesTwo() async throws {
        let (rig, whole) = try await twoShows(), before = try files(rig.folder.root)
        #expect(before.count > 7)
        try await look(rig)
        #expect(Set(rig.library.shows.map(\.show.tracks.count)) == [3, 4] && !rig.library.shows.contains { $0.id == whole.id })
        let ids = Set(rig.library.shows.map(\.id))
        #expect(ids.allSatisfy(rig.library.isDivided))
        // Each has its share of the one answer, so neither is asked about again.
        #expect(rig.pretend.sent.count == 1 && Set(rig.library.shows.map(\.show.showOfDay)) == ["early", "late"] && rig.library.waitingForLookup.isEmpty)
        // Still two after a scan that found nothing new, one that did, and a relaunch.
        await rig.library.rescan()
        #expect(Set(rig.library.shows.map(\.id)) == ids)
        #expect(try files(rig.folder.root) == before, "The listener's own files are only read")
        try rig.folder.addShow("Other", songs: ["a", "b"])
        await rig.library.rescan()
        #expect(rig.library.shows.count == 3 && ids.isSubset(of: rig.library.shows.map(\.id)) && ids.allSatisfy(rig.library.isDivided))
        let again = try await LookupRig(folder: rig.folder, isAllowed: false)
        #expect(ids.isSubset(of: again.library.shows.map(\.id)) && ids.allSatisfy(again.library.isDivided))
    }

    private func twoSides() async throws -> LookupRig {
        let folder = try TestFolder()
        for side in ["lato A", "lato B"] { for n in 1...3 { try folder.write("Open - \(side)/\(n).flac", "\(side)|\(n)") } }
        let rig = try await LookupRig(folder: folder) { request, _ in
            let side = String(request.folders[0].suffix(6))
            return LookupReply(band: .init("Marlow Kites", .stated, quote: "Open"), songs: request.files.map { .init(file: $0.n, "\(side) song \($0.n)", .stated, quote: side) })
        }
        try await rig.library.addFolder(folder.root)
        return rig
    }

    @Test func twoSidesOfOneShowBecomeOne() async throws {
        let rig = try await twoSides(), sides = rig.library.shows.map(\.id)
        rig.library.setFavorite(true, showID: try #require(sides.last))
        #expect(sides.count == 2)
        try await look(rig)
        func isOne(_ library: LibraryStore) throws {
            let show = try #require(library.shows.first)
            #expect(library.shows.count == 1 && show.show.tracks.map(\.number) == Array(1...6) && show.show.tracks.first?.title.value == "lato A song 1" && show.show.tracks.last?.title.value == "lato B song 3")
            #expect(show.isFavorite && show.isLookedUp && !library.isDivided(show.id) && library.waitingForLookup.isEmpty && sides.allSatisfy { library.currentID(for: $0) == show.id })
        }
        try isOne(rig.library)
        #expect(rig.pretend.sent.count == 2)
        await rig.library.rescan()
        try isOne(rig.library)
        try isOne(try await LookupRig(folder: rig.folder, isAllowed: false).library)
    }

    @Test func aJoinedShowCanBeSeparated() async throws {
        let rig = try await twoSides(), sides = rig.library.shows.map(\.id), before = try files(rig.folder.root)
        #expect(sides.allSatisfy { rig.library.joinedParts($0) == 0 })
        try await look(rig)
        let joined = try #require(rig.library.shows.first)
        #expect(rig.library.joinedParts(joined.id) == 2)
        rig.library.setFavorite(true, showID: joined.id)
        var edit = ShowEdit()
        edit.titles = [2: "On side A", 5: "On side B"]
        rig.library.apply(edit, to: joined.id)
        #expect(rig.library.joinedParts(joined.id) == 2, "a correction takes nothing apart")
        await rig.library.separate(joined.id)
        func isApart(_ library: LibraryStore) throws {
            let a = try #require(library.shows.first { $0.show.folders == ["Open - lato A"] }), b = try #require(library.shows.first { $0.show.folders == ["Open - lato B"] })
            #expect(Set([a.id, b.id]).isSubset(of: sides) && a.isFavorite && b.isFavorite && library.currentID(for: joined.id) == a.id)
            #expect(a.show.tracks.map(\.title.value) == ["lato A song 1", "On side A", "lato A song 3"] && b.show.tracks.map(\.title.value) == ["lato B song 1", "On side B", "lato B song 3"])
            #expect([a, b].allSatisfy { library.joinedParts($0.id) == 0 && $0.isLookedUp } && library.waitingForLookup.isEmpty)
            #expect(![a, b].contains { $0.show.questions.contains { $0.topic == .grouping } })
        }
        #expect(rig.library.shows.count == 2)
        try isApart(rig.library)
        // For good: with nothing typed over them, after a scan, when the same answers come again, and after a relaunch.
        for id in sides { rig.library.clearEdit(for: id) }
        await rig.library.rescan()
        #expect(rig.library.shows.count == 2)
        for answer in (rig.library.lookups?.answers ?? [:]).values {
            rig.library.keep(LookupAnswer(folderID: answer.folderID, request: answer.request, reply: answer.reply))
        }
        await rig.library.showLookupAnswers()
        try rig.folder.addShow("Other", songs: ["a", "b"])
        await rig.library.rescan()
        #expect(Set(sides).isSubset(of: rig.library.shows.map(\.id)) && rig.library.shows.count == 3)
        try rig.folder.remove("Other")
        let again = try await LookupRig(folder: rig.folder, isAllowed: false)
        #expect(Set(sides).isSubset(of: again.library.shows.map(\.id)) && again.library.show(id: joined.id)?.show.folders == ["Open - lato A"])
        #expect(rig.pretend.sent.count == 2 && again.library.waitingForLookup.isEmpty)
        #expect(try files(rig.folder.root) == before)
    }

    /// A favorite from before the sides were joined goes back to its own side.
    @Test func aFavoriteGoesBackToItsSide() async throws {
        let rig = try await twoSides()
        let side = try #require(rig.library.shows.first { $0.show.folders == ["Open - lato B"] })
        rig.library.setFavorite(true, showID: side.id)
        try await look(rig)
        #expect(rig.library.shows.map(\.isFavorite) == [true])
        await rig.library.separate(side.id)
        #expect(rig.library.shows.filter(\.isFavorite).map(\.id) == [side.id] && rig.library.shows.count == 2)
    }

    /// Whoever has typed over one side has looked at it.
    @Test func aSideTheListenerCorrectedStaysAShow() async throws {
        let rig = try await twoSides()
        var edit = ShowEdit()
        edit.titles = [1: "Typed by me"]
        let side = try #require(rig.library.shows.first)
        rig.library.apply(edit, to: side.id)
        try await look(rig)
        #expect(rig.library.shows.count == 2 && rig.library.shows.contains { $0.show.tracks[0].title.value == "Typed by me" })
    }

    @Test(arguments: [LookupReply.Contains.oneShow, .notAShow]) func nothingIsDividedUnlessTheReplySaysSo(_ contains: LookupReply.Contains) async throws {
        let (rig, whole) = try await twoShows(contains)
        try await look(rig)
        await rig.library.rescan()
        #expect(rig.pretend.sent.count == 1 && rig.library.shows.map(\.id) == [whole.id] && !rig.library.isDivided(whole.id))
    }

    @Test func aDividedFolderCanBePutBack() async throws {
        let (rig, whole) = try await twoShows(), before = try files(rig.folder.root)
        rig.library.setFavorite(true, showID: whole.id)
        try await look(rig)
        #expect(rig.library.shows.count == 2)
        let part = try #require(rig.library.shows.last)
        await rig.library.putBackAsOne(part.id)
        func isWhole(_ library: LibraryStore) -> Bool {
            let show = library.shows.first { $0.id == whole.id }
            return show?.show.tracks.count == 7 && show?.isFavorite == true && show?.show.questions.contains { $0.topic == .grouping } == false && !library.isDivided(whole.id) && !library.shows.contains { $0.id == part.id }
        }
        #expect(isWhole(rig.library) && rig.library.shows.count == 1 && rig.library.currentID(for: part.id) == whole.id)
        // For good: after both kinds of scan, when it is asked about again because a neighbor is new, and after a relaunch.
        await rig.library.rescan()
        #expect(isWhole(rig.library) && rig.library.waitingForLookup.isEmpty)
        #expect(try files(rig.folder.root) == before)
        try rig.folder.addShow("Other", songs: ["a", "b"])
        await rig.library.rescan()
        #expect(isWhole(rig.library))
        let sent = rig.pretend.sent.count
        try await look(rig)
        #expect(rig.pretend.sent.count > sent && isWhole(rig.library))
        let again = try await LookupRig(folder: rig.folder, isAllowed: false)
        #expect(isWhole(again.library))
    }

    @Test func whatTheListenerConfirmedIsNotDivided() async throws {
        let (rig, whole) = try await twoShows(), request = try #require(await rig.library.lookupRequest(for: whole.id))
        rig.library.apply(ShowEdit(isConfirmed: true), to: whole.id)
        rig.library.keep(LookupAnswer(folderID: request.folderID, request: request.request, reply: LookupReply(contains: .severalShows, shows: Self.halves(request.request))))
        await rig.library.showLookupAnswers()
        await rig.library.rescan()
        #expect(rig.library.shows.map(\.id) == [whole.id])
    }

    @Test func nothingIsSentBeforePermission() async throws {
        let rig = try await LookupRig(open: 2, isAllowed: false)
        #expect(!rig.model.isOn && rig.model.waiting == 2)
        rig.model.start()
        #expect(!rig.model.isRunning)
        try await Task.sleep(for: .milliseconds(50))
        #expect(rig.pretend.sent.isEmpty)
        // Allowing is not asking: only a press sends.
        rig.model.agree()
        try await Task.sleep(for: .milliseconds(50))
        #expect(rig.pretend.sent.isEmpty)
    }

    @Test func nothingIsSentWithoutThePurchase() async throws {
        let rig = try await LookupRig(open: 1)
        rig.isUnlocked.on = false
        rig.model.start()
        #expect(!rig.model.isRunning && rig.pretend.sent.isEmpty)
    }

    @Test func onlyOpenShowsAreSentAndTheirAnswersAreLikely() async throws {
        let first = try await LookupRig(open: 2)
        try first.folder.addShow("Sorted Band", songs: ["c"])
        await first.library.rescan()
        #expect(first.library.shows.count == 3)
        first.model.start()
        try await first.finish()
        #expect(Set(first.pretend.sent.flatMap(\.folders)) == ["Open 0", "Open 1"])
        #expect(first.pretend.proofs == ["signed"])
        let found = try #require(first.library.shows.first { $0.show.band.value == "Band of Open 0" })
        #expect(found.show.band.certainty == .likely && found.show.band.evidence.contains("online lookup") && found.isSettled)
        #expect(first.model.waiting == 0 && first.model.allowanceLeft == 40)
        #expect(first.model.ending == .init(answered: 2))
    }

    @Test func answersSurviveARelaunchAndARescan() async throws {
        let first = try await LookupRig(open: 2)
        first.model.start()
        try await first.finish()
        let second = try await LookupRig(folder: first.folder, isAllowed: false)
        #expect(second.model.isOn, "Permission is remembered")
        #expect(Set(second.bands()) == ["Band of Open 0", "Band of Open 1"])
        await second.library.rescan()
        #expect(Set(second.bands()) == ["Band of Open 0", "Band of Open 1"] && second.model.waiting == 0)
        second.model.start()
        #expect(!second.model.isRunning && second.pretend.sent.isEmpty)
    }

    @Test func aGuessedBandIsOnlyTheFirstSuggestion() async throws {
        let rig = try await LookupRig(open: 1) { request, turn in
            var reply = try await PretendLookup.band(request, turn)
            reply.band = .init("Orchard Static", .guess, quote: "")
            return reply
        }
        rig.model.start()
        try await rig.finish()
        let show = try #require(rig.library.shows.first)
        #expect(show.show.band.value == nil && !show.isSettled && show.isLookedUp && rig.model.waiting == 0)
        #expect(LookQuestions.all(for: show.show).first?.choices.first?.answer == .band("Orchard Static"))
    }

    /// Put in quotation marks that are nowhere, it is no more than a suggestion.
    @Test func aBandWithAFalseQuoteIsOnlyTheFirstSuggestionAndIsNotAskedForAgain() async throws {
        let rig = try await LookupRig(open: 1) { _, _ in LookupReply(band: .init("Orchard Static", .stated, quote: "not in the files")) }
        rig.model.start()
        try await rig.finish()
        let show = try #require(rig.library.shows.first)
        #expect(show.show.band.value == nil && !show.isSettled && show.isLookedUp && rig.model.waiting == 0)
        #expect(LookQuestions.all(for: show.show).first?.choices.first?.answer == .band("Orchard Static"))
    }

    @Test func aGuessedDateAndPlaceAreAnswersToTap() throws {
        var show = SortedShow.sample()
        show.date = .unknown
        show.place = .unknown
        for index in show.tracks.indices { show.tracks[index].title.certainty = .sure }
        show.questions = [Question(.date, "When was this show?", choices: ["2012-07-08"])]
        // The band and the songs stand in the files, so only the date and the place are open.
        let files = show.tracks.map { track in
            var audio = AudioInfo()
            (audio.tags.artist, audio.tags.title) = (show.band.value, track.title.value)
            return InputFile(path: track.file, size: 1, audio: audio)
        }
        let request = try #require(Lookup.request(for: show, in: files))
        let found = Lookup.merge(LookupReply(date: .init("2012-08-07", .guess, quote: ""), place: .init(venue: "Copperwick Room", city: "Port Ansel", region: "CA", .guess, quote: "")),
                                 into: show, request: request)
        #expect(found.date.value == nil && found.place.value == nil)
        #expect(LookQuestions.all(for: found).map { $0.choices.map(\.answer) } == [
            [.date(ShowDate(2012, 8, 7)), .date(ShowDate(2012, 7, 8))], [.place(Place(venue: "Copperwick Room", city: "Port Ansel", region: "CA"))]
        ])
    }

    @Test func theListenersAnswerWins() async throws {
        let rig = try await LookupRig(open: 2) { request, turn in
            try await Task.sleep(for: .milliseconds(150))
            return try await PretendLookup.band(request, turn)
        }
        let ids = rig.library.shows.map(\.id)
        rig.model.start()
        try await rig.wait { rig.pretend.sent.count == 2 }
        rig.library.apply(ShowEdit(band: "My Answer"), to: ids[0])
        try await rig.finish()
        rig.library.apply(ShowEdit(band: "My Other Answer"), to: ids[1])
        await rig.library.rescan()
        #expect(Set(rig.bands()) == ["My Answer", "My Other Answer"])
        #expect(!rig.pretend.sent.contains { "\($0)".contains("Answer") })
    }

    @Test func turningItOffStopsEverythingWaiting() async throws {
        let rig = try await LookupRig(open: 8) { request, turn in
            try await Task.sleep(for: .milliseconds(100))
            return try await PretendLookup.band(request, turn)
        }
        rig.model.start()
        try await rig.wait { rig.pretend.sent.count == 3 }
        rig.model.turnOff()
        try await rig.finish()
        try await Task.sleep(for: .milliseconds(200))
        #expect(rig.pretend.sent.count == 3 && !rig.model.isOn && rig.bands().allSatisfy { $0 == nil })
        rig.model.start()
        #expect(!rig.model.isRunning)
        let again = try await LookupRig(folder: rig.folder, isAllowed: false)
        #expect(!again.model.isOn)
    }

    @Test func stoppingKeepsWhatArrivedAndTheNextPressGoesOn() async throws {
        let rig = try await LookupRig(open: 7) { request, turn in
            if turn > 3 { try await Task.sleep(for: .seconds(30)) }
            return try await PretendLookup.band(request, turn)
        }
        rig.model.start()
        try await rig.wait { rig.model.progress?.done == 3 }
        rig.model.stop()
        try await rig.finish()
        #expect(rig.bands().compactMap { $0 }.count == 3 && rig.model.waiting == 4 && rig.pretend.most <= LookupModel.atOnce)
        let before = rig.pretend.sent.count
        rig.pretend.answer = PretendLookup.band
        rig.model.start()
        #expect(rig.model.progress?.total == 4)
        try await rig.finish()
        #expect(rig.pretend.sent.count == before + 4 && rig.model.waiting == 0)
    }

    @Test(arguments: [LookupFailure.noConnection, .allowanceUsed, .notUnlocked]) func aFailureEndsTheBatchAndLeavesTheRestOpen(_ failure: LookupFailure) async throws {
        let rig = try await LookupRig(open: 9) { _, _ in throw failure }
        rig.model.start()
        try await rig.finish()
        #expect(rig.model.ending?.failure == failure && rig.pretend.sent.count <= 3 && rig.model.waiting == 9)
        #expect(LookupPanelText.lines(rig.model.ending!, left: 9) == [failure.text])
        if failure == .allowanceUsed { #expect(rig.model.allowanceLeft == 0) }
    }

    @Test func aShortPauseIsWaitedOut() async throws {
        let rig = try await LookupRig(open: 4) { request, turn in
            if turn <= 3 { throw LookupFailure.busy(0.3) }
            return try await PretendLookup.band(request, turn)
        }
        let start = Date.now
        rig.model.start()
        try await rig.wait { rig.model.isPausing }
        try await rig.finish()
        #expect(Date.now.timeIntervalSince(start) >= 0.29)
        #expect(rig.model.ending == .init(answered: 4) && rig.model.waiting == 0 && !rig.model.isPausing)
    }

    @Test func stoppingWorksDuringAPause() async throws {
        let rig = try await LookupRig(open: 4) { _, _ in throw LookupFailure.busy(200) }
        rig.model.start()
        try await rig.wait { rig.model.isPausing }
        rig.model.stop()
        try await rig.finish()
        #expect(rig.pretend.sent.count <= 3 && rig.model.waiting == 4)
    }

    @Test func aLongPauseEndsTheBatchAndSaysWhenToGoOn() async throws {
        let rig = try await LookupRig(open: 6) { request, turn in
            if turn > 2 { throw LookupFailure.busy(9 * 3600) }
            return try await PretendLookup.band(request, turn)
        }
        rig.model.start()
        try await rig.finish()
        let ending = try #require(rig.model.ending), until = try #require(ending.until)
        #expect(ending.answered == 2 && rig.model.waiting == 4)
        #expect(abs(until.timeIntervalSinceNow - 9 * 3600) < 60)
        let time = until.formatted(date: .omitted, time: .shortened)
        let lines = LookupPanelText.lines(ending, left: rig.model.waiting)
        #expect(lines.contains { $0.contains(time) } && lines.last?.contains("4") == true)
        let noon = Calendar.current.startOfDay(for: .now).addingTimeInterval(12 * 3600)
        func line(_ hours: Double) -> String { LookupPanelText.lines(.init(failure: .busy(1), until: noon.addingTimeInterval(hours * 3600)), left: 0, now: noon)[0] }
        #expect(line(2).contains("today after") && line(20).contains("no more shows today"))
        // The next day, a press goes on with the rest.
        rig.pretend.answer = PretendLookup.band
        rig.model.start()
        #expect(rig.model.progress?.total == 4)
        try await rig.finish()
        #expect(rig.model.waiting == 0)
    }

    @Test func oneShowTheServiceCannotReadIsTriedTwiceAndHoldsUpNothing() async throws {
        let rig = try await LookupRig(open: 6) { request, turn in
            if request.folders == ["Open 0"] { throw LookupFailure.unavailable }
            return try await PretendLookup.band(request, turn)
        }
        rig.model.start()
        try await rig.finish()
        #expect(rig.pretend.sent.filter { $0.folders == ["Open 0"] }.count == 2)
        #expect(rig.model.ending == .init(answered: 5, unread: 1) && rig.model.waiting == 1)
    }

    @Test func aServiceThatIsDownStopsTheBatch() async throws {
        let rig = try await LookupRig(open: 12) { _, _ in throw LookupFailure.unavailable }
        rig.model.start()
        try await rig.finish()
        #expect(rig.model.ending?.failure == .unavailable && rig.model.waiting == 12 && rig.pretend.sent.count <= 10)
    }

    @Test func aShowThatWasRefusedIsNotOfferedAgainAtOnce() async throws {
        let rig = try await LookupRig(open: 2) { request, turn in
            if request.folders == ["Open 0"] { throw LookupFailure.refused }
            return try await PretendLookup.band(request, turn)
        }
        rig.model.start()
        try await rig.finish()
        #expect(rig.model.ending == .init(answered: 1, unread: 1) && rig.model.waiting == 0)
    }

    @Test func changedFilesMayBeAskedAboutAgain() async throws {
        let rig = try await LookupRig(open: 1) { _, _ in LookupReply() }
        rig.model.start()
        try await rig.finish()
        #expect(rig.model.waiting == 0)
        try rig.folder.write("Open 0/info.txt", "A note that was not there before")
        await rig.library.rescan()
        #expect(rig.model.waiting == 1)
        rig.model.start()
        try await rig.finish()
        #expect(rig.pretend.sent.last?.notes.count == 1 && rig.model.waiting == 0)
    }

    @Test func aReplyWithoutSongsAsksAboutLikelyTitles() async throws {
        let rig = try await LookupRig(open: 1) { request, turn in
            var reply = try await PretendLookup.band(request, turn)
            reply.songs = nil
            return reply
        }
        rig.model.start()
        try await rig.finish()
        let show = try #require(rig.library.shows.first)
        #expect(!show.isSettled && show.show.band.value == "Band of Open 0")
        #expect(LookQuestions.all(for: show.show).map(\.topic) == [.songs])
    }

    @Test func whatTheLookupReplacedCanBePutBackForGood() async throws {
        let rig = try await LookupRig { request, turn in
            var reply = try await PretendLookup.band(request, turn)
            reply.place = .init(venue: "Cedar Room", city: "Ithaca", .known, quote: "Cedar Room")
            return reply
        }
        try rig.folder.addShow("Open Cedar Room", songs: ["First", "Second"])
        await rig.library.rescan()
        rig.model.start()
        try await rig.finish()
        let show = try #require(rig.library.shows.first), id = show.id
        let barton = Place(venue: "Barton Hall", city: "Ithaca", region: "NY")
        #expect(show.show.place.value?.venue == "Cedar Room" && show.replaced?.place == barton)
        #expect(show.replaced?.titles == [1: "First", 2: "Second"] && show.replaced?.band == nil, "There was no band to replace")

        // As the edit sheet does it.
        let original = EditDraft(show: show.show, saved: nil)
        var draft = original
        draft.putBack(barton)
        #expect(draft.isAt(barton) && draft.differs(from: show.replaced!.titles))
        rig.library.apply(draft.edit(from: original, saved: nil), to: id)
        func isBack() -> Bool {
            let now = rig.library.shows.first
            return now?.show.place.value == barton && now?.replaced?.place == nil && now?.replaced?.titles.count == 2 && now?.show.tracks[0].title.value == "Song 1"
        }
        #expect(isBack())
        await rig.library.rescan()
        #expect(isBack())
        await rig.library.showLookupAnswers()
        #expect(isBack())
        let again = try await LookupRig(folder: rig.folder, isAllowed: false)
        #expect(again.library.shows.first?.show.place.value == barton)

        let titles = try #require(rig.library.shows.first?.replaced?.titles), start = EditDraft(show: rig.library.shows[0].show, saved: rig.library.edit(for: id))
        draft = start
        draft.putBack(titles)
        rig.library.apply(draft.edit(from: start, saved: rig.library.edit(for: id)), to: id)
        await rig.library.rescan()
        #expect(rig.library.shows.first?.show.tracks.map(\.title.value) == ["First", "Second"] && rig.library.shows.first?.replaced == nil)
        rig.library.clearEdit(for: id)
        #expect(rig.library.shows.first?.replaced?.place == barton)
        rig.library.apply(ShowEdit(isConfirmed: true), to: id)
        #expect(rig.library.shows.first?.replaced == nil, "Confirmed means settled")
    }

    @Test func removingAFolderDeletesItsAnswers() async throws {
        let rig = try await LookupRig(open: 2)
        rig.model.start()
        try await rig.finish()
        #expect(rig.library.lookups?.answers.count == 2)
        rig.library.removeFolder(try #require(rig.library.folders.first?.id))
        #expect(LookupArchive(directory: rig.folder.records.appendingPathComponent("Lookups")).answers.isEmpty)
    }

    @Test func answersMoveWithAFolderAddedFromAbove() async throws {
        let rig = try await LookupRig()
        try rig.folder.addShow("Drive/Open 1", songs: ["a"])
        try rig.folder.addShow("Drive/Else", songs: ["z"])
        rig.library.removeFolder(try #require(rig.library.folders.first?.id))
        try await rig.library.addFolder(rig.folder.root.appendingPathComponent("Drive"))
        rig.model.start()
        try await rig.finish()
        let id = try #require(rig.library.folders.first?.id), new = UUID()
        rig.library.lookups?.move(from: id, under: "Drive", to: new)
        let moved = try #require(rig.library.lookups?.answers.values.first)
        #expect(moved.folderID == new && moved.request.folders == ["Drive/Open 1"] && moved.request.files[0].path == "Drive/Open 1/1.flac")
        #expect(moved.reply.band?.value == "Band of Open 1")
    }

    @Test func anEmptyAddressMeansNoLookup() {
        for text in [nil, "", " ", "$(LOOKUP_URL)", "http://example.com", "https://"] { #expect(AppInfo.lookupURL(text) == nil) }
        #expect(AppInfo.lookupURL("https://lookup.example.com")?.host() == "lookup.example.com")
        #expect(AppInfo.lookupURL == nil, "The address is empty as committed")
    }
}

struct InterfaceLookupAnswerTests {
    private func show(_ titles: [String?]) -> SortedShow {
        var show = SortedShow.sample(songs: titles.map { $0 ?? "" })
        for (index, title) in titles.enumerated() where title == nil { show.tracks[index].title = .unknown }
        return show
    }

    @Test func suggestedSongsAndOrderCanBeTapped() {
        let open = show(["Slow Canal", nil, nil])
        #expect(LookQuestions.answer("Slow Canal / Drums / Paper Weather", topic: .songs, show: open) == .titles(["Slow Canal", "Drums", "Paper Weather"]))
        #expect(LookQuestions.answer("Slow Canal / Drums", topic: .songs, show: open) == nil)
        #expect(LookQuestions.answer("3.flac / Slow Canal / 2.flac", topic: .order, show: open) == .order([3, 1, 2]))
        #expect(LookQuestions.answer("Same / Same", topic: .order, show: show(["Same", "Same"])) == nil)
    }

    @Test func songsMovedByHandKeepTheirNumbers() {
        var edit = ShowEdit(order: [3, 1, 2])
        LookQuestions.apply(.titles(["C", "A", "B"]), to: &edit)
        #expect(edit.titles == [3: "C", 1: "A", 2: "B"])
        LookQuestions.apply(.order([2, 3, 1]), to: &edit)
        #expect(edit.order == [1, 2, 3])
    }

    @Test func thePageSaysWhatIsTrue() {
        let text = "a<!--NO-LOOKUP-->none<!--/NO-LOOKUP--><!--LOOKUP<p>sent</p>LOOKUP-->b"
        #expect(HelpPage.page(text, offersLookup: false) == text)
        #expect(HelpPage.page(text, offersLookup: true) == "a<p>sent</p>b")
        #expect(PrivacyText.title(offersLookup: false) == "Nothing leaves your devices")
        for page in [HelpPage.privacy, .support] {
            #expect(!page.html(offersLookup: true).contains("LOOKUP"))
            #expect(page.html(offersLookup: true).contains("Anthropic"))
        }
        #expect(HelpPage.privacy.html(offersLookup: true).contains("30 days"))
        #expect(!HelpPage.privacy.html(offersLookup: true).contains("We collect no data from the app"))
        #expect(HelpPage.privacy.html(offersLookup: false).contains("We collect no data from the app"))
    }
}

/// Stands in for the network: nothing leaves the test.
private final class PretendWeb: URLProtocol {
    struct Reply: Sendable { var status = 200, headers: [String: String] = [:], body = "", failure: URLError.Code? }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var replies: [String: Reply] = [:], requests: [String: (URLRequest, Data)] = [:]

    /// Each test has its own address, so they can run side by side.
    static func ask(_ reply: Reply) async -> (result: Result<LookupReply, Error>, request: URLRequest?, body: Data) {
        let host = "test-\(UUID().uuidString.lowercased()).example"
        lock.withLock { replies[host] = reply }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PretendWeb.self]
        let service = LookupService.online(URL(string: "https://\(host)")!, configuration: configuration)
        let show = InputFile(path: "Open/1.flac", size: 1, audio: AudioInfo())
        let question = Lookup.request(for: SortedShow.sample(band: nil, songs: ["a"], files: ["Open/1.flac"], folder: "Open"), in: [show])!
        let result: Result<LookupReply, Error>
        do { result = .success(try await service.send(question, "a.b.c")) } catch { result = .failure(error) }
        let seen = lock.withLock { requests[host] }
        return (result, seen?.0, seen?.1 ?? Data())
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        guard let url = request.url, let host = url.host() else { return }
        var body = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 65_536)
            while true {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                body.append(contentsOf: buffer[..<count])
            }
            stream.close()
        }
        let reply = Self.lock.withLock { Self.requests[host] = (request, body); return Self.replies[host] } ?? Reply()
        if let failure = reply.failure { client?.urlProtocol(self, didFailWithError: URLError(failure)); return }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: nil, headerFields: reply.headers)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

struct InterfaceLookupWebTests {
    @Test func theRequestIsWhatTheContractSays() async throws {
        let (result, request, body) = await PretendWeb.ask(.init(body: #"{"version":1,"band":{"value":"X","basis":"guess","quote":""},"contains":"oneShow","allowance":{"left":7}}"#))
        #expect(try result.get().band?.value == "X" && result.get().allowance?.left == 7)
        #expect(request?.url?.path == "/v1/read" && request?.httpMethod == "POST")
        #expect(request?.value(forHTTPHeaderField: "Authorization") == "Bearer a.b.c")
        #expect(request?.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(Set(json.keys).isSubset(of: ["version", "folders", "nearby", "sharedTags", "files", "notes", "asking"]))
    }

    @Test func eachErrorIsToldApart() async {
        func failure(_ status: Int, _ code: String, _ headers: [String: String] = [:]) async -> LookupFailure? {
            guard case .failure(let error) = await PretendWeb.ask(.init(status: status, headers: headers, body: #"{"error":"\#(code)"}"#)).result else { return nil }
            return error as? LookupFailure
        }
        #expect(await failure(400, "badRequest") == .refused)
        #expect(await failure(413, "tooLarge") == .refused)
        #expect(await failure(401, "notUnlocked") == .notUnlocked)
        #expect(await failure(429, "allowanceUsed", ["Retry-After": "86400"]) == .allowanceUsed)
        #expect(await failure(429, "busy", ["Retry-After": "40"]) == .busy(40))
        #expect(await failure(503, "unavailable") == .unavailable)
        // A page from the host itself, not from the service.
        #expect(await failure(502, "<html>") == .unavailable)
        guard case .failure(let nonsense) = await PretendWeb.ask(.init(body: "hello")).result else { Issue.record("read nonsense"); return }
        #expect(nonsense as? LookupFailure == .refused)
        guard case .failure(let offline) = await PretendWeb.ask(.init(failure: .notConnectedToInternet)).result else { Issue.record("answered offline"); return }
        #expect(offline as? LookupFailure == .noConnection)
    }

    @Test func thePauseIsReadAsSecondsOrADate() {
        let now = Date(timeIntervalSince1970: 784_111_717)
        #expect(LookupService.pause("120", now: now) == 120)
        #expect(LookupService.pause("Sun, 06 Nov 1994 08:49:37 GMT", now: now) == 60)
        #expect(LookupService.pause(nil, now: now) == 5 && LookupService.pause("soon", now: now) == 5 && LookupService.pause("-4", now: now) == 0)
    }
}
