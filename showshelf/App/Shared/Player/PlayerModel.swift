import Foundation
import Observation
import ShowKit

/// One entry in the queue. `id` is unique per entry, so a song can be queued twice.
struct QueueItem: Identifiable, Hashable, Sendable {
    let id = UUID()
    var showID: String
    var trackNumber: Int
    var title: String
    var band: String
    /// "May 8, 1977 · Barton Hall, Ithaca, NY"
    var showLine: String
    /// Resolved at load time through `PlayerModel.resolveURL`, since bookmarks go stale.
    var file: String
    /// For a song inside a longer file. nil = whole file.
    var startSeconds: Double?
    var seconds: Double?
    var runsIntoNext = false
}

/// STUB: the shape the interface builds against. The player work replaces the body, not the signatures.
@MainActor @Observable
final class PlayerModel {
    enum RepeatMode: String, CaseIterable, Sendable { case off, all, one }

    private(set) var queue: [QueueItem] = []
    private(set) var index = 0
    var current: QueueItem? { queue.indices.contains(index) ? queue[index] : nil }
    var hasNext: Bool { index < queue.count - 1 }
    var hasPrevious: Bool { index > 0 }
    private(set) var isPlaying = false
    private(set) var isLoading = false
    /// Updates about 4 times a second. Read it only in small leaf views.
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    private(set) var errorText: String?
    private(set) var signal: Signal?
    var volume: Float = 1
    var repeatMode: RepeatMode = .off
    private(set) var isShuffled = false

    struct Signal: Equatable, Sendable { var codec: String; var sampleRate: Double; var channels: Int; var bitDepth: Int? }

    /// Injected by the library: turns a stored file reference into a readable URL (with security scope held).
    @ObservationIgnored var resolveURL: (@MainActor (QueueItem) throws -> URL)?
    @ObservationIgnored var artwork: (@MainActor (String) -> Data?)?

    func play(_ items: [QueueItem], startAt: Int = 0) { queue = items; index = startAt }
    func enqueue(_ items: [QueueItem]) { queue += items }
    func playNext(_ items: [QueueItem]) { queue.insert(contentsOf: items, at: min(index + 1, queue.count)) }
    func jump(to index: Int) { self.index = index }
    func remove(at index: Int) { queue.remove(at: index) }
    func move(from source: IndexSet, to destination: Int) {}
    func clear() { queue = [] }
    func next() {}
    func previous() {}
    func togglePlayPause() { isPlaying.toggle() }
    func pause() { isPlaying = false }
    func seek(to seconds: Double) { currentTime = seconds }
    func seek(by delta: Double) {}
    func setShuffled(_ on: Bool) { isShuffled = on }
    /// Scene phase hooks (iOS): the 4 Hz tick is off in the background.
    func didEnterBackground() {}
    func willEnterForeground() {}
}
