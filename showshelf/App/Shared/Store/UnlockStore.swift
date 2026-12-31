import Foundation
import Observation
#if canImport(StoreKit)
import StoreKit
#endif

/// One non-consumable purchase, shared by Mac and iPhone, checked on the device by StoreKit 2.
@MainActor @Observable
final class UnlockStore {
    // Constants, readable from anywhere.
    nonisolated static let productID = "com.timvbs.showshelf.unlock"
    nonisolated static let freeShows = 3

    private(set) var isUnlocked = false
    /// From the App Store, already localized ("$29.99"). nil until loaded.
    private(set) var price: String?
    /// The last request found no price: offline, or not for sale here. Offer to ask again with `loadPrice()`.
    private(set) var isPriceMissing = false
    private(set) var isWorking = false
    private(set) var errorText: String?
    /// Waiting for a parent's or the bank's approval. The purchase finishes by itself.
    private(set) var isPending = false
    /// Shows already opened under the free allowance.
    private(set) var freeShowIDs: Set<String> = []

    var freeShowsLeft: Int { max(0, Self.freeShows - freeShowIDs.count) }

    /// Set to `LibraryStore.knownIDs(for:)`: adding a file to a show changes its id, and must not cost a free show.
    @ObservationIgnored var knownIDs: (@MainActor (String) -> Set<String>)?

    private struct Record: Codable { var isUnlocked = false; var freeShowIDs: Set<String> = [] }
    @ObservationIgnored private let files: LibraryFiles
    @ObservationIgnored private let service: PurchaseService
    @ObservationIgnored private var listening: Task<Void, Never>?

    init(service: PurchaseService, directory: URL = LibraryFiles.standardDirectory) {
        self.service = service
        files = LibraryFiles(directory: directory)
        let record = files.load(Record.self, "unlock") ?? Record()
        // The last verified answer stands until the App Store gives another, so a plane trip locks nobody out.
        isUnlocked = record.isUnlocked
        freeShowIDs = record.freeShowIDs
    }

    #if canImport(StoreKit)
    convenience init() { self.init(service: .appStore(UnlockStore.productID)) }
    #endif

    deinit { listening?.cancel() }

    func load() async {
        if listening == nil {
            let changes = service.changes()
            listening = Task { [weak self] in
                for await _ in changes { await self?.refresh() }
            }
        }
        await refresh()
        await loadPrice()
    }

    func loadPrice() async {
        guard price == nil else { return }
        if let found = try? await service.price() { price = found }
        isPriceMissing = price == nil
    }

    private func refresh() async { settle(await service.standing()) }

    private func settle(_ standing: PurchaseService.Standing) {
        switch standing {
        case .owned: isUnlocked = true; isPending = false; errorText = nil
        case .revoked: isUnlocked = false
        case .unknown: return
        }
        save()
    }

    func buy() async {
        guard !isWorking, !isUnlocked else { return }
        isWorking = true
        errorText = nil
        defer { isWorking = false }
        do {
            switch try await service.buy() {
            case .bought: settle(.owned)
            case .waitingForApproval: isPending = true
            case .cancelled: break
            case .unverified: errorText = "The App Store couldn’t confirm this purchase. You can try Restore Purchase."
            }
        } catch { errorText = error.localizedDescription }
        await loadPrice()
    }

    func restore() async {
        guard !isWorking else { return }
        isWorking = true
        errorText = nil
        defer { isWorking = false }
        do { try await service.sync() } catch {
            if !Self.isCancel(error) { errorText = error.localizedDescription }
            return
        }
        // "Nothing found" can be another Apple Account or a check that failed. Only a refund takes back a verified purchase.
        settle(await service.standing())
        if !isUnlocked { errorText = "No purchase was found for this Apple Account." }
    }

    private static func isCancel(_ error: Error) -> Bool {
        #if canImport(StoreKit)
        if case StoreKitError.userCancelled = error { return true }
        #endif
        return error is CancellationError
    }

    private func isCounted(_ showID: String) -> Bool {
        !freeShowIDs.isDisjoint(with: (knownIDs?(showID) ?? []).union([showID]))
    }

    func canPlay(showID: String) -> Bool { isUnlocked || isCounted(showID) || freeShowIDs.count < Self.freeShows }

    /// Call when a show first plays or is copied to a phone.
    func use(showID: String) {
        guard !isUnlocked, !isCounted(showID), freeShowIDs.count < Self.freeShows else { return }
        freeShowIDs.insert(showID)
        save()
    }

    private func save() {
        do { try files.save(Record(isUnlocked: isUnlocked, freeShowIDs: freeShowIDs), "unlock") } catch {
            errorText = "This couldn’t be saved: \(error.localizedDescription)"
        }
    }
}
