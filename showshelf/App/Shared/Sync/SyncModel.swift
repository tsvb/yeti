import Foundation
import Observation

/// STUB: Mac sends, iPhone receives, on the local network only.
@MainActor @Observable
final class SyncModel {
    enum State: Equatable, Sendable {
        case off, waitingForPhone, looking, connected(name: String)
        case copying(show: String, done: Int64, total: Int64), failed(String)
    }
    private(set) var state: State = .off
    /// Names of paired devices.
    private(set) var paired: [String] = []
    /// What the Mac draws as a QR code.
    private(set) var pairingPayload: String?
    /// Show ids the listener wants on the phone, and those already there.
    private(set) var wanted: Set<String> = []
    private(set) var onPhone: Set<String> = []

    // Mac
    func startSharing() {}
    func beginPairing() {}
    func setWanted(_ on: Bool, showID: String) {}
    // iPhone
    func pair(scanned payload: String) {}
    func syncNow() {}
    func removeFromPhone(showID: String) {}
    // Both
    func stop() {}
    func forget(device: String) {}
}
