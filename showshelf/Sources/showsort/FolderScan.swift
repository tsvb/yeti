import Foundation
import ShowKit

/// Reads with `pread`, so many threads can share the work without sharing a file position.
final class DiskSource: ByteSource {
    struct ReadFailed: Error {}
    private let descriptor: Int32
    let count: Int64

    init?(path: String) {
        descriptor = open(path, O_RDONLY)
        guard descriptor >= 0 else { return nil }
        var s = stat()
        guard fstat(descriptor, &s) == 0 else { close(descriptor); return nil }
        count = Int64(s.st_size)
    }
    deinit { close(descriptor) }

    func read(at offset: Int64, length: Int) throws -> [UInt8] {
        guard length > 0, offset < count else { return [] }
        let wanted = Int(min(Int64(length), count - offset))
        var got = 0, failed = false
        let bytes = [UInt8](unsafeUninitializedCapacity: wanted) { buffer, filled in
            while got < wanted {
                let n = pread(descriptor, buffer.baseAddress! + got, wanted - got, off_t(offset) + off_t(got))
                if n < 0, errno == EINTR { continue }
                if n < 0 { failed = true }
                guard n > 0 else { break }
                got += n
            }
            filled = got
        }
        if failed { throw ReadFailed() }
        return bytes
    }
}

struct FolderScan: Sendable {
    var files: [InputFile] = []
    /// Audio by extension that couldn't be opened or recognized.
    var unreadable: [String] = []
    /// Folders inside that couldn't be opened, so nobody knows what they hold.
    var closedFolders = 0
    static let textLimit: Int64 = 1 << 20

    /// nil when `folder` can't be listed. Links aren't followed; hidden files and the "._" files Macs leave are skipped.
    init?(_ folder: String) {
        let root = folder.count > 1 && folder.hasSuffix("/") ? String(folder.dropLast()) : folder
        guard (try? FileManager.default.contentsOfDirectory(atPath: root)) != nil else { return nil }
        var found: [(path: String, size: Int64)] = [], pending = [""]
        while let dir = pending.popLast() {
            let full = dir.isEmpty ? root : root + "/" + dir
            let names = try? FileManager.default.contentsOfDirectory(atPath: full)
            if names == nil { closedFolders += 1 }
            for name in (names ?? []).sorted() where !name.hasPrefix(".") {
                var s = stat()
                guard lstat(full + "/" + name, &s) == 0 else { continue }
                let path = dir.isEmpty ? name : dir + "/" + name
                switch s.st_mode & S_IFMT {
                case S_IFDIR: pending.append(path)
                case S_IFREG: found.append((path, Int64(s.st_size)))
                default: break
                }
            }
        }
        found.sort { $0.path < $1.path }

        let work = found, results = Results(count: work.count)
        DispatchQueue.concurrentPerform(iterations: work.count) { i in
            let (path, size) = work[i]
            var file = InputFile(path: path, size: size), bad = false
            let name = path.split(separator: "/").last ?? "", ext = name.contains(".") ? name.split(separator: ".").last?.lowercased() ?? "" : ""
            if TagReader.audioExtensions.contains(ext) {
                file.audio = DiskSource(path: root + "/" + path).flatMap { try? TagReader.read($0, path: path) }
                bad = file.audio == nil
            } else if TagReader.textExtensions.contains(ext), size <= Self.textLimit {
                file.text = DiskSource(path: root + "/" + path).flatMap { try? $0.read(at: 0, length: Int(size)) }
            } else {
                bad = Scoring.isAudio(file)
            }
            results.set(i, file, bad)
        }
        files = results.files.compactMap { $0 }
        unreadable = results.bad.sorted()
    }

    private final class Results: @unchecked Sendable {
        private let lock = NSLock()
        var files: [InputFile?]
        var bad: [String] = []
        init(count: Int) { files = Array(repeating: nil, count: count) }
        func set(_ i: Int, _ f: InputFile, _ isBad: Bool) { lock.lock(); files[i] = f; if isBad { bad.append(f.path) }; lock.unlock() }
    }
}
