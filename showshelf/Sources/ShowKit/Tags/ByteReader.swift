/// Bounded, cached reads over a `ByteSource`. Out-of-range or over-budget reads come back short instead of failing,
/// so a parser only has to check lengths. Sizes stay `Int64`: in the browser `Int` is 32 bits.
final class ByteReader<Source: ByteSource> {
    private let source: Source
    let count: Int64
    /// The first read error the host reported.
    private(set) var failure: (any Error)?
    /// Stops a file built to make us read forever.
    private var budget = 24 << 20
    private var calls = 0
    private var window: [UInt8] = []
    private var windowStart: Int64 = 0
    private static var windowSize: Int { 16 << 10 }

    init(_ source: Source) { self.source = source; count = max(0, source.count) }

    var exhausted: Bool { budget <= 0 || calls > 200_000 || failure != nil }

    func bytes(_ offset: Int64, _ length: Int) -> [UInt8] {
        calls += 1
        guard length > 0, offset >= 0, offset < count, !exhausted else { return [] }
        let length = Int(min(Int64(length), count - offset))
        if offset >= windowStart, offset + Int64(length) <= windowStart + Int64(window.count) {
            let start = Int(offset - windowStart)
            return Array(window[start..<start + length])
        }
        if length >= Self.windowSize { return fetch(offset, length) }
        window = fetch(offset, Self.windowSize)
        windowStart = offset
        return Array(window.prefix(length))
    }

    private func fetch(_ offset: Int64, _ length: Int) -> [UInt8] {
        budget -= length
        do {
            let got = try source.read(at: offset, length: length)
            return got.count > length ? Array(got.prefix(length)) : got
        } catch {
            if failure == nil { failure = error }
            return []
        }
    }

    func ascii(_ offset: Int64, _ length: Int) -> String { String(decoding: bytes(offset, length), as: UTF8.self) }
    func be(_ offset: Int64, _ width: Int) -> Int64? { let b = bytes(offset, width); return b.count == width ? b.be(0, width) : nil }
    func le(_ offset: Int64, _ width: Int) -> Int64? { let b = bytes(offset, width); return b.count == width ? b.le(0, width) : nil }
}

extension Array where Element == UInt8 {
    /// Big-endian unsigned value; 0 when out of range. An 8-byte value past Int64.max comes back as Int64.max.
    func be(_ at: Int, _ width: Int) -> Int64 {
        guard at >= 0, width <= 8, at <= count - width else { return 0 }
        var v: UInt64 = 0
        for i in 0..<width { v = v << 8 | UInt64(self[at + i]) }
        return Int64(clamping: v)
    }
    func le(_ at: Int, _ width: Int) -> Int64 {
        guard at >= 0, width <= 8, at <= count - width else { return 0 }
        var v: UInt64 = 0
        for i in (0..<width).reversed() { v = v << 8 | UInt64(self[at + i]) }
        return Int64(clamping: v)
    }
    func slice(_ at: Int, _ length: Int) -> [UInt8] {
        guard at >= 0, at < count, length > 0 else { return [] }
        return Array(self[at..<at + Swift.min(length, count - at)])
    }
    func starts(_ text: StaticString, at: Int = 0) -> Bool {
        let n = text.utf8CodeUnitCount
        guard at >= 0, at <= count - n else { return false }
        for i in 0..<n where self[at + i] != text.utf8Start[i] { return false }
        return true
    }
}

/// Positive `Int` in a sane range, or nil.
func small(_ value: Int64?, _ range: ClosedRange<Int64> = 1...50_000_000) -> Int? {
    guard let value, range.contains(value) else { return nil }
    return Int(value)
}

/// Rounds a non-negative value. `rounded()` needs the C maths library, which the browser and a bare Linux link lack.
func nearest(_ value: Double) -> Int64 {
    guard value >= 0, value < 9e18 else { return 0 }
    return Int64(value + 0.5)
}
