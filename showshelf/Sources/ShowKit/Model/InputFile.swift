/// One file the host found under the folder the listener chose. The host does
/// the disk work; everything after this is pure.
public struct InputFile: Sendable, Hashable, Codable {
    /// Path relative to the chosen folder, "/" separators, no leading slash.
    public var path: String
    public var size: Int64
    /// Set for audio files the tag reader could open.
    public var audio: AudioInfo?
    /// Raw bytes of small text-like files (txt, nfo, md5, ffp, st5, cue, m3u, log, rtf, html). Encoding unknown.
    public var text: [UInt8]?

    public init(path: String, size: Int64, audio: AudioInfo? = nil, text: [UInt8]? = nil) {
        self.path = path; self.size = size; self.audio = audio; self.text = text
    }
}

public enum AudioCodec: String, Sendable, Hashable, Codable {
    case flac, alac, aac, mp3, wav, aiff, shorten, vorbis, opus, wavpack, ape, dsd, unknown
    public var isLossless: Bool {
        switch self {
        case .flac, .alac, .wav, .aiff, .shorten, .wavpack, .ape, .dsd: true
        case .aac, .mp3, .vorbis, .opus, .unknown: false
        }
    }
}

/// What the file itself says. Nothing here is interpreted.
public struct AudioInfo: Sendable, Hashable, Codable {
    public var codec: AudioCodec = .unknown
    public var sampleRate: Int?
    public var channels: Int?
    public var bitDepth: Int?
    /// Playable frames after encoder delay/padding are removed, when known.
    public var frames: Int64?
    /// Frames of silence the encoder added at the start / end (MP3 LAME, AAC iTunSMPB or edit list).
    public var encoderDelay: Int?
    public var encoderPadding: Int?
    /// Lowercase hex. FLAC STREAMINFO MD5 when present: identical audio has an identical value whatever the
    /// tags or names. For other codecs, a hash of the audio payload only, prefixed "mp3:", "aac:" etc.
    public var audioHash: String?
    public var tags = RawTags()

    public init() {}
    public var seconds: Double? {
        guard let frames, let sampleRate, sampleRate > 0 else { return nil }
        return Double(frames) / Double(sampleRate)
    }
}

public struct RawTags: Sendable, Hashable, Codable {
    public var title: String?, artist: String?, albumArtist: String?, album: String?
    public var date: String?, venue: String?, location: String?, comment: String?
    public var track: Int?, trackTotal: Int?, disc: Int?, discTotal: Int?
    /// Everything else, keys uppercased ("GROUPING", "DESCRIPTION", "SOURCE"…).
    public var other: [String: String] = [:]
    /// An embedded cue sheet, if the file carries one.
    public var cueSheet: String?
    public var hasPicture = false
    public init() {}
    public var isEmpty: Bool { self == RawTags() }
}
