import AVFoundation
import Foundation
import Observation
import ShowKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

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

/// The queue and transport. The sound itself is `GaplessEngine`'s; this decides what plays and tells the system.
@MainActor @Observable
final class PlayerModel {
    enum RepeatMode: String, CaseIterable, Sendable { case off, all, one }
    struct Signal: Equatable, Sendable { var codec: String; var sampleRate: Double; var channels: Int; var bitDepth: Int? }

    // MARK: - What the interface reads

    private var order = PlayQueue()
    var queue: [QueueItem] { order.items }
    var index: Int { order.index }
    var current: QueueItem? { order.current }
    var hasNext: Bool { order.hasNext }
    var hasPrevious: Bool { order.hasPrevious }
    var isShuffled: Bool { order.isShuffled }
    /// What the listener asked for. During a short wait for the disk this stays true and `isLoading` is set.
    private(set) var isPlaying = false
    private(set) var isLoading = false
    /// Updates about 4 times a second. Read it only in small leaf views.
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    private(set) var errorText: String?
    private(set) var signal: Signal?
    var volume: Float {
        didSet {
            engine.setVolume(volume)
            UserDefaults.standard.set(volume, forKey: Self.volumeKey)
        }
    }
    var repeatMode: RepeatMode = .off {
        didSet {
            guard repeatMode != order.repeatMode else { return }
            order.repeatMode = repeatMode
            queueChanged()
        }
    }

    /// Injected by the library: turns a stored file reference into a readable URL (with security scope held).
    @ObservationIgnored var resolveURL: (@MainActor (QueueItem) throws -> URL)?
    /// Cover art for a show id. May take its time: it reads from the listener's drive.
    @ObservationIgnored var artwork: (@MainActor (String) async -> Data?)? { didSet { refreshArtwork() } }

    // MARK: - Internals

    private static let volumeKey = "playerVolume"
    /// Enough songs that even a run of very short ones is decoded in time.
    private static let lookAhead = 6

    @ObservationIgnored let engine: GaplessEngine
    @ObservationIgnored private let store: PlaybackStateStore
    @ObservationIgnored private let system: SystemPlayback?
    /// Rises with every load, so news about an earlier one is ignored.
    @ObservationIgnored private var generation = 0
    /// False while a restored queue waits for its first play.
    @ObservationIgnored private var isLoaded = false
    /// The last song has played out; the next thing queued starts at once.
    @ObservationIgnored private var hasEnded = false
    /// Where a queue that isn't loaded yet will start.
    @ObservationIgnored private var resumePosition: Double?
    @ObservationIgnored private var sample = (position: 0.0, at: ProcessInfo.processInfo.systemUptime)
    @ObservationIgnored private var savedPosition = 0.0
    @ObservationIgnored private var skipsInARow = 0
    @ObservationIgnored private var skipNotice: String?
    /// Set only between a call or Siri pausing us and that ending, so that we never restart what the listener paused.
    @ObservationIgnored private var pausedByInterruption = false
    @ObservationIgnored private var artworkTask: Task<Void, Never>?
    @ObservationIgnored private var artworkShow: String?
    @ObservationIgnored private var hasArtwork = false
    @ObservationIgnored private var refusedAt: TimeInterval?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []

    init(engine: GaplessEngine = GaplessEngine(), store: PlaybackStateStore = .standard, usesSystemControls: Bool = true) {
        self.engine = engine
        self.store = store
        system = usesSystemControls ? SystemPlayback() : nil
        volume = UserDefaults.standard.object(forKey: Self.volumeKey) as? Float ?? 1
        engine.setVolume(volume)
        engine.onEvent = { [weak self] generation, event in
            // The main queue, not a Task: events must arrive in the order they were sent.
            DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.handle(event, generation) } }
        }
        restore()
        system?.connect(to: self)
        observeSystem()
    }

    // MARK: - Queue

    func play(_ items: [QueueItem], startAt: Int = 0) {
        guard !items.isEmpty else { return }
        order.replace(items, startAt: startAt)
        load(playing: true)
    }

    /// Returns true when what is playing was left alone (worth a "Added" note); false when it started playing.
    @discardableResult
    func enqueue(_ items: [QueueItem]) -> Bool {
        guard !items.isEmpty else { return false }
        let startHere = current == nil || hasEnded, firstNew = queue.count
        order.append(items)
        if startHere {
            order.jump(to: firstNew)
            load(playing: true)
            return false
        }
        queueChanged()
        return true
    }

    @discardableResult
    func playNext(_ items: [QueueItem]) -> Bool {
        guard current != nil, !hasEnded, !items.isEmpty else { return enqueue(items) }
        order.insertNext(items)
        queueChanged()
        return true
    }

    func jump(to index: Int) {
        guard queue.indices.contains(index) else { return }
        if index == self.index, isLoaded, !hasEnded {
            if !isPlaying { resume() }
            return
        }
        order.jump(to: index)
        load(playing: true)
    }

    /// Playback goes on untouched unless the playing song itself is removed; then whatever takes its place starts.
    func remove(at index: Int) {
        let removedCurrent = order.remove(at: index)
        if queue.isEmpty { return clear() }
        if removedCurrent { load(playing: isPlaying) } else { queueChanged() }
    }

    func move(from source: IndexSet, to destination: Int) {
        order.move(from: source, to: destination)
        queueChanged()
    }

    func clear() {
        order.clear()
        generation += 1
        engine.stop()
        reset()
        isPlaying = false
        isLoading = false
        isLoaded = false
        refreshArtwork()
        pushNowPlaying()
        save()
    }

    func setShuffled(_ on: Bool) {
        order.setShuffled(on)
        queueChanged()
    }

    // MARK: - Transport

    func next() {
        guard let n = order.next(after: index) else { return }
        order.jump(to: n)
        load(playing: true)
    }

    /// A few seconds in, "previous" means "from the top", as on every music player.
    func previous() {
        if livePosition > 3, !hasEnded { return seek(to: 0) }
        guard let n = order.previous(before: index) else { return seek(to: 0) }
        order.jump(to: n)
        load(playing: true)
    }

    func togglePlayPause() { isPlaying ? pause() : resume() }

    func resume() {
        guard current != nil, !isPlaying else { return }
        guard isLoaded, !hasEnded else { return load(at: hasEnded ? 0 : resumePosition ?? 0, playing: true) }
        errorText = nil
        pausedByInterruption = false
        sample = (currentTime, ProcessInfo.processInfo.systemUptime)
        isPlaying = true
        engine.play()
        pushNowPlaying()
    }

    func pause() {
        guard isPlaying else { return }
        currentTime = livePosition
        isPlaying = false
        isLoading = false
        engine.pause()
        pushNowPlaying()
        save()
    }

    func seek(to seconds: Double) {
        guard current != nil else { return }
        let target = duration > 0 ? min(max(seconds, 0), duration) : max(seconds, 0)
        guard isLoaded else {
            resumePosition = target
            currentTime = target
            pushNowPlaying()
            return save()
        }
        load(at: target, playing: isPlaying)
    }

    func seek(by delta: Double) {
        guard duration > 0 else { return }
        seek(to: livePosition + delta)
    }

    // MARK: - Foreground and background

    /// Scene phase hooks (iOS). In the background nothing on screen needs the 4 Hz position; one a minute keeps the
    /// saved place current, and the lock screen works the time out by itself.
    func didEnterBackground() {
        engine.setTicking(.background)
        save()
    }

    func willEnterForeground() { engine.setTicking(.onScreen) }

    // MARK: - Engine

    private func load(at position: Double = 0, playing: Bool) {
        guard let item = current else { return }
        generation += 1
        let isSameSong = isLoaded && loadedID == item.id
        let known = isSameSong ? duration : item.seconds ?? 0
        let oldSignal = isSameSong ? signal : nil
        reset()
        loadedID = item.id
        isLoaded = true
        currentTime = position
        duration = known
        signal = oldSignal
        sample = (position, ProcessInfo.processInfo.systemUptime)
        isPlaying = playing
        let coming = upcoming()
        engine.load(engineTrack(item), at: position, upcoming: coming.tracks, isAll: coming.isAll, generation: generation, playing: playing)
        if !isSameSong { refreshArtwork() }
        pushNowPlaying()
        save()
    }

    @ObservationIgnored private var loadedID: UUID?

    private func reset() {
        currentTime = 0
        duration = 0
        signal = nil
        errorText = nil
        skipNotice = nil
        skipsInARow = 0
        hasEnded = false
        resumePosition = nil
        pausedByInterruption = false
        loadedID = nil
    }

    private func engineTrack(_ item: QueueItem) -> EngineTrack {
        var track = EngineTrack(id: item.id, start: item.startSeconds, seconds: item.seconds)
        do {
            track.url = try resolveURL?(item) ?? URL(filePath: item.file)
        } catch {
            track.problem = .missingFolder
        }
        return track
    }

    private func upcoming() -> (tracks: [EngineTrack], isAll: Bool) {
        let next = order.upcoming(Self.lookAhead)
        return (next.items.map(engineTrack), next.isAll)
    }

    private func queueChanged() {
        if isLoaded, !hasEnded {
            let coming = upcoming()
            engine.setUpcoming(coming.tracks, isAll: coming.isAll, generation: generation)
        }
        pushNowPlaying()
        save()
    }

    /// Moves the cursor to the entry the engine reports, preferring the nearest one ahead.
    private func follow(_ id: UUID) -> Bool {
        if current?.id == id { return true }
        guard let at = queue.firstIndex(where: { $0.id == id }) else { return false }
        order.jump(to: at)
        loadedID = id
        refreshArtwork()
        return true
    }

    private func handle(_ event: GaplessEngine.Event, _ from: Int) {
        guard from == generation else { return }
        switch event {
        case .began(let id, let start, let length, let format):
            // Removed from the queue in the instant it began: play what the queue says instead.
            guard follow(id) else { return load(playing: isPlaying) }
            errorText = skipNotice
            skipNotice = nil
            skipsInARow = 0
            duration = length
            signal = format
            currentTime = start
            sample = (start, ProcessInfo.processInfo.systemUptime)
            queueChanged()
        case .position(let id, let seconds):
            guard id == current?.id else { return }
            if currentTime != seconds { currentTime = seconds }
            sample = (seconds, ProcessInfo.processInfo.systemUptime)
            if abs(seconds - savedPosition) >= 5 { save() }
        case .waiting(let value):
            isLoading = value
            sample = (currentTime, ProcessInfo.processInfo.systemUptime)
            pushNowPlaying()
        case .skipped(let id, let problem):
            guard follow(id) else { return load(playing: isPlaying) }
            skipsInARow += 1
            say(problem)
            if skipsInARow >= (repeatMode == .one ? 1 : queue.count) {
                engine.stop()
                stopped()
                isLoaded = false
            } else {
                queueChanged()
            }
        case .blocked(let id, let problem):
            guard follow(id) else { return load(playing: isPlaying) }
            say(problem)
            isLoaded = false
            resumePosition = nil
            stopped()
        case .finished:
            // Songs added in the last instant, after the engine had already run out.
            if let n = order.next(after: index), repeatMode != .one {
                order.jump(to: n)
                return load(playing: true)
            }
            hasEnded = true
            currentTime = duration
            stopped()
        case .refused(let words):
            errorText = words
            refusedAt = isPlaying ? ProcessInfo.processInfo.systemUptime : nil
            stopped()
        case .outputLost:
            stopped()
        }
    }

    private func say(_ problem: PlaybackProblem) {
        guard let title = current?.title else { return }
        skipNotice = "Couldn't play “\(title)”: \(problem.words)"
        errorText = skipNotice
    }

    /// Playback came to rest without the listener asking.
    private func stopped() {
        isPlaying = false
        isLoading = false
        pushNowPlaying()
        save()
    }

    /// Where playback is now, worked out from the last report: in the background those are a minute apart.
    private var livePosition: Double {
        guard isPlaying, !isLoading else { return currentTime }
        let now = sample.position + ProcessInfo.processInfo.systemUptime - sample.at
        return duration > 0 ? min(now, duration) : now
    }

    // MARK: - Memory

    private func restore() {
        guard let saved = store.load(), !saved.items.isEmpty else { return }
        order.restore(saved.items.map(\.queueItem), index: saved.index, unshuffled: saved.unshuffled)
        // The rules first: `repeatMode` would otherwise save a half-restored queue.
        order.repeatMode = RepeatMode(rawValue: saved.repeatMode) ?? .off
        repeatMode = order.repeatMode
        duration = current?.seconds ?? 0
        if saved.position > 1, duration == 0 || saved.position < duration - 1 {
            resumePosition = saved.position
            currentTime = saved.position
            savedPosition = saved.position
        }
        pushNowPlaying()
    }

    private func save() {
        guard !queue.isEmpty else { return store.clear() }
        let position = hasEnded ? 0 : livePosition
        savedPosition = position
        store.save(PersistedPlayback(items: queue.map(PersistedPlayback.Item.init), index: index, position: position,
                                     repeatMode: repeatMode.rawValue, unshuffled: order.unshuffledPositions))
    }

    // MARK: - System

    /// Also for the library to call once it has loaded, so that a restored queue has its cover before it plays.
    func refreshArtwork() {
        guard let system else { return }
        let id = current?.showID
        // The songs of one show share a cover, so look only until it is found.
        if id == artworkShow, hasArtwork { return }
        artworkTask?.cancel()
        if id != artworkShow { system.setArtwork(nil) }
        (artworkShow, hasArtwork) = (id, false)
        guard let id, let artwork else { return }
        artworkTask = Task { [weak self] in
            let data = await artwork(id)
            guard let self, !Task.isCancelled, artworkShow == id, data != nil else { return }
            hasArtwork = true
            system.setArtwork(data)
            pushNowPlaying()
        }
    }

    private func pushNowPlaying() {
        system?.show(current, index: index, count: queue.count, duration: duration, elapsed: livePosition,
                     isPlaying: isPlaying, isMoving: isPlaying && !isLoading, hasNext: hasNext)
    }

    private func observe(_ name: Notification.Name, in center: NotificationCenter = .default,
                         _ act: @escaping @MainActor @Sendable (PlayerModel) -> Void) {
        observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { act(self) } }
        })
    }

    private func observeSystem() {
        guard system != nil else { return }
        #if os(macOS)
        observe(NSApplication.willTerminateNotification) { $0.save() }
        // Waking a laptop shouldn't start music in the room; the place is kept.
        observe(NSWorkspace.willSleepNotification, in: NSWorkspace.shared.notificationCenter) { $0.pause() }
        #else
        observe(UIApplication.willTerminateNotification) { $0.save() }
        observe(AVAudioSession.mediaServicesWereResetNotification) { $0.engine.rebuild() }
        observers.append(NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            guard raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            MainActor.assumeIsolated { self?.pause() }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = AVAudioSession.InterruptionOptions(
                rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated {
                switch type {
                case .began: self?.interruptionBegan()
                case .ended: self?.interruptionEnded(shouldResume: options.contains(.shouldResume))
                default: break
                }
            }
        })
        #endif
    }

    /// A call, Siri or another app took the sound.
    func interruptionBegan() {
        // The engine may have been refused the output a moment before this notice arrived; that still counts as playing.
        let refusedJustNow = refusedAt.map { ProcessInfo.processInfo.systemUptime - $0 < 2 } ?? false
        guard isPlaying || refusedJustNow else { return }
        pause()
        errorText = nil
        pausedByInterruption = true
    }

    /// `shouldResume` alone says nothing about us: only what the interruption itself paused may start again.
    func interruptionEnded(shouldResume: Bool) {
        let ours = pausedByInterruption
        pausedByInterruption = false
        if ours, shouldResume { resume() }
    }
}
