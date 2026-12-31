import Foundation

/// Remembers a folder between launches. A value, so tests can stand in for the system.
struct FolderBookmarks: Sendable {
    var make: @Sendable (URL) throws -> Data
    var resolve: @Sendable (Data) throws -> (url: URL, isStale: Bool)

    static let system = FolderBookmarks(
        make: { url in
            #if os(macOS)
            try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess])
            #elseif canImport(Darwin)
            try url.bookmarkData()
            #else
            Data(url.path.utf8)
            #endif
        },
        resolve: { data in
            #if canImport(Darwin)
            var stale = false
            #if os(macOS)
            let options: URL.BookmarkResolutionOptions = [.withSecurityScope, .withoutUI, .withoutMounting]
            #else
            let options: URL.BookmarkResolutionOptions = [.withoutUI]
            #endif
            let url = try URL(resolvingBookmarkData: data, options: options, bookmarkDataIsStale: &stale)
            return (url, stale)
            #else
            return (URL(fileURLWithPath: String(decoding: data, as: UTF8.self)), false)
            #endif
        })
}

/// An opened folder. The security scope is held for exactly as long as this object lives.
final class OpenFolder: Sendable {
    let url: URL
    private let isScoped: Bool

    init(_ url: URL) {
        self.url = url
        #if canImport(Darwin)
        isScoped = url.startAccessingSecurityScopedResource()
        #else
        isScoped = false
        #endif
    }

    deinit {
        #if canImport(Darwin)
        if isScoped { url.stopAccessingSecurityScopedResource() }
        #endif
    }

    var isReachable: Bool { (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil }

    /// Opens a saved folder. `refreshed` is a new bookmark when the old one had gone stale.
    static func open(_ folder: LibraryFolder, with bookmarks: FolderBookmarks) throws -> (folder: OpenFolder, refreshed: Data?) {
        if folder.isAppOwned {
            return (OpenFolder(try appOwnedURL(folder.bookmark)), nil)
        }
        let (url, stale) = try bookmarks.resolve(folder.bookmark)
        let open = OpenFolder(url)
        guard open.isReachable else { throw LibraryError.notConnected(folder.name) }
        return (open, stale ? try? bookmarks.make(url) : nil)
    }

    // The container moves when an iPhone app is updated, so its own folders are stored relative to home.
    static func appOwnedBookmark(_ url: URL) -> Data {
        let home = URL(fileURLWithPath: NSHomeDirectory()).standardizedFileURL.path + "/"
        let path = url.standardizedFileURL.path
        return Data((path.hasPrefix(home) ? String(path.dropFirst(home.count)) : path).utf8)
    }

    private static func appOwnedURL(_ data: Data) throws -> URL {
        let path = String(decoding: data, as: UTF8.self)
        let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(path)
        guard FileManager.default.fileExists(atPath: url.path) else { throw LibraryError.notConnected(url.lastPathComponent) }
        return url
    }
}
