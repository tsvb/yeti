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
        return try AppleReader(url)
    } catch let problem as PlaybackProblem {
        throw problem
    } catch {
        let kind = url.pathExtension.lowercased()
        let known = ["flac", "m4a", "mp4", "aac", "mp3", "wav", "wave", "aif", "aiff", "aifc", "caf"]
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

    func seek(to frame: Int64) throws { file.framePosition = min(max(frame, 0), length) }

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

/// Mono goes to both sides. Anything past two channels (surround) is folded in, scaled so it can't clip.
private func mixToStereo(_ data: UnsafePointer<UnsafeMutablePointer<Float>>, channels: Int, frames: Int,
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
