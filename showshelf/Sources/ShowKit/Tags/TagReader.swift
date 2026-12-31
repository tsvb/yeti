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
    public static func read(_ source: some ByteSource, path: String) throws -> AudioInfo? { nil }
}
