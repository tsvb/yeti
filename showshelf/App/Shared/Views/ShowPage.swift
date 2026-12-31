import ShowKit
import SwiftUI

/// Everything about one show: its songs in order, where it came from, and why the app thinks so.
struct ShowPage: View {
    private var app: ShelfModel { .main }
    var showID: String
    /// The show as last seen. When it leaves the shelf the page keeps its list and changes what is in it: taking away a
    /// scrolling view while the queue is open beside it can crash macOS 27 (see InterfaceSwapTests).
    @State private var last: ShelfShow?

    var body: some View {
        let found = app.show(showID)
        if let item = found ?? last {
            ShowDetail(item: item, isGone: found == nil)
                .onChange(of: found, initial: true) { _, new in if let new { last = new } }
        } else {
            ContentUnavailableView("Show Not Found", systemImage: "questionmark.folder",
                                   description: Text("It may have been in a folder you removed."))
        }
    }
}

private struct ShowDetail: View {
    private var app: ShelfModel { .main }
    var item: ShelfShow
    var isGone: Bool
    @State private var selection: Int?
    @State private var isRemoving = false

    private var show: SortedShow { item.show }

    var body: some View {
        list
            .navigationTitle(ShelfText.spine(show.date.value))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItemGroup {
                    Button(item.isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: item.isFavorite ? "star.fill" : "star") {
                        app.setFavorite(!item.isFavorite, item.id)
                    }
                    .accessibilityIdentifier("favorite")
                    .disabled(isGone)
                    Menu("More", systemImage: "ellipsis.circle") {
                        ShowActions(item: item)
                        #if os(iOS)
                        if isOnThisPhoneOnly {
                            Divider()
                            Button("Remove from This iPhone…", systemImage: "trash", role: .destructive) { isRemoving = true }
                        }
                        #endif
                    }
                    .accessibilityIdentifier("more")
                    .disabled(isGone)
                }
            }
            .confirmationDialog("Remove this show from this iPhone?", isPresented: $isRemoving, titleVisibility: .visible) {
                Button("Remove", role: .destructive) { app.sync.removeFromPhone(showID: item.id) }
            } message: { Text("Only the copy on this iPhone is deleted. Your Mac keeps the original.") }
    }

    /// A copy the app made itself, so it is the app's to delete. The listener's own files never are.
    private var isOnThisPhoneOnly: Bool { !app.isSample(item) && app.folders.contains { $0.id == item.folderID && $0.isAppOwned } }

    @ViewBuilder private var list: some View {
        #if os(macOS)
        List(selection: $selection) { content }
            .contextMenu(forSelectionType: Int.self) { tracks in
                if let track = tracks.first { Button("Play from Here") { app.play(item, track: track) } }
            } primaryAction: { tracks in
                if let track = tracks.first { app.play(item, track: track) }
            }
            .accessibilityIdentifier("show-page")
        #else
        List { content }
            .listStyle(.insetGrouped)
            .accessibilityIdentifier("show-page")
        #endif
    }

    @ViewBuilder private var content: some View {
        if isGone {
            ContentUnavailableView("Show Not Found", systemImage: "questionmark.folder",
                                   description: Text("It may have been in a folder you removed."))
                .listRowSeparator(.hidden)
        } else {
            details
        }
    }

    @ViewBuilder private var details: some View {
        Section { header }
            #if os(iOS)
            .listRowBackground(Color.clear)
            #endif
            .listRowSeparator(.hidden)
        if show.tracks.isEmpty {
            Section { Text("No songs found in this folder.").foregroundStyle(.secondary) }
        }
        ForEach(ShelfText.groups(show.tracks)) { group in
            Section {
                ForEach(group.tracks, id: \.number) { track in row(track) }
            } header: { Text(group.title) }
        }
        if show.order < .sure, !show.tracks.isEmpty {
            Section { Label(show.order == .likely ? "The running order is likely, not certain." : "The running order is not certain.", systemImage: "circle.dotted") }
                .font(.footnote).foregroundStyle(.secondary)
        }
        recording
        others
        reasons
    }

    private func row(_ track: SortedTrack) -> some View {
        #if os(macOS)
        TrackRow(showID: item.id, track: track).tag(track.number)
        #else
        Button { app.play(item, track: track.number) } label: { TrackRow(showID: item.id, track: track) }
            .tint(.primary)
            .disabled(!item.isAvailable)
        #endif
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Button { if let band = show.band.value { app.open(band: band) } } label: {
                    HStack(spacing: 6) {
                        Text(ShelfText.band(show)).font(.title3.weight(.semibold))
                        LikelyMark(certainty: show.band.certainty, evidence: show.band.evidence)
                    }
                }
                .buttonStyle(.plain)
                .disabled(show.band.value == nil)
                .accessibilityHint("Shows everything by this band")
                .accessibilityIdentifier("show-band")
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(ShelfText.spine(show.date.value))
                        .font(.spineLarge).lineLimit(1).minimumScaleFactor(0.5)
                        .accessibilityLabel(ShelfText.longDate(show.date.value))
                    LikelyMark(certainty: show.date.certainty, evidence: show.date.evidence)
                }
                HStack(spacing: 6) {
                    Text(ShelfText.venue(show)).font(.headline)
                    LikelyMark(certainty: show.place.certainty, evidence: show.place.evidence)
                }
                Text(ShelfText.city(show.place.value) ?? String(localized: "City unknown")).foregroundStyle(.secondary)
                Text(summary).font(.subheadline).foregroundStyle(.secondary)
            }
            if !item.isAvailable {
                Label("The folder or drive holding this show isn’t connected.", systemImage: "externaldrive.badge.xmark").font(.callout)
            }
            if app.isSample(item) {
                Label("A sample. The band and the music are made up.", systemImage: "sparkles").font(.callout)
            }
            if !item.isSettled {
                Label("Some of this is a guess. Check it under Needs a Look.", systemImage: "questionmark.circle").font(.callout)
            }
            HStack {
                Button { app.play(item) } label: { Label("Play", systemImage: "play.fill").frame(minWidth: 90) }
                    .mainAction()
                    .disabled(!item.isAvailable || show.tracks.isEmpty)
                    .accessibilityIdentifier("play-show")
                Button("Add to Queue") { app.queue(item, .last) }
                    .buttonStyle(.bordered)
                    .disabled(!item.isAvailable || show.tracks.isEmpty)
            }
            .controlSize(.large)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summary: String {
        [ShelfText.showOfDay(show.showOfDay), String(localized: "\(show.tracks.count) songs"), ShelfText.length(show), ShelfText.source(show.source.kind)]
            .compactMap(\.self).joined(separator: " · ")
    }

    private var recording: some View {
        Section("This Recording") {
            fact("Source", ShelfText.source(show.source.kind))
            fact("Taper", show.source.taper ?? String(localized: "Unknown"))
            fact("Lineage", show.source.lineage ?? String(localized: "Unknown"))
            if let id = show.source.shnid { fact("Recording ID", id) }
            if let text = show.textFile { fact("Text file", text) }
            ForEach(show.folders, id: \.self) { fact("Folder", $0) }
        }
    }

    private func fact(_ name: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent(name) { Text(value).textSelection(.enabled) }
    }

    @ViewBuilder private var others: some View {
        let tapes = show.otherSources.compactMap(app.show)
        if !tapes.isEmpty {
            Section("Other Tapes of This Night") {
                ForEach(tapes) { tape in
                    Button { app.open(show: tape.id) } label: {
                        LabeledContent {
                            Text(ShelfText.length(tape.show) ?? "")
                        } label: {
                            Text(ShelfText.source(tape.show.source.kind))
                            if let taper = tape.show.source.taper { Text("Taped by \(taper)") }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        if !show.duplicates.isEmpty {
            Section {
                ForEach(show.duplicates, id: \.self) { copy in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(copy.reason)
                        Text("\(copy.files.count) files in \(copy.folder)").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            } header: { Text("Duplicates Left Out") } footer: { Text("The files are still in your folder. They are just not on the shelf twice.") }
        }
    }

    private var reasons: some View {
        Section("How We Know") {
            reason("Band", show.band.certainty, show.band.evidence)
            reason("Date", show.date.certainty, show.date.evidence)
            reason("Venue", show.place.certainty, show.place.evidence)
            if item.isEdited {
                Label("You corrected or confirmed this show.", systemImage: "checkmark.circle")
            }
        }
    }

    private func reason(_ name: LocalizedStringKey, _ certainty: Certainty, _ evidence: [String]) -> some View {
        LabeledContent {
            Text(evidence.isEmpty ? String(localized: "Nothing to go on") : evidence.formatted(.list(type: .and)))
                .multilineTextAlignment(.trailing)
        } label: {
            Text(name)
            switch certainty {
            case .sure: Text("Certain")
            case .likely: Text("Likely")
            case .unsure: Text("Not certain")
            }
        }
    }
}

struct TrackRow: View {
    private var app: ShelfModel { .main }
    var showID: String
    var track: SortedTrack

    private var isCurrent: Bool { app.player.current.map { $0.showID == showID && $0.trackNumber == track.number } ?? false }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            ZStack(alignment: .trailing) {
                Text("88").hidden()
                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill").foregroundStyle(.tint).font(.caption)
                } else {
                    Text(verbatim: "\(track.number)").foregroundStyle(.secondary)
                }
            }
            .font(.trackNumber)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(ShelfText.title(track)).foregroundStyle(track.title.value == nil ? .secondary : .primary)
                    LikelyMark(certainty: track.title.certainty, evidence: track.title.evidence)
                    if track.segue {
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary).help("Runs into the next song")
                    }
                }
                if let note = track.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 8)
            Text(ShelfText.clock(track.seconds)).font(.callout).monospacedDigit().foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("track-\(track.number)")
    }

    private var spoken: String {
        var parts = ["\(track.number)", ShelfText.title(track)]
        if track.title.certainty == .likely { parts.append(String(localized: "likely")) }
        if let note = track.note { parts.append(note) }
        if track.segue { parts.append(String(localized: "runs into the next song")) }
        if let seconds = track.seconds { parts.append(ShelfText.spokenTime(seconds)) }
        return parts.joined(separator: ", ")
    }
}
