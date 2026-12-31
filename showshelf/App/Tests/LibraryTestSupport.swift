import Foundation
import ShowKit
@testable import ShowShelf

/// A throwaway folder of made-up shows. A fake "audio" file holds nothing but the text of its own hash.
final class TestFolder: @unchecked Sendable {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("shelf-\(UUID().uuidString)", isDirectory: true)
    var root: URL { base.appendingPathComponent("Shows", isDirectory: true) }
    var records: URL { base.appendingPathComponent("Records", isDirectory: true) }

    init() throws { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: base) }

    @discardableResult
    func write(_ path: String, _ text: String = "") throws -> URL {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        return url
    }

    func remove(_ path: String) throws { try FileManager.default.removeItem(at: root.appendingPathComponent(path)) }

    /// A real, playable file: 16-bit stereo at 44.1 kHz, with sound that differs by `seed`.
    func writeWAV(_ path: String, frames: Int = 4410, seed: Int = 1) throws {
        func little(_ n: Int, _ width: Int) -> [UInt8] { (0..<width).map { UInt8(n >> ($0 * 8) & 0xFF) } }
        let samples = (0..<frames * 2).flatMap { little(($0 &* 37 &* seed) & 0x3FFF, 2) }
        var bytes = Array("RIFF".utf8) + little(36 + samples.count, 4) + Array("WAVEfmt ".utf8) + little(16, 4)
        bytes += little(1, 2) + little(2, 2) + little(44100, 4) + little(176_400, 4) + little(4, 2) + little(16, 2)
        try Data(bytes + Array("data".utf8) + little(samples.count, 4) + samples).write(to: write(path))
    }

    /// "1977-05-08 Barton" with songs "a", "b"…
    func addShow(_ folder: String, songs: [String]) throws {
        for (index, song) in songs.enumerated() { try write("\(folder)/\(index + 1).flac", "\(folder)|\(song)") }
    }

    static let plainBookmarks = FolderBookmarks(
        make: { Data($0.path.utf8) },
        resolve: { (URL(fileURLWithPath: String(decoding: $0, as: UTF8.self), isDirectory: true), false) })

    @MainActor func store(_ scanner: FolderScanner = .fake()) -> LibraryStore {
        LibraryStore(directory: records, bookmarks: Self.plainBookmarks, scanner: scanner)
    }
}

final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var value: Int { lock.withLock { count } }
    func add() { lock.withLock { count += 1 } }
}

extension FolderScanner {
    /// One show per folder. Its id depends on its files, as the real engine's does.
    static func fake(reads: Counter? = nil, sorts: Counter? = nil, engine: String = "test") -> FolderScanner {
        FolderScanner(
            readTags: { url, _ in
                reads?.add()
                let source = try FileSource(url)
                let text = String(decoding: try source.read(at: 0, length: Int(source.count)), as: UTF8.self)
                guard !text.isEmpty else { return nil }
                var info = AudioInfo()
                info.codec = .flac
                info.audioHash = text
                info.tags.title = text.split(separator: "|").last.map(String.init)
                return info
            },
            sort: { files in
                sorts?.add()
                var groups: [String: [InputFile]] = [:]
                var loose: [String] = []
                for file in files where file.audio != nil {
                    if let slash = file.path.lastIndex(of: "/") { groups[String(file.path[..<slash]), default: []].append(file) } else { loose.append(file.path) }
                }
                let shows = groups.sorted { $0.key < $1.key }.map { folder, files in
                    SortedShow.sample(id: files.compactMap(\.audio?.audioHash).joined(separator: ","), band: String(folder.split(separator: "/")[0]),
                                      songs: files.map { $0.audio?.tags.title ?? "" }, files: files.map(\.path), folder: folder)
                }
                return SortResult(shows: shows, loose: loose)
            },
            engine: engine)
    }
}

extension SortedShow {
    static func sample(id: String = "s1", band: String? = "The Lamplighters", date: ShowDate? = ShowDate(1977, 5, 8),
                       place: Place? = Place(venue: "Barton Hall", city: "Ithaca", region: "NY"), songs: [String] = ["Opener", "Closer"],
                       files: [String]? = nil, folder: String = "show") -> SortedShow {
        SortedShow(id: id, band: Finding(band, .sure), date: Finding(date, .sure), place: Finding(place, .sure),
                   tracks: songs.enumerated().map { SortedTrack(number: $0 + 1, title: Finding($1, .likely), file: files?[$0] ?? "\(folder)/\($0 + 1).flac") },
                   order: .sure, folders: [folder])
    }
}

extension ShelfShow {
    static func sample(_ show: SortedShow) -> ShelfShow {
        ShelfShow(folderID: UUID(), show: show, isEdited: false, addedAt: .now, isFavorite: false, isAvailable: true)
    }
}
