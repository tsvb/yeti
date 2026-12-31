import Testing
@testable import ShowKit

private func read(_ name: String) throws -> AudioInfo { try #require(try TagReader.read(MemorySource(TagFixtures.bytes(name)), path: name)) }
private func read(bytes: [UInt8], _ path: String = "x.mp3") throws -> AudioInfo? { try TagReader.read(MemorySource(bytes), path: path) }

@Test(arguments: ["a.flac", "cbr.mp3", "vbr.mp3", "aac.m4a", "aacfast.m4a", "alac.m4a", "wavinfo.wav", "a.aiff", "a.ogg", "a.opus", "a.wv"])
func tagCommonFields(name: String) throws {
    let t = try read(name).tags
    #expect(t.title == "Café_Jam")
    #expect(t.artist == "The_Example_Band")
    #expect(t.album == "1999-07-04_Some_Hall")
    #expect(t.date == "1999-07-04")
    #expect(t.track == 3)
    #expect(t.comment ?? t.other["DESCRIPTION"] == "SBD")
    #expect(!t.hasPicture)
    if name != "wavinfo.wav" { #expect(t.trackTotal == 12); #expect(t.disc == 1); #expect(t.discTotal == 2) }
}

@Test(arguments: [
    ("a.flac", AudioCodec.flac, 44100, 2, 11025), ("cbr.mp3", .mp3, 44100, 1, 11025), ("vbr.mp3", .mp3, 44100, 1, 11025),
    ("aac.m4a", .aac, 44100, 1, 11025), ("aacfast.m4a", .aac, 44100, 1, 11025), ("alac.m4a", .alac, 44100, 1, 11025),
    ("wavinfo.wav", .wav, 8000, 1, 2000), ("ext24.wav", .wav, 8000, 1, 2000), ("a.aiff", .aiff, 8000, 1, 2000),
    ("a.ogg", .vorbis, 44100, 1, 11025), ("a.opus", .opus, 48000, 1, 12000), ("a.wv", .wavpack, 8000, 1, 2000)])
func tagFormat(name: String, codec: AudioCodec, rate: Int, channels: Int, frames: Int) throws {
    let i = try read(name)
    #expect(i.codec == codec)
    #expect(i.sampleRate == rate)
    #expect(i.channels == channels)
    #expect(i.frames == Int64(frames))
    #expect(i.audioHash != nil)
}

@Test func tagBitDepthAndDelay() throws {
    #expect(try read("a.flac").bitDepth == 16)
    #expect(try read("alac.m4a").bitDepth == 16)
    #expect(try read("ext24.wav").bitDepth == 24)
    #expect(try read("a.aiff").bitDepth == 16)
    #expect(try read("aac.m4a").encoderDelay == 1024)
    let mp3 = try read("cbr.mp3")
    let delay = try #require(mp3.encoderDelay), padding = try #require(mp3.encoderPadding)
    #expect((11025 + delay + padding) % 1152 == 0)
}

@Test func tagBareMP3AndADTSEstimates() throws {
    let mp3 = try read("bare.mp3")
    #expect(mp3.codec == .mp3 && mp3.encoderDelay == nil)
    #expect((11025...11025 + 2400).contains(try #require(mp3.frames)))
    let aac = try read("a.aac")
    #expect(aac.codec == .aac && aac.sampleRate == 44100 && aac.channels == 1)
    #expect((11025...11025 + 3072).contains(try #require(aac.frames)))
}

@Test func tagFLACExtras() throws {
    var b = TagFixtures.bytes("a.flac")
    let i = try read("a.flac")
    #expect(i.tags.venue == "Some_Hall" && i.tags.location == "Springfield_IL")
    let md5 = try #require(i.audioHash)
    #expect(md5.count == 32 && !md5.contains(":"))
    #expect(md5 == hex(Array(b[26..<42])))
    // All zeros means the encoder never set it.
    for k in 26..<42 { b[k] = 0 }
    #expect(try read(bytes: b)?.audioHash?.hasPrefix("flac:") == true)
    // An ID3 tag stuck on the front, and the wrong extension.
    let tagged = id3(3, [frame("TPE1", [0] + Array("Front".utf8), 3)]) + TagFixtures.bytes("a.flac")
    let t = try #require(try read(bytes: tagged, "x.mp3"))
    #expect(t.codec == .flac && t.audioHash == md5 && t.tags.artist == "Front" && t.tags.title == "Café_Jam")
}

@Test func tagFLACCueSheetBlock() throws {
    let b = TagFixtures.bytes("a.flac")
    var cue = [UInt8](repeating: 0, count: 395) + [2]
    func track(_ offset: Int, _ n: UInt8) -> [UInt8] {
        var bytes: [UInt8] = be(offset, 8)
        bytes.append(n)
        bytes += [UInt8](repeating: 0, count: 26)
        bytes.append(1)
        bytes += be(0, 8)
        bytes += [1, 0, 0, 0] as [UInt8]
        return bytes
    }
    cue += track(0, 1) + track(44100 * 61 + 588 * 5, 2)
    let info = try #require(try read(bytes: Array(b[..<42]) + [5] + be(cue.count, 3) + cue + Array(b[42...]), "x.flac"))
    #expect(info.tags.cueSheet == "FILE \"\" WAVE\n  TRACK 01 AUDIO\n    INDEX 01 00:00:00\n  TRACK 02 AUDIO\n    INDEX 01 01:01:05\n")
    #expect(info.tags.title == "Café_Jam")
}

// MARK: ID3 built by hand

private func be(_ v: Int, _ n: Int) -> [UInt8] { (0..<n).reversed().map { UInt8(truncatingIfNeeded: v >> ($0 * 8)) } }
private func le(_ v: Int, _ n: Int) -> [UInt8] { (0..<n).map { UInt8(truncatingIfNeeded: v >> ($0 * 8)) } }
private func syncsafe(_ v: Int) -> [UInt8] { (0..<4).reversed().map { UInt8(v >> ($0 * 7) & 0x7F) } }
private func frame(_ id: String, _ body: [UInt8], _ version: Int, flags: UInt8 = 0) -> [UInt8] {
    Array(id.utf8) + (version == 2 ? be(body.count, 3) : version == 3 ? be(body.count, 4) + [0, flags] : syncsafe(body.count) + [0, flags]) + body
}
private func id3(_ version: UInt8, _ frames: [[UInt8]], flags: UInt8 = 0, padding: Int = 64) -> [UInt8] {
    let body = frames.flatMap { $0 } + [UInt8](repeating: 0, count: padding)
    return Array("ID3".utf8) + [version, 0, flags] + syncsafe(body.count) + body
}
private func utf16(_ s: String, big: Bool, bom: Bool) -> [UInt8] {
    (bom ? (big ? [0xFE, 0xFF] : [0xFF, 0xFE]) : []) + s.utf16.flatMap { big ? [UInt8($0 >> 8), UInt8($0 & 255)] : [UInt8($0 & 255), UInt8($0 >> 8)] }
}
private let audio = TagFixtures.bytes("bare.mp3")

@Test func tagID3TextEncodings() throws {
    let name = "Björk Über → 東京"
    for (code, bytes) in [(1, utf16(name, big: false, bom: true)), (1, utf16(name, big: true, bom: true)), (2, utf16(name, big: true, bom: false)), (3, Array(name.utf8))] as [(UInt8, [UInt8])] {
        #expect(try read(bytes: id3(4, [frame("TIT2", [code] + bytes, 4)]) + audio)?.tags.title == name)
    }
    // Real Latin-1, Windows punctuation, and UTF-8 wrongly marked as Latin-1.
    #expect(try read(bytes: id3(3, [frame("TIT2", [0, 0x42, 0x6A, 0xF6, 0x72, 0x6B, 0x92, 0x73], 3)]) + audio)?.tags.title == "Björk’s")
    #expect(try read(bytes: id3(3, [frame("TIT2", [0] + Array("Café".utf8), 3)]) + audio)?.tags.title == "Café")
}

@Test func tagID3v22() throws {
    let t = try #require(try read(bytes: id3(2, [
        frame("TT2", [0] + Array("Song\0".utf8), 2), frame("TP1", [0] + Array("Band".utf8), 2), frame("TRK", [0] + Array("4/9".utf8), 2),
        frame("COM", [0] + Array("eng\0hello".utf8), 2), frame("PIC", [0, 1, 2, 3], 2)]) + audio)).tags
    #expect(t.title == "Song" && t.artist == "Band" && t.track == 4 && t.trackTotal == 9 && t.comment == "hello" && t.hasPicture)
}

@Test func tagID3DatesCommentsAndUserText() throws {
    let t = try #require(try read(bytes: id3(3, [
        frame("TYER", [0] + Array("1987".utf8), 3), frame("TDAT", [0] + Array("2509".utf8), 3),
        frame("COMM", [0] + Array("engiTunNORM\0 0000".utf8), 3), frame("COMM", [1] + Array("eng".utf8) + utf16("", big: false, bom: true) + [0, 0] + utf16("Matrix", big: false, bom: true), 3),
        frame("TXXX", [0] + Array("Venue\0Some Barn".utf8), 3)]) + audio)).tags
    #expect(t.date == "1987-09-25")
    #expect(t.comment == "Matrix")
    #expect(t.venue == "Some Barn")
    #expect(t.other["ITUNNORM"] == "0000")
}

@Test func tagID3Unsynchronized() throws {
    // FF 00 in the data stands for FF; the size counts bytes after undoing it.
    let raw = frame("TIT2", [1] + utf16("Hi", big: false, bom: true), 3)
    let stuffed = raw.flatMap { $0 == 0xFF ? [0xFF, 0x00] : [$0] }
    #expect(try read(bytes: id3(3, [stuffed], flags: 0x80) + audio)?.tags.title == "Hi")
}

@Test func tagID3v24WithPlainSizes() throws {
    // Old iTunes wrote ordinary sizes into 2.4 tags.
    let long = String(repeating: "x", count: 299)
    let body = [3] + Array(long.utf8)
    let odd = Array("TIT2".utf8) + be(body.count, 4) + [0, 0] + body
    let t = try #require(try read(bytes: id3(4, [odd, frame("TPE1", [3] + Array("Band".utf8), 4)]) + audio)).tags
    #expect(t.title == long && t.artist == "Band")
}

@Test func tagTrailersAndRetaggingKeepsTheHash() throws {
    let plain = try #require(try read(bytes: audio))
    func item(_ k: String, _ v: String) -> [UInt8] { le(v.utf8.count, 4) + le(0, 4) + Array(k.utf8) + [0] + Array(v.utf8) }
    let items = item("Title", "Ape Song") + item("Track", "7/8") + item("Cuesheet", "TRACK 01 AUDIO")
    func ape(_ flags: Int) -> [UInt8] { Array("APETAGEX".utf8) + le(2000, 4) + le(items.count + 32, 4) + le(3, 4) + le(flags, 4) + [UInt8](repeating: 0, count: 8) }
    var v1 = Array("TAGOld Title".utf8)
    v1 += [UInt8](repeating: 0, count: 126 - v1.count) + [9, 255]
    let full = id3(4, [frame("TALB", [3] + Array("Front".utf8), 4)]) + audio + ape(0xA000_0000) + items + ape(0x8000_0000) + v1
    let i = try #require(try read(bytes: full))
    #expect(i.tags.title == "Ape Song" && i.tags.track == 7 && i.tags.album == "Front" && i.tags.cueSheet == "TRACK 01 AUDIO")
    #expect(i.audioHash == plain.audioHash && i.frames == plain.frames)
    #expect(try read(bytes: audio + v1)?.tags.title == "Old Title")
    #expect(try read(bytes: audio + v1)?.tags.track == 9)
}

@Test func tagDifferentAudioHasDifferentHash() throws {
    var b = audio
    b[b.count / 2] ^= 1
    #expect(try read(bytes: b)?.audioHash != read(bytes: audio)?.audioHash)
}

@Test func tagMP4Gapless() throws {
    // iTunes' own gapless note wins over the edit list.
    func atom(_ k: String, _ b: [UInt8]) -> [UInt8] { be(b.count + 8, 4) + Array(k.utf8) + b }
    let note = " 00000000 00000840 000001CA 00000000000F31F6 00000000"
    let ours = atom("----", atom("mean", be(0, 4) + Array("com.apple.iTunes".utf8)) + atom("name", be(0, 4) + Array("iTunSMPB".utf8)) + atom("data", be(1, 4) + be(0, 4) + Array(note.utf8)))
    let hdlr = atom("hdlr", be(0, 8) + Array("mdirappl".utf8) + be(0, 9))
    let extra = atom("moov", atom("udta", atom("meta", be(0, 4) + hdlr + atom("ilst", ours + atom("covr", atom("data", be(13, 4) + be(0, 4) + [1, 2]))))))
    let i = try #require(try read(bytes: TagFixtures.bytes("aac.m4a") + extra, "x.m4a"))
    #expect(i.encoderDelay == 2112 && i.encoderPadding == 458 && i.frames == 0xF31F6)
    #expect(i.tags.hasPicture && i.tags.other["ITUNSMPB"] == nil)
}

@Test func tagWAVLiesAboutItsLength() throws {
    var b = TagFixtures.bytes("ext24.wav")
    let at = try #require((0..<b.count - 4).first { Array(b[$0..<$0 + 4]) == Array("data".utf8) })
    b.replaceSubrange(at + 4..<at + 8, with: [255, 255, 255, 255])
    #expect(try read(bytes: b)?.frames == 2000)
}

@Test func tagRareFormats() throws {
    let dsf = Array("DSD ".utf8) + le(28, 8) + le(0, 8) + le(0, 8) + Array("fmt ".utf8) + le(52, 8) + le(1, 4) + le(0, 4) + le(2, 4) + le(2, 4)
        + le(2_822_400, 4) + le(1, 4) + le(28_224_000, 8) + le(4096, 4) + le(0, 4) + Array("data".utf8) + le(112, 8) + [UInt8](repeating: 0x69, count: 100)
    let d = try #require(try read(bytes: dsf, "x.dsf"))
    #expect(d.codec == .dsd && d.channels == 2 && d.sampleRate == 2_822_400 && d.seconds == 10)
    let mac = Array("MAC ".utf8) + le(3990, 2) + le(0, 2) + le(52, 4) + le(24, 4) + [UInt8](repeating: 0, count: 36)
        + le(2000, 2) + le(0, 2) + le(73728, 4) + le(100, 4) + le(3, 4) + le(16, 2) + le(2, 2) + le(44100, 4) + [UInt8](repeating: 1, count: 60)
    let m = try #require(try read(bytes: mac, "x.ape"))
    #expect(m.codec == .ape && m.frames == 73728 * 2 + 100 && m.bitDepth == 16 && m.channels == 2)
}

@Test func tagNotAudio() throws {
    #expect(try read(bytes: []) == nil)
    #expect(try read(bytes: Array("just some words, not a song".utf8)) == nil)
    #expect(try read(bytes: [UInt8](repeating: 0, count: 100_000)) == nil)
    var rng = Seeded(7)
    #expect(try read(bytes: (0..<200_000).map { _ in UInt8.random(in: 0...255, using: &rng) }) == nil)
}

@Test func tagHostReadErrorIsThrown() {
    struct Broken: ByteSource { struct Gone: Error {}; var count: Int64 { 1000 }; func read(at: Int64, length: Int) throws -> [UInt8] { throw Gone() } }
    #expect(throws: Broken.Gone.self) { try TagReader.read(Broken(), path: "a.flac") }
}

@Test func tagReadsStaySmall() throws {
    // A big file: a tagged MP3 stretched to 400 MB of virtual bytes.
    final class Counting: ByteSource {
        let head = id3(3, [frame("TIT2", [0] + Array("Long".utf8), 3)]) + audio
        var total = 0
        var count: Int64 { 400_000_000 }
        func read(at offset: Int64, length: Int) -> [UInt8] {
            total += length
            return (0..<length).map { let i = offset + Int64($0); return i < Int64(head.count) ? head[Int(i)] : UInt8(truncatingIfNeeded: i &* 31) }
        }
    }
    let s = Counting()
    #expect(try TagReader.read(s, path: "x.mp3")?.tags.title == "Long")
    #expect(s.total < 600_000)
}

struct Seeded: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> UInt64 { state ^= state << 13; state ^= state >> 7; state ^= state << 17; return state }
}

@Test(arguments: TagFixtures.all.keys.sorted())
func tagFuzz(name: String) throws {
    let original = TagFixtures.bytes(name)
    var rng = Seeded(UInt64(name.utf8.reduce(5) { ($0 * 31 + Int($1)) % 100_003 }))
    for round in 0..<400 {
        var b = original
        let head = min(b.count, round % 2 == 0 ? 400 : b.count)
        for _ in 0..<Int.random(in: 1...12, using: &rng) {
            let i = Int.random(in: 0..<head, using: &rng)
            switch Int.random(in: 0..<5, using: &rng) {
            case 0: b[i] = 0xFF
            case 1: b[i] = 0
            case 2: for k in i..<min(b.count, i + 4) { b[k] = 0xFF }
            case 3: b[i] = 0x7F
            default: b[i] = UInt8.random(in: 0...255, using: &rng)
            }
        }
        if round % 3 == 0 { b.removeLast(Int.random(in: 0..<b.count, using: &rng)) }
        if round % 7 == 0 { let i = Int.random(in: 0..<max(1, b.count), using: &rng); b.insert(contentsOf: original.prefix(64), at: min(i, b.count)) }
        if let info = try read(bytes: b, name) {
            if let f = info.frames { #expect(f >= 0) }
            _ = info.seconds
        }
    }
}

@Test func tagMP3InformationFrameIsNotMusic() throws {
    let b = TagFixtures.bytes("cbr.mp3")
    let start = Int(try #require(ID3.end(ByteReader(MemorySource(b)), at: 0)))
    let h = try #require(MPEGReader.header(b, start))
    let without = Array(b[..<start]) + Array(b[(start + h.size)...])
    let a = try #require(try read(bytes: without)), c = try read("cbr.mp3")
    #expect(a.encoderDelay == nil && c.encoderDelay != nil && a.audioHash == c.audioHash)
}
