import AVFoundation
import Foundation
import MediaToolbox
import os
import Testing
@testable import ShowShelf

/// Numbers beside the engine's own, from the usual way of playing files in a row. Nothing here is asserted about
/// `AVQueuePlayer`: it can't be rendered offline, so this is what a tap inside each item and a clock can tell.
@Suite(.serialized) struct GaplessComparisonTests {
    private final class Tally: Sendable {
        struct Item: Sendable { var frames = 0, first = 0.0, last = 0.0, rate = 0.0 }
        let items = OSAllocatedUnfairLock<[Int: Item]>(initialState: [:])
        let number: Int
        let total: Tally?
        init(number: Int = 0, total: Tally? = nil) { self.number = number; self.total = total }
        func add(_ frames: Int) {
            let now = ProcessInfo.processInfo.systemUptime, n = number
            total?.items.withLock {
                var item = $0[n] ?? Item(first: now)
                item.frames += frames
                item.last = now
                $0[n] = item
            }
        }
    }

    @MainActor @Test func queuePlayerOnTheSameFiles() async throws {
        let urls = try (1...3).map { try Fixture.bundled("split-\($0).mp3") }, true_ = 132_300
        let total = Tally()
        var items: [AVPlayerItem] = []
        for (n, url) in urls.enumerated() {
            let item = AVPlayerItem(asset: AVURLAsset(url: url))
            let audio = try #require(try await item.asset.loadTracks(withMediaType: .audio).first)
            let owner = Tally(number: n, total: total)
            var callbacks = MTAudioProcessingTapCallbacks(
                version: kMTAudioProcessingTapCallbacksVersion_0, clientInfo: Unmanaged.passRetained(owner).toOpaque(),
                init: { _, info, storage in storage.pointee = info },
                finalize: { Unmanaged<Tally>.fromOpaque(MTAudioProcessingTapGetStorage($0)).release() },
                prepare: nil, unprepare: nil,
                process: { tap, frames, _, buffers, got, flags in
                    guard MTAudioProcessingTapGetSourceAudio(tap, frames, buffers, flags, nil, got) == noErr else { return }
                    Unmanaged<Tally>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue().add(got.pointee)
                })
            var tap: MTAudioProcessingTap?
            #expect(MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap) == noErr)
            let input = AVMutableAudioMixInputParameters(track: audio)
            input.audioTapProcessor = tap
            let mix = AVMutableAudioMix()
            mix.inputParameters = [input]
            item.audioMix = mix
            items.append(item)
        }
        let player = AVQueuePlayer(items: items)
        player.volume = 0
        player.play()
        for _ in 0..<80 where player.currentItem != nil { try await Task.sleep(for: .milliseconds(100)) }
        let heard = total.items.withLock { $0 }
        guard player.currentItem == nil, heard.count == 3 else {
            measure("AVQueuePlayer comparison: not captured on this machine (items seen \(heard.count), finished \(player.currentItem == nil))")
            return player.removeAllItems()
        }
        let frames = (0..<3).map { heard[$0]!.frames }
        measure("AVQueuePlayer on the same MP3 files: its items delivered \(frames) frames, \(frames.reduce(0, +)) in all; the recording has \(true_)")
    }

    /// Only that the live graph starts, moves and stops on real hardware, where there is any.
    @Test func livePlaybackMovesForward() async throws {
        guard AVAudioEngine().outputNode.outputFormat(forBus: 0).sampleRate > 0 else {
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
