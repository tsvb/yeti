import Foundation
import Network
import Testing
@testable import ShowShelf

/// Temporary: which pre-shared-key suites does this system negotiate?
@Test func probeSuites() async throws {
    let key = SyncKey.random()
    for (suite, version) in [(UInt16(0x00A8), tls_protocol_version_t.TLSv12), (0x00A9, .TLSv12), (0xCCAC, .TLSv12), (0xC035, .TLSv12), (0x1301, .TLSv13)] {
        let listener = try NWListener(using: SyncNetwork.parameters(keys: [key], suites: [suite], version: version))
        listener.newConnectionHandler = { c in c.start(queue: .global()); c.receive(minimumIncompleteLength: 1, maximumLength: 10) { _, _, _, _ in _ = c } }
        listener.start(queue: .global())
        for _ in 0..<300 where (listener.port?.rawValue ?? 0) == 0 { try await Task.sleep(for: .milliseconds(10)) }
        let c = NWConnection(to: .hostPort(host: "127.0.0.1", port: listener.port!), using: SyncNetwork.parameters(keys: [key], suites: [suite], version: version))
        c.start(queue: .global())
        var end = "timeout"
        for _ in 0..<300 {
            if case .ready = c.state {
                let meta = c.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata
                end = "ready " + (meta.map { String(sec_protocol_metadata_get_negotiated_tls_ciphersuite($0.securityProtocolMetadata).rawValue, radix: 16) } ?? "?")
                break
            }
            if case .waiting(let e) = c.state { end = "waiting \(e)"; break }
            if case .failed(let e) = c.state { end = "failed \(e)"; break }
            try await Task.sleep(for: .milliseconds(10))
        }
        print("MEASURE: PROBE", String(suite, radix: 16), version.rawValue, end)
        c.cancel(); listener.cancel()
    }
}
