import Foundation
import Observation

/// STUB. One non-consumable purchase, shared by Mac and iPhone, checked on the device by StoreKit 2.
@MainActor @Observable
final class UnlockStore {
    static let productID = "com.timvbs.showshelf.unlock"
    static let freeShows = 3

    private(set) var isUnlocked = false
    /// From the App Store, already localized ("$29.99"). nil until loaded.
    private(set) var price: String?
    private(set) var isWorking = false
    private(set) var errorText: String?
    /// Shows already opened under the free allowance.
    private(set) var freeShowIDs: Set<String> = []

    func load() async {}
    func buy() async {}
    func restore() async {}
    func canPlay(showID: String) -> Bool { isUnlocked || freeShowIDs.contains(showID) || freeShowIDs.count < Self.freeShows }
    /// Call when a show first plays or is copied to a phone.
    func use(showID: String) { if !isUnlocked { freeShowIDs.insert(showID) } }
}
