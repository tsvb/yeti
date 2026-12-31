import Foundation

/// The queue, cursor and position, kept across launches.
struct PersistedPlayback: Codable, Equatable {
    struct Item: Codable, Equatable {
        var showID: String, trackNumber: Int, title: String, band: String, showLine: String, file: String
        var startSeconds: Double?, seconds: Double?
        var runsIntoNext: Bool
    }
    var items: [Item]
    var index: Int
    var position: Double
    var repeatMode: String
    /// Positions in `items`, in unshuffled order. nil when shuffle is off.
    var unshuffled: [Int]?
}

extension PersistedPlayback.Item {
    init(_ q: QueueItem) {
        self.init(showID: q.showID, trackNumber: q.trackNumber, title: q.title, band: q.band, showLine: q.showLine,
                  file: q.file, startSeconds: q.startSeconds, seconds: q.seconds, runsIntoNext: q.runsIntoNext)
    }
    var queueItem: QueueItem {
        QueueItem(showID: showID, trackNumber: trackNumber, title: title, band: band, showLine: showLine, file: file,
                  startSeconds: startSeconds, seconds: seconds, runsIntoNext: runsIntoNext)
    }
}

struct PlaybackStateStore {
    /// nil = remember nothing.
    var fileURL: URL?

    /// Test and UI-test launches must never overwrite the listener's real queue.
    static var standard: PlaybackStateStore {
        let process = ProcessInfo.processInfo
        if process.arguments.contains("-UITEST") || process.environment["XCTestConfigurationFilePath"] != nil {
            return PlaybackStateStore(fileURL: nil)
        }
        let dir = URL.applicationSupportDirectory.appending(path: "Player", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return PlaybackStateStore(fileURL: dir.appending(path: "nowplaying.json"))
    }

    func load() -> PersistedPlayback? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(PersistedPlayback.self, from: data)
    }

    func save(_ state: PersistedPlayback) {
        guard let fileURL, let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func clear() {
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
    }
}
