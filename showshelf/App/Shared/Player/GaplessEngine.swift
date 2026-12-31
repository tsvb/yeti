import AVFoundation
#if os(macOS)
import CoreAudio
#endif

/// Plays songs back to back with no join to hear. One `AVAudioPlayerNode` is fed a single unbroken stream of buffers
/// that `DecodeRun` prepares ahead of time, so moving from song to song is only bookkeeping: the audio never stops.
///
/// All state lives on `queue`. Calls return at once and are carried out in order; news comes back through `onEvent`.
final class GaplessEngine: @unchecked Sendable {
    enum Mode: Sendable {
        case live
        /// Renders on demand through the same graph, for tests.
        case offline
    }

    enum Event: Sendable {
        /// This song is now the one being heard, from `at` seconds in.
        case began(UUID, at: Double, duration: Double, signal: PlayerModel.Signal)
        case position(UUID, Double)
        /// Playback is wanted but there is nothing to play yet.
        case waiting(Bool)
        /// This song can't be played; the engine has gone on to the next.
        case skipped(UUID, PlaybackProblem)
        /// Its drive or folder is gone, so the ones after it would fail too: playback stopped here.
        case blocked(UUID, PlaybackProblem)
        case finished
        /// The system won't let us play right now.
        case refused(String)
        /// The headphones or speaker in use went away (Mac).
        case outputLost
    }

    /// How often `position` is sent while playing.
    enum Ticking: Double, Sendable { case onScreen = 0.25, background = 60 }

    /// Buffers handed to the node. Few enough that the queue can change late, many enough to ride out a busy moment.
    private static let scheduleAhead = 3.0
    /// The next song's first buffer goes to the node this long before the join, at the earliest.
    private static let joinWindow = 1.0
    /// Decoded audio kept ready, enough for an external drive to spin up.
    private static let decodeAhead = 15.0
    private static let startWith = 0.3
    private static let fadeSeconds = 0.005

    /// Set once, before the first call.
    var onEvent: (@Sendable (_ generation: Int, Event) -> Void)?

    private let mode: Mode
    private let queue = DispatchQueue(label: "player", qos: .userInitiated)

    // Graph
    private var engine = AVAudioEngine()
    private var node = AVAudioPlayerNode()
    private var connected: AVAudioFormat?
    private var volume: Float = 1
    private var configObserver: (any NSObjectProtocol)?
    private var startAttempts = 0
    #if os(macOS)
    private var device = OutputDevice.current
    #endif

    // What to play
    private var generation = 0
    private var wantsPlay = false
    private var plan: [PlannedTrack] = []
    private var nextSerial = 0
    private var isWholePlan = true
    private var planVersion = 0
    private var run: DecodeRun?
    private var runState = DecodeRun.State.ended
    private var isDecoding = false
    private var isFinished = false

    // What is ready
    private var ready: [Chunk] = []
    private var scheduled: [Chunk] = []
    /// Bumped whenever the node is stopped, so late callbacks from before are ignored.
    private var epoch = 0
    private var isNodeActive = false
    /// Timeline frame at the node's sample 0, and the last playhead we read.
    private var base: Int64 = 0
    private var playhead: Int64 = 0
    private var announced: Chunk.Song?
    private var isWaiting = false

    /// The node is being eased to silence before it is stopped.
    private struct Fade { var id: Int; var resumeAt: Int64; var discard: Bool; var frames: Int64; var rendered: Int64 = 0 }
    private var fade: Fade?
    private var fadeCount = 0

    private var timer: (any DispatchSourceTimer)?
    private var ticking = Ticking.onScreen

    init(mode: Mode = .live) { self.mode = mode }

    deinit {
        timer?.cancel()
        if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
    }

    // MARK: - Commands

    /// Drops everything and starts over at `track`. `generation` comes back with every event that follows.
    func load(_ track: EngineTrack, at seconds: Double, upcoming: [EngineTrack], isAll: Bool, generation: Int, playing: Bool) {
        queue.async { [self] in
            self.generation = generation
            wantsPlay = playing
            isFinished = false
            announced = nil
            startAttempts = 0
            plan = ([track] + upcoming).map(number)
            isWholePlan = isAll
            let run = DecodeRun(plan, isWholePlan: isAll, startOffset: seconds)
            self.run = run
            (runState, isDecoding) = (.more, false)
            ready = []
            halt(discard: true)
            playhead = 0
            pump()
        }
    }

    /// Replaces what follows the song now playing. Songs already waiting in the right order are left untouched.
    func setUpcoming(_ tracks: [EngineTrack], isAll: Bool, generation: Int) {
        queue.async { [self] in
            guard generation == self.generation, let run, !isFinished else { return }
            var wanted = tracks
            let now = plan.firstIndex { $0.serial == announced?.serial } ?? 0
            guard plan.indices.contains(now) else { return }
            let coming = plan[(now + 1)...]
            let same = zip(coming, wanted).prefix { $0.track == $1 }.count
            if same == coming.count, same == wanted.count, isAll == isWholePlan { return }
            let keep = plan[now + same].serial
            wanted.removeFirst(same)
            let new = wanted.map(number)
            plan = Array(plan[...(now + same)]) + new
            isWholePlan = isAll
            ready.removeAll { !isPlanned($0) }
            if scheduled.contains(where: { !isPlanned($0) }) { halt(discard: false) }
            // Until the decoder answers we can't know whether the end is still the end.
            planVersion += 1
            runState = .more
            run.queue.async { [self] in
                let redoneFrom = run.replan(after: keep, with: new, isWholePlan: isAll)
                queue.async { [self] in
                    guard run === self.run else { return }
                    if let redoneFrom {
                        ready.removeAll { $0.song.serial == keep && $0.buffer != nil && $0.start >= redoneFrom }
                    }
                    runState = .more
                    pump()
                }
            }
        }
    }

    func play() {
        queue.async { [self] in
            guard run != nil, !isFinished else { return }
            wantsPlay = true
            startAttempts = 0
            pump()
        }
    }

    func pause() {
        queue.async { [self] in
            wantsPlay = false
            setWaiting(false)
            halt(discard: false)
        }
    }

    func stop() {
        queue.async { [self] in
            wantsPlay = false
            run = nil
            plan = []; ready = []
            announced = nil
            halt(discard: true)
        }
    }

    /// The listener's volume, 0...1.
    func setVolume(_ value: Float) {
        queue.async { [self] in
            volume = min(max(value, 0), 1)
            if connected != nil { engine.mainMixerNode.outputVolume = volume }
        }
    }

    func setTicking(_ value: Ticking) {
        queue.async { [self] in
            guard ticking != value else { return }
            ticking = value
            stopTimer()
            if isNodeActive { startTimer() }
            sendPosition()
        }
    }

    /// iOS threw away every audio object ("media services were reset"): build new ones and carry on from here.
    func rebuild() {
        queue.async { [self] in
            readPlayhead()
            dropNode()
            engine = AVAudioEngine()
            node = AVAudioPlayerNode()
            connected = nil
            pump()
        }
    }

    // MARK: - Feeding

    private func number(_ track: EngineTrack) -> PlannedTrack {
        nextSerial += 1
        return PlannedTrack(serial: nextSerial, track: track)
    }

    private func isPlanned(_ chunk: Chunk) -> Bool { plan.contains { $0.serial == chunk.song.serial } }

    private var rate: Double { (ready.first { $0.buffer != nil } ?? scheduled.first)?.buffer?.format.sampleRate ?? connected?.sampleRate ?? 44_100 }
    private func seconds(_ chunks: [Chunk]) -> Double { Double(chunks.reduce(0) { $0 + $1.frames }) / rate }

    /// The one place that moves things along; safe to call at any time.
    private func pump() {
        if let run, !isDecoding, runState == .more, seconds(scheduled) + seconds(ready) < Self.decodeAhead {
            isDecoding = true
            let version = planVersion
            run.queue.async { [self] in
                let made = run.produce()
                queue.async { [self] in
                    guard run === self.run else { return }
                    isDecoding = false
                    receive(made.chunks)
                    // A new plan may have arrived while this was being made; then the answer is out of date.
                    if version == planVersion { runState = made.state }
                    pump()
                }
            }
        }
        guard fade == nil else { return }
        if isNodeActive { schedule() } else { start() }
    }

    private func receive(_ chunks: [Chunk]) {
        for chunk in chunks where isPlanned(chunk) {
            guard chunk.buffer != nil else { ready.append(chunk); continue }
            // After a late queue change the decoder makes the last few frames of the current song again.
            let have = (ready.last ?? scheduled.last { isPlanned($0) })?.end ?? chunk.start
            if chunk.start >= have { ready.append(chunk) } else if let rest = chunk.tail(from: have) { ready.append(rest) }
        }
    }

    private func start() {
        guard wantsPlay, !isFinished, run != nil else { return }
        ready.removeAll { $0.buffer != nil && $0.end <= playhead }
        passProblems()
        guard wantsPlay else { return }
        guard let first = ready.first, let format = first.buffer?.format else {
            if runState == .ended, ready.isEmpty { finish() } else { setWaiting(true) }
            return
        }
        guard runState != .more || seconds(ready) >= Self.startWith else { return setWaiting(true) }
        guard connect(format), startEngine() else { return retryStart() }
        startAttempts = 0

        let from = max(playhead, first.start)
        let isMidSong = from > first.song.firstFrame || first.song.offset > 0
        if isMidSong, let eased = first.tail(from: from, fadeIn: Int(format.sampleRate * Self.fadeSeconds)) { ready[0] = eased }
        base = ready[0].start
        playhead = base
        epoch += 1
        isNodeActive = true
        schedule()
        node.play()
        setWaiting(false)
        announce(first.song)
        startTimer()
        sendPosition()
    }

    private func schedule() {
        while let next = ready.first, seconds(scheduled) < Self.scheduleAhead {
            if let last = scheduled.last, last.song.serial != next.song.serial, seconds(scheduled) > Self.joinWindow { return }
            guard let buffer = next.buffer else {
                // Word of an unplayable song waits its turn, then is told in `advance`.
                if scheduled.isEmpty { passProblems(); continue }
                guard let after = ready.firstIndex(where: { $0.buffer != nil }), seconds(scheduled) <= Self.joinWindow else { return }
                scheduled += ready[..<after]
                ready.removeFirst(after)
                continue
            }
            ready.removeFirst()
            scheduled.append(next)
            let epoch = epoch, end = next.end
            node.scheduleBuffer(buffer, completionCallbackType: .dataRendered) { [weak self] _ in
                guard let self else { return }
                self.queue.async { self.rendered(upTo: end, epoch: epoch) }
            }
        }
    }

    private func rendered(upTo end: Int64, epoch: Int) {
        // When the system stops the engine under us the node "completes" everything it held; none of that was heard.
        guard epoch == self.epoch, isNodeActive, fade == nil, engine.isRunning else { return }
        playhead = max(playhead, end)
        // One at a time and in order: the node's callbacks can come late or swapped, and then a very short song may be over
        // by the time we hear of the one before it. It still has to be told.
        while let first = scheduled.first, first.buffer == nil || first.end <= end {
            scheduled.removeFirst()
            if first.buffer == nil { report(first) } else { announce(first.song) }
        }
        if let song = scheduled.first?.song {
            announce(song)
        } else {
            // Nothing left on the node: either the end, or the decoder fell behind and we start again when it has more.
            dropNode()
            passProblems()
        }
        pump()
    }

    private func passProblems() {
        while wantsPlay, let first = ready.first, first.buffer == nil { ready.removeFirst(); report(first) }
    }

    private func report(_ chunk: Chunk) {
        guard let problem = chunk.problem else { return }
        plan.removeAll { $0.serial < chunk.song.serial }
        announced = chunk.song
        if problem == .missingFolder {
            wantsPlay = false
            setWaiting(false)
            halt(discard: true)
            run = nil
            ready = []
            send(.blocked(chunk.song.id, problem))
        } else {
            send(.skipped(chunk.song.id, problem))
        }
    }

    private func announce(_ song: Chunk.Song) {
        guard announced?.serial != song.serial else { return }
        announced = song
        plan.removeAll { $0.serial < song.serial }
        let generation = generation
        afterLatency { [self] in
            guard generation == self.generation else { return }
            send(.began(song.id, at: song.offset, duration: song.duration, signal: song.signal))
        }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        wantsPlay = false
        setWaiting(false)
        let generation = generation
        afterLatency { [self] in
            guard generation == self.generation else { return }
            if !isNodeActive, mode == .live { engine.pause() }
            send(.finished)
        }
    }

    // MARK: - Stopping

    /// Eases to silence, then stops the node. `discard`: what it held is no longer wanted; otherwise playback can go on
    /// later from exactly where it began to fade.
    private func halt(discard: Bool) {
        if fade != nil {
            if discard { fade?.discard = true }
            return
        }
        guard isNodeActive else {
            if discard { scheduled = [] }
            return
        }
        readPlayhead()
        sendPosition()
        // Far enough ahead that the output can't have reached it yet.
        let from = playhead + max(3 * outputQuantum, Int64(rate * 0.01)), length = Int64(rate * Self.fadeSeconds)
        let resumeAt = min(from + length, scheduled.last { isPlanned($0) }?.end ?? playhead)
        scheduled = scheduled.compactMap { easeOut($0, from: from, length: length, keepingFrom: resumeAt) }
        fadeCount += 1
        let id = fadeCount
        fade = Fade(id: id, resumeAt: resumeAt, discard: discard, frames: from + length - playhead)
        if mode == .live {
            let wait = Double(from + length + 2 * outputQuantum - playhead) / rate
            queue.asyncAfter(deadline: .now() + wait) { [self] in if fade?.id == id { endFade() } }
        }
    }

    /// Eases the chunk to silence inside the very buffer the node is about to play. That makes the fade exact and always
    /// the same, where the mixer's own easing of volume changes comes and goes. Returns an untouched copy of what
    /// follows the fade, for going on later.
    private func easeOut(_ chunk: Chunk, from: Int64, length: Int64, keepingFrom resumeAt: Int64) -> Chunk? {
        // The node is stopped long before the end of this stretch.
        let until = from + length + Int64(rate / 2)
        guard let data = chunk.buffer?.floatChannelData, let channels = chunk.buffer?.format.channelCount,
              chunk.end > from, chunk.start < until else { return chunk }
        let rest = chunk.tail(from: resumeAt)
        for frame in max(from, chunk.start)..<min(until, chunk.end) {
            let gain = max(0, 1 - Float(frame - from) / Float(length))
            for channel in 0..<Int(channels) { data[channel][Int(frame - chunk.start)] *= gain }
        }
        return rest
    }

    private func endFade() {
        guard let done = fade else { return }
        dropNode(keep: !done.discard, from: done.resumeAt)
        if !wantsPlay, mode == .live { engine.pause() }
        pump()
    }

    /// Stops the node at once and takes back what it had not played yet.
    private func dropNode(keep: Bool = true, from: Int64? = nil) {
        let isDiscarding = !keep || fade?.discard == true
        epoch += 1
        if connected != nil { node.stop() }
        isNodeActive = false
        fade = nil
        stopTimer()
        if isDiscarding {
            playhead = 0
        } else {
            if let from { playhead = from }
            ready = (scheduled + ready).filter { isPlanned($0) && ($0.buffer == nil || $0.end > playhead) }
        }
        scheduled = []
    }

    // MARK: - Graph

    private func connect(_ format: AVAudioFormat) -> Bool {
        if connected == format { return true }
        if engine.isRunning { engine.stop() }
        switch mode {
        case .live:
            // The session comes first: asking for the output node starts the audio hardware, and on iOS that must not
            // happen before the app has said what kind of sound it plays.
            guard activateSession(for: format) else { return false }
            // With no output device even asking for the mixer can raise an exception.
            guard engine.outputNode.outputFormat(forBus: 0).sampleRate > 0 else { return false }
            watchConfiguration()
        case .offline:
            do { try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096) } catch { return false }
        }
        if node.engine == nil { engine.attach(node) }
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = volume
        connected = format
        return true
    }

    private func activateSession(for format: AVAudioFormat) -> Bool {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, policy: .longFormAudio)
            try? session.setPreferredSampleRate(format.sampleRate)
            try session.setActive(true)
        } catch {
            return false
        }
        #endif
        return true
    }

    private func startEngine() -> Bool {
        if engine.isRunning { return true }
        // Again here, because an interruption ends the session while the graph stays connected.
        if mode == .live, let connected, !activateSession(for: connected) { return false }
        do {
            engine.prepare()
            try engine.start()
            return engine.isRunning
        } catch {
            return false
        }
    }

    /// Right after a device change the new one may need a moment.
    private func retryStart() {
        startAttempts += 1
        guard startAttempts < 4 else {
            wantsPlay = false
            setWaiting(false)
            return send(.refused("There's no sound output to play through right now."))
        }
        setWaiting(true)
        connected = nil
        queue.asyncAfter(deadline: .now() + 0.4) { [self] in pump() }
    }

    private func watchConfiguration() {
        if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
            guard let self else { return }
            // Never touch the engine from inside its own notification.
            self.queue.async { self.configurationChanged() }
        }
    }

    /// The output changed (AirPods, a DAC, another rate, waking up) and the engine has stopped itself.
    private func configurationChanged() {
        if isNodeActive { dropNode(from: fade?.resumeAt) }
        connected = nil
        #if os(macOS)
        let old = device
        device = OutputDevice.current
        if let old, old != device, !old.isAlive {
            wantsPlay = false
            setWaiting(false)
            sendPosition()
            return send(.outputLost)
        }
        #endif
        pump()
    }

    // MARK: - Reporting

    private func readPlayhead() {
        guard isNodeActive, fade == nil, let at = nodeFrame, let end = scheduled.last?.end else { return }
        playhead = max(playhead, min(base + at, end))
    }

    /// Frames the node has played since it started; nil while it has no valid clock (before its first render, or once
    /// the system stopped it), when asking would raise an exception. `playhead` then keeps its last known value.
    private var nodeFrame: Int64? {
        guard engine.isRunning, let now = node.lastRenderTime, now.isSampleTimeValid,
              let time = node.playerTime(forNodeTime: now), time.isSampleTimeValid else { return nil }
        return max(0, time.sampleTime)
    }

    /// How many frames the output takes at a time.
    private var outputQuantum: Int64 {
        guard mode == .live else { return offlineQuantum }
        #if os(iOS)
        return Int64(AVAudioSession.sharedInstance().ioBufferDuration * rate)
        #else
        guard let device, let frames = device.bufferFrames else { return 512 }
        return Int64(Double(frames) * rate / engine.outputNode.outputFormat(forBus: 0).sampleRate)
        #endif
    }

    private func afterLatency(_ work: @escaping @Sendable () -> Void) {
        let latency = mode == .live && engine.isRunning ? engine.outputNode.presentationLatency : 0
        if latency > 0.02 { queue.asyncAfter(deadline: .now() + latency, execute: work) } else { work() }
    }

    private func sendPosition() {
        guard let song = announced else { return }
        readPlayhead()
        let latency = mode == .live && isNodeActive ? engine.outputNode.presentationLatency : 0
        let at = song.offset + Double(playhead - song.firstFrame) / rate - latency
        send(.position(song.id, min(max(at, 0), song.duration)))
    }

    private func setWaiting(_ value: Bool) {
        guard isWaiting != value else { return }
        isWaiting = value
        send(.waiting(value))
    }

    private func send(_ event: Event) { onEvent?(generation, event) }

    private func startTimer() {
        guard timer == nil, mode == .live else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        let every = ticking.rawValue
        timer.schedule(deadline: .now() + every, repeating: every, leeway: .milliseconds(Int(every * 100)))
        timer.setEventHandler { [weak self] in self?.sendPosition() }
        timer.resume()
        self.timer = timer
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    // MARK: - Offline rendering

    private var offlineQuantum: Int64 = 0

    struct OfflineState: Sendable { var isFinished: Bool, isIdle: Bool, bufferedSeconds: Double }

    var offlineState: OfflineState {
        queue.sync { OfflineState(isFinished: isFinished, isIdle: !isNodeActive && !wantsPlay, bufferedSeconds: seconds(scheduled) + seconds(ready)) }
    }

    /// Renders the next `frames` through the real graph once the decoder has kept up, as it does in real time.
    /// Returns nil when nothing is playing.
    func renderOffline(_ frames: Int, timeout: Double = 10) -> [[Float]]? {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let (isReady, isDone) = queue.sync { () -> (Bool, Bool) in
                if fade != nil { return (true, false) }
                guard isNodeActive else { return (false, isFinished || !wantsPlay) }
                let left = (scheduled.last?.end ?? 0) - base - (nodeFrame.map { $0 + 4096 } ?? 0)
                return (left >= Int64(frames) || (runState == .ended && ready.isEmpty), false)
            }
            if isDone { return nil }
            if isReady {
                return queue.sync { () -> [[Float]]? in
                    guard let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: AVAudioFrameCount(frames)),
                          (try? engine.renderOffline(AVAudioFrameCount(frames), to: buffer)) == .success,
                          let data = buffer.floatChannelData else { return nil }
                    offlineQuantum = Int64(frames)
                    if fade != nil {
                        fade?.rendered += Int64(frames)
                        if fade!.rendered >= fade!.frames { endFade() }
                    } else {
                        sendPosition()
                    }
                    return (0..<2).map { Array(UnsafeBufferPointer(start: data[$0], count: Int(buffer.frameLength))) }
                }
            }
            Thread.sleep(forTimeInterval: 0.0005)
        }
        return nil
    }
}

#if os(macOS)
/// Just enough Core Audio to tell "switched to another speaker" from "the headphones were pulled out".
struct OutputDevice: Equatable {
    var id: AudioObjectID

    static var current: OutputDevice? {
        var id = AudioObjectID(kAudioObjectUnknown)
        guard read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, &id),
              id != kAudioObjectUnknown else { return nil }
        return OutputDevice(id: id)
    }

    var isAlive: Bool {
        var alive = UInt32(0)
        return Self.read(id, kAudioDevicePropertyDeviceIsAlive, &alive) && alive != 0
    }

    var bufferFrames: UInt32? {
        var frames = UInt32(0)
        return Self.read(id, kAudioDevicePropertyBufferFrameSize, &frames) && frames > 0 ? frames : nil
    }

    private static func read(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ value: inout UInt32) -> Bool {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr
    }
}
#endif
