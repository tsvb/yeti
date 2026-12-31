import Foundation
import ShowKit

/// Why a lookup did not happen, in words for the listener.
enum LookupFailure: Error, Hashable, Sendable {
    case noConnection, allowanceUsed, notUnlocked, unavailable
    /// The service asked for a pause of this many seconds.
    case busy(TimeInterval)
    /// This one show could not be read; others may.
    case refused

    var text: String {
        switch self {
        case .noConnection: String(localized: "The lookup couldn’t be reached. Check your connection and try again.")
        case .allowanceUsed: String(localized: "You’ve used this month’s lookups. You can look up more next month.")
        case .notUnlocked: String(localized: "The lookup couldn’t confirm your purchase. In Settings, choose Restore Purchase, then try again.")
        case .unavailable: String(localized: "The lookup isn’t available right now. Try again later.")
        case .busy: String(localized: "The lookup is busy right now. Try again later.")
        case .refused: String(localized: "This show couldn’t be looked up.")
        }
    }
}

/// The way to the online lookup. A value, so tests and the demo never touch the network.
struct LookupService: Sendable {
    /// The request, and Apple's signed proof of the purchase.
    var send: @Sendable (LookupRequest, String) async throws -> LookupReply
}

extension LookupService {
    /// docs/LOOKUP.md has the contract.
    static func online(_ address: URL, configuration: URLSessionConfiguration = .ephemeral) -> LookupService {
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 120
        // Otherwise the system adds the device's system version and languages by itself.
        configuration.httpAdditionalHeaders = ["User-Agent": "App/1", "Accept-Language": "en"]
        let session = URLSession(configuration: configuration, delegate: StayPut(), delegateQueue: nil)
        let url = address.appendingPathComponent("v1/read")
        return LookupService { question, proof in
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(proof)", forHTTPHeaderField: "Authorization")
            request.httpBody = try JSONEncoder().encode(question)
            let data: Data, response: URLResponse
            do { (data, response) = try await session.data(for: request) } catch {
                if error is CancellationError || (error as? URLError)?.code == .cancelled { throw CancellationError() }
                throw LookupFailure.noConnection
            }
            guard let response = response as? HTTPURLResponse else { throw LookupFailure.unavailable }
            if response.statusCode == 200 {
                guard let reply = try? JSONDecoder().decode(LookupReply.self, from: data), reply.version == 1 else { throw LookupFailure.refused }
                return reply
            }
            throw failure(response.statusCode, data, retryAfter: response.value(forHTTPHeaderField: "Retry-After"))
        }
    }

    static func failure(_ status: Int, _ body: Data, retryAfter: String?, now: Date = .now) -> LookupFailure {
        struct Problem: Decodable { var error: String }
        switch (status, (try? JSONDecoder().decode(Problem.self, from: body))?.error) {
        case (400, _), (413, _): return .refused
        case (401, _): return .notUnlocked
        case (429, "allowanceUsed"): return .allowanceUsed
        case (429, _): return .busy(pause(retryAfter, now: now))
        default: return .unavailable
        }
    }

    /// Seconds, or a date.
    static func pause(_ text: String?, now: Date) -> TimeInterval {
        guard let text = text?.trimmingCharacters(in: .whitespaces) else { return 5 }
        if let seconds = TimeInterval(text), seconds.isFinite { return max(0, seconds) }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "GMT")
        format.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return format.date(from: text).map { max(0, $0.timeIntervalSince(now)) } ?? 5
    }
}

/// The listener agreed to one address. A redirect would take their file names and proof of purchase to another.
private final class StayPut: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) { completionHandler(nil) }
}
