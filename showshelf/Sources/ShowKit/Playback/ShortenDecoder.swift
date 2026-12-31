/// Decodes Shorten (.shn) versions 1 to 3, 8- and 16-bit, one block at a time.
///
/// Format: Tony Robinson's 1994 Shorten report. A Rice-coded bit stream of commands, one predicted block per channel
/// in turn, with the original WAV or AIFF header carried in "verbatim" commands.
public struct ShortenDecoder<Source: ByteSource> {
    public let version: Int
    public let channels: Int
    /// 44100 when the file carries no readable header.
    public private(set) var sampleRate = 44100
    public let bitDepth: Int
    /// From the embedded header; nil when that is missing or says nothing useful.
    public private(set) var totalFrames: Int64?
    /// Frames handed out so far: the position of the next block's first frame.
    public private(set) var position: Int64 = 0
    /// The file ended without its end mark. Everything decoded before the cut was returned.
    public private(set) var isTruncated = false
    /// The bytes that stood before the audio in the original file.
    public private(set) var embeddedHeader: [UInt8] = []

    private var bits: BitReader
    private var state: State
    private let nmean: Int, nwrap: Int, maxLPC: Int
    private let isUnsigned8: Bool
    private var finished = false
    /// Decoded while reading the header, not handed out yet.
    private var held: [[Int32]]?
    /// Places to resume from, about ten seconds apart, noted as decoding passes them.
    private var checkpoints: [(frame: Int64, bit: Int64, state: State)] = []

    private struct State {
        /// Per channel: `nwrap` frames of history, then the current block.
        var buffer: [[Int32]]
        var means: [[Int32]]
        var blockSize: Int
        var shift: Int
        var channel = 0
    }

    public init(source: Source) throws { try self.init(source: source, at: 0) }

    init(source: Source, at start: Int64) throws {
        bits = BitReader(source: source, at: start)
        guard try bits.take(32) == 0x616A_6B67 else { throw ShortenError.notShorten }
        version = Int(try bits.take(8))
        guard (1...3).contains(version) else { throw ShortenError.unsupported }
        let kind = try bits.number()
        // 1 and 2 are 8-bit, 3...6 are 16-bit of either sign and byte order; the rest are telephone formats.
        guard [1, 2, 3, 5].contains(kind) else { throw ShortenError.unsupported }
        isUnsigned8 = kind == 2
        bitDepth = kind < 3 ? 8 : 16
        let ch = try bits.number(), size = try bits.number(), lpc = try bits.number(), mean = try bits.number(), extra = try bits.number()
        guard (1...8).contains(ch), (1...65535).contains(size), lpc <= 1024, mean <= 1024, extra <= 1 << 16 else { throw ShortenError.damaged }
        channels = Int(ch); maxLPC = Int(lpc); nmean = Int(mean); nwrap = max(3, Int(lpc))
        for _ in 0..<extra { _ = try bits.rice(7) }
        state = State(buffer: Array(repeating: Array(repeating: 0, count: nwrap + Int(size)), count: channels),
                      means: Array(repeating: Array(repeating: kind == 2 ? 0x80 : 0, count: max(1, nmean)), count: channels),
                      blockSize: Int(size), shift: 0)
        held = try decode()
        readEmbeddedHeader()
    }

    /// The next block, one array per channel, signed values. nil at the end.
    public mutating func nextBlock() throws -> [[Int32]]? {
        guard let block = try upcoming() else { return nil }
        held = nil
        position += Int64(block[0].count)
        return block
    }

    /// Decodes the next block if it isn't already waiting.
    private mutating func upcoming() throws -> [[Int32]]? {
        if let held { return held }
        if !finished, position - (checkpoints.last?.frame ?? -441_000) >= 441_000 { checkpoints.append((position, bits.bitPosition, state)) }
        held = try decode()
        return held
    }

    /// Moves so the next block starts at `frame`. Going back restarts from a noted place, going forward decodes
    /// up to it. Embedded seek tables are ignored: some were written wrong, and this is quick enough.
    public mutating func seek(toFrame frame: Int64) throws {
        let frame = max(0, frame)
        if let c = checkpoints.last(where: { $0.frame <= frame }), frame < position || c.frame > position {
            bits = try BitReader(source: bits.source, origin: bits.origin, bit: c.bit)
            state = c.state; position = c.frame
            held = nil; finished = false; isTruncated = false
        } else if frame < position {
            self = try ShortenDecoder(source: bits.source, at: bits.origin)
        }
        while position < frame, let block = try upcoming() {
            let n = Int64(block[0].count), ahead = frame - position
            if ahead < n {
                held = block.map { Array($0[Int(ahead)...]) }
                position = frame
            } else {
                held = nil
                position += n
            }
        }
    }

    /// One block for every channel, or nil at the end.
    private mutating func decode() throws -> [[Int32]]? {
        guard !finished else { return nil }
        var out: [[Int32]] = []
        do {
            while true {
                let command = Int(try bits.rice(2))
                switch command {
                case 0...3, Command.lpc, Command.zero:
                    // A block size change between channels would leave them uneven.
                    out.append(try block(command))
                    guard out[0].count == out[out.count - 1].count else { throw ShortenError.damaged }
                    state.channel += 1
                    if state.channel == channels { state.channel = 0; return out }
                case Command.quit:
                    finished = true
                    return nil
                case Command.blockSize:
                    let size = Int(try bits.number())
                    guard (1...65535).contains(size) else { throw ShortenError.damaged }
                    state.blockSize = size
                    for c in 0..<channels where state.buffer[c].count < nwrap + size {
                        state.buffer[c] += Array(repeating: 0, count: nwrap + size - state.buffer[c].count)
                    }
                case Command.bitShift:
                    let n = Int(try bits.rice(2))
                    guard n < 32 else { throw ShortenError.damaged }
                    state.shift = n
                case Command.verbatim:
                    let n = Int(try bits.rice(5))
                    guard n <= 1 << 20 else { throw ShortenError.damaged }
                    for _ in 0..<n {
                        let b = UInt8(truncatingIfNeeded: try bits.rice(8))
                        if position == 0, embeddedHeader.count < 1 << 16 { embeddedHeader.append(b) }
                    }
                default: throw ShortenError.damaged
                }
            }
        } catch ShortenError.endOfData {
            finished = true
            isTruncated = true
            return nil
        } catch {
            finished = true
            throw error
        }
    }

    private mutating func block(_ command: Int) throws -> [Int32] {
        let n = state.blockSize, w = nwrap, ch = state.channel, shift = state.shift
        // Take the array out so it can be changed without a copy.
        var buf: [Int32] = []
        swap(&buf, &state.buffer[ch])
        defer { swap(&buf, &state.buffer[ch]) }

        var mean: Int32 = 0
        if nmean == 0 { mean = state.means[ch][0] } else {
            var sum: Int32 = version < 2 ? 0 : Int32(nmean / 2)
            for m in state.means[ch] { sum = sum &+ m }
            mean = sum / Int32(nmean)
            if version >= 2, shift > 0 { mean = (mean >> Int32(shift - 1)) >> 1 }
        }

        if command == Command.zero {
            for i in w..<w + n { buf[i] = 0 }
        } else {
            let k = Int(try bits.rice(3))
            guard k <= 30 else { throw ShortenError.damaged }
            if command == Command.lpc {
                let order = Int(try bits.rice(2))
                guard order <= maxLPC else { throw ShortenError.damaged }
                var coefficients: [Int32] = []
                for _ in 0..<order { coefficients.append(try bits.signedRice(5)) }
                for i in 0..<order { buf[w - 1 - i] = buf[w - 1 - i] &- mean }
                let bias: Int32 = version < 2 ? 0 : 32
                try buf.withUnsafeMutableBufferPointer { b in
                    try coefficients.withUnsafeBufferPointer { q in
                        for i in w..<w + n {
                            var sum = bias
                            for j in 0..<order { sum = sum &+ q[j] &* b[i - 1 - j] }
                            b[i] = try bits.signedRice(k) &+ (sum >> 5)
                        }
                        if mean != 0 { for i in w..<w + n { b[i] = b[i] &+ mean } }
                    }
                }
            } else {
                try buf.withUnsafeMutableBufferPointer { b in
                    switch command {
                    case 0: for i in w..<w + n { b[i] = try bits.signedRice(k) &+ mean }
                    case 1: for i in w..<w + n { b[i] = try bits.signedRice(k) &+ b[i - 1] }
                    case 2: for i in w..<w + n { b[i] = try bits.signedRice(k) &+ (2 &* b[i - 1] &- b[i - 2]) }
                    default: for i in w..<w + n { b[i] = try bits.signedRice(k) &+ (3 &* (b[i - 1] &- b[i - 2]) &+ b[i - 3]) }
                    }
                }
            }
        }

        if nmean > 0 {
            var sum: Int32 = version < 2 ? 0 : Int32(n / 2)
            for i in w..<w + n { sum = sum &+ buf[i] }
            var m = sum / Int32(n)
            if version >= 2 { m = m << Int32(shift) }
            state.means[ch].removeFirst()
            state.means[ch].append(m)
        }
        let offset: Int32 = isUnsigned8 ? 128 : 0
        let out = shift == 0 && offset == 0 ? Array(buf[w..<w + n]) : buf[w..<w + n].map { ($0 << Int32(shift)) &- offset }
        for i in 0..<w { buf[i] = buf[i + n] }
        return out
    }

    private mutating func readEmbeddedHeader() {
        guard embeddedHeader.count >= 12 else { return }
        let r = ByteReader(MemorySource(embeddedHeader))
        let isWAV = embeddedHeader.starts("RIFF"), isAIFF = embeddedHeader.starts("FORM")
        guard isWAV || isAIFF else { return }
        var at: Int64 = 12
        for _ in 0..<100 {
            let h = r.bytes(at, 8)
            guard h.count == 8 else { return }
            let size = isWAV ? h.le(4, 4) : h.be(4, 4), body = at + 8
            if h.starts("fmt "), let rate = small(r.le(body + 4, 4)) { sampleRate = rate }
            if h.starts("COMM") {
                let b = r.bytes(body, 18)
                guard b.count == 18 else { return }
                sampleRate = small(ChunkReader.extended(b, 8)) ?? sampleRate
                totalFrames = b.be(2, 4) > 0 ? b.be(2, 4) : nil
            }
            if h.starts("data") {
                if size > 0, size < 0xFFFF_0000 { totalFrames = size / Int64(channels * bitDepth / 8) }
                return
            }
            at = body + size + (size & 1)
        }
    }

    /// Most significant bit first, over a sliding window of the file.
    struct BitReader {
        let source: Source
        let origin: Int64
        private var chunk: [UInt8] = []
        private var index = 0
        private var next: Int64
        private var word: UInt64 = 0
        private var available = 0

        init(source: Source, at start: Int64) { self.source = source; origin = start; next = start }

        init(source: Source, origin: Int64, bit: Int64) throws {
            self.source = source; self.origin = origin; next = bit / 8
            _ = try take(Int(bit % 8))
        }

        var bitPosition: Int64 { (next - Int64(chunk.count - index)) * 8 - Int64(available) }

        @inline(__always) private mutating func fill() throws {
            while available <= 56 {
                if index == chunk.count {
                    chunk = try source.read(at: next, length: 64 << 10)
                    index = 0
                    next += Int64(chunk.count)
                    if chunk.isEmpty { return }
                }
                word |= UInt64(chunk[index]) << UInt64(56 - available)
                index += 1
                available += 8
            }
        }

        @inline(__always) mutating func take(_ n: Int) throws -> UInt32 {
            guard n > 0 else { return 0 }
            if available < n { try fill(); guard available >= n else { throw ShortenError.endOfData } }
            let v = UInt32(truncatingIfNeeded: word >> UInt64(64 - n))
            word <<= UInt64(n)
            available -= n
            return v
        }

        /// Zeros up to a one, then `k` plain bits.
        @inline(__always) mutating func rice(_ k: Int) throws -> UInt32 {
            var high: UInt32 = 0
            if available < 40 { try fill() }
            while word == 0 {
                high += UInt32(available)
                available = 0
                guard high < 1 << 24 else { throw ShortenError.damaged }
                try fill()
                guard available > 0 else { throw ShortenError.endOfData }
            }
            let zeros = word.leadingZeroBitCount
            guard zeros < available else { throw ShortenError.endOfData }
            high += UInt32(zeros)
            word <<= UInt64(zeros)
            word <<= 1
            available -= zeros + 1
            return high << UInt32(k) | (try take(k))
        }

        @inline(__always) mutating func signedRice(_ k: Int) throws -> Int32 {
            let u = try rice(k + 1)
            return Int32(bitPattern: u >> 1) ^ -Int32(bitPattern: u & 1)
        }

        /// A number that says its own width first.
        mutating func number() throws -> UInt32 {
            let width = Int(try rice(2))
            guard width <= 31 else { throw ShortenError.damaged }
            return try rice(width)
        }
    }
}

private enum Command { static let quit = 4, blockSize = 5, bitShift = 6, lpc = 7, zero = 8, verbatim = 9 }

public enum ShortenError: Error, Sendable, Equatable { case notShorten, unsupported, damaged, endOfData }

enum ShortenHeader {
    static func read<S>(_ r: ByteReader<S>, source: ByteReader<S>, at start: Int64) -> AudioInfo {
        var info = AudioInfo()
        info.codec = .shorten
        if let d = try? ShortenDecoder(source: ReaderSource(reader: source), at: start) {
            info.sampleRate = d.sampleRate
            info.channels = d.channels
            info.bitDepth = d.bitDepth
            info.frames = d.totalFrames
        }
        var end = TrailingTags.read(r, start: start, into: &info.tags)
        // A seek table is added after the fact; the same recording may have one or not.
        if end - start > 12, r.bytes(end - 8, 8).starts("SHNAMPSK"), let n = r.le(end - 12, 4), n >= 12, n < end - start { end -= n }
        info.audioHash = PayloadHash.sampled(r, start: start, end: end, prefix: "shorten")
        return info
    }

    private struct ReaderSource<S: ByteSource>: ByteSource {
        let reader: ByteReader<S>
        var count: Int64 { reader.count }
        func read(at offset: Int64, length: Int) -> [UInt8] { reader.bytes(offset, length) }
    }
}
