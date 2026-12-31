import Foundation

/// The app's own records: small JSON files with a version number, replaced whole.
/// A file that won't load is set aside for repair and never written over.
final class LibraryFiles: @unchecked Sendable {
    struct Envelope<Content: Codable>: Codable { var version: Int; var content: Content }
    private struct VersionOnly: Decodable { var version: Int }

    static let version = 1
    let directory: URL
    private let lock = NSLock()
    /// Names that exist on disk but could be neither read nor moved aside.
    private var locked: Set<String> = []
    private var setAside: [String] = []

    init(directory: URL) { self.directory = directory }

    static var standardDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return base.appendingPathComponent("Library", isDirectory: true)
    }

    /// Names of files that failed to load, for one plain message to the listener.
    var problems: [String] { lock.withLock { setAside } }

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name + ".json") }

    func load<Content: Codable>(_ type: Content.Type, _ name: String) -> Content? {
        lock.withLock {
            let url = url(name)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            // Unreadable is not the same as damaged: a locked iPhone refuses reads that succeed a minute later.
            guard let data = try? Data(contentsOf: url) else {
                locked.insert(name); setAside.append(name)
                return nil
            }
            if let version = try? JSONDecoder().decode(VersionOnly.self, from: data).version, version == Self.version,
               let envelope = try? JSONDecoder().decode(Envelope<Content>.self, from: data) {
                locked.remove(name)
                return envelope.content
            }
            let kept = directory.appendingPathComponent("\(name).unreadable-\(UUID().uuidString.prefix(8)).json")
            do { try FileManager.default.moveItem(at: url, to: kept) } catch { locked.insert(name) }
            setAside.append(name)
            return nil
        }
    }

    func save<Content: Codable>(_ content: Content, _ name: String) throws {
        let data = try JSONEncoder().encode(Envelope(version: Self.version, content: content))
        try lock.withLock {
            guard !locked.contains(name) else { throw CocoaError(.fileWriteNoPermission) }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url(name), options: .atomic)
        }
    }

    /// For the app's own index files only.
    func remove(_ name: String) {
        lock.withLock { try? FileManager.default.removeItem(at: url(name)) }
    }
}
