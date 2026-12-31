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

    /// nil when there is no file yet. A file that can't be understood is kept beside the new one, and `isDamaged` is set.
    static func load(_ url: URL) throws -> (settings: SyncSettings, isDamaged: Bool)? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        // Unreadable is not damaged: before the first unlock after a restart, the file is there but closed.
        let data = try Data(contentsOf: url)
        if let settings = try? JSONDecoder().decode(SyncSettings.self, from: data) { return (settings, false) }
        let aside = url.deletingPathExtension().appendingPathExtension("damaged.json")
        try? FileManager.default.removeItem(at: aside)
        try FileManager.default.moveItem(at: url, to: aside)
        return (SyncSettings(), true)
    }
    func save(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }

    init() {}
    // By hand, so that a field added later doesn't make older files unreadable.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        deviceID = try c.decode(String.self, forKey: .deviceID)
        devices = try c.decodeIfPresent([Device].self, forKey: .devices) ?? []
        wanted = try c.decodeIfPresent([String].self, forKey: .wanted) ?? []
        removedHere = try c.decodeIfPresent(Set<String>.self, forKey: .removedHere) ?? []
    }

    /// Two phones called "iPhone" must be told apart when one is forgotten.
    func freeName(_ name: String, for id: String) -> String {
        let taken = Set(devices.filter { $0.id != id }.map(\.name))
        let name = name.isEmpty ? "iPhone" : name
        guard taken.contains(name) else { return name }
        return (2...).lazy.map { "\(name) (\($0))" }.first { !taken.contains($0) }!
    }
}

extension SyncSettings.Device {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(String.self, forKey: .name),
                  lastSeen: try c.decodeIfPresent(Date.self, forKey: .lastSeen) ?? .distantPast,
                  has: try c.decodeIfPresent(Set<String>.self, forKey: .has) ?? [],
                  toRemove: try c.decodeIfPresent(Set<String>.self, forKey: .toRemove) ?? [],
                  declined: try c.decodeIfPresent(Set<String>.self, forKey: .declined) ?? [])
    }
}
