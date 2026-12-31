#if canImport(StoreKitTest)
import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import ShowShelf

/// The real StoreKit calls against the local price list. No account, no money.
@MainActor @Suite(.serialized) struct UnlockAppStoreTests {
    final class BundleMarker {}

    /// The practice store runs in another process, which on a fresh Mac can answer with an empty list at first.
    func session() async throws -> SKTestSession {
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "Unlock", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        let clock = ContinuousClock(), start = clock.now
        var last = "an empty list"
        while clock.now - start < .seconds(30) {
            do {
                if try await !Product.products(for: [UnlockStore.productID]).isEmpty {
                    print("MEASURE: practice store ready after \(clock.now - start)")
                    return session
                }
            } catch { last = "\(error)" }
            try await Task.sleep(for: .milliseconds(250))
        }
        Issue.record("The practice store offers nothing after 30 seconds: \(last)")
        return session
    }

    func make() -> UnlockStore {
        UnlockStore(service: .appStore(UnlockStore.productID), directory: FileManager.default.temporaryDirectory.appendingPathComponent("unlock-\(UUID().uuidString)"))
    }

    func wait(_ done: () -> Bool) async throws { for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(20)) } }

    @Test func buyRelaunchAndRefund() async throws {
        let session = try await session()
        let unlock = make()
        await unlock.load()
        #expect(unlock.price?.contains("29.99") == true)
        #expect(!unlock.isUnlocked)
        await unlock.buy()
        #expect(unlock.isUnlocked, "\(unlock.errorText ?? "")")

        // A new installation, with nothing saved. The store can lag behind the purchase; the app must unlock by itself all the same.
        let fresh = make(), clock = ContinuousClock(), start = clock.now
        await fresh.load()
        print("MEASURE: a new installation is \(fresh.isUnlocked ? "unlocked" : "still locked") right after loading")
        try await wait { fresh.isUnlocked }
        #expect(fresh.isUnlocked)
        print("MEASURE: a new installation knew of the purchase after \(clock.now - start)")

        let bought = try #require(session.allTransactions().first)
        try session.refundTransaction(identifier: bought.identifier)
        try await wait { !unlock.isUnlocked }
        #expect(!unlock.isUnlocked)
    }

    @Test func askToBuyUnlocksOnApproval() async throws {
        let session = try await session()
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
