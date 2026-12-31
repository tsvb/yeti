import Foundation
#if canImport(StoreKit)
import StoreKit
#endif

/// What the App Store says about the one purchase. A value, so the rules can be tested without a store.
struct PurchaseService: Sendable {
    enum Standing: Sendable, Equatable { case owned, revoked, unknown }
    enum Outcome: Sendable, Equatable { case bought, cancelled, waitingForApproval, unverified }

    var price: @Sendable () async throws -> String?
    /// `.unknown` covers both "never bought" and "can't tell while offline".
    var standing: @Sendable () async -> Standing
    var buy: @Sendable () async throws -> Outcome
    var sync: @Sendable () async throws -> Void
    /// Yields whenever a purchase changes elsewhere: another device, an approval, a refund.
    var changes: @Sendable () -> AsyncStream<Void>
    /// The purchase as Apple signed it, for the online lookup to check. nil when there is none.
    var proof: @Sendable () async -> String? = { nil }
}

#if canImport(StoreKit)
extension PurchaseService {
    enum StoreError: LocalizedError {
        case notForSale
        var errorDescription: String? { "The App Store isn’t offering this purchase right now. Try again later." }
    }

    static func appStore(_ productID: String) -> PurchaseService {
        @Sendable func product() async throws -> Product? { try await Product.products(for: [productID]).first }
        return PurchaseService(
            price: { try await product()?.displayPrice },
            standing: {
                // Only what the App Store signed counts. An unverified transaction proves nothing either way.
                for await case .verified(let owned) in Transaction.currentEntitlements where owned.productID == productID && owned.revocationDate == nil {
                    return .owned
                }
                // The list above can lag a moment behind a purchase; the newest transaction settles it. This purchase never expires.
                guard case .verified(let last)? = await Transaction.latest(for: productID) else { return .unknown }
                return last.revocationDate == nil ? .owned : .revoked
            },
            buy: {
                guard let product = try await product() else { throw StoreError.notForSale }
                switch try await product.purchase() {
                case .success(.verified(let transaction)):
                    await transaction.finish()
                    return .bought
                case .success(.unverified): return .unverified
                case .pending: return .waitingForApproval
                case .userCancelled: return .cancelled
                @unknown default: return .cancelled
                }
            },
            sync: { try await AppStore.sync() },
            changes: {
                AsyncStream { continuation in
                    let task = Task {
                        for await update in Transaction.updates {
                            if case .verified(let transaction) = update { await transaction.finish() }
                            continuation.yield()
                        }
                        continuation.finish()
                    }
                    continuation.onTermination = { _ in task.cancel() }
                }
            },
            proof: {
                for await entitlement in Transaction.currentEntitlements {
                    if case .verified(let owned) = entitlement, owned.productID == productID, owned.revocationDate == nil { return entitlement.jwsRepresentation }
                }
                guard let last = await Transaction.latest(for: productID), case .verified(let owned) = last, owned.revocationDate == nil else { return nil }
                return last.jwsRepresentation
            })
    }
}
#endif
