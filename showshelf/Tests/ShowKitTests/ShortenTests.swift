import Foundation
import Testing
@testable import ShowKit

/// Test-only Shorten writer, from the published format. It works through every predictor in turn rather than picking
/// the best, so each one is exercised.
struct ShortenWriter {
    var version = 2, blockSize = 256, maxLPC = 0, nmean = 4, eightBit = false, bitShift = 0
    private var out: [UInt8] = [], bit = 0

    init() {}

    private mutating func put(_ value: UInt32, _ n: Int) {
        for i in (0..<n).reversed() {
            if bit == 0 { out.append(0) }
            if value >> UInt32(i) & 1 == 1 { out[out.count - 1] |= 0x80 >> UInt8(bit) }
            bit = (bit + 1) & 7
        }
    }
    private mutating func rice(_ v: UInt32, _ k: Int) {
        for _ in 0..<(v >> UInt32(k)) { put(0, 1) }
        put(1, 1)
        if k > 0 { put(v & (1 << UInt32(k) - 1), k) }
    }
    private mutating func signed(_ v: Int32, _ k: Int) { rice(UInt32(bitPattern: v < 0 ? ~(v << 1) : v << 1), k + 1) }
    private mutating func number(_ v: Int) {
        let width = v == 0 ? 0 : Int.bitWidth - v.leadingZeroBitCount
        rice(UInt32(width), 2); rice(UInt32(v), width)
    }

    static func wavHeader(frames: Int, channels: Int, rate: Int, bytes: Int) -> [UInt8] {
        func le(_ v: Int, _ n: Int) -> [UInt8] { (0..<n).map { UInt8(truncatingIfNeeded: v >> ($0 * 8)) } }
        let data = frames * channels * bytes
        return Array("RIFF".utf8) + le(data + 36, 4) + Array("WAVEfmt ".utf8) + le(16, 4) + le(1, 2) + le(channels, 2) + le(rate, 4)
            + le(rate * channels * bytes, 4) + le(channels * bytes, 2) + le(bytes * 8, 2) + Array("data".utf8) + le(data, 4)
    }

    /// `pcm` is one array per channel of signed samples.
    mutating func encode(_ pcm: [[Int32]], rate: Int = 44100) -> [UInt8] {
        let channels = pcm.count, frames = pcm[0].count, wrap = max(3, maxLPC)
        put(0x616A_6B67, 32); put(UInt32(version), 8)
        number(eightBit ? 2 : 5); number(channels); number(blockSize); number(maxLPC); number(nmean); number(0)
        let header = Self.wavHeader(frames: frames, channels: channels, rate: rate, bytes: eightBit ? 1 : 2)
        rice(9, 2); rice(UInt32(header.count), 5)
        for b in header { rice(UInt32(b), 8) }
        if bitShift > 0 { rice(6, 2); rice(UInt32(bitShift), 2) }

        var history = Array(repeating: [Int32](repeating: 0, count: wrap), count: channels)
        var means = Array(repeating: [Int32](repeating: eightBit ? 128 : 0, count: max(1, nmean)), count: channels)
        var at = 0, size = blockSize, turn = 0
        while at < frames {
            if frames - at < size { size = frames - at; rice(5, 2); number(size) }
            for c in 0..<channels {
                let x = pcm[c][at..<at + size].map { ($0 + (eightBit ? 128 : 0)) >> Int32(bitShift) }
                var mean = means[c][0]
                if nmean > 0 {
                    mean = (means[c].reduce(version < 2 ? 0 : Int32(nmean / 2), +)) / Int32(nmean)
                    if version > 1, bitShift > 0 { mean = (mean >> Int32(bitShift - 1)) >> 1 }
                }
                let h = history[c] + x
                let kinds = maxLPC > 0 ? 5 : 4
                let kind = x.allSatisfy { $0 == 0 } ? 8 : turn % kinds == 4 ? 7 : turn % kinds
                turn += 1
                let q: [Int32] = kind == 7 ? Array([58, -31, 4, -2, 1, 0, 3, -1].prefix(1 + turn % maxLPC)) : []
                var r: [Int32] = []
                for i in wrap..<wrap + size where kind != 8 {
                    switch kind {
                    case 0: r.append(h[i] - mean)
                    case 1: r.append(h[i] - h[i - 1])
                    case 2: r.append(h[i] - 2 * h[i - 1] + h[i - 2])
                    case 3: r.append(h[i] - 3 * (h[i - 1] - h[i - 2]) - h[i - 3])
                    default:
                        var sum: Int32 = version < 2 ? 0 : 32
                        for j in 0..<q.count { sum += q[j] * (h[i - 1 - j] - mean) }
                        r.append(h[i] - mean - (sum >> 5))
                    }
                }
                rice(UInt32(kind), 2)
                if kind != 8 {
                    let average = max(1, r.reduce(0) { $0 + Int($1.magnitude) } / r.count)
                    let k = Int.bitWidth - average.leadingZeroBitCount - 1
                    rice(UInt32(k), 3)
                    if kind == 7 { rice(UInt32(q.count), 2); for v in q { signed(v, 5) } }
                    for v in r { signed(v, k) }
                }
                if nmean > 0 {
                    let m = x.reduce(version < 2 ? 0 : Int32(size / 2), +) / Int32(size)
                    means[c].removeFirst(); means[c].append(version < 2 ? m : m << Int32(bitShift))
                }
                history[c] = Array(h.suffix(wrap))
            }
            at += size
        }
        rice(4, 2)
        while out.count % 4 != 1 || bit != 0 { put(0, 1) }  // 5 header bytes, then whole 32-bit words
        return out
    }
}

private func decodeAll(_ bytes: [UInt8]) throws -> ([[Int32]], ShortenDecoder<MemorySource>) {
    var d = try ShortenDecoder(source: MemorySource(bytes))
    var out = Array(repeating: [Int32](), count: d.channels)
    while let b = try d.nextBlock() { for c in 0..<d.channels { out[c] += b[c] } }
    return (out, d)
}

/// A few tones, a hum, noise, full-scale clicks and a silent stretch.
private func music(_ frames: Int, channels: Int, peak: Double = 32767, step: Int32 = 1) -> [[Int32]] {
    var rng = Seeded(99)
    return (0..<channels).map { c in
        (0..<frames).map { i in
            if (3000..<4500).contains(i) { return 0 }
            let t = Double(i) / 44100
            var v = 0.4 * sin(t * 2764 * Double(c + 1)) + 0.2 * sin(t * 377) + 0.03 + Double.random(in: -0.02...0.02, using: &rng)
            if i % 2500 == 77 { v = i % 5000 == 77 ? 1 : -1 }
            return Int32(max(-peak - 1, min(peak, v * peak))) / step * step
        }
    }
}

struct ShortenCase: Sendable, CustomTestStringConvertible {
    var version = 2, channels = 2, blockSize = 256, maxLPC = 0, nmean = 4, eightBit = false, bitShift = 0, frames = 20_011
    var testDescription: String { "v\(version) \(channels)ch block \(blockSize) lpc \(maxLPC) mean \(nmean) \(eightBit ? 8 : 16)-bit shift \(bitShift)" }
    var pcm: [[Int32]] { music(frames, channels: channels, peak: eightBit ? 127 : 32767, step: 1 << Int32(bitShift)) }
    var file: [UInt8] {
        var w = ShortenWriter()
        w.version = version; w.blockSize = blockSize; w.maxLPC = maxLPC; w.nmean = nmean; w.eightBit = eightBit; w.bitShift = bitShift
        return w.encode(pcm)
    }
    static let all = [
        ShortenCase(), ShortenCase(version: 3), ShortenCase(channels: 1), ShortenCase(maxLPC: 3), ShortenCase(version: 3, maxLPC: 8),
        ShortenCase(blockSize: 1024, maxLPC: 6, nmean: 0), ShortenCase(bitShift: 2), ShortenCase(maxLPC: 4, bitShift: 3),
        ShortenCase(channels: 1, maxLPC: 2, eightBit: true), ShortenCase(version: 1), ShortenCase(version: 1, maxLPC: 3, nmean: 0), ShortenCase(blockSize: 300, frames: 299)]
}

@Test(arguments: ShortenCase.all)
func shortenRoundTrip(c: ShortenCase) throws {
    let (pcm, d) = try decodeAll(c.file)
    #expect(pcm == c.pcm)
    #expect(d.version == c.version && d.channels == c.channels && d.sampleRate == 44100 && d.totalFrames == Int64(c.frames))
    #expect(d.position == Int64(c.frames) && !d.isTruncated && d.bitDepth == (c.eightBit ? 8 : 16))
}

let ffmpegPath = ["/usr/local/bin/ffmpeg", "/opt/homebrew/bin/ffmpeg", "/usr/bin/ffmpeg"].first { FileManager.default.isExecutableFile(atPath: $0) }

/// Proves the writer above is honest: an unrelated decoder must read the same samples from its files.
@Test(.enabled(if: ffmpegPath != nil), arguments: ShortenCase.all)
func shortenAgreesWithFFmpeg(c: ShortenCase) throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let shn = dir.appendingPathComponent("a.shn"), raw = dir.appendingPathComponent("a.raw")
    try Data(c.file).write(to: shn)
    let p = Process()
    p.executableURL = URL(fileURLWithPath: ffmpegPath!)
    p.arguments = ["-loglevel", "error", "-nostdin", "-i", shn.path, "-f", "s16le", raw.path]
    try p.run()
    p.waitUntilExit()
    let b = [UInt8](try Data(contentsOf: raw))
    let scale: Int32 = c.eightBit ? 256 : 1
    var expected: [UInt8] = []
    let pcm = c.pcm
    for i in 0..<c.frames { for ch in 0..<c.channels { let v = pcm[ch][i] * scale; expected += [UInt8(truncatingIfNeeded: v), UInt8(truncatingIfNeeded: v >> 8)] } }
    #expect(b == expected, "ffmpeg gave \(b.count) bytes, expected \(expected.count)")
}

@Test func shortenSeek() throws {
    let c = ShortenCase(maxLPC: 3, frames: 1_000_003)
    let pcm = c.pcm
    var d = try ShortenDecoder(source: MemorySource(c.file))
    for target in [0, 1, 255, 256, 257, 700_001, 950_000, 500_123, 441_100, 5, 1_000_002, 999_999, 0] {
        try d.seek(toFrame: Int64(target))
        #expect(d.position == Int64(target))
        var got: [Int32] = []
        while got.count < 600, let b = try d.nextBlock() { got += b[1] }
        #expect(got.prefix(600) == pcm[1][target...].prefix(600), "at \(target)")
    }
    try d.seek(toFrame: 5_000_000)
    #expect(try d.nextBlock() == nil)
    #expect(d.position == 1_000_003)
    try d.seek(toFrame: 10)
    #expect(try d.nextBlock()?[0].first == pcm[0][10])
}

@Test func shortenCutShort() throws {
    let c = ShortenCase()
    let f = c.file, (pcm, d) = try decodeAll(Array(f.prefix(f.count / 2)))
    #expect(d.isTruncated)
    #expect(pcm[0].count > 5000 && pcm[0] == Array(c.pcm[0].prefix(pcm[0].count)))
}

@Test func shortenTags() throws {
    let f = ShortenCase().file
    let i = try #require(try TagReader.read(MemorySource(f), path: "a.shn"))
    #expect(i.codec == .shorten && i.sampleRate == 44100 && i.channels == 2 && i.bitDepth == 16 && i.frames == 20_011)
    // A seek table added later doesn't make it another recording.
    let table = Array("SEEK".utf8) + [UInt8](repeating: 3, count: 88)
    let n = table.count + 12
    let withTable = f + table + [UInt8(n & 255), UInt8(n >> 8), 0, 0] + Array("SHNAMPSK".utf8)
    #expect(try TagReader.read(MemorySource(withTable), path: "a.shn")?.audioHash == i.audioHash)
    #expect(try decodeAll(withTable).0 == decodeAll(f).0)
}

@Test func shortenFuzz() throws {
    #expect(throws: ShortenError.notShorten) { try ShortenDecoder(source: MemorySource(Array("RIFFxxxxWAVE".utf8))) }
    let files = [ShortenCase(frames: 3000).file, ShortenCase(version: 3, maxLPC: 8, frames: 3000).file]
    var rng = Seeded(4)
    for round in 0..<600 {
        var b = files[round % 2]
        let head = round % 3 == 0 ? 60 : b.count
        for _ in 0..<Int.random(in: 1...8, using: &rng) { b[Int.random(in: 4..<head, using: &rng)] = UInt8.random(in: 0...255, using: &rng) }
        if round % 5 == 0 { b.removeLast(Int.random(in: 0..<b.count - 4, using: &rng)) }
        guard var d = try? ShortenDecoder(source: MemorySource(b)) else { continue }
        var blocks = 0
        while blocks < 2000, let block = try? d.nextBlock() { blocks += 1; #expect(block.count == d.channels) }
        try? d.seek(toFrame: 700)
        _ = try? d.nextBlock()
    }
}
