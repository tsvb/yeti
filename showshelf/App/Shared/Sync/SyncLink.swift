import Foundation
import ShowKit

enum SyncProblem: Error, Equatable {
    /// The connection went away. Worth trying again.
    case dropped
    /// The other end does not hold our key.
    case refused
    /// The other end broke the rules of the conversation.
    case nonsense
    /// Local network access is switched off for the app.
    case notAllowed
    /// Only this show is affected; the text is for the listener.
    case show(String)
}

/// One encrypted conversation between two paired devices.
protocol SyncLink: AnyObject, Sendable {
    /// Returns once the message is on its way, so a slow reader slows the sender.
    func send(_ message: SyncMessage) async throws
    func receive() async throws -> SyncMessage
    /// Safe to call at any time, more than once. Pending calls throw.
    func close()
}

extension SyncLink {
    /// Closes the connection when nothing arrives in time.
    func receive(within seconds: Double) async throws -> SyncMessage {
        let alarm = Task { [self] in
            try await Task.sleep(for: .seconds(seconds))
            close()
        }
        defer { alarm.cancel() }
        return try await receive()
    }
}

/// A Mac seen on the network. `macID` is its random id, not its name: names are only exchanged inside the encryption.
struct SyncSpot: Sendable, Hashable { var macID: String, address: String }

protocol SyncTransport: Sendable {
    /// Mac: take connections from anyone holding one of `keys`. Throws or calls `failed` when it can't.
    func listen(macID: String, keys: [SyncKey], accept: @escaping @Sendable (any SyncLink) -> Void,
                failed: @escaping @Sendable (SyncProblem) -> Void) throws -> any SyncListening
    /// iPhone: the Macs in sight, each time that changes. Ends when the caller stops reading.
    func browse() -> AsyncThrowingStream<[SyncSpot], any Error>
    func connect(to spot: SyncSpot, key: SyncKey) async throws -> any SyncLink
}

protocol SyncListening: AnyObject, Sendable { func stop() }
