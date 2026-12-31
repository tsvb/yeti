import Foundation
import ShowKit

/// What each side remembers between launches. Keys are not here: they are in the Keychain.
struct SyncSettings: Codable, Sendable {
    struct Device: Codable, Sendable, Identifiable {
        var id: String
        var name: String
        var lastSeen: Date
        // The rest is kept by the Mac.
        /// Shows this phone said it has.
        var has: Set<String> = []
        /// Shows to take off this phone, until it says they are gone.
        var toRemove: Set<String> = []
        /// Shows the listener removed on the phone itself. Not sent again unless chosen again on the Mac.
        var declined: Set<String> = []
    }
    /// Random, made once. Not the device's name.
    var deviceID = PairingCode.deviceID(random: (0..<16).map { _ in UInt8.random(in: .min ... .max) })
    var devices: [Device] = []
    /// Mac: shows chosen for the phone, in the order they were chosen.
    var wanted: [String] = []
    /// iPhone: shows removed here that the Mac has not heard about yet.
    var removedHere: Set<String> = []

    static func load(_ url: URL) -> SyncSettings? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(SyncSettings.self, from: $0) }
    }
    func save(_ url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(self).write(to: url, options: .atomic)
    }

    /// Two phones called "iPhone" must be told apart when one is forgotten.
    func freeName(_ name: String, for id: String) -> String {
        let taken = Set(devices.filter { $0.id != id }.map(\.name))
        let name = name.isEmpty ? "iPhone" : name
        guard taken.contains(name) else { return name }
        return (2...).lazy.map { "\(name) (\($0))" }.first { !taken.contains($0) }!
    }
}
