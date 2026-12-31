/// One show the Mac offers. Cheap to make: nothing has been read from the audio files yet.
public struct SyncEntry: Sendable, Hashable {
    public var id: String
    /// For progress and messages: "Band, 1977-05-08".
    public var title: String
    public var bytes: Int64
    /// Changes when any file is added, removed or altered. Opaque to the phone.
    public var filesStamp: String
    /// Changes when only the answer or the listener's corrections change.
    public var answerStamp: String
    public init(id: String, title: String, bytes: Int64, filesStamp: String, answerStamp: String) {
        self.id = id; self.title = title; self.bytes = bytes; self.filesStamp = filesStamp; self.answerStamp = answerStamp
    }
}

public struct SyncFile: Sendable, Hashable, Codable {
    /// As the Mac knows it. Never used as a path on the phone: see `SyncNames`.
    public var path: String
    public var size: Int64
    /// SHA-256 of the whole file.
    public var hash: [UInt8]
    public init(path: String, size: Int64, hash: [UInt8]) { self.path = path; self.size = size; self.hash = hash }
    public var hashText: String { SyncNames.hex(hash) }
}

/// Everything needed to copy one show. Sent when the phone asks for that show, since hashing takes a while.
public struct SyncDetail: Sendable, Hashable {
    public var entry: SyncEntry
    /// `SortedShow` and `ShowEdit`, JSON-coded by the app: they grow, and this format shouldn't have to.
    public var answer: [UInt8]
    public var edit: [UInt8]
    public var files: [SyncFile]
    public init(entry: SyncEntry, answer: [UInt8], edit: [UInt8] = [], files: [SyncFile]) {
        self.entry = entry; self.answer = answer; self.edit = edit; self.files = files
    }

    /// The things a well-formed message can still get wrong.
    public func check() throws {
        guard !entry.id.isEmpty, !files.isEmpty, files.count <= SyncLimit.filesPerShow,
              Set(files.map(\.path)).count == files.count,
              files.allSatisfy({ $0.hash.count == 32 && !$0.path.isEmpty && (0...SyncLimit.fileSize).contains($0.size) }),
              files.reduce(Int64(0), { $0 + $1.size }) == entry.bytes else { throw SyncError.badValue }
    }
}

public struct SyncList: Sendable, Hashable {
    public var entries: [SyncEntry]
    /// Shows the listener took off the phone from the Mac. Nothing else is ever removed: a show merely missing
    /// from `entries` may be on a drive that is unplugged.
    public var removals: [String]
    /// Removals made on the phone that the Mac has recorded.
    public var acknowledged: [String]
    public init(entries: [SyncEntry] = [], removals: [String] = [], acknowledged: [String] = []) {
        self.entries = entries; self.removals = removals; self.acknowledged = acknowledged
    }
}

extension WireWriter {
    mutating func put(_ entry: SyncEntry) throws {
        try put(entry.id, limit: SyncLimit.id)
        try put(entry.title, limit: SyncLimit.title)
        try put(size: entry.bytes)
        try put(entry.filesStamp, limit: SyncLimit.id)
        try put(entry.answerStamp, limit: SyncLimit.id)
    }
}

extension WireReader {
    mutating func entry() throws -> SyncEntry {
        SyncEntry(id: try text(limit: SyncLimit.id), title: try text(limit: SyncLimit.title), bytes: try size(),
                  filesStamp: try text(limit: SyncLimit.id), answerStamp: try text(limit: SyncLimit.id))
    }
}

/// Points an answer at the phone's copies and drops what stayed behind on the Mac.
extension SortedShow {
    /// nil when the answer names an audio file that was not copied: such a show could not play.
    public func relocated(_ local: [String: String]) -> SortedShow? {
        var show = self
        for i in show.tracks.indices {
            guard let path = local[show.tracks[i].file] else { return nil }
            show.tracks[i].file = path
        }
        guard !show.tracks.isEmpty else { return nil }
        show.textFile = show.textFile.flatMap { local[$0] }
        show.artwork = show.artwork.flatMap { local[$0] }
        show.duplicates = []
        var folders: [String] = []
        for track in show.tracks {
            let folder = track.file.unicodeScalars.split(separator: "/").dropLast().map { String($0) }.joined(separator: "/")
            if !folders.contains(folder) { folders.append(folder) }
        }
        show.folders = folders
        return show
    }
}
