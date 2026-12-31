import Foundation
import MediaPlayer
#if os(macOS)
import AppKit
private typealias PlatformImage = NSImage
#else
import UIKit
private typealias PlatformImage = UIImage
#endif

/// Media keys, Control Center and the lock screen. Told only about real changes; the system runs the clock itself.
@MainActor
final class SystemPlayback {
    private var artwork: MPMediaItemArtwork?
    private var artworkData: Data?

    func connect(to player: PlayerModel) {
        let center = MPRemoteCommandCenter.shared()
        func on(_ command: MPRemoteCommand, _ act: @escaping @MainActor (PlayerModel) -> Void) {
            command.addTarget { [weak player] _ in
                guard let player, player.current != nil else { return .noActionableNowPlayingItem }
                act(player)
                return .success
            }
        }
        on(center.playCommand) { $0.resume() }
        on(center.pauseCommand) { $0.pause() }
        on(center.togglePlayPauseCommand) { $0.togglePlayPause() }
        on(center.nextTrackCommand) { $0.next() }
        on(center.previousTrackCommand) { $0.previous() }
        center.changePlaybackPositionCommand.addTarget { [weak player] event in
            guard let player, let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            player.seek(to: event.positionTime)
            return .success
        }
    }

    func setArtwork(_ data: Data?) {
        guard data != artworkData else { return }
        artworkData = data
        artwork = data.flatMap(Self.makeArtwork)
    }

    /// The system asks for the picture on a thread of its own, so nothing here may belong to the main actor.
    private nonisolated static func makeArtwork(_ data: Data) -> MPMediaItemArtwork? {
        guard let size = PlatformImage(data: data)?.size else { return nil }
        return MPMediaItemArtwork(boundsSize: size) { _ in PlatformImage(data: data) ?? PlatformImage() }
    }

    func show(_ item: QueueItem?, index: Int, count: Int, duration: Double, elapsed: Double,
              isPlaying: Bool, isMoving: Bool, hasNext: Bool) {
        let center = MPNowPlayingInfoCenter.default()
        MPRemoteCommandCenter.shared().nextTrackCommand.isEnabled = hasNext
        guard let item else {
            center.nowPlayingInfo = nil
            center.playbackState = .stopped
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: item.title,
            MPMediaItemPropertyArtist: item.band,
            MPMediaItemPropertyAlbumTitle: item.showLine,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            // 0 while waiting for the disk, so the system's clock doesn't run ahead of the sound.
            MPNowPlayingInfoPropertyPlaybackRate: isMoving ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: index,
            MPNowPlayingInfoPropertyPlaybackQueueCount: count,
        ]
        if let artwork { info[MPMediaItemPropertyArtwork] = artwork }
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
    }
}
