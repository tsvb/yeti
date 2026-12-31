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
    private var fromSpare: Set<String> = []

    init(directory: URL) { self.directory = directory }

    static var standardDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return base.appendingPathComponent("Library", isDirectory: true)
    }

    /// Names of files that failed to load, for one plain message to the listener.
    var problems: [String] { lock.withLock { setAside } }

    /// True when the file was damaged and the copy from an earlier launch took its place.
    func usedSpare(_ name: String) -> Bool { lock.withLock { fromSpare.contains(name) } }

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name + ".json") }

    /// `keepsSpare`: for what can't be made again. Every good load leaves a second copy, used if the first is damaged.
    func load<Content: Codable>(_ type: Content.Type, _ name: String, keepsSpare: Bool = false) -> Content? {
        lock.withLock {
            let url = url(name), spare = self.url(name + ".spare")
            guard FileManager.default.fileExists(atPath: url.path) else { return keepsSpare ? restore(type, from: spare, to: url) : nil }
            // Unreadable is not the same as damaged: a locked iPhone refuses reads that succeed a minute later.
            guard let data = try? Data(contentsOf: url) else {
                locked.insert(name); setAside.append(name)
                return nil
            }
            if let content = Self.decode(type, data) {
                locked.remove(name)
                if keepsSpare, (try? Data(contentsOf: spare)) != data { try? data.write(to: spare, options: .atomic) }
                return content
            }
            let kept = directory.appendingPathComponent("\(name).unreadable-\(UUID().uuidString.prefix(8)).json")
            do { try FileManager.default.moveItem(at: url, to: kept) } catch { locked.insert(name) }
            setAside.append(name)
            guard keepsSpare, let content = restore(type, from: spare, to: locked.contains(name) ? nil : url) else { return nil }
            fromSpare.insert(name)
            return content
        }
    }

    private static func decode<Content: Codable>(_ type: Content.Type, _ data: Data) -> Content? {
        guard let version = try? JSONDecoder().decode(VersionOnly.self, from: data).version, version == Self.version else { return nil }
        return try? JSONDecoder().decode(Envelope<Content>.self, from: data).content
    }

    private func restore<Content: Codable>(_ type: Content.Type, from spare: URL, to url: URL?) -> Content? {
        guard let data = try? Data(contentsOf: spare), let content = Self.decode(type, data) else { return nil }
        if let url { try? data.write(to: url, options: .atomic) }
        return content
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
