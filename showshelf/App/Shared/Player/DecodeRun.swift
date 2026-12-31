import AVFoundation

/// One song as the engine sees it. The same queue entry may appear many times (repeat one).
struct EngineTrack: Sendable, Equatable {
    var id: UUID
    /// nil when the library couldn't find the file; `problem` then says why.
    var url: URL?
    var problem: PlaybackProblem?
    /// For a song inside a longer file.
    var start: Double?
    var seconds: Double?
}

struct PlannedTrack: Sendable {
    /// Unique per appearance in the engine's plan, rising.
    var serial: Int
    var track: EngineTrack
}

/// A stretch of finished output belonging to exactly one song, or (no buffer) word that a song can't be played.
struct Chunk: @unchecked Sendable {
    struct Song: Sendable {
        var serial: Int
        var id: UUID
        var duration: Double
        var signal: PlayerModel.Signal
        /// Seconds into the song at which this run started it.
        var offset: Double
        /// Timeline frame of that point.
        var firstFrame: Int64
    }
    var song: Song
    /// Position on the run's output timeline.
    var start: Int64
    var frames: Int
    /// Written to after decoding only to ease out what is about to be stopped.
    var buffer: AVAudioPCMBuffer?
    var problem: PlaybackProblem?
    var end: Int64 { start + Int64(frames) }

    /// The part from timeline frame `from` on, optionally eased in from silence.
    func tail(from: Int64, fadeIn: Int = 0) -> Chunk? {
        let skip = Int(max(0, from - start)), left = frames - skip
        guard left > 0, let buffer, let source = buffer.floatChannelData,
              let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: AVAudioFrameCount(left)),
              let target = copy.floatChannelData else { return nil }
        copy.frameLength = AVAudioFrameCount(left)
        for channel in 0..<Int(buffer.format.channelCount) {
            target[channel].update(from: source[channel] + skip, count: left)
            for i in 0..<min(fadeIn, left) { target[channel][i] *= Float(i) / Float(fadeIn) }
        }
        var result = self
        result.start += Int64(skip); result.frames = left; result.buffer = copy
        return result
    }
}

/// Turns a list of songs into one unbroken stream of samples at one rate. Files are laid end to end on the sample;
/// nothing is inserted, dropped or faded where they meet. Confined to `queue`; each run has its own, so a read stuck
/// on a sleeping drive never holds up the run that replaces it.
final class DecodeRun: @unchecked Sendable {
    enum State: Sendable { case more, waitingForSongs, ended }
    let queue = DispatchQueue(label: "decode", qos: .userInitiated)

    private struct Open {
        var song: Chunk.Song
        var reader: any PCMReader
        var url: URL
        var end: Int64
    }
    /// Everything needed to go on from the end of a song with a different one.
    private struct Checkpoint {
        var serial: Int
        var timeline: Int64
        var converter: StereoResampler?
        var converterStart: Int64
        var owed: [(song: Chunk.Song, end: Int64)]
        var source: (url: URL, position: Int64)?
    }

    private static let chunkSeconds = 0.5
    /// Cue points are rounded; songs of one file this close together were meant to touch.
    private static let touching = 0.05

    private var plan: [PlannedTrack]
    private var isWholePlan: Bool
    private var startOffset: Double
    private var format: AVAudioFormat?
    private var timeline: Int64 = 0
    private var open: Open?
    private var lastStarted = -1
    private var hasEnded = false
    private var converter: StereoResampler?
    private var converterStart: Int64 = 0
    /// Songs fully read whose last few frames are still inside the converter.
    private var owed: [(song: Chunk.Song, end: Int64)] = []
    private var checkpoints: [Checkpoint] = []
    private var source: (url: URL, position: Int64)?
    /// Kept so that songs of one long file are one continuous read.
    private var reader: (url: URL, file: any PCMReader)?

    init(_ plan: [PlannedTrack], isWholePlan: Bool, startOffset: Double) {
        self.plan = plan; self.isWholePlan = isWholePlan; self.startOffset = startOffset
    }

    func produce() -> (chunks: [Chunk], state: State) {
        var out: [Chunk] = []
        if hasEnded { return ([], .ended) }
        if open == nil {
            guard !plan.isEmpty else {
                guard isWholePlan else { return ([], .waitingForSongs) }
                flush(&out)
                hasEnded = true
                return (out, .ended)
            }
            openNext(&out)
        }
        guard let song = open else { return (out, .more) }
        var l: [Float] = [], r: [Float] = []
        let wanted = min(Int64(song.reader.sampleRate * Self.chunkSeconds), song.end - song.reader.position)
        // A read that fails partway means a damaged tail: play what there is, then go on.
        let got = (try? song.reader.read(Int(wanted), into: &l, &r)) ?? 0
        if got > 0 {
            if converter == nil {
                emit(l, r, &out)
            } else {
                var a: [Float] = [], b: [Float] = []
                converter!.push(l, r, into: &a, &b)
                emit(a, b, &out)
            }
        }
        if got == 0 || song.reader.position >= song.end { finishSong() }
        return (out, .more)
    }

    /// Changes what follows the song numbered `keep`. If something else had already been started, returns the timeline
    /// frame from which the output is being made again.
    func replan(after keep: Int, with new: [PlannedTrack], isWholePlan whole: Bool) -> Int64? {
        plan = plan.filter { $0.serial <= keep } + new
        isWholePlan = whole
        guard lastStarted > keep || hasEnded, let c = checkpoints.last(where: { $0.serial == keep }) else { return nil }
        checkpoints.removeAll { $0.serial > keep }
        open = nil
        hasEnded = false
        lastStarted = keep
        (timeline, converter, converterStart, owed, source) = (c.timeline, c.converter, c.converterStart, c.owed, c.source)
        return timeline
    }

    // MARK: - Songs

    private func openNext(_ out: inout [Chunk]) {
        let next = plan.removeFirst(), track = next.track
        lastStarted = next.serial
        let offset = startOffset
        startOffset = 0
        do {
            if let problem = track.problem { throw problem }
            guard let url = track.url else { throw PlaybackProblem.missingFile }
            let file: any PCMReader
            if let reader, reader.url == url { file = reader.file } else { file = try openReader(url) }
            let rate = file.sampleRate
            var first = Int64(((track.start ?? 0) * rate).rounded())
            if track.start != nil, let source, source.url == url, offset == 0,
               abs(first - source.position) <= Int64(rate * Self.touching) { first = source.position }
            var end = file.length
            if let start = track.start, let seconds = track.seconds {
                let cut = Int64(((start + seconds) * rate).rounded())
                if end - cut > Int64(rate * Self.touching) { end = cut }
            }
            guard first < end else { throw PlaybackProblem.damaged }
            let from = min(first + Int64((offset * rate).rounded()), end)
            if file.position != from { try file.seek(to: from) }
            prepareConverter(for: rate, &out)
            let song = Chunk.Song(serial: next.serial, id: track.id, duration: Double(end - first) / rate,
                                  signal: file.signal, offset: Double(from - first) / rate,
                                  firstFrame: owed.last?.end ?? timeline)
            open = Open(song: song, reader: file, url: url, end: end)
            (reader, source) = ((url, file), (url, from))
        } catch {
            flush(&out)
            let song = Chunk.Song(serial: next.serial, id: track.id, duration: 0,
                                  signal: .init(codec: "", sampleRate: 0, channels: 0), offset: 0, firstFrame: timeline)
            out.append(Chunk(song: song, start: timeline, frames: 0, problem: error as? PlaybackProblem ?? .damaged))
            (reader, source) = (nil, nil)
            saveCheckpoint(next.serial)
        }
    }

    private func finishSong() {
        guard let song = open else { return }
        open = nil
        source = (song.url, song.reader.position)
        if let converter {
            owed.append((song.song, converterStart + converter.outputFrames(for: converter.inputCount)))
        }
        saveCheckpoint(song.song.serial)
    }

    private func saveCheckpoint(_ serial: Int) {
        checkpoints.append(Checkpoint(serial: serial, timeline: timeline, converter: converter,
                                      converterStart: converterStart, owed: owed, source: source))
        if checkpoints.count > 16 { checkpoints.removeFirst() }
    }

    // MARK: - Output

    /// The first song's own rate becomes the rate of the whole run. Neighbors that need converting from the same rate
    /// share one converter, so the filter never restarts between them.
    private func prepareConverter(for rate: Double, _ out: inout [Chunk]) {
        if format == nil { format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) }
        guard let format else { return }
        if converter?.inputRate == Int(rate.rounded()), format.sampleRate != rate { return }
        flush(&out)
        if format.sampleRate != rate {
            converter = StereoResampler(from: rate, to: format.sampleRate)
            converterStart = timeline
        }
    }

    private func flush(_ out: inout [Chunk]) {
        guard converter != nil else { return }
        var l: [Float] = [], r: [Float] = []
        converter!.finish(into: &l, &r)
        converter = nil
        emit(l, r, &out)
        owed = []
    }

    /// Cuts converted output where one song's time ends and the next one's begins.
    private func emit(_ l: [Float], _ r: [Float], _ out: inout [Chunk]) {
        guard let format else { return }
        var i = 0
        while i < l.count {
            while let first = owed.first, timeline >= first.end { owed.removeFirst() }
            guard let song = owed.first?.song ?? open?.song else { return }
            let n = min(l.count - i, owed.first.map { Int($0.end - timeline) } ?? .max)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)),
                  let data = buffer.floatChannelData else { return }
            buffer.frameLength = AVAudioFrameCount(n)
            l.withUnsafeBufferPointer { data[0].update(from: $0.baseAddress! + i, count: n) }
            r.withUnsafeBufferPointer { data[1].update(from: $0.baseAddress! + i, count: n) }
            out.append(Chunk(song: song, start: timeline, frames: n, buffer: buffer))
            timeline += Int64(n)
            i += n
        }
    }
}
