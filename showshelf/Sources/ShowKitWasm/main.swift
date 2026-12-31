// C-ABI shim: the browser page hands over files one at a time, then asks for the sorted result as JSON.
import ShowKit

#if arch(wasm32)
/// Supplied by the page: copies up to `length` bytes of the open file at `offset` to `into`; returns the count.
@_extern(wasm, module: "host", name: "read") @_extern(c)
func host_read(_ offset: Double, _ length: Int32, _ into: UnsafeMutablePointer<UInt8>) -> Int32
#else
func host_read(_ offset: Double, _ length: Int32, _ into: UnsafeMutablePointer<UInt8>) -> Int32 { 0 }
#endif

struct HostSource: ByteSource {
    let count: Int64
    func read(at offset: Int64, length: Int) -> [UInt8] {
        let n = Int(min(Int64(length), max(0, count - offset)))
        guard offset >= 0, n > 0 else { return [] }
        return [UInt8](unsafeUninitializedCapacity: n) { buffer, used in
            used = max(0, min(n, Int(host_read(Double(offset), Int32(n), buffer.baseAddress!))))
        }
    }
}

nonisolated(unsafe) var files: [InputFile] = []
nonisolated(unsafe) var output: [UInt8] = []

func text(_ p: UnsafePointer<UInt8>, _ n: Int32) -> String {
    String(decoding: UnsafeBufferPointer(start: p, count: Int(n)), as: UTF8.self)
}

@_cdecl("ss_alloc") public func ss_alloc(_ n: Int32) -> UnsafeMutablePointer<UInt8> { .allocate(capacity: max(1, Int(n))) }
@_cdecl("ss_free") public func ss_free(_ p: UnsafeMutablePointer<UInt8>) { p.deallocate() }
@_cdecl("ss_reset") public func ss_reset() { files = []; output = [] }

/// kind 0: audio, read through `host_read`. Returns 1 when the tags could be read.
@_cdecl("ss_audio") public func ss_audio(_ path: UnsafePointer<UInt8>, _ n: Int32, _ size: Double) -> Int32 {
    let name = text(path, n), bytes = Int64(size)
    let info = (try? TagReader.read(HostSource(count: bytes), path: name)) ?? nil
    // Unreadable audio still belongs to its folder, so it keeps an empty record rather than vanishing.
    files.append(InputFile(path: name, size: bytes, audio: info ?? AudioInfo()))
    return info == nil ? 0 : 1
}

@_cdecl("ss_file") public func ss_file(_ path: UnsafePointer<UInt8>, _ n: Int32, _ size: Double,
                                       _ body: UnsafePointer<UInt8>?, _ length: Int32) {
    files.append(InputFile(path: text(path, n), size: Int64(size),
                           text: body.map { Array(UnsafeBufferPointer(start: $0, count: Int(length))) }))
}

/// A made-up audio file for the page's sample shelf: no bytes, just what a tag reader would have found.
@_cdecl("ss_sample") public func ss_sample(_ path: UnsafePointer<UInt8>, _ n: Int32, _ seconds: Double, _ hash: Int32,
                                           _ album: UnsafePointer<UInt8>?, _ albumLength: Int32) {
    let name = text(path, n)
    var info = AudioInfo()
    info.codec = name.hasSuffix("mp3") ? .mp3 : .flac
    info.sampleRate = 44100; info.channels = 2; info.bitDepth = 16
    info.frames = Int64(seconds * 44100)
    if hash != 0 { info.audioHash = (info.codec == .mp3 ? "mp3:" : "") + "sample\(hash)" }
    if let album { info.tags.album = text(album, albumLength) }
    files.append(InputFile(path: name, size: Int64(seconds * 100_000), audio: info))
}

@_cdecl("ss_sort") public func ss_sort() -> Int32 {
    var json = JSONText()
    json.result(Sorter.sort(files))
    output = json.bytes
    return Int32(output.count)
}
@_cdecl("ss_copy_output") public func ss_copy_output(_ into: UnsafeMutablePointer<UInt8>) {
    for (i, b) in output.enumerated() { into[i] = b }
}
