import AVFoundation
import ShowKit

/// A file as plain samples: floating point, always handed over as two channels.
protocol PCMReader: AnyObject {
    var sampleRate: Double { get }
    /// Playable frames, with the encoder's own silence already taken off.
    var length: Int64 { get }
    var position: Int64 { get }
    var signal: PlayerModel.Signal { get }
    func seek(to frame: Int64) throws
    /// Appends up to `count` frames and returns how many there were; 0 at the end.
    func read(_ count: Int, into left: inout [Float], _ right: inout [Float]) throws -> Int
}

extension PCMReader {
    /// MP3 and AAC frames build on the ones before them, so a decoder dropped in the middle needs a run-up.
    static var runUp: Int64 { 4_608 }

    func skip(to frame: Int64) throws {
        var l: [Float] = [], r: [Float] = []
        while position < frame, try read(Int(frame - position), into: &l, &r) > 0 {}
    }
}

enum PlaybackProblem: Error, Equatable {
    case missingFile, missingFolder, unsupported(String), damaged

    /// Finishes the sentence "Couldn't play “Song”: …".
    var words: String {
        switch self {
        case .missingFile: "the file isn't there anymore."
        case .missingFolder: "its drive or folder isn't connected."
        case .unsupported(let kind): "this device can't play \(kind) files."
        case .damaged: "the file is damaged."
        }
    }
}

func openReader(_ url: URL) throws -> any PCMReader {
    let files = FileManager.default
    guard files.fileExists(atPath: url.path) else {
        let folder = url.deletingLastPathComponent().path
        throw files.fileExists(atPath: folder) ? PlaybackProblem.missingFile : .missingFolder
    }
    do {
        if url.pathExtension.lowercased() == "shn" { return try ShortenReader(url) }
        let plain = try AppleReader(url)
        if ["m4a", "mp4", "m4b", "mov"].contains(url.pathExtension.lowercased()), let exact = MovieFileReader(url, plain: plain) { return exact }
        return plain
    } catch let problem as PlaybackProblem {
        throw problem
    } catch {
        let kind = url.pathExtension.lowercased()
        let known = ["shn", "flac", "m4a", "mp4", "aac", "mp3", "wav", "wave", "aif", "aiff", "aifc", "caf"]
        throw known.contains(kind) ? PlaybackProblem.damaged : .unsupported(kind.isEmpty ? "these" : ".\(kind)")
    }
}

/// Everything Core Audio can open.
final class AppleReader: PCMReader {
    private let file: AVAudioFile
    private var buffer: AVAudioPCMBuffer?
    let sampleRate: Double
    let length: Int64
    let signal: PlayerModel.Signal
    var position: Int64 { file.framePosition }

    init(_ url: URL) throws {
        file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        sampleRate = file.processingFormat.sampleRate
        length = file.length
        guard sampleRate > 0, length > 0, file.processingFormat.channelCount > 0 else { throw PlaybackProblem.damaged }
        signal = Self.describe(file.fileFormat)
    }

    func seek(to frame: Int64) throws {
        let frame = min(max(frame, 0), length)
        file.framePosition = signal.bitDepth == nil ? max(0, frame - Self.runUp) : frame
        try skip(to: frame)
    }

    func read(_ count: Int, into left: inout [Float], _ right: inout [Float]) throws -> Int {
        // At the end AVAudioFile throws rather than returning nothing.
        let wanted = Int(min(Int64(count), length - position))
        guard wanted > 0 else { return 0 }
        if buffer == nil || Int(buffer!.frameCapacity) < wanted {
            buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(wanted))
        }
        guard let buffer else { throw PlaybackProblem.damaged }
        try file.read(into: buffer, frameCount: AVAudioFrameCount(wanted))
        let got = Int(buffer.frameLength)
        guard got > 0, let data = buffer.floatChannelData else { return 0 }
        mixToStereo(data, channels: Int(buffer.format.channelCount), frames: got, into: &left, &right)
        return got
    }

    private static func describe(_ format: AVAudioFormat) -> PlayerModel.Signal {
        let asbd = format.streamDescription.pointee
        let codec: String, bits: Int?
        // Lossless codecs report their source depth in the format flags (1 = 16, 2 = 20, 3 = 24, 4 = 32).
        let sourceDepth = [1: 16, 2: 20, 3: 24, 4: 32][Int(asbd.mFormatFlags)]
        switch asbd.mFormatID {
        case kAudioFormatFLAC: (codec, bits) = ("FLAC", sourceDepth)
        case kAudioFormatAppleLossless: (codec, bits) = ("Apple Lossless", sourceDepth)
        case kAudioFormatLinearPCM: (codec, bits) = ("PCM", Int(asbd.mBitsPerChannel))
        case kAudioFormatMPEGLayer3: (codec, bits) = ("MP3", nil)
        case kAudioFormatOpus: (codec, bits) = ("Opus", nil)
        case kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_HE_V2, kAudioFormatMPEG4AAC_LD:
            (codec, bits) = ("AAC", nil)
        default: (codec, bits) = ("Audio", nil)
        }
        return .init(codec: codec, sampleRate: asbd.mSampleRate, channels: Int(asbd.mChannelsPerFrame), bitDepth: bits)
    }
}

/// Old trading-era files, which no Apple device can open by itself.
final class ShortenReader: PCMReader {
    private struct FileSource: ByteSource {
        let handle: FileHandle
        let count: Int64
        init(_ url: URL) throws {
            handle = try FileHandle(forReadingFrom: url)
            count = Int64(try handle.seekToEnd())
        }
        func read(at offset: Int64, length: Int) throws -> [UInt8] {
            guard offset >= 0, offset < count, length > 0 else { return [] }
            try handle.seek(toOffset: UInt64(offset))
            return [UInt8](try handle.read(upToCount: length) ?? Data())
        }
    }

    private var decoder: ShortenDecoder<FileSource>
    /// Decoded but not yet handed over.
    private var held: [[Int32]] = []
    private var heldFrom = 0
    private let scale: Float
    let length: Int64
    let signal: PlayerModel.Signal
    private(set) var position: Int64 = 0
    var sampleRate: Double { signal.sampleRate }

    init(_ url: URL) throws {
        decoder = try ShortenDecoder(source: FileSource(url))
        scale = 1 / Float(1 << (decoder.bitDepth - 1))
        signal = .init(codec: "Shorten", sampleRate: Double(decoder.sampleRate), channels: decoder.channels, bitDepth: decoder.bitDepth)
        if let frames = decoder.totalFrames {
            length = frames
        } else {
            // No usable header inside: the only way to know the length is to go through it once.
            while try decoder.nextBlock() != nil {}
            length = decoder.position
            try decoder.seek(toFrame: 0)
        }
        guard length > 0, decoder.channels > 0, sampleRate > 0 else { throw PlaybackProblem.damaged }
    }

    func seek(to frame: Int64) throws {
        held = []; heldFrom = 0
        position = min(max(frame, 0), length)
        try decoder.seek(toFrame: position)
    }

    func read(_ count: Int, into left: inout [Float], _ right: inout [Float]) throws -> Int {
        let wanted = Int(min(Int64(count), length - position))
        var got = 0
        while got < wanted {
            if held.isEmpty || heldFrom >= held[0].count {
                guard let block = try decoder.nextBlock() else { break }
                held = block; heldFrom = 0
            }
            let n = min(wanted - got, held[0].count - heldFrom), range = heldFrom..<heldFrom + n
            left += held[0][range].map { Float($0) * scale }
            right += held[held.count > 1 ? 1 : 0][range].map { Float($0) * scale }
            heldFrom += n; got += n
        }
        position += Int64(got)
        return got
    }
}

/// Mono goes to both sides. Anything past two channels (surround) is folded in, scaled so it can't clip.
func mixToStereo(_ data: UnsafePointer<UnsafeMutablePointer<Float>>, channels: Int, frames: Int,
                         into left: inout [Float], _ right: inout [Float]) {
    let l = UnsafeBufferPointer(start: data[0], count: frames)
    let r = UnsafeBufferPointer(start: data[channels > 1 ? 1 : 0], count: frames)
    guard channels > 2 else {
        left += l; right += r
        return
    }
    // (left, right) share of channels 3 and up in the usual L R C LFE Ls Rs order; quad is L R Ls Rs.
    let shares: [(Float, Float)] = channels == 4
        ? [(0.7, 0), (0, 0.7)]
        : (2..<channels).map { $0 == 2 ? (0.7, 0.7) : $0 == 3 ? (0, 0) : $0 % 2 == 0 ? (0.7, 0) : (0, 0.7) }
    let gain = 1 / (1 + shares.reduce(0) { $0 + $1.0 })
    for i in 0..<frames {
        var a = l[i], b = r[i]
        for (n, share) in shares.enumerated() {
            let x = data[n + 2][i]
            a += x * share.0; b += x * share.1
        }
        left.append(a * gain); right.append(b * gain)
    }
}
