import Foundation
import Observation

/// The session's jam maps, by show date, in memory only.
///
/// Each date is asked for once, when a Goose track from it starts playing.
/// Whatever comes back is the answer until relaunch: a 404, a failure and an
/// empty list all leave the date without maps, silently. No other artist's
/// show is ever asked about.
@MainActor
@Observable
final class JamMapStore {
    private var mapsByDate: [String: [JamMap]] = [:]
    @ObservationIgnored private var asked: Set<String> = []
    @ObservationIgnored private let fetch: @Sendable (String) async -> [JamMap]

    /// `fetch` is injected so the once-per-show rule is testable with no network.
    init(fetch: @escaping @Sendable (String) async -> [JamMap] = { await JamMapClient.maps(date: $0) }) {
        self.fetch = fetch
    }

    func maps(date: String) -> [JamMap] { mapsByDate[date] ?? [] }

    /// Fire-and-forget `load`, for the player's track changes.
    func trackStarted(artist: String?, slot: ShowSlot?) {
        guard let date = slot?.date, JamMatch.covers(artist: artist), !asked.contains(date) else { return }
        Task { await load(artist: artist, slot: slot) }
    }

    func load(artist: String?, slot: ShowSlot?) async {
        guard let date = slot?.date, JamMatch.covers(artist: artist),
              asked.insert(date).inserted else { return }
        let maps = await fetch(date)
        if !maps.isEmpty { mapsByDate[date] = maps }
    }
}

enum JamMapClient {
    /// Ephemeral: no cookies, credentials or cache on disk.
    private static let session = URLSession(configuration: .ephemeral)

    static func maps(date: String) async -> [JamMap] {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        guard let request = JamMapRequest.make(date: date, version: version ?? ""),
              let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return [] }
        return JamMap.maps(from: data, date: date)
    }
}
