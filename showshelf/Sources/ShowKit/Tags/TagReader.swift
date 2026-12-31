/// Random access to a file's bytes, supplied by the host (a FileHandle, a mapped file, a browser slice).
public protocol ByteSource {
    var count: Int64 { get }
    /// Up to `length` bytes at `offset`; fewer at the end, empty past it.
    func read(at offset: Int64, length: Int) throws -> [UInt8]
}

public struct MemorySource: ByteSource {
    let bytes: [UInt8]
    public init(_ bytes: [UInt8]) { self.bytes = bytes }
    public var count: Int64 { Int64(bytes.count) }
    public func read(at offset: Int64, length: Int) -> [UInt8] {
        guard offset >= 0, offset < count, length > 0 else { return [] }
        let start = Int(offset)
        return Array(bytes[start..<min(bytes.count, start + length)])
    }
}

public enum TagReader {
    /// Extensions the host should open as audio, lowercase.
    public static let audioExtensions: Set<String> = ["flac", "mp3", "m4a", "m4b", "mp4", "aac", "wav", "wave", "aif", "aiff", "aifc", "shn", "ogg", "oga", "opus", "wv", "ape", "dsf", "dff"]
    /// Extensions whose bytes go in `InputFile.text` (when under 1 MB), lowercase.
    public static let textExtensions: Set<String> = ["txt", "nfo", "md5", "ffp", "st5", "cue", "m3u", "m3u8", "log", "rtf", "html", "htm", "md", "text", "info", "sfv"]

    /// nil when the bytes aren't audio we recognize. Must never trap on hostile input.
    /// The bytes decide the format, not the extension: people rename files. Throws only when the host's read fails.
    public static func read(_ source: some ByteSource, path: String) throws -> AudioInfo? {
        let r = ByteReader(source)
        let info = sniff(r, path: path)
        if let failure = r.failure { throw failure }
        return info
    }

    private static func sniff<S>(_ r: ByteReader<S>, path: String) -> AudioInfo? {
        // Some programs put an ID3 tag in front of anything, or stack several.
        var start: Int64 = 0, id3 = RawTags()
        for _ in 0..<4 {
            guard let end = ID3.end(r, at: start) else { break }
            var one = RawTags()
            ID3.readV2(r, at: start, into: &one)
            id3.merge(one)
            start = end
        }
        let h = r.bytes(start, 16)
        var info: AudioInfo?
        if h.starts("fLaC") { info = FLACReader.read(r, at: start) }
        else if h.starts("OggS") { info = OggReader.read(r, at: start) }
        else if h.starts("wvpk") { info = WavPackReader.read(r, at: start) }
        else if h.starts("MAC ") { info = MonkeyReader.read(r, at: start) }
        else if h.starts("ajkg") { info = ShortenHeader.read(r, source: r, at: start) }
        else if start == 0, h.starts("WAVE", at: 8), h.starts("RIFF") || h.starts("RF64") || h.starts("BW64") { info = ChunkReader.wav(r) }
        else if start == 0, h.starts("FORM"), h.starts("AIFF", at: 8) || h.starts("AIFC", at: 8) { info = ChunkReader.aiff(r) }
        else if start == 0, h.starts("DSD ") { info = DSDReader.dsf(r) }
        else if start == 0, h.starts("FRM8"), h.starts("DSD ", at: 12) { info = DSDReader.dff(r) }
        else if start == 0, h.starts("ftyp", at: 4) || h.starts("moov", at: 4) || h.starts("mdat", at: 4) || h.starts("wide", at: 4) || h.starts("free", at: 4) {
            info = MP4Reader.read(r)
        } else {
            var tail = RawTags()
            let end = TrailingTags.read(r, start: start, into: &tail)
            info = MPEGReader.read(r, from: start, to: end)
            info?.tags = tail
            if info == nil, start > 0, path.lowercased().hasSuffix(".mp3") {
                // Tagged but cut off before the audio.
                info = AudioInfo()
                info?.codec = .mp3
            }
        }
        guard var info else { return nil }
        if start > 0 { id3.merge(info.tags); info.tags = id3 }
        return info
    }
}
