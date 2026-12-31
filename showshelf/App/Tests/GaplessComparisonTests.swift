import AVFoundation
import Foundation
import os
import Testing
@testable import ShowShelf

/// Numbers beside the engine's own, from the usual way of playing files in a row. `AVQueuePlayer` can't be rendered
/// offline, so this reads its clocks: when each song's time zero fell, against when the join says it should have.
/// Nothing is asserted about it.
@Suite(.serialized) struct GaplessComparisonTests {
    @MainActor @Test func queuePlayerOnTheSameFiles() async throws {
        let dir = try Fixture.folder(), signal = try Fixture.read(Fixture.bundled("split-reference.flac")), cuts = [0, 40_001, 90_007, 132_300]
        let flac = try (0..<3).map { n in
            let url = dir.appending(path: "\(n).flac")
            try Fixture.write(signal, cuts[n]..<cuts[n + 1], to: url, Fixture.lossless(kAudioFormatFLAC, 16, rate: 44_100))
            return url
        }
        await time("FLAC", flac, cuts)
        await time("AAC (ffmpeg)", try (1...3).map { try Fixture.bundled("split-\($0).m4a") }, cuts)
        await time("MP3", try (1...3).map { try Fixture.bundled("split-\($0).mp3") }, cuts)
    }

    @MainActor private func time(_ name: String, _ urls: [URL], _ cuts: [Int]) async {
        let items = urls.map { AVPlayerItem(asset: AVURLAsset(url: $0)) }, player = AVQueuePlayer(items: items)
        player.volume = 0
        player.play()
        var zeros: [[Double]] = [[], [], []]
        for _ in 0..<800 {
            try? await Task.sleep(for: .milliseconds(10))
            guard let item = player.currentItem, let n = items.firstIndex(of: item) else { break }
            guard let clock = item.timebase, clock.rate == 1, item.currentTime().seconds > 0.1 else { continue }
            zeros[n].append(clock.convertTime(.zero, to: CMClock.hostTimeClock).seconds)
        }
        player.removeAllItems()
        let starts = zeros.compactMap { $0.isEmpty ? nil : $0.sorted()[$0.count / 2] }
        guard starts.count == 3 else { return measure("AVQueuePlayer on \(name): its clocks could not be read on this machine") }
        let late = (1...2).map { (n: Int) -> Double in
            let heard: Double = starts[n] - starts[n - 1]
            let exact: Double = Double(cuts[n] - cuts[n - 1]) / 44_100
            return ((heard - exact) * 100_000).rounded() / 100
        }
        measure("AVQueuePlayer on \(name), by its own clocks: the next song starts \(late) ms after the exact join")
    }

    /// Only that the live graph starts, moves and stops on real hardware, where there is any.
    @Test func livePlaybackMovesForward() async throws {
        // The node doesn't keep its engine alive.
        let probe = AVAudioEngine(), hasOutput = withExtendedLifetime(probe) { probe.outputNode.outputFormat(forBus: 0).sampleRate > 0 }
        guard hasOutput else {
            return measure("live playback: this machine has no sound output, not tried")
        }
        let engine = GaplessEngine(), log = OSAllocatedUnfairLock<[GaplessEngine.Event]>(initialState: [])
        engine.onEvent = { _, event in log.withLock { $0.append(event) } }
        engine.setVolume(0)
        let songs = try (1...3).map { track(try Fixture.bundled("split-\($0).mp3")) }
        engine.load(songs[0], at: 0, upcoming: Array(songs.dropFirst()), isAll: true, generation: 1, playing: true)
        let start = Date()
        var finished = false, refused = false
        while !finished, !refused, Date().timeIntervalSince(start) < 10 {
            try await Task.sleep(for: .milliseconds(50))
            (finished, refused) = log.withLock { events in
                (events.contains { if case .finished = $0 { true } else { false } }, events.contains { if case .refused = $0 { true } else { false } })
            }
        }
        measure("live playback of 3.0 s in three files: finished \(finished), refused \(refused), after \(Date().timeIntervalSince(start)) s")
        if !refused { #expect(finished) }
    }
}
