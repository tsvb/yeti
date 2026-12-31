/// For matching audio, not for security.
struct MD5 {
    private static let shifts: [UInt32] = [7, 12, 17, 22, 5, 9, 14, 20, 4, 11, 16, 23, 6, 10, 15, 21]
    private static let table: [UInt32] = [
        0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee, 0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
        0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be, 0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
        0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa, 0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
        0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed, 0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
        0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c, 0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
        0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05, 0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
        0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039, 0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
        0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1, 0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391]
    private var a: UInt32 = 0x67452301, b: UInt32 = 0xefcdab89, c: UInt32 = 0x98badcfe, d: UInt32 = 0x10325476
    private var pending: [UInt8] = []
    private var total: UInt64 = 0

    mutating func update(_ bytes: [UInt8]) {
        total &+= UInt64(bytes.count)
        pending += bytes
        var at = 0
        pending.withUnsafeBufferPointer { p in
            while p.count - at >= 64 { block(p, at); at += 64 }
        }
        pending.removeFirst(at)
    }

    /// Lowercase hex.
    mutating func finish() -> String {
        let bits = total &* 8
        var tail: [UInt8] = [0x80]
        while (pending.count + tail.count) % 64 != 56 { tail.append(0) }
        for i in 0..<8 { tail.append(UInt8(truncatingIfNeeded: bits >> UInt64(8 * i))) }
        update(tail)
        return hex([a, b, c, d].flatMap { w in (0..<4).map { UInt8(truncatingIfNeeded: w >> UInt32(8 * $0)) } })
    }

    private mutating func block(_ p: UnsafeBufferPointer<UInt8>, _ at: Int) {
        var w = [UInt32](repeating: 0, count: 16)
        for i in 0..<16 {
            let j = at + i * 4
            w[i] = UInt32(p[j]) | UInt32(p[j + 1]) << 8 | UInt32(p[j + 2]) << 16 | UInt32(p[j + 3]) << 24
        }
        var (x, y, z, u) = (a, b, c, d)
        for i in 0..<64 {
            let f: UInt32, g: Int
            switch i >> 4 {
            case 0: f = (y & z) | (~y & u); g = i
            case 1: f = (u & y) | (~u & z); g = (5 * i + 1) & 15
            case 2: f = y ^ z ^ u; g = (3 * i + 5) & 15
            default: f = z ^ (y | ~u); g = (7 * i) & 15
            }
            let t = x &+ f &+ Self.table[i] &+ w[g]
            let s = Self.shifts[(i >> 4) * 4 + (i & 3)]
            (x, u, z, y) = (u, z, y, y &+ (t << s | t >> (32 - s)))
        }
        a = a &+ x; b = b &+ y; c = c &+ z; d = d &+ u
    }
}

func hex(_ bytes: [UInt8]) -> String {
    let digits = Array("0123456789abcdef".utf8)
    return String(decoding: bytes.flatMap { [digits[Int($0 >> 4)], digits[Int($0 & 15)]] }, as: UTF8.self)
}

enum PayloadHash {
    static let spot = 16 << 10
    /// MD5 of the payload's length (8 bytes, little-endian) followed by five 16 KiB pieces starting at 0, 1/4, 1/2, 3/4
    /// and the end minus 16 KiB. A payload of 80 KiB or less is hashed whole. Tags lie outside the payload, so
    /// retagging never changes it. It is a sample: two files differing only between the pieces hash alike.
    static func sampled<S>(_ r: ByteReader<S>, start: Int64, end: Int64, prefix: String) -> String? {
        let end = min(end, r.count)
        guard start >= 0, end > start else { return nil }
        let length = end - start
        var md5 = MD5()
        md5.update((0..<8).map { UInt8(truncatingIfNeeded: length >> Int64(8 * $0)) })
        if length <= Int64(5 * spot) {
            let b = r.bytes(start, Int(length))
            guard Int64(b.count) == length else { return nil }
            md5.update(b)
        } else {
            for i in 0..<5 {
                let b = r.bytes(start + (length - Int64(spot)) / 4 * Int64(i), spot)
                guard b.count == spot else { return nil }
                md5.update(b)
            }
        }
        return prefix + ":" + md5.finish()
    }
}
