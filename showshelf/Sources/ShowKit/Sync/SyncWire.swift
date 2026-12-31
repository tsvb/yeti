/// Why bytes from the other device were refused. Input from the network never traps; it throws one of these.
public enum SyncError: Error, Equatable, Sendable {
    case truncated, trailingBytes, badText, tooLarge, unknownMessage(UInt8), badValue
}

/// Every limit on what the other device may make us hold in memory.
public enum SyncLimit {
    public static let id = 200, name = 200, title = 600, reason = 600, path = 4_096
    public static let shows = 5_000, filesPerShow = 5_000
    public static let answer = 4 << 20, edit = 512 << 10
    /// Bytes of a file in one message. Small enough that a dropped connection loses little.
    public static let chunk = 256 << 10
    public static let frame = 8 << 20
    /// No single recording file is a terabyte.
    public static let fileSize: Int64 = 1 << 40
}

/// Big-endian, length-prefixed fields.
struct WireWriter {
    var bytes: [UInt8] = []

    mutating func put<T: FixedWidthInteger & UnsignedInteger>(_ value: T) {
        for shift in stride(from: T.bitWidth - 8, through: 0, by: -8) { bytes.append(UInt8(truncatingIfNeeded: value >> T(shift))) }
    }
    mutating func put(size: Int64) throws {
        guard (0...SyncLimit.fileSize).contains(size) else { throw SyncError.badValue }
        put(UInt64(size))
    }
    mutating func put(_ value: Bool) { bytes.append(value ? 1 : 0) }
    mutating func put(_ value: [UInt8], limit: Int) throws {
        guard value.count <= limit else { throw SyncError.tooLarge }
        put(UInt32(value.count)); bytes += value
    }
    mutating func put(_ value: String, limit: Int) throws { try put(Array(value.utf8), limit: limit) }
    mutating func put(_ values: [String], each: Int, limit: Int) throws {
        guard values.count <= limit else { throw SyncError.tooLarge }
        put(UInt32(values.count))
        for value in values { try put(value, limit: each) }
    }
}

struct WireReader {
    private let bytes: [UInt8]
    private var at = 0
    init(_ bytes: [UInt8]) { self.bytes = bytes }

    var left: Int { bytes.count - at }

    mutating func integer<T: FixedWidthInteger & UnsignedInteger>(_: T.Type = T.self) throws -> T {
        let width = T.bitWidth / 8
        guard left >= width else { throw SyncError.truncated }
        var value: T = 0
        for _ in 0..<width { value = (value << 8) | T(bytes[at]); at += 1 }
        return value
    }
    mutating func size() throws -> Int64 {
        let value: UInt64 = try integer()
        guard value <= UInt64(SyncLimit.fileSize) else { throw SyncError.badValue }
        return Int64(value)
    }
    mutating func bool() throws -> Bool {
        switch try integer(UInt8.self) { case 0: false; case 1: true; default: throw SyncError.badValue }
    }
    mutating func blob(limit: Int) throws -> [UInt8] {
        let count = Int(try integer(UInt32.self))
        guard count <= limit else { throw SyncError.tooLarge }
        guard count <= left else { throw SyncError.truncated }
        defer { at += count }
        return Array(bytes[at..<at + count])
    }
    mutating func text(limit: Int) throws -> String {
        let raw = try blob(limit: limit)
        let text = String(decoding: raw, as: UTF8.self)
        // Decoding repairs bad UTF-8, which would let two different byte strings become one name.
        guard text.utf8.elementsEqual(raw) else { throw SyncError.badText }
        return text
    }
    /// `minimum` is the fewest bytes one element can take, so a huge claimed count fails before anything is reserved.
    mutating func list<T>(limit: Int, minimum: Int, _ element: (inout WireReader) throws -> T) throws -> [T] {
        let count = Int(try integer(UInt32.self))
        guard count <= limit else { throw SyncError.tooLarge }
        guard count <= left / max(1, minimum) else { throw SyncError.truncated }
        var out: [T] = []
        out.reserveCapacity(count)
        for _ in 0..<count { out.append(try element(&self)) }
        return out
    }
    mutating func texts(each: Int, limit: Int) throws -> [String] {
        try list(limit: limit, minimum: 4) { try $0.text(limit: each) }
    }
    func finish() throws { guard left == 0 else { throw SyncError.trailingBytes } }
}
