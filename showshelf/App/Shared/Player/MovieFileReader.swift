import AudioToolbox
import AVFoundation

/// Many M4A files (everything ffmpeg writes, AAC and Apple Lossless alike) note where the music ends on a clock of
/// 1/1000 s, and Core Audio believes it: up to 22 samples go missing or are added at every join. The exact length is
/// in the same file, on the sample clock. This hands Core Audio the file with those few header numbers restated on the
/// sample clock. Only the bytes passed to the decoder change, never the file.
struct MovieClockFix {
    /// Replacement bytes and where they go, in file order.
    private(set) var edits: [(offset: Int64, bytes: [UInt8])] = []

    /// nil when the file has no such rounding, or isn't laid out as expected; it is then best left as it is.
    init?(_ file: FileHandle, size: Int64) {
        var at: Int64 = 0
        while at + 8 <= size {
            guard let head = Self.read(file, at, 16), head.count >= 8 else { return nil }
            var length = Self.number(head, 0, 4)
            if length == 1, head.count == 16 { length = Self.number(head, 8, 8) }
            if length == 0 { length = size - at }
            guard length >= 8, length <= size - at else { return nil }
            if Self.kind(head, 4) == "moov" {
                guard length < 64 << 20, let moov = Self.read(file, at, Int(length)), moov.count == Int(length) else { return nil }
                guard restate(moov, from: at) else { return nil }
                return
            }
            at += length
        }
        return nil
    }

    func apply(to buffer: UnsafeMutableRawPointer, offset: Int64, count: Int) {
        for edit in edits {
            for (i, byte) in edit.bytes.enumerated() {
                let at = edit.offset + Int64(i) - offset
                if at >= 0, at < Int64(count) { buffer.storeBytes(of: byte, toByteOffset: Int(at), as: UInt8.self) }
            }
        }
    }

    private struct Box { var kind: String; var body: Int; var end: Int }

    private mutating func restate(_ m: [UInt8], from base: Int64) -> Bool {
        let top = Self.boxes(m, 8, m.count), tracks = top.filter { $0.kind == "trak" }
        guard let mvhd = top.first(where: { $0.kind == "mvhd" }), let header = Self.clock(m, mvhd) else { return false }
        var media: (scale: Int64, duration: Int64)?
        for track in tracks {
            let mdia = Self.boxes(m, track).first { $0.kind == "mdia" }
            let parts = mdia.map { Self.boxes(m, $0) } ?? []
            guard let hdlr = parts.first(where: { $0.kind == "hdlr" }), hdlr.end - hdlr.body >= 12, Self.kind(m, hdlr.body + 8) == "soun",
                  let mdhd = parts.first(where: { $0.kind == "mdhd" }), let c = Self.clock(m, mdhd) else { continue }
            media = (c.scale, c.duration)
            break
        }
        guard let media, header.scale > 0, media.scale > header.scale, media.duration > 0 else { return false }
        func rescale(_ v: Int64) -> Int64 { Int64((Double(v) * Double(media.scale) / Double(header.scale)).rounded()) }
        var changed: [(offset: Int64, bytes: [UInt8])] = []
        func put(_ value: Int64, _ width: Int, _ at: Int) -> Bool {
            guard value >= 0, width == 8 || value < 1 << 32 else { return false }
            changed.append((base + Int64(at), (0..<width).map { UInt8(truncatingIfNeeded: value >> Int64(8 * (width - 1 - $0))) }))
            return true
        }

        guard put(media.scale, 4, header.scaleAt), put(rescale(header.duration), header.width, header.scaleAt + 4) else { return false }
        var isRounded = false
        for track in tracks {
            let parts = Self.boxes(m, track)
            if let tkhd = parts.first(where: { $0.kind == "tkhd" }), tkhd.end - tkhd.body >= 36 {
                let wide = m[tkhd.body] == 1, at = tkhd.body + (wide ? 28 : 20)
                guard put(rescale(Self.number(m, at, wide ? 8 : 4)), wide ? 8 : 4, at) else { return false }
            }
            guard let edts = parts.first(where: { $0.kind == "edts" }), let elst = Self.boxes(m, edts).first(where: { $0.kind == "elst" }),
                  elst.end - elst.body >= 8 else { continue }
            let width = m[elst.body] == 1 ? 8 : 4, entry = 2 * width + 4
            let count = Int(Self.number(m, elst.body + 4, 4))
            guard count <= (elst.end - elst.body - 8) / entry else { return false }
            for n in 0..<count {
                let at = elst.body + 8 + n * entry
                let length = Self.number(m, at, width), start = Self.number(m, at + width, width)
                var exact = rescale(length)
                let isEmpty = start == (width == 8 ? -1 : 0xFFFF_FFFF), rest = media.duration - start
                // An edit that runs to the end of the media within one tick of the coarse clock was meant to.
                if !isEmpty, n == count - 1, rest > 0, abs(rest - exact) <= rescale(1) + 1 {
                    isRounded = true
                    exact = rest
                }
                guard put(exact, width, at) else { return false }
            }
        }
        edits = changed
        return isRounded
    }

    /// The scale and duration fields shared by `mvhd` and `mdhd`.
    private static func clock(_ m: [UInt8], _ box: Box) -> (scale: Int64, duration: Int64, scaleAt: Int, width: Int)? {
        guard box.end - box.body >= 32 || (box.end - box.body >= 20 && m[box.body] == 0) else { return nil }
        let wide = m[box.body] == 1, at = box.body + (wide ? 20 : 12), width = wide ? 8 : 4
        return (number(m, at, 4), number(m, at + 4, width), at, width)
    }

    private static func boxes(_ m: [UInt8], _ parent: Box) -> [Box] { boxes(m, parent.body, parent.end) }
    private static func boxes(_ m: [UInt8], _ from: Int, _ end: Int) -> [Box] {
        var found: [Box] = [], at = from
        while at + 8 <= end {
            let length = Int(number(m, at, 4))
            guard length >= 8, length <= end - at else { break }
            found.append(Box(kind: kind(m, at + 4), body: at + 8, end: at + length))
            at += length
        }
        return found
    }

    private static func kind(_ m: [UInt8], _ at: Int) -> String { String(decoding: m[at..<at + 4], as: UTF8.self) }
    private static func number(_ m: [UInt8], _ at: Int, _ width: Int) -> Int64 {
        m[at..<at + width].reduce(0) { $0 << 8 | Int64($1) }
    }
    private static func read(_ file: FileHandle, _ at: Int64, _ count: Int) -> [UInt8]? {
        guard (try? file.seek(toOffset: UInt64(at))) != nil else { return nil }
        return (try? file.read(upToCount: count)).flatMap { $0 }.map { [UInt8]($0) }
    }
}

/// Core Audio's own reader and decoder, fed through `MovieClockFix`.
final class MovieFileReader: PCMReader {
    private final class Source {
        let file: FileHandle, size: Int64, fix: MovieClockFix
        init?(_ url: URL) {
            guard let file = try? FileHandle(forReadingFrom: url), let end = try? file.seekToEnd(),
                  let fix = MovieClockFix(file, size: Int64(end)) else { return nil }
            (self.file, size, self.fix) = (file, Int64(end), fix)
        }
    }

    private let source: Source
    private var audio: AudioFileID?
    private var decoder: ExtAudioFileRef?
    private let format: AVAudioFormat
    private var buffer: AVAudioPCMBuffer?
    let length: Int64
    let signal: PlayerModel.Signal
    private(set) var position: Int64 = 0
    var sampleRate: Double { format.sampleRate }

    /// nil when the file needs no fix. `plain` is the same file opened the usual way.
    init?(_ url: URL, plain: AppleReader) {
        guard (1...2).contains(plain.signal.channels), let source = Source(url),
              let format = AVAudioFormat(standardFormatWithSampleRate: plain.sampleRate, channels: AVAudioChannelCount(plain.signal.channels))
        else { return nil }
        (self.source, self.format, signal) = (source, format, plain.signal)
        var audio: AudioFileID?, decoder: ExtAudioFileRef?
        AudioFileOpenWithCallbacks(
            Unmanaged.passUnretained(source).toOpaque(),
            { info, offset, wanted, buffer, got in
                let source = Unmanaged<Source>.fromOpaque(info).takeUnretainedValue()
                got.pointee = 0
                guard offset >= 0, offset < source.size else { return noErr }
                do {
                    try source.file.seek(toOffset: UInt64(offset))
                    let data = try source.file.read(upToCount: Int(wanted)) ?? Data()
                    data.copyBytes(to: UnsafeMutableRawBufferPointer(start: buffer, count: data.count))
                    source.fix.apply(to: buffer, offset: offset, count: data.count)
                    got.pointee = UInt32(data.count)
                    return noErr
                } catch {
                    return kAudioFileUnspecifiedError
                }
            }, nil, { Unmanaged<Source>.fromOpaque($0).takeUnretainedValue().size }, nil, kAudioFileM4AType, &audio)
        if let audio { ExtAudioFileWrapAudioFileID(audio, false, &decoder) }
        self.audio = audio
        self.decoder = decoder
        var frames = Int64(0), size = UInt32(MemoryLayout<Int64>.size), client = format.streamDescription.pointee
        guard let decoder,
              ExtAudioFileSetProperty(decoder, kExtAudioFileProperty_ClientDataFormat, UInt32(MemoryLayout.size(ofValue: client)), &client) == noErr,
              ExtAudioFileGetProperty(decoder, kExtAudioFileProperty_FileLengthFrames, &size, &frames) == noErr,
              // More than a tick apart means something else is going on: trust the usual way.
              frames > 0, abs(frames - plain.length) <= Int64(format.sampleRate / 100) else {
            length = 0
            return nil
        }
        length = frames
    }

    deinit {
        if let decoder { ExtAudioFileDispose(decoder) }
        if let audio { AudioFileClose(audio) }
    }

    func seek(to frame: Int64) throws {
        let frame = min(max(frame, 0), length), start = signal.bitDepth == nil ? max(0, frame - Self.runUp) : frame
        guard let decoder, ExtAudioFileSeek(decoder, start) == noErr else { throw PlaybackProblem.damaged }
        position = start
        try skip(to: frame)
    }

    func read(_ count: Int, into left: inout [Float], _ right: inout [Float]) throws -> Int {
        let wanted = Int(min(Int64(count), length - position))
        guard wanted > 0, let decoder else { return 0 }
        if buffer == nil || Int(buffer!.frameCapacity) < wanted {
            buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(wanted))
        }
        guard let buffer else { throw PlaybackProblem.damaged }
        buffer.frameLength = AVAudioFrameCount(wanted)
        var got = UInt32(wanted)
        guard ExtAudioFileRead(decoder, &got, buffer.mutableAudioBufferList) == noErr else { throw PlaybackProblem.damaged }
        guard got > 0, let data = buffer.floatChannelData else { return 0 }
        mixToStereo(data, channels: Int(format.channelCount), frames: Int(got), into: &left, &right)
        position += Int64(got)
        return Int(got)
    }
}
