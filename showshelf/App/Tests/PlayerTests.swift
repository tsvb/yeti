import AVFoundation
import Foundation
import Testing
@testable import ShowShelf

private func item(_ n: Int, file: String = "", seconds: Double? = nil) -> QueueItem {
    QueueItem(showID: "show", trackNumber: n, title: "Song \(n)", band: "Band", showLine: "Line", file: file, seconds: seconds)
}

struct PlayerQueueTests {
    @Test func shuffleKeepsTheCurrentSongAndComesBack() {
        let items = (1...12).map { item($0) }
        var q = PlayQueue()
        q.replace(items, startAt: 4)
        q.setShuffled(true)
        #expect(q.current == items[4])
        #expect(q.index == 0)
        #expect(Set(q.items) == Set(items))
        let extra = item(13), next = item(14)
        q.append([extra])
        q.insertNext([next])
        #expect(q.items[1] == next)
        q.jump(to: 5)
        let now = q.current
        q.setShuffled(false)
        #expect(q.current == now)
        #expect(q.items == Array(items[0...4]) + [next] + Array(items[5...]) + [extra])
    }

    @Test func removingKeepsTheCursorOnTheSameSong() {
        let items = (1...4).map { item($0) }
        var q = PlayQueue()
        q.replace(items, startAt: 2)
        let first = q.remove(at: 0)
        #expect(!first && q.current == items[2])
        let playing = q.remove(at: 1)
        #expect(playing && q.current == items[3])
        let last = q.remove(at: 1)
        #expect(last && q.current == items[1])
    }

    @Test func movingFollowsThePlayingSong() {
        let items = (1...5).map { item($0) }
        var q = PlayQueue()
        q.replace(items, startAt: 1)
        q.move(from: [1], to: 5)
        #expect(q.items == [items[0], items[2], items[3], items[4], items[1]])
        #expect(q.current == items[1])
        q.move(from: [0, 2], to: 4)
        #expect(q.items == [items[2], items[4], items[0], items[3], items[1]])
        #expect(q.current == items[1])
    }

    @Test func repeatDecidesWhatFollows() {
        let items = (1...3).map { item($0) }
        var q = PlayQueue()
        q.replace(items, startAt: 1)
        #expect(q.upcoming(4).items == [items[2]] && q.upcoming(4).isAll)
        q.repeatMode = .all
        #expect(q.upcoming(4).items == [items[2], items[0], items[1], items[2]] && !q.upcoming(4).isAll)
        q.repeatMode = .one
        #expect(q.upcoming(2).items == [items[1], items[1]])
        // The next button still moves on.
        #expect(q.next(after: 1) == 2 && q.next(after: 2) == nil)
    }
}

/// The model with the real engine behind it, rendered instead of played.
@MainActor @Suite(.serialized) struct PlayerModelTests {
    let dir: URL
    let store: PlaybackStateStore
    let signal = Fixture.signal(44_100 * 8)

    init() throws {
        dir = try Fixture.folder()
        store = PlaybackStateStore(fileURL: dir.appending(path: "state.json"))
    }

    private func make() -> PlayerModel {
        PlayerModel(engine: GaplessEngine(mode: .offline), store: store, usesSystemControls: false)
    }

    /// `count` songs of two seconds each.
    private func songs(_ count: Int) throws -> [QueueItem] {
        try (1...count).map { n in
            let url = dir.appending(path: "\(n).wav")
            try Fixture.write(signal, (n - 1) * 88_200..<n * 88_200, to: url, Fixture.pcm(16, rate: 44_100))
            return item(n, file: url.path, seconds: 2)
        }
    }

    /// Plays `seconds` of sound, letting the model hear about it.
    private func listen(_ player: PlayerModel, _ seconds: Double) async {
        for _ in 0..<Int(seconds * 44_100 / 1_024) {
            let engine = player.engine
            _ = await Task.detached { engine.renderOffline(1_024, timeout: 0.5) }.value
            await settle()
        }
    }

    private func settle() async {
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
    }

    @Test func playsThroughAndStops() async throws {
        let player = make(), items = try songs(3)
        player.play(items)
        #expect(player.isPlaying)
        await listen(player, 1)
        #expect(player.current == items[0])
        #expect(abs(player.currentTime - 1) < 0.1)
        #expect(player.duration == 2)
        #expect(player.signal == .init(codec: "PCM", sampleRate: 44_100, channels: 2, bitDepth: 16))
        await listen(player, 2)
        #expect(player.current == items[1])
        await listen(player, 4)
        #expect(player.current == items[2])
        #expect(!player.isPlaying)
        #expect(player.currentTime == 2)
        player.enqueue([item(4, file: items[0].file, seconds: 2)])
        #expect(player.isPlaying && player.index == 3)
    }

    @Test func repeatsOneAndAll() async throws {
        let player = make(), items = try songs(2)
        player.repeatMode = .one
        player.play(items)
        await listen(player, 5)
        #expect(player.current == items[0] && player.isPlaying)
        player.repeatMode = .all
        await listen(player, 2)
        #expect(player.current == items[1])
        await listen(player, 2)
        #expect(player.current == items[0] && player.isPlaying)
    }

    @Test func remembersTheQueueAndPlace() async throws {
        let player = make(), items = try songs(3)
        player.play(items, startAt: 1)
        player.repeatMode = .all
        player.setShuffled(true)
        await listen(player, 1.5)
        player.pause()
        await listen(player, 0.3)
        let titles = player.queue.map(\.title), at = player.currentTime
        #expect(abs(at - 1.5) < 0.2)

        let again = make()
        #expect(again.queue.map(\.title) == titles)
        #expect(again.current?.title == "Song 2")
        #expect(!again.isPlaying && again.isShuffled && again.repeatMode == .all)
        #expect(abs(again.currentTime - at) < 0.1)
        again.setShuffled(false)
        #expect(again.queue.map(\.title) == ["Song 1", "Song 2", "Song 3"])
        again.togglePlayPause()
        await listen(again, 0.2)
        #expect(again.current?.title == "Song 2")
        #expect(abs(again.currentTime - at - 0.2) < 0.1)
    }

    @Test func pauseSeekAndPlay() async throws {
        let player = make()
        player.play(try songs(2))
        await listen(player, 0.5)
        player.pause()
        await listen(player, 0.2)
        player.seek(to: 1.25)
        #expect(player.currentTime == 1.25 && !player.isPlaying)
        await listen(player, 0.2)
        #expect(player.currentTime == 1.25)
        player.togglePlayPause()
        await listen(player, 0.5)
        #expect(abs(player.currentTime - 1.75) < 0.1)
    }

    @Test func saysWhatItSkipped() async throws {
        let player = make(), good = try songs(2)
        let bad = dir.appending(path: "bad.flac")
        try Data("nope".utf8).write(to: bad)
        player.play([good[0], item(9, file: bad.path), good[1]])
        await listen(player, 2.5)
        #expect(player.current == good[1] && player.isPlaying)
        #expect(player.errorText == "Couldn't play “Song 9”: the file is damaged.")

        // Nothing playable at all must come to rest, even on repeat.
        player.repeatMode = .all
        player.play([item(9, file: bad.path), item(10, file: bad.path)])
        await listen(player, 0.2)
        #expect(!player.isPlaying)
    }

    @Test func aMissingDriveStopsInsteadOfSkippingTheShow() async throws {
        let player = make(), good = try songs(2)
        player.resolveURL = { item in
            if item.trackNumber == 1 { throw CocoaError(.fileNoSuchFile) }
            return URL(filePath: item.file)
        }
        player.play(good)
        await listen(player, 0.2)
        #expect(!player.isPlaying && player.index == 0)
        #expect(player.errorText?.contains("drive") == true)
        player.resolveURL = nil
        player.togglePlayPause()
        await listen(player, 0.5)
        #expect(player.isPlaying && player.errorText == nil && player.currentTime > 0.3)
    }

    @Test func onlyAnInterruptionThatPausedUsMayResume() async throws {
        let player = make()
        player.play(try songs(1))
        await listen(player, 0.3)
        player.interruptionBegan()
        #expect(!player.isPlaying)
        player.interruptionEnded(shouldResume: true)
        #expect(player.isPlaying)
        player.pause()
        player.interruptionBegan()
        player.interruptionEnded(shouldResume: true)
        #expect(!player.isPlaying)
    }

    @Test func removingTheNextSongJustBeforeItStarts() async throws {
        let player = make(), items = try songs(3)
        player.play(items)
        await listen(player, 1.8)
        player.remove(at: 1)
        await listen(player, 0.6)
        #expect(player.current == items[2] && player.index == 1 && player.isPlaying)
    }
}
