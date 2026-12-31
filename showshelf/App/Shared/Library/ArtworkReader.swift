import Foundation
import ShowKit

/// A show's cover: the picture beside the files, or one stored inside them. Every length read from a file is checked.
struct ArtworkReader: Sendable {
    var root: URL
    /// Relative path the engine picked, if any.
    var image: String?
    /// Relative paths to look inside, in order.
    var tracks: [String]

    private static let limit = 20_000_000

    func read() -> Data? {
        if let image, let file = open(image), file.count <= Self.limit, let bytes = try? file.read(at: 0, length: Int(file.count)), Self.isPicture(bytes) {
            return Data(bytes)
        }
        for track in tracks {
            if let file = open(track), let bytes = try? Self.embedded(in: file), Self.isPicture(bytes) { return Data(bytes) }
        }
        return nil
    }

    /// Never opens a file that is only in the cloud: drawing a cover must not start a download.
    private func open(_ path: String) -> FileSource? {
        let url = root.appendingPathComponent(path)
        guard let info = FileStat(path: url.path), info.kind == .file, !info.isPlaceholder else { return nil }
        return try? FileSource(url)
    }

    static func isPicture(_ bytes: [UInt8]) -> Bool {
        let heads: [[UInt8]] = [[0xFF, 0xD8, 0xFF], [0x89, 0x50, 0x4E, 0x47], Array("GIF8".utf8), Array("BM".utf8), [0x49, 0x49, 0x2A, 0], [0x4D, 0x4D, 0, 0x2A]]
        if heads.contains(where: { bytes.starts(with: $0) }) { return true }
        guard bytes.count > 12 else { return false }
        return Array(bytes[4..<8]) == Array("ftyp".utf8) || Array(bytes[8..<12]) == Array("WEBP".utf8)
    }

    static func embedded(in file: some ByteSource) throws -> [UInt8]? {
        let head = try file.read(at: 0, length: 12)
        guard head.count == 12 else { return nil }
        if head.starts(with: Array("ID3".utf8)) {
            let size = synchsafe(head[6..<10])
            if size <= limit, let picture = id3Picture(try file.read(at: 10, length: size), version: Int(head[3]), flags: head[5]) { return picture }
            return try flacPicture(in: file, at: Int64(size) + 10)
        }
        if Array(head[4..<8]) == Array("ftyp".utf8) { return try mp4Picture(in: file) }
        return try flacPicture(in: file, at: 0)
    }

    private static func big(_ bytes: some Collection<UInt8>) -> Int { bytes.reduce(0) { $0 << 8 | Int($1) } }
    private static func synchsafe(_ bytes: some Collection<UInt8>) -> Int { bytes.reduce(0) { $0 << 7 | Int($1 & 0x7F) } }

    // MARK: FLAC

    private static func flacPicture(in file: some ByteSource, at start: Int64) throws -> [UInt8]? {
        guard try file.read(at: start, length: 4) == Array("fLaC".utf8) else { return nil }
        var offset = start + 4
        while true {
            let header = try file.read(at: offset, length: 4)
            guard header.count == 4 else { return nil }
            let length = big(header[1...])
            if header[0] & 0x7F == 6 { return pictureBlock(try file.read(at: offset + 4, length: length)) }
            guard header[0] & 0x80 == 0 else { return nil }
            offset += 4 + Int64(length)
        }
    }

    private static func pictureBlock(_ bytes: [UInt8]) -> [UInt8]? {
        var at = 4
        func next() -> Int? {
            guard at + 4 <= bytes.count else { return nil }
            defer { at += 4 }
            return big(bytes[at..<at + 4])
        }
        guard let mime = next() else { return nil }
        at += mime
        guard let description = next() else { return nil }
        at += description + 16
        guard let length = next(), at + length <= bytes.count else { return nil }
        return Array(bytes[at..<at + length])
    }

    // MARK: ID3

    private static func id3Picture(_ tag: [UInt8], version: Int, flags: UInt8) -> [UInt8]? {
        guard (2...4).contains(version) else { return nil }
        // Before 2.4 the whole tag is unsynchronized at once; in 2.4 each frame says for itself.
        let tag = flags & 0x80 != 0 && version < 4 ? resynchronized(tag[...]) : tag
        let nameLength = version == 2 ? 3 : 4, headerLength = version == 2 ? 6 : 10
        var at = 0
        if flags & 0x40 != 0, version > 2, tag.count >= 4 {
            at = version == 4 ? synchsafe(tag[0..<4]) : big(tag[0..<4]) + 4
        }
        while at + headerLength <= tag.count, tag[at] != 0 {
            let name = Array(tag[at..<at + nameLength])
            let sizeBytes = tag[at + nameLength..<at + (version == 2 ? 6 : 8)]
            let size = version == 4 ? synchsafe(sizeBytes) : big(sizeBytes)
            let start = at + headerLength
            guard size > 0, start + size <= tag.count else { return nil }
            if name == Array((version == 2 ? "PIC" : "APIC").utf8) {
                var body = tag[start..<start + size]
                let flags = version == 4 ? tag[at + 9] : 0
                if flags & 0x01 != 0 { body = body.dropFirst(4) }
                return pictureFrame(flags & 0x02 != 0 ? resynchronized(body) : Array(body), version: version)
            }
            at = start + size
        }
        return nil
    }

    private static func resynchronized(_ bytes: ArraySlice<UInt8>) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(bytes.count)
        var afterFF = false
        for byte in bytes {
            if afterFF && byte == 0 { afterFF = false; continue }
            out.append(byte)
            afterFF = byte == 0xFF
        }
        return out
    }

    private static func pictureFrame(_ body: [UInt8], version: Int) -> [UInt8]? {
        guard let encoding = body.first else { return nil }
        var at = 1
        if version == 2 { at += 3 } else {
            guard let end = body[1...].firstIndex(of: 0) else { return nil }
            at = end + 1
        }
        at += 1  // picture type
        guard at < body.count else { return nil }
        if encoding == 1 || encoding == 2 {
            while at + 1 < body.count, body[at] != 0 || body[at + 1] != 0 { at += 2 }
            at += 2
        } else {
            guard let end = body[at...].firstIndex(of: 0) else { return nil }
            at = end + 1
        }
        return at < body.count ? Array(body[at...]) : nil
    }

    // MARK: MP4

    private static func mp4Picture(in file: some ByteSource) throws -> [UInt8]? {
        var range: Range<Int64> = 0..<file.count
        for name in ["moov", "udta", "meta", "ilst", "covr", "data"] {
            guard let box = try child(name, in: range, of: file) else { return nil }
            range = name == "meta" ? min(box.lowerBound + 4, box.upperBound)..<box.upperBound : box
        }
        let length = range.upperBound - range.lowerBound - 8
        guard length > 0, length <= limit else { return nil }
        return try file.read(at: range.lowerBound + 8, length: Int(length))
    }

    private static func child(_ name: String, in range: Range<Int64>, of file: some ByteSource) throws -> Range<Int64>? {
        var at = range.lowerBound
        while at + 8 <= range.upperBound {
            let header = try file.read(at: at, length: 16)
            guard header.count >= 8 else { return nil }
            var size = Int64(big(header[0..<4])), start = at + 8
            if size == 1 {
                guard header.count == 16, header[8] < 0x40 else { return nil }
                size = Int64(big(header[8..<16])); start = at + 16
            } else if size == 0 { size = range.upperBound - at }
            guard size >= start - at, size <= range.upperBound - at else { return nil }
            if Array(header[4..<8]) == Array(name.utf8) { return start..<at + size }
            at += size
        }
        return nil
    }
}
