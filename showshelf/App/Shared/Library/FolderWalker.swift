import Foundation
#if canImport(Glibc)
import Glibc
#endif

/// Size, date and kind of one item, without opening it.
struct FileStat: Hashable, Sendable {
    enum Kind: Sendable { case file, folder, other }
    var kind: Kind
    var size: Int64
    /// Nanoseconds since 1970: exact, so a cache comparison never trips over rounding.
    var modified: Int64
    var isHidden = false
    /// The name is here but the contents are in the cloud. Opening it would start a download.
    var isPlaceholder = false

    init?(path: String) {
        var info = stat()
        guard lstat(path, &info) == 0 else { return nil }
        switch info.st_mode & S_IFMT {
        case S_IFREG: kind = .file
        case S_IFDIR: kind = .folder
        default: kind = .other  // symbolic links, sockets, devices
        }
        size = Int64(info.st_size)
        #if canImport(Darwin)
        modified = Int64(info.st_mtimespec.tv_sec) * 1_000_000_000 + Int64(info.st_mtimespec.tv_nsec)
        isHidden = info.st_flags & UInt32(UF_HIDDEN) != 0
        isPlaceholder = info.st_flags & 0x4000_0000 != 0  // SF_DATALESS
        #else
        modified = Int64(info.st_mtim.tv_sec) * 1_000_000_000 + Int64(info.st_mtim.tv_nsec)
        #endif
    }
}

struct FolderListing: Sendable {
    struct File: Hashable, Sendable { var path: String; var size: Int64; var modified: Int64; var isPlaceholder: Bool }
    var files: [File] = []
    /// Subfolders that would not open. What was known about them is kept.
    var unreadable: [String] = []
}

enum FolderWalker {
    private static let systemNames: Set<String> = ["__macosx", "$recycle.bin", "system volume information", "lost+found"]

    /// Lists everything worth looking at below `root`. Throws only when the root itself can't be read, or on cancel.
    static func list(_ root: URL) throws -> FolderListing {
        let manager = FileManager.default
        var listing = FolderListing()
        var pending = [""]
        while let folder = pending.popLast() {
            try Task.checkCancellation()
            let base = folder.isEmpty ? root.path : root.path + "/" + folder
            let names: [String]
            do { names = try manager.contentsOfDirectory(atPath: base) } catch {
                if folder.isEmpty { throw error }
                listing.unreadable.append(folder)
                continue
            }
            for name in names {
                let path = folder.isEmpty ? name : folder + "/" + name
                if name.hasPrefix(".") {
                    // Older systems leave ".Song.flac.icloud" in place of a file that is only in iCloud.
                    if name.hasSuffix(".icloud"), name.count > 8 {
                        let real = String(name.dropFirst().dropLast(7))
                        listing.files.append(.init(path: folder.isEmpty ? real : folder + "/" + real, size: 0, modified: 0, isPlaceholder: true))
                    }
                    continue
                }
                guard !systemNames.contains(name.lowercased()) else { continue }
                guard let info = FileStat(path: base + "/" + name) else {
                    listing.unreadable.append(path)
                    continue
                }
                guard !info.isHidden else { continue }
                switch info.kind {
                case .file: listing.files.append(.init(path: path, size: info.size, modified: info.modified, isPlaceholder: info.isPlaceholder))
                case .folder: if !isPackage(base + "/" + name) { pending.append(path) }
                case .other: break
                }
            }
        }
        listing.files.sort { $0.path < $1.path }
        return listing
    }

    private static func isPackage(_ path: String) -> Bool {
        #if canImport(Darwin)
        // Only a name with an extension can be a package, which spares most folders the slower question.
        guard !(path as NSString).pathExtension.isEmpty else { return false }
        return (try? URL(fileURLWithPath: path, isDirectory: true).resourceValues(forKeys: [.isPackageKey]).isPackage) ?? false
        #else
        return false
        #endif
    }
}
