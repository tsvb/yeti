import Foundation
import Network
import ShowKit
import Testing
@testable import ShowShelf

/// Real TLS over the loopback interface; Bonjour needs two devices and is the owner's check (docs/SYNC-CHECK.md).
func testTransport() -> any SyncTransport { SyncNetwork(loopback: .init()) }

@Suite(.serialized) struct SyncNetworkTests {
    private func listen(_ port: SyncNetwork.LoopbackPort, _ keys: [SyncKey], _ tally: Tally = Tally()) async throws -> (any SyncListening, AsyncStream<any SyncLink>) {
        let (stream, more) = AsyncStream<any SyncLink>.makeStream()
        let listener = try SyncNetwork(loopback: port).listen(macID: "MAC", keys: keys, accept: { tally.add(); more.yield($0) }, failed: { _ in })
        for _ in 0..<500 where port.spot.port == 0 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(port.spot.port != 0)
        return (listener, stream)
    }
    private func spot(_ port: SyncNetwork.LoopbackPort) -> SyncSpot { SyncSpot(macID: "MAC", address: "\(port.spot.port)") }

    @Test func eachOfSeveralKeysConnectsAndNoOther() async throws {
        let port = SyncNetwork.LoopbackPort(), keys = (0..<3).map { _ in SyncKey.random() }
        let (listener, stream) = try await listen(port, keys)
        defer { listener.stop() }
        var links = stream.makeAsyncIterator()
        for key in keys {
            let phone = try await SyncNetwork(loopback: port).connect(to: spot(port), key: key)
            let mac = try #require(await links.next())
            try await phone.send(.getShow(id: "é"))
            #expect(try await mac.receive() == .getShow(id: "é"))
            let big = SyncMessage.chunk(offset: 0, bytes: [UInt8](repeating: 7, count: SyncLimit.chunk))
            async let sent: Void = mac.send(big)
            #expect(try await phone.receive() == big)
            try await sent
            phone.close()
            await #expect(throws: (any Error).self) { try await mac.receive() }
        }
        await #expect(throws: SyncProblem.refused) { _ = try await SyncNetwork(loopback: port).connect(to: spot(port), key: .random()) }
    }

    /// Strangers, tried right after a good connection so that nothing remembered from it can help them.
    @Test func nothingButTheRightKeyUnderTheRightNameGetsIn() async throws {
        let port = SyncNetwork.LoopbackPort(), key = SyncKey.random(), other = SyncKey.random()
        let accepted = Tally(), (listener, stream) = try await listen(port, [key], accepted)
        defer { listener.stop() }
        let good = try await SyncNetwork(loopback: port).connect(to: spot(port), key: key)
        try await good.send(.working)
        #expect((good as? SyncConnection)?.suite == 0xCCAC, "a fresh key for each connection, on systems that can")

        let anyone = NWProtocolTLS.Options()
        sec_protocol_options_set_verify_block(anyone.securityProtocolOptions, { _, _, done in done(true) }, .global())
        let strangers: [(String, NWParameters)] = [
            ("unknown key", SyncNetwork.parameters(keys: [other])),
            ("right key, wrong name", SyncNetwork.parameters(pairs: [(key.secret, other.identity)])),
            ("right name, wrong key", SyncNetwork.parameters(pairs: [(other.secret, key.identity)])),
            ("no key, our suite", SyncNetwork.parameters(pairs: [])),
            ("no key, every usual suite, any certificate", NWParameters(tls: anyone)),
        ]
        for (who, parameters) in strangers {
            let end = await Stranger.knock(port.spot.port, parameters)
            #expect(!end.isReady && end.bytes == 0, "\(who) got in")
        }
        let plain = await Stranger.knock(port.spot.port, .tcp, saying: try SyncFrame.encode(.getShow(id: "x")))
        #expect(plain.bytes <= 7, "at most a TLS alert, never one of our messages")

        // The Mac's side was handed the good connection and nobody else's.
        var links = stream.makeAsyncIterator()
        let mac = try #require(await links.next())
        #expect(try await mac.receive() == .working)
        #expect(accepted.count == 1)
    }

    /// Someone on the network flips one bit on its way past.
    @Test func bytesAlteredOnTheWireEndTheConnection() async throws {
        let port = SyncNetwork.LoopbackPort(), key = SyncKey.random()
        let (listener, stream) = try await listen(port, [key])
        defer { listener.stop() }
        let relay = try Relay(to: port.spot.port)
        defer { relay.stop() }
        let through = try await relay.port()
        let phone = try await SyncNetwork(loopback: port).connect(to: SyncSpot(macID: "MAC", address: "\(through)"), key: key)
        var links = stream.makeAsyncIterator()
        let mac = try #require(await links.next())
        try await mac.send(.getShow(id: "clean"))
        #expect(try await phone.receive() == .getShow(id: "clean"))
        relay.isTampering = true
        try await mac.send(.getShow(id: "altered"))
        await #expect(throws: (any Error).self) { try await phone.receive() }
    }

    @Test func keychainKeepsReplacesAndForgets() throws {
        let keychain = SyncKeychain(service: "test.\(UUID().uuidString)")
        defer { try? keychain.remove("a") }
        #expect(try keychain.key(for: "a") == nil)
        let first = SyncKey.random(), second = SyncKey.random()
        try keychain.save(first, for: "a")
        #expect(try keychain.key(for: "a") == first)
        try keychain.save(second, for: "a")
        #expect(try keychain.key(for: "a") == second)
        try keychain.remove("a")
        #expect(try keychain.key(for: "a") == nil)
    }
}

private final class Tally: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    var count: Int { lock.withLock { n } }
    func add(_ more: Int = 1) { lock.withLock { n += more } }
}

/// Knocks with settings of its own, bypassing our client code and its checks.
private enum Stranger {
    static func knock(_ port: UInt16, _ parameters: NWParameters, saying words: [UInt8] = [1]) async -> (isReady: Bool, bytes: Int) {
        let connection = NWConnection(to: .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!), using: parameters)
        let ready = Tally(), bytes = Tally(), over = Tally()
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                ready.add()
                connection.send(content: Data(words), completion: .contentProcessed { _ in })
            case .waiting, .failed, .cancelled: over.add()
            default: break
            }
        }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4_096) { data, _, _, _ in bytes.add(data?.count ?? 0); over.add() }
        connection.start(queue: .global())
        for _ in 0..<300 where over.count == 0 { try? await Task.sleep(for: .milliseconds(10)) }
        connection.stateUpdateHandler = nil
        connection.cancel()
        return (ready.count > 0, bytes.count)
    }
}

/// Plain TCP pipe that can damage what the Mac sends.
private final class Relay: @unchecked Sendable {
    private let listener: NWListener, target: NWEndpoint, queue = DispatchQueue(label: "relay")
    private let lock = NSLock()
    private var tampering = false, open: [NWConnection] = []
    var isTampering: Bool { get { lock.withLock { tampering } } set { lock.withLock { tampering = newValue } } }

    init(to port: UInt16) throws {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        listener = try NWListener(using: parameters)
        target = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!)
        listener.newConnectionHandler = { [weak self] in self?.join($0) }
        listener.start(queue: queue)
    }
    func port() async throws -> UInt16 {
        for _ in 0..<500 {
            if let port = listener.port, port.rawValue != 0 { return port.rawValue }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw TookTooLong(what: "relay")
    }
    private func join(_ phone: NWConnection) {
        let mac = NWConnection(to: target, using: .tcp)
        lock.withLock { open += [phone, mac] }
        phone.start(queue: queue); mac.start(queue: queue)
        pump(phone, mac, false); pump(mac, phone, true)
    }
    private func pump(_ from: NWConnection, _ to: NWConnection, _ mayTamper: Bool) {
        from.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, done, error in
            guard let self, var data, !data.isEmpty, error == nil else { return to.cancel() }
            if mayTamper, isTampering { data[data.count - 1] ^= 1 }
            to.send(content: data, completion: .contentProcessed { _ in })
            if done { to.cancel() } else { pump(from, to, mayTamper) }
        }
    }
    func stop() {
        listener.cancel()
        for connection in lock.withLock({ open }) { connection.cancel() }
    }
}
