import SwiftUI

// Only `Scrubber` reads the playing time, which changes four times a second, so nothing else redraws with it.

extension View {
    /// Room for a finger. It goes on a button's label: a frame around the button moves its neighbors but takes no touches.
    @ViewBuilder func fingerSized(onMac: Bool = true) -> some View {
        #if os(macOS)
        if onMac { frame(minWidth: 44, minHeight: 44).contentShape(.rect) } else { self }
        #else
        frame(minWidth: 44, minHeight: 44).contentShape(.rect)
        #endif
    }
}

struct Scrubber: View {
    var player: PlayerModel
    @State private var dragged: Double?

    var body: some View {
        let length = player.duration.isFinite ? max(player.duration, 0) : 0
        let time = min(dragged ?? player.currentTime, length)
        VStack(spacing: 2) {
            Slider(value: Binding { time } set: { dragged = $0 }, in: 0...max(length, 1)) {
                Text("Position")
            } onEditingChanged: { isDragging in
                guard !isDragging, let target = dragged else { return }
                player.seek(to: target)
                dragged = nil
            }
            .labelsHidden()
            .controlSize(.small)
            .disabled(length <= 0)
            .accessibilityValue(Text("\(ShelfText.spokenTime(time)) of \(ShelfText.spokenTime(length))"))
            .accessibilityIdentifier("scrubber")
            HStack {
                Text(ShelfText.clock(length > 0 ? time : nil)).accessibilityIdentifier("elapsed")
                Spacer()
                Text(length > 0 ? "−" + ShelfText.clock(length - time) : ShelfText.clock(nil))
            }
            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
        }
    }
}

/// Previous, play or pause, next.
struct TransportButtons: View {
    var player: PlayerModel
    var spacing: CGFloat = 8
    var size: Font = .title2

    var body: some View {
        HStack(spacing: spacing) {
            Button { player.previous() } label: { Label("Previous Song", systemImage: "backward.fill").fingerSized() }
                .font(size).accessibilityIdentifier("previous-song")
            PlayPauseButton(player: player).font(size)
            NextButton(player: player).font(size)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .tint(.primary)
    }
}

struct NextButton: View {
    var player: PlayerModel
    var body: some View {
        Button { player.next() } label: { Label("Next Song", systemImage: "forward.fill").labelStyle(.iconOnly).fingerSized() }
            .disabled(!player.hasNext)
            .accessibilityIdentifier("next-song")
    }
}

struct PlayPauseButton: View {
    var player: PlayerModel
    var body: some View {
        Button { player.togglePlayPause() } label: {
            ZStack {
                // Holds the width, so the buttons either side don't move when the symbol changes.
                Image(systemName: "pause.fill").hidden()
                if player.isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                }
            }
            .fingerSized()
        }
        .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
        .accessibilityIdentifier("play-pause")
    }
}

/// Shuffle and repeat.
struct ModeButtons: View {
    @Bindable var player: PlayerModel

    var body: some View {
        Button { player.setShuffled(!player.isShuffled) } label: {
            Label(player.isShuffled ? "Shuffle On" : "Shuffle Off", systemImage: "shuffle")
                .foregroundStyle(player.isShuffled ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .fingerSized(onMac: false)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("shuffle")
        .help(player.isShuffled ? "Shuffle On" : "Shuffle Off")
        Button { player.repeatMode = next } label: {
            Label(label, systemImage: player.repeatMode == .one ? "repeat.1" : "repeat")
                .foregroundStyle(player.repeatMode == .off ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                .fingerSized(onMac: false)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("repeat")
        .help(label)
    }

    private var next: PlayerModel.RepeatMode {
        switch player.repeatMode { case .off: .all; case .all: .one; case .one: .off }
    }
    private var label: String {
        switch player.repeatMode {
        case .off: String(localized: "Repeat Off")
        case .all: String(localized: "Repeat Queue")
        case .one: String(localized: "Repeat Song")
        }
    }
}

struct SignalLine: View {
    var signal: PlayerModel.Signal?
    var body: some View {
        // Always takes its line, so the screen doesn't move when a song loads.
        Text(verbatim: text ?? " ").font(.caption).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
    }
    private var text: String? {
        guard let signal else { return nil }
        let rate = (signal.sampleRate / 1000).formatted(.number.precision(.fractionLength(0...1)))
        return [signal.codec, "\(rate) kHz", signal.bitDepth.map { "\($0)-bit" }].compactMap(\.self).joined(separator: " · ")
    }
}

struct QueueList: View {
    private var app: ShelfModel { .main }
    @State private var isClearing = false

    var body: some View {
        let player = app.player
        VStack(spacing: 0) {
            HStack {
                Text("Up Next").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { isClearing = true } label: { Text("Clear…").fingerSized() }.buttonStyle(.borderless).disabled(player.queue.isEmpty)
                    .accessibilityIdentifier("clear-queue")
                    .confirmationDialog("Clear the queue?", isPresented: $isClearing, titleVisibility: .visible) {
                        Button("Clear Queue", role: .destructive) { player.clear() }
                    } message: { Text("The music stops. Your shows stay on the shelf.") }
            }
            .padding(.horizontal)
            // The list stays even when empty; see ShowPage.
            ScrollViewReader { scroller in
                List {
                    ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, entry in row(entry, at: index) }
                        .onMove { player.move(from: $0, to: $1) }
                        .onDelete { offsets in for index in offsets.sorted(by: >) { player.remove(at: index) } }
                }
                .listStyle(.plain)
                .onAppear { if let id = player.current?.id { scroller.scrollTo(id, anchor: .center) } }
            }
            .overlay {
                if player.queue.isEmpty {
                    ContentUnavailableView("Nothing in the Queue", systemImage: "list.bullet", description: Text("Play a show to fill it."))
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("queue")
    }

    private func row(_ entry: QueueItem, at index: Int) -> some View {
        let isCurrent = index == app.player.index
        return Button { app.player.jump(to: index) } label: {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(entry.title).fontWeight(isCurrent ? .semibold : .regular)
                        if entry.runsIntoNext { Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary).accessibilityLabel("runs into the next song") }
                    }
                    Text("\(entry.band) · \(entry.showLine)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill").font(.caption).foregroundStyle(.tint).accessibilityLabel("playing now")
                } else {
                    Text(ShelfText.clock(entry.seconds)).font(.callout).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Go to Show") { app.open(show: entry.showID) }
            Button("Remove from Queue", role: .destructive) { app.player.remove(at: index) }
        }
        .accessibilityElement(children: .combine)
    }
}
