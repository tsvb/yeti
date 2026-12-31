#if canImport(StoreKitTest)
import Foundation
import StoreKitTest
import Testing
@testable import ShowShelf

/// The real StoreKit calls against the local price list. No account, no money.
@MainActor @Suite(.serialized) struct UnlockAppStoreTests {
    final class BundleMarker {}

    func session() throws -> SKTestSession {
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "Unlock", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    func make() -> UnlockStore {
        UnlockStore(service: .appStore(UnlockStore.productID), directory: FileManager.default.temporaryDirectory.appendingPathComponent("unlock-\(UUID().uuidString)"))
    }

    func wait(_ done: () -> Bool) async throws { for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(20)) } }

    @Test func buyRelaunchAndRefund() async throws {
        let session = try session()
        let unlock = make()
        await unlock.load()
        #expect(unlock.price?.contains("29.99") == true)
        #expect(!unlock.isUnlocked)
        await unlock.buy()
        #expect(unlock.isUnlocked, "\(unlock.errorText ?? "")")

        let fresh = make()
        await fresh.load()
        #expect(fresh.isUnlocked)

        let bought = try #require(session.allTransactions().first)
        try session.refundTransaction(identifier: bought.identifier)
        try await wait { !unlock.isUnlocked }
        #expect(!unlock.isUnlocked)
    }

    @Test func askToBuyUnlocksOnApproval() async throws {
        let session = try session()
        session.askToBuyEnabled = true
        let unlock = make()
        await unlock.load()
        await unlock.buy()
        #expect(unlock.isPending && !unlock.isUnlocked)
        let waiting = try #require(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: waiting.identifier)
        try await wait { unlock.isUnlocked }
        #expect(unlock.isUnlocked && !unlock.isPending)
    }
}
#endif
