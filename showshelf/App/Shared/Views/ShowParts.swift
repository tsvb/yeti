import ImageIO
import ShowKit
import SwiftUI

/// Beside a value the app worked out but isn't certain of. Unknown values need no mark: they say so in words.
struct LikelyMark: View {
    var certainty: Certainty
    var evidence: [String] = []

    var body: some View {
        if certainty == .likely {
            Image(systemName: "circle.dotted")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .help(evidence.isEmpty ? Text("Likely, not certain") : Text("Likely, from \(evidence.formatted(.list(type: .and)))"))
                .accessibilityLabel(Text("likely"))
        }
    }
}

/// How a show is labeled everywhere: band above, date large, venue beneath. Every line is always there, so
/// rows and cards keep one height.
struct ShowLabel: View {
    var item: ShelfShow
    var showsBand = true
    var isRuled = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private var app: ShelfModel { .main }

    private var show: SortedShow { item.show }
    private var lines: Int? { typeSize.isAccessibilitySize ? nil : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if showsBand {
                Text(ShelfText.band(show))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(show.band.value == nil ? .secondary : .primary)
                    .lineLimit(lines)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ShelfText.spine(show.date.value))
                    .font(.spine)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                LikelyMark(certainty: show.date.certainty, evidence: show.date.evidence)
                Spacer(minLength: 0)
                ShowMarks(item: item)
            }
            if isRuled { Divider().padding(.vertical, 3) }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ShelfText.venue(show))
                    .foregroundStyle(show.place.value?.venue == nil ? .secondary : .primary)
                LikelyMark(certainty: show.place.certainty, evidence: show.place.evidence)
            }
            .font(.subheadline)
            .lineLimit(lines)
            Text([ShelfText.city(show.place.value), ShelfText.showOfDay(show.showOfDay)].compactMap(\.self).joined(separator: " · ").nonEmpty ?? " ")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(lines)
        }
        .opacity(item.isAvailable ? 1 : 0.55)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken))
    }

    private var spoken: String {
        var parts = [ShelfText.spoken(show)]
        if show.date.certainty == .likely { parts.append(String(localized: "date likely")) }
        if show.place.certainty == .likely { parts.append(String(localized: "venue likely")) }
        if app.isSample(item) { parts.append(String(localized: "sample")) }
        if item.isFavorite { parts.append(String(localized: "favorite")) }
        if !item.isAvailable { parts.append(String(localized: "not connected")) }
        return parts.joined(separator: ", ")
    }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}

struct ShowMarks: View {
    private var app: ShelfModel { .main }
    var item: ShelfShow
    var body: some View {
        HStack(spacing: 6) {
            if app.isSample(item) { Text("Sample").font(.caption) }
            if !item.isAvailable { Image(systemName: "externaldrive.badge.xmark").help("Not connected") }
            if !item.show.otherSources.isEmpty { Image(systemName: "square.on.square").help("More than one tape of this night") }
            if item.isFavorite { Image(systemName: "star.fill").foregroundStyle(.tint).help("Favorite") }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

/// The show's own picture when it has one; otherwise its label, set like the front of a tape.
struct ShowCover: View {
    private var app: ShelfModel { .main }
    var showID: String
    @State private var picture: CGImage?

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let picture {
                    Image(decorative: picture, scale: 1).resizable().scaledToFill()
                } else if let show = app.show(showID)?.show {
                    label(show)
                }
            }
            .card()
            .clipShape(.rect(cornerRadius: 8))
            .task(id: showID) { await load() }
            .accessibilityHidden(true)
    }

    private func label(_ show: SortedShow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(ShelfText.band(show)).font(.title2.weight(.semibold))
            Text(ShelfText.spine(show.date.value)).font(.spineLarge)
            Divider()
            Spacer(minLength: 0)
            Text(ShelfText.venue(show)).font(.headline)
            Text(ShelfText.city(show.place.value) ?? " ").font(.subheadline).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.4)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(20)
    }

    private struct Decoded: @unchecked Sendable { let image: CGImage? }

    private func load() async {
        picture = nil
        guard let data = await app.artwork(for: showID) else { return }
        let decoded = await Task.detached(priority: .userInitiated) { () -> Decoded in
            let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 1200,
                           kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary
            guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return Decoded(image: nil) }
            return Decoded(image: CGImageSourceCreateThumbnailAtIndex(source, 0, options))
        }.value
        if !Task.isCancelled { picture = decoded.image }
    }
}

/// The commands for one show, the same in every menu.
struct ShowActions: View {
    private var app: ShelfModel { .main }
    var item: ShelfShow

    var body: some View {
        Button("Play", systemImage: "play") { app.play(item) }.disabled(!item.isAvailable)
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") { app.queue(item, .next) }.disabled(!item.isAvailable)
        Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") { app.queue(item, .last) }.disabled(!item.isAvailable)
        Divider()
        Button(item.isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: item.isFavorite ? "star.slash" : "star") {
            app.setFavorite(!item.isFavorite, item.id)
        }
        Button("Edit Details…", systemImage: "pencil") { app.sheet = .edit(item.id) }
        if app.isDivided(item.id) { Button("Put Back as One Show", systemImage: "arrow.triangle.merge") { app.putBackAsOne(item.id) } }
        let parts = app.joinedParts(item.id)
        if parts > 1 { Button("Separate into \(parts) Shows", systemImage: "arrow.triangle.branch") { app.separate(item.id) } }
        #if os(macOS)
        if !app.isSample(item) { Toggle("Copy to iPhone", isOn: Binding { app.wantedOnPhone.contains(item.id) } set: { app.setWanted($0, item.id) }) }
        #endif
    }
}

/// While the only shows are the samples, says so, and offers the way on.
struct SampleBanner: View {
    private var app: ShelfModel { .main }

    var body: some View {
        if app.sampleFolder != nil, app.folders.count == 1 {
            VStack(alignment: .leading, spacing: 10) {
                Text("These are sample shows, made up so you can look around. They don’t count toward your \(UnlockStore.freeShows) free shows.").font(.callout)
                HStack {
                    Button("Add a Folder…") { app.isChoosingFolder = true }
                    Button("Remove Samples") { app.removeSamples() }.accessibilityIdentifier("remove-samples")
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .card()
        }
    }
}

struct ScanBanner: View {
    private var app: ShelfModel { .main }

    var body: some View {
        switch app.scan {
        case .idle: EmptyView()
        case .reading(let done, let total):
            row {
                ProgressView(value: Double(done), total: Double(max(total, done, 1))) {
                    Text("Reading your folder")
                } currentValueLabel: {
                    Text("\(done) of \(total) files").monospacedDigit()
                }
            }
        case .sorting:
            row { ProgressView { Text("Working out your shows") }.progressViewStyle(.linear) }
        case .failed(let reason):
            HStack {
                Label(reason, systemImage: "exclamationmark.triangle").font(.callout)
                Spacer()
                Button("Try Again") { app.rescan() }
            }
            .padding()
        }
    }

    private func row(@ViewBuilder _ progress: () -> some View) -> some View {
        HStack(spacing: 16) {
            progress().font(.callout)
            Button("Stop") { app.cancelScan() }.buttonStyle(.bordered)
        }
        .padding()
        .accessibilityIdentifier("scan")
    }
}
