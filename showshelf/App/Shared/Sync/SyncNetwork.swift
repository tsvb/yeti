import Foundation
import Network
import ShowKit

/// Bonjour and TLS with a pre-shared key. Peers without a key we issued fail the handshake, before a byte of ours is sent.
struct SyncNetwork: SyncTransport {
    static let service = "_showshelf._tcp"
    private static let queue = DispatchQueue(label: "sync.network")
    /// Tests only: connect to this port on the same machine instead of using Bonjour.
    var loopback: LoopbackPort?

    final class LoopbackPort: @unchecked Sendable {
        private let lock = NSLock()
        private var _port: UInt16 = 0, _macID = ""
        var spot: (macID: String, port: UInt16) { lock.withLock { (_macID, _port) } }
        func set(macID: String, port: UInt16) { lock.withLock { _macID = macID; _port = port } }
    }

    static func parameters(keys: [SyncKey], suites: [UInt16] = suites, version: tls_protocol_version_t = .TLSv12) -> NWParameters {
        parameters(pairs: keys.map { ($0.secret, $0.identity) }, suites: suites, version: version)
    }
    static func parameters(pairs: [(secret: [UInt8], identity: String)], suites: [UInt16] = suites, version: tls_protocol_version_t = .TLSv12) -> NWParameters {
        let tls = NWProtocolTLS.Options(), options = tls.securityProtocolOptions
        func data(_ bytes: [UInt8]) -> __DispatchData { bytes.withUnsafeBytes { DispatchData(bytes: $0) } as __DispatchData }
        for pair in pairs { sec_protocol_options_add_pre_shared_key(options, data(pair.secret), data(Array(pair.identity.utf8))) }
        // Network.framework refuses our own pre-shared keys in TLS 1.3 (tried on macOS 26: "handshake failed").
        sec_protocol_options_set_min_tls_protocol_version(options, version)
        sec_protocol_options_set_max_tls_protocol_version(options, version)
        // Each connection proves the key anew. A remembered session would let a forgotten phone straight back in, and the
        // system shares remembered sessions between all connections to the same address.
        sec_protocol_options_set_tls_resumption_enabled(options, false)
        sec_protocol_options_set_tls_tickets_enabled(options, false)
        for suite in suites { if let suite = tls_ciphersuite_t(rawValue: suite) { sec_protocol_options_append_tls_ciphersuite(options, suite) } }
        let tcp = NWProtocolTCP.Options()
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 10; tcp.keepaliveInterval = 5; tcp.keepaliveCount = 4
        tcp.connectionTimeout = 10
        let parameters = NWParameters(tls: tls, tcp: tcp)
        // Never over a phone plan or a relay.
        parameters.prohibitedInterfaceTypes = [.cellular]
        parameters.preferNoProxies = true
        return parameters
    }
    /// Both prove the key. The first (ECDHE_PSK with ChaCha20-Poly1305) also makes a throwaway key for each connection,
    /// so traffic recorded today stays closed even if the pairing key leaks later. Apple's headers have no name for it;
    /// the second is there for a system that doesn't know it.
    static let suites: [UInt16] = [0xCCAC, UInt16(TLS_PSK_WITH_AES_128_GCM_SHA256)]

    func listen(macID: String, keys: [SyncKey], accept: @escaping @Sendable (any SyncLink) -> Void,
                failed: @escaping @Sendable (SyncProblem) -> Void) throws -> any SyncListening {
        let parameters = Self.parameters(keys: keys)
        if loopback != nil { parameters.requiredInterfaceType = .loopback }
        let listener = try NWListener(using: parameters)
        // A crowd of strangers knocking must not use up the Mac.
        listener.newConnectionLimit = 32
        if loopback == nil { listener.service = NWListener.Service(name: macID, type: Self.service) }
        listener.newConnectionHandler = { [weak listener] connection in
            listener?.newConnectionLimit = 32
            let link = SyncConnection(connection)
            Task {
                guard (try? await link.open()) != nil else { return link.close() }
                accept(link)
            }
        }
        listener.stateUpdateHandler = { [loopback, weak listener] state in
            switch state {
            case .ready: if let port = listener?.port { loopback?.set(macID: macID, port: port.rawValue) }
            case .waiting(let error): failed(SyncConnection.problem(error))
            case .failed(let error): failed(SyncConnection.problem(error))
            default: break
            }
        }
        listener.start(queue: Self.queue)
        return Listening(listener)
    }

    private final class Listening: SyncListening {
        let listener: NWListener
        init(_ listener: NWListener) { self.listener = listener }
        func stop() { listener.cancel() }
    }

    func browse() -> AsyncThrowingStream<[SyncSpot], any Error> {
        AsyncThrowingStream { stream in
            if let loopback {
                let task = Task {
                    var last: UInt16 = 0
                    while !Task.isCancelled {
                        let spot = loopback.spot
                        if spot.port != last { last = spot.port; stream.yield([SyncSpot(macID: spot.macID, address: "\(spot.port)")]) }
                        try? await Task.sleep(for: .milliseconds(20))
                    }
                }
                stream.onTermination = { _ in task.cancel() }
                return
            }
            let browser = NWBrowser(for: .bonjour(type: Self.service, domain: "local."), using: NWParameters())
            browser.browseResultsChangedHandler = { results, _ in
                stream.yield(results.compactMap {
                    guard case let .service(name, _, _, _) = $0.endpoint else { return nil }
                    // Bonjour adds " (2)" when the Mac starts listening again before the old name has expired.
                    return SyncSpot(macID: String(name.prefix { $0 != " " }), address: name)
                }.sorted { $0.address > $1.address })
            }
            browser.stateUpdateHandler = { state in
                switch state {
                case .waiting(let error), .failed(let error): stream.finish(throwing: SyncConnection.problem(error))
                default: break
                }
            }
            stream.onTermination = { _ in browser.cancel() }
            browser.start(queue: Self.queue)
        }
    }

    func connect(to spot: SyncSpot, key: SyncKey) async throws -> any SyncLink {
        let endpoint: NWEndpoint = if loopback != nil {
            .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: UInt16(spot.address) ?? 0) ?? .any)
        } else {
            .service(name: spot.address, type: Self.service, domain: "local.", interface: nil)
        }
        let link = SyncConnection(NWConnection(to: endpoint, using: Self.parameters(keys: [key])))
        do { try await link.open() } catch { link.close(); throw error }
        return link
    }
}

final class SyncConnection: SyncLink {
    private let connection: NWConnection
    private static let queue = DispatchQueue(label: "sync.connection")
    init(_ connection: NWConnection) { self.connection = connection }

    static func problem(_ error: NWError) -> SyncProblem {
        switch error {
        // Closed in the middle of the handshake: the Mac app is quitting, or the Wi-Fi went. Not a verdict on the key.
        case .tls(errSSLClosedGraceful), .tls(errSSLClosedAbort), .tls(errSSLClosedNoNotify), .tls(errSSLNetworkTimeout): .dropped
        case .tls: .refused
        case .dns(let code) where code == DNSServiceErrorType(kDNSServiceErr_PolicyDenied): .notAllowed
        default: .dropped
        }
    }

    /// The cipher suite in use. nil when there is no encryption.
    var suite: UInt16? {
        (connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata)
            .map { sec_protocol_metadata_get_negotiated_tls_ciphersuite($0.securityProtocolMetadata).rawValue }
    }
    private var isKeyed: Bool { suite.map(SyncNetwork.suites.contains) ?? false }

    /// Ready means the other end proved it holds the key.
    func open() async throws {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (waiting: CheckedContinuation<Void, any Error>) in
                let once = Once(waiting) { [connection] in connection.stateUpdateHandler = nil }
                connection.stateUpdateHandler = { [self] state in
                    switch state {
                    case .ready:
                        // Only suites that prove the key are offered. Look anyway: this is the one lock on the door.
                        once.finish(isKeyed ? .success(()) : .failure(SyncProblem.refused))
                    case .waiting(let error), .failed(let error): once.finish(.failure(Self.problem(error)))
                    case .cancelled: once.finish(.failure(SyncProblem.dropped))
                    default: break
                    }
                }
                connection.start(queue: Self.queue)
                // A peer that connects and then says nothing.
                Self.queue.asyncAfter(deadline: .now() + 15) { once.finish(.failure(SyncProblem.dropped)) }
            }
        } onCancel: { close() }
    }

    /// The state handler can fire again after the first answer.
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var waiting: CheckedContinuation<Void, any Error>?
        private let after: @Sendable () -> Void
        init(_ waiting: CheckedContinuation<Void, any Error>, after: @escaping @Sendable () -> Void) { self.waiting = waiting; self.after = after }
        func finish(_ result: Result<Void, any Error>) {
            guard let waiting = lock.withLock({ defer { self.waiting = nil }; return self.waiting }) else { return }
            after()
            waiting.resume(with: result)
        }
    }

    func send(_ message: SyncMessage) async throws {
        let frame = Data(try SyncFrame.encode(message))
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            connection.send(content: frame, completion: .contentProcessed { error in
                if let error { done.resume(throwing: Self.problem(error)) } else { done.resume() }
            })
        }
    }

    func receive() async throws -> SyncMessage {
        let header = try SyncFrame.header(try await bytes(SyncFrame.headerSize))
        return try SyncFrame.decode(kind: header.kind, payload: try await bytes(header.length))
    }

    private func bytes(_ count: Int) async throws -> [UInt8] {
        var out: [UInt8] = []
        while out.count < count {
            let data = try await withCheckedThrowingContinuation { (done: CheckedContinuation<Data, any Error>) in
                connection.receive(minimumIncompleteLength: 1, maximumLength: min(count - out.count, 1 << 20)) { data, _, _, error in
                    if let data, !data.isEmpty { done.resume(returning: data) }
                    else { done.resume(throwing: error.map(Self.problem) ?? SyncProblem.dropped) }
                }
            }
            out += data
        }
        return out
    }

    func close() { connection.cancel() }
}
