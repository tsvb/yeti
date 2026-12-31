import AppKit
import SwiftUI

/// The player along the bottom of the window.
struct TransportBar: View {
    private var app: ShelfModel { .main }

    var body: some View {
        @Bindable var player = app.player
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 20) {
                TransportButtons(player: player)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(player.current?.title ?? " ").font(.headline)
                        if player.current?.runsIntoNext == true {
                            Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary).help("Runs into the next song")
                        }
                    }
                    if let error = player.errorText {
                        Label(error, systemImage: "exclamationmark.triangle").font(.subheadline).help(error)
                    } else {
                        Button { if let id = player.current?.showID { app.open(show: id) } } label: {
                            Text(player.current.map { "\($0.band) · \($0.showLine)" } ?? " ").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Go to this show")
                    }
                }
                .lineLimit(1)
                .frame(minWidth: 120, maxWidth: 320, alignment: .leading)
                .accessibilityIdentifier("now-playing-text")
                Scrubber(player: player).frame(minWidth: 140)
                HStack(spacing: 8) {
                    Button("AirPlay and Sound Output", systemImage: "airplay.audio") { SoundOutput.choose() }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.secondary)
                        .help("AirPlay and Sound Output")
                        .accessibilityHint("Opens Sound settings")
                        .accessibilityIdentifier("sound-output")
                    ModeButtons(player: player).labelStyle(.iconOnly)
                    Slider(value: $player.volume, in: 0...1) { Text("Volume") } minimumValueLabel: {
                        Image(systemName: "speaker.fill").accessibilityHidden(true)
                    } maximumValueLabel: { Image(systemName: "speaker.wave.3.fill").accessibilityHidden(true) }
                        .labelsHidden().controlSize(.small).font(.caption).foregroundStyle(.secondary).frame(width: 110)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.bar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transport")
    }
}

/// The Mac's own list of speakers, AirPlay ones included. The player follows whatever is chosen there. AVKit's AirPlay button is
/// no use here: on the Mac it only moves the sound of an AVPlayer, and the gapless player is not one.
@MainActor enum SoundOutput {
    static let settings = URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension")!
    static func choose() { NSWorkspace.shared.open(settings) }
}
