import Foundation
import ShowKit
import Testing
@testable import ShowShelf

struct LibraryArtworkTests {
    let picture: [UInt8] = [0xFF, 0xD8, 0xFF, 0xE0] + (0..<40).map { UInt8($0) }

    func big(_ n: Int, _ width: Int = 4) -> [UInt8] { (0..<width).reversed().map { UInt8(n >> ($0 * 8) & 0xFF) } }
    func box(_ name: String, _ body: [UInt8]) -> [UInt8] { big(body.count + 8) + Array(name.utf8) + body }

    var flac: [UInt8] {
        let block = big(3) + big(10) + Array("image/jpeg".utf8) + big(5) + Array("cover".utf8) + [UInt8](repeating: 0, count: 16) + big(picture.count) + picture
        return Array("fLaC".utf8) + [0] + big(34, 3) + [UInt8](repeating: 0, count: 34) + [0x86] + big(block.count, 3) + block
    }
    func id3(version: UInt8) -> [UInt8] {
        let body = [UInt8(1)] + (version == 2 ? Array("JPG".utf8) : Array("image/jpeg".utf8) + [0]) + [3, 0xFF, 0xFE, 0x41, 0, 0, 0] + picture
        let frame = version == 2 ? Array("PIC".utf8) + big(body.count, 3) + body : Array("APIC".utf8) + big(body.count) + [0, 0] + body
        let size = frame.count + 10
        return Array("ID3".utf8) + [version, 0, 0, 0, 0, UInt8(size >> 7), UInt8(size & 0x7F)] + frame + [UInt8](repeating: 0, count: 10)
    }
    var mp4: [UInt8] {
        let data = box("data", big(13) + big(0) + picture)
        let meta = box("meta", big(0) + box("hdlr", big(0)) + box("ilst", box("trkn", [1]) + box("covr", data)))
        return box("ftyp", Array("M4A ".utf8) + big(0)) + box("mdat", [1, 2, 3]) + box("moov", box("udta", meta))
    }

    @Test func picturesComeOutOfEachKind() throws {
        for bytes in [flac, id3(version: 2), id3(version: 3), id3(version: 4), mp4] {
            #expect(try ArtworkReader.embedded(in: MemorySource(bytes)) == picture)
        }
    }

    @Test func damagedFilesNeverCrash() throws {
        var random = SystemRandomNumberGenerator()
        for good in [flac, id3(version: 2), id3(version: 3), id3(version: 4), mp4] {
            for length in 0..<good.count { _ = try ArtworkReader.embedded(in: MemorySource(Array(good[..<length]))) }
            for _ in 0..<3000 {
                var bytes = good
                for _ in 0..<Int.random(in: 1...4, using: &random) { bytes[Int.random(in: 0..<min(bytes.count, 120), using: &random)] = .random(in: 0...255, using: &random) }
                _ = try ArtworkReader.embedded(in: MemorySource(bytes))
            }
        }
    }

    @Test func theFolderPictureWinsAndNonsenseIsIgnored() throws {
        let folder = try TestFolder()
        try Data(flac).write(to: folder.root.appendingPathComponent("1.flac"))
        try folder.write("bad.jpg", "hello")
        let png: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 1, 2, 3]
        try Data(png).write(to: folder.root.appendingPathComponent("good.png"))
        #expect(ArtworkReader(root: folder.root, image: "good.png", tracks: ["1.flac"]).read() == Data(png))
        #expect(ArtworkReader(root: folder.root, image: "bad.jpg", tracks: ["missing.flac", "1.flac"]).read() == Data(picture))
        #expect(ArtworkReader(root: folder.root, image: nil, tracks: []).read() == nil)
    }
}
