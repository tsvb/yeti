import Foundation

/// Invented shows that ship in the app (see scripts/make-samples), so it can be tried before a folder is
/// added. They are unpacked into the app's own folder and sorted like any other shows.
enum SampleShows {
    static let folderName = "Sample Shows"

    static func isSampleFolder(_ folder: LibraryFolder) -> Bool { folder.isAppOwned && folder.name == folderName }

    private static var home: URL { URL.applicationSupportDirectory.appending(path: folderName, directoryHint: .isDirectory) }

    // Not isolated, so the copying happens off the main thread.
    static func unpack() async throws -> URL {
        guard let bundled = Bundle.main.url(forResource: "Samples", withExtension: nil) else { throw CocoaError(.fileNoSuchFile) }
        let files = FileManager.default, home = home
        try files.createDirectory(at: home.deletingLastPathComponent(), withIntermediateDirectories: true)
        if files.fileExists(atPath: home.path) { try files.removeItem(at: home) }
        try files.copyItem(at: bundled, to: home)
        return home
    }

    /// The app made these copies, so it may delete them.
    static func delete() async { try? FileManager.default.removeItem(at: home) }
}
