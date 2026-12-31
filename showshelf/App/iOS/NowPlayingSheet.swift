import AVKit
import MediaPlayer
import SwiftUI

struct NowPlayingSheet: View {
    @Environment(ShelfModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var isQueueShown = false

    var body: some View {
        NavigationStack {
            Group {
                if app.player.current == nil {
                    ContentUnavailableView("Nothing Playing", systemImage: "music.note", description: Text("Choose a show to play."))
                } else {
                    VStack(spacing: 16) {
                        if isQueueShown {
                            QueueList()
                            controls
                        } else {
                            // At the largest text sizes the cover gives way, and then the whole player scrolls.
                            ViewThatFits(in: .vertical) {
                                VStack(spacing: 20) { cover.frame(minHeight: 180); title; controls }
                                VStack(spacing: 20) { title; controls }
                                ScrollView { VStack(spacing: 20) { title; controls } }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 560)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "chevron.down") { dismiss() }.accessibilityIdentifier("close-player")
                }
                ToolbarItem(placement: .primaryAction) {
                    if let item = app.player.current.flatMap({ app.show($0.showID) }) {
                        Menu("More", systemImage: "ellipsis.circle") {
                            Button("Go to Show", systemImage: "books.vertical") { app.open(show: item.id) }
                            Button(item.isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: item.isFavorite ? "star.slash" : "star") {
                                app.setFavorite(!item.isFavorite, item.id)
                            }
                        }
                    }
                }
            }
            .toolbarTitleDisplayMode(.inline)
        }
        .accessibilityIdentifier("now-playing")
    }

    @ViewBuilder private var cover: some View {
        if let id = app.player.current?.showID { ShowCover(showID: id).frame(maxWidth: 420) }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(app.player.current?.title ?? " ").font(.title2.weight(.semibold)).lineLimit(2).accessibilityAddTraits(.isHeader)
                if app.player.current?.runsIntoNext == true {
                    Image(systemName: "arrow.right").foregroundStyle(.secondary).accessibilityLabel("runs into the next song")
                }
            }
            Button { if let id = app.player.current?.showID { app.open(show: id) } } label: {
                Text(app.player.current.map { "\($0.band)\n\($0.showLine)" } ?? " \n ")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Goes to this show")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if let error = app.player.errorText { Label(error, systemImage: "exclamationmark.triangle").font(.callout) }
            Scrubber(player: app.player)
            SignalLine(signal: app.player.signal)
            TransportButtons(player: app.player, spacing: 36, size: .title)
            VolumeSlider().frame(height: 34)
            HStack {
                ModeButtons(player: app.player).frame(minWidth: 44, minHeight: 44)
                Spacer()
                RoutePicker().frame(width: 44, height: 44).accessibilityLabel("AirPlay")
                Spacer()
                Toggle("Up Next", systemImage: "list.bullet", isOn: $isQueueShown).toggleStyle(.button).frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("toggle-queue")
            }
            .labelStyle(.iconOnly)
        }
    }
}

private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .label
        view.activeTintColor = UIColor(named: "AccentColor")
        return view
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

/// The phone's own volume, so it always agrees with the side buttons.
private struct VolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView { MPVolumeView() }
    func updateUIView(_ view: MPVolumeView, context: Context) {}
}
