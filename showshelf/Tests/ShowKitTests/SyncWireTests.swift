import Testing
@testable import ShowKit

private struct Rng: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

private let hash = [UInt8](repeating: 7, count: 32)
private let entry = SyncEntry(id: "a", title: "Bänd, 1977-05-08", bytes: 30, filesStamp: "f", answerStamp: "e")
private let samples: [SyncMessage] = [
    .challenge(version: 1, macID: "M", name: "Study", nonce: hash),
    .hello(version: 1, deviceID: "P", name: "📱", isPairing: true, proof: hash),
    .welcome(key: []), .welcome(key: hash), .refused(.notPaired), .refused(.wrongVersion),
    .inventory(have: ["a", "b"], removed: ["c"]),
    .list(SyncList(entries: [entry, entry], removals: ["x"], acknowledged: ["y", ""])),
    .getShow(id: "a"),
    .show(SyncDetail(entry: entry, answer: [1, 2, 3], edit: [], files: [SyncFile(path: "a/b.flac", size: 30, hash: hash)])),
    .showUnavailable(id: "a", reason: "drive"), .getFile(id: "a", index: 3, offset: 1 << 33),
    .chunk(offset: 5, bytes: Array(0...255)), .fileUnavailable(id: "a", index: 0, reason: ""), .working,
]

private func roundTrip(_ frame: [UInt8]) throws -> SyncMessage {
    let head = try SyncFrame.header(Array(frame.prefix(SyncFrame.headerSize)))
    let payload = Array(frame.dropFirst(SyncFrame.headerSize))
    guard payload.count == head.length else { throw SyncError.truncated }
    return try SyncFrame.decode(kind: head.kind, payload: payload)
}

@Test func syncMessagesSurviveTheWire() throws {
    for message in samples { #expect(try roundTrip(SyncFrame.encode(message)) == message) }
}

@Test func syncRefusesOversizedClaimsBeforeReading() {
    #expect(throws: SyncError.tooLarge) { try SyncFrame.header([0xFF, 0xFF, 0xFF, 0xFF, 6]) }
    #expect(throws: SyncError.tooLarge) { try SyncFrame.header([0, 0, 0, 1, 13]) }
    #expect(throws: SyncError.unknownMessage(99)) { try SyncFrame.header([0, 0, 0, 0, 99]) }
    #expect(throws: SyncError.truncated) { try SyncFrame.header([0, 0]) }
    // Five thousand entries claimed in four bytes.
    #expect(throws: SyncError.truncated) { try SyncFrame.decode(kind: 6, payload: [0, 0, 0x13, 0x88]) }
    #expect(throws: SyncError.tooLarge) { try SyncFrame.decode(kind: 6, payload: [0xFF, 0xFF, 0xFF, 0xFF]) }
}

@Test func syncRefusesBadContent() throws {
    #expect(throws: SyncError.badText) { try SyncFrame.decode(kind: 7, payload: [0, 0, 0, 1, 0xFF]) }
    #expect(throws: SyncError.trailingBytes) { try SyncFrame.decode(kind: 7, payload: [0, 0, 0, 1, 65, 0]) }
    #expect(throws: SyncError.badValue) { try SyncFrame.decode(kind: 11, payload: [UInt8](repeating: 0xFF, count: 8) + [0, 0, 0, 0]) }
    #expect(throws: SyncError.tooLarge) { try SyncFrame.encode(.chunk(offset: 0, bytes: [UInt8](repeating: 0, count: SyncLimit.chunk + 1))) }
    #expect(throws: SyncError.badValue) { try SyncFrame.encode(.getFile(id: "a", index: 0, offset: -1)) }
}

@Test func syncTheLargestChunkFits() throws {
    let message = SyncMessage.chunk(offset: SyncLimit.fileSize, bytes: [UInt8](repeating: 9, count: SyncLimit.chunk))
    #expect(try roundTrip(SyncFrame.encode(message)) == message)
}

/// Garbage, truncations and flipped bytes: throw or decode, never trap. Anything that decodes must encode again.
@Test func syncFuzz() throws {
    var rng = Rng(state: 1)
    let frames = try samples.map { try SyncFrame.encode($0) }
    for round in 0..<60_000 {
        var frame: [UInt8]
        if round % 3 == 0 {
            frame = (0..<Int.random(in: 0...80, using: &rng)).map { _ in UInt8.random(in: .min ... .max, using: &rng) }
            if frame.count > 5 { frame[4] = UInt8.random(in: 0...15, using: &rng) }
        } else {
            frame = frames.randomElement(using: &rng)!
            for _ in 0...Int.random(in: 0...3, using: &rng) {
                switch Int.random(in: 0..<3, using: &rng) {
                case 0: frame[Int.random(in: 4..<frame.count, using: &rng)] = UInt8.random(in: .min ... .max, using: &rng)
                case 1 where frame.count > 6: frame.removeLast(Int.random(in: 1..<frame.count - 5, using: &rng))
                default: frame.append(UInt8.random(in: .min ... .max, using: &rng))
                }
            }
        }
        _ = try? SyncFrame.header(Array(frame.prefix(5)))
        guard frame.count >= 5, let message = try? SyncFrame.decode(kind: frame[4], payload: Array(frame.dropFirst(5))) else { continue }
        #expect(try Array(SyncFrame.encode(message).dropFirst(5)) == Array(frame.dropFirst(5)))
        if case let .show(detail) = message, (try? detail.check()) != nil { _ = SyncNames.localPaths(for: detail.files.map(\.path)) }
    }
}

@Test func syncDetailChecksItself() {
    func detail(_ files: [SyncFile], bytes: Int64) -> SyncDetail {
        var e = entry; e.bytes = bytes
        return SyncDetail(entry: e, answer: [], files: files)
    }
    let good = SyncFile(path: "a", size: 10, hash: hash)
    #expect(throws: Never.self) { try detail([good], bytes: 10).check() }
    #expect(throws: SyncError.badValue) { try detail([], bytes: 0).check() }
    #expect(throws: SyncError.badValue) { try detail([good, good], bytes: 20).check() }
    #expect(throws: SyncError.badValue) { try detail([good], bytes: 11).check() }
    #expect(throws: SyncError.badValue) { try detail([SyncFile(path: "a", size: 10, hash: [1])], bytes: 10).check() }
}

@Test func pairingPayloadRoundTrips() throws {
    let key = (0..<32).map { UInt8($0 * 7 & 255) }, id = PairingCode.deviceID(random: Array(1...16))
    let text = PairingCode.payload(macID: id, key: key)
    #expect(PairingCode.parse(text) == .scanned(macID: id, key: key))
    #expect(text.utf8.allSatisfy { "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:".utf8.contains($0) })
    #expect(PairingCode.parse(text.replacing(":1:", with: ":2:")) == nil)
    for i in text.indices {
        var broken = text
        broken.replaceSubrange(i...i, with: text[i] == "7" ? "8" : "7")
        #expect(PairingCode.parse(broken) == nil)
    }
}

@Test func typedCodeForgivesTypingHabitsButNotMistakes() throws {
    let code = try #require(PairingCode.typedCode(random: (0..<22).map { UInt8($0 * 11 & 255) }))
    #expect(code.count == 29)
    let parsed = PairingCode.parse(code)
    #expect(parsed != nil)
    #expect(PairingCode.parse(code.lowercased().replacing("-", with: " ")) == parsed)
    #expect(PairingCode.parse(code.replacing("0", with: "o").replacing("1", with: "l")) == parsed)
    #expect(PairingCode.parse(String(code.dropLast())) == nil)
    var wrong = Array(code); wrong[0] = wrong[0] == "2" ? "3" : "2"
    #expect(PairingCode.parse(String(wrong)) == nil)
    #expect(PairingCode.typedCode(random: [1, 2]) == nil)
    #expect(PairingCode.characterCount(of: " \(code.lowercased()) ") == PairingCode.typedCharacters)
    #expect(PairingCode.parse(PairingCode.randomTypedCode()) != nil)
}

@Test func pairingFuzz() {
    var rng = Rng(state: 2)
    let pool = Array("SHELFPAIR:1:0Oil-é\u{0301}\u{200D} 🎸\n\0")
    for _ in 0..<20_000 { _ = PairingCode.parse(String((0..<Int.random(in: 0...60, using: &rng)).map { _ in pool.randomElement(using: &rng)! })) }
}
