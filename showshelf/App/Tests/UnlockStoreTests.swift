import Foundation
import Testing
@testable import ShowShelf

/// A pretend App Store whose answers a test can change.
final class PretendStore: @unchecked Sendable {
    private let lock = NSLock()
    private var _standing = PurchaseService.Standing.unknown
    private var _outcome = PurchaseService.Outcome.bought
    private var _isOffline = false
    private let stream = AsyncStream<Void>.makeStream()
    var standing: PurchaseService.Standing { get { lock.withLock { _standing } } set { lock.withLock { _standing = newValue } } }
    var outcome: PurchaseService.Outcome { get { lock.withLock { _outcome } } set { lock.withLock { _outcome = newValue } } }
    var isOffline: Bool { get { lock.withLock { _isOffline } } set { lock.withLock { _isOffline = newValue } } }
    func announce() { stream.continuation.yield() }

    var service: PurchaseService {
        @Sendable func online() throws { if isOffline { throw URLError(.notConnectedToInternet) } }
        return PurchaseService(price: { try online(); return "$29.99" }, standing: { self.standing },
                               buy: { try online(); return self.outcome }, sync: { try online() }, changes: { self.stream.stream })
    }
}

@MainActor struct UnlockStoreTests {
    let store = PretendStore()
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("unlock-\(UUID().uuidString)")
    func make() -> UnlockStore { UnlockStore(service: store.service, directory: directory) }

    @Test func threeShowsAreFreeForever() {
        let unlock = make()
        for id in ["a", "b", "a", "a", "c"] { #expect(unlock.canPlay(showID: id)); unlock.use(showID: id) }
        #expect(unlock.freeShowsLeft == 0)
        #expect(!unlock.canPlay(showID: "d"))
        unlock.use(showID: "d")
        #expect(unlock.freeShowIDs == ["a", "b", "c"])
        let relaunched = make()
        #expect(relaunched.canPlay(showID: "a") && !relaunched.canPlay(showID: "d"))
    }

    @Test func aShowWhoseFilesChangedIsNotCountedAgain() {
        let unlock = make()
        unlock.use(showID: "a"); unlock.use(showID: "b"); unlock.use(showID: "old")
        unlock.knownIDs = { $0 == "new" ? ["new", "old"] : [$0] }
        #expect(unlock.canPlay(showID: "new") && !unlock.canPlay(showID: "other"))
        unlock.use(showID: "new")
        #expect(unlock.freeShowIDs.count == 3)
    }

    @Test func buyingUnlocksAndSurvivesAnOfflineLaunch() async {
        let unlock = make()
        await unlock.load()
        #expect(unlock.price == "$29.99" && !unlock.isUnlocked)
        await unlock.buy()
        #expect(unlock.isUnlocked && unlock.errorText == nil && !unlock.isWorking)
        store.isOffline = true
        let relaunched = make()
        await relaunched.load()
        #expect(relaunched.isUnlocked && relaunched.errorText == nil)
        relaunched.use(showID: "x")
        #expect(relaunched.freeShowIDs.isEmpty)
    }

    @Test func aPurchaseTheStoreIsSlowToMentionStillUnlocks() async throws {
        let unlock = UnlockStore(service: store.service, directory: directory, askAgainAfter: Array(repeating: .milliseconds(20), count: 100))
        await unlock.load()
        #expect(!unlock.isUnlocked)
        store.standing = .owned  // and no word of a change
        for _ in 0..<400 where !unlock.isUnlocked { try await Task.sleep(for: .milliseconds(5)) }
        #expect(unlock.isUnlocked)
    }

    @Test func askingAgainNeverUnlocksWhatWasNotBought() async throws {
        let unlock = UnlockStore(service: store.service, directory: directory, askAgainAfter: [.milliseconds(5), .milliseconds(5)])
        await unlock.load()
        try await Task.sleep(for: .milliseconds(200))
        #expect(!unlock.isUnlocked && unlock.errorText == nil)
    }

    @Test func cancelPendingAndUnverifiedDoNotUnlock() async {
        let unlock = make()
        store.outcome = .cancelled
        await unlock.buy()
        #expect(!unlock.isUnlocked && unlock.errorText == nil)
        store.outcome = .unverified
        await unlock.buy()
        #expect(!unlock.isUnlocked && unlock.errorText != nil)
        store.outcome = .waitingForApproval
        await unlock.buy()
        #expect(!unlock.isUnlocked && unlock.isPending && unlock.errorText == nil)
        store.isOffline = true
        await unlock.buy()
        #expect(!unlock.isUnlocked && unlock.errorText != nil && !unlock.isWorking)
    }

    @Test func approvalAndRefundArriveByThemselves() async throws {
        let unlock = make()
        store.outcome = .waitingForApproval
        await unlock.load()
        await unlock.buy()
        store.standing = .owned
        store.announce()
        for _ in 0..<400 where !unlock.isUnlocked { try await Task.sleep(for: .milliseconds(5)) }
        #expect(unlock.isUnlocked && !unlock.isPending)
        store.standing = .revoked
        store.announce()
        for _ in 0..<400 where unlock.isUnlocked { try await Task.sleep(for: .milliseconds(5)) }
        #expect(!unlock.isUnlocked && !make().isUnlocked)
    }

    @Test func restoreFindsAPurchaseOrSaysSo() async {
        let unlock = make()
        await unlock.restore()
        #expect(!unlock.isUnlocked && unlock.errorText != nil)
        store.standing = .owned
        await unlock.restore()
        #expect(unlock.isUnlocked && unlock.errorText == nil)
        store.isOffline = true
        await unlock.restore()
        #expect(unlock.isUnlocked && unlock.errorText != nil)
    }

    @Test func restoreNeverLocksOutSomeoneWhoPaid() async {
        let unlock = make()
        await unlock.buy()
        // Signed in to another Apple Account, or the check failed.
        store.standing = .unknown
        await unlock.restore()
        #expect(unlock.isUnlocked && unlock.errorText == nil)
        store.standing = .revoked
        await unlock.restore()
        #expect(!unlock.isUnlocked && unlock.errorText != nil)
    }

    @Test func thePriceCanBeAskedForAgain() async {
        let unlock = make()
        store.isOffline = true
        await unlock.load()
        #expect(unlock.price == nil && unlock.isPriceMissing)
        store.isOffline = false
        await unlock.loadPrice()
        #expect(unlock.price == "$29.99" && !unlock.isPriceMissing)
    }
}
