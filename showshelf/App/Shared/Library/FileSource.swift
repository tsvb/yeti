import Foundation
import ShowKit
#if canImport(Glibc)
import Glibc
#endif

/// Read-only random access to one file. Small reads come from a buffer: tag parsing asks for a few bytes at a time.
final class FileSource: ByteSource {
    let count: Int64
    private let handle: FileHandle
    private var buffer: [UInt8] = []
    private var bufferStart: Int64 = 0
    private static let bufferSize = 64 * 1024

    init(_ url: URL) throws {
        handle = try FileHandle(forReadingFrom: url)
        count = Int64(try handle.seekToEnd())
    }

    deinit { try? handle.close() }

    func read(at offset: Int64, length: Int) throws -> [UInt8] {
        guard offset >= 0, offset < count, length > 0 else { return [] }
        let wanted = Int(min(Int64(length), count - offset))
        if wanted >= Self.bufferSize { return try readDirect(at: offset, length: wanted) }
        if offset < bufferStart || offset + Int64(wanted) > bufferStart + Int64(buffer.count) {
            buffer = try readDirect(at: offset, length: Int(min(Int64(Self.bufferSize), count - offset)))
            bufferStart = offset
        }
        let start = Int(offset - bufferStart)
        guard start < buffer.count else { return [] }
        return Array(buffer[start..<min(buffer.count, start + wanted)])
    }

    private func readDirect(at offset: Int64, length: Int) throws -> [UInt8] {
        let descriptor = handle.fileDescriptor
        var failure: Int32 = 0
        let bytes = [UInt8](unsafeUninitializedCapacity: length) { target, filled in
            while filled < length {
                let n = pread(descriptor, target.baseAddress! + filled, length - filled, off_t(offset) + off_t(filled))
                if n > 0 { filled += n } else if n == 0 { break } else if errno != EINTR { failure = errno; break }
            }
        }
        if failure != 0 { throw POSIXError(POSIXErrorCode(rawValue: failure) ?? .EIO) }
        return bytes
    }
}
