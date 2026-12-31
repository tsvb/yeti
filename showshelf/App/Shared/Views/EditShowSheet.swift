import ShowKit
import SwiftUI

/// Holds on to the show as it was when the sheet opened, so a scan that finishes meanwhile can't take the
/// typing away.
struct EditSheetHost: View {
    private var app: ShelfModel { .main }
    var id: String
    @State private var item: ShelfShow?

    var body: some View {
        Group {
            if let item { EditShowSheet(item: item, saved: app.savedEdit(for: id), files: app.engineFiles(for: id)) } else { ProgressView().padding(40) }
        }
        .onAppear { if item == nil { item = app.show(id) } }
    }
}

/// Every detail of a show, open to correction. The recordings themselves are never changed.
struct EditShowSheet: View {
    private var app: ShelfModel { .main }
    @Environment(\.dismiss) private var dismiss
    let item: ShelfShow
    @State private var original: EditDraft
    @State private var saved: ShowEdit?
    /// The files the song numbers stood for when the sheet opened.
    @State private var files: [String]?
    @State private var trouble: String?
    @State private var draft: EditDraft
    @State private var pane = Pane.details
    @State private var isDiscarding = false
    @State private var isResetting = false

    private enum Pane: Hashable { case details, songs }

    init(item: ShelfShow, saved: ShowEdit?, files: [String]?) {
        self.item = item
        _saved = State(initialValue: saved)
        _files = State(initialValue: files)
        let start = EditDraft(show: item.show, saved: saved)
        _original = State(initialValue: start)
        _draft = State(initialValue: start)
    }

    private var isChanged: Bool { draft != original }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Edit", selection: $pane) {
                    Text("Details").tag(Pane.details)
                    Text("Songs").tag(Pane.songs)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding()
                switch pane {
                case .details: details
                case .songs: songs
                }
            }
            .navigationTitle("Edit Details")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if isChanged { isDiscarding = true } else { dismiss() } }
                        .confirmationDialog("Discard your changes?", isPresented: $isDiscarding, titleVisibility: .visible) {
                            Button("Discard Changes", role: .destructive) { dismiss() }
                            Button("Keep Editing", role: .cancel) {}
                        }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!draft.isValid).accessibilityIdentifier("save-edit")
                }
            }
        }
        .interactiveDismissDisabled(isChanged)
        // The show has left the shelf. Anything typed stays until the listener closes it; Save says what happened.
        .onChange(of: app.show(item.id) == nil) { _, isGone in if isGone, !isChanged { dismiss() } }
        .alert("Not Saved", isPresented: Binding { trouble != nil } set: { if !$0 { trouble = nil } }) {
            Button("OK") {}
        } message: { Text(trouble ?? "") }
        #if os(macOS)
        .frame(minWidth: 460, idealWidth: 520, minHeight: 520, idealHeight: 620)
        #endif
        .accessibilityIdentifier("edit-sheet")
    }

    private var details: some View {
        Form {
            Section("Band") {
                Group {
                    TextField("Band", text: $draft.band, prompt: Text("Unknown")).accessibilityIdentifier("edit-band")
                    if !app.bands.isEmpty {
                        Menu("Choose from Your Shelf") {
                            ForEach(app.bands, id: \.name) { band in Button(band.name) { draft.band = band.name } }
                        }
                    }
                }
                .disabled(draft.unknown.contains(.band))
                if let band = item.replaced?.band, band != draft.band {
                    ReplacedRow(before: band, id: "put-back-band") { draft.unknown.remove(.band); draft.band = band }
                }
                UnknownToggle(text: "I don’t know the band", isOn: unknown(.band), id: "unknown-band")
            }
            Section {
                TextField("Year", text: $draft.year, prompt: Text("Unknown"))
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .disabled(draft.unknown.contains(.date))
                Picker("Month", selection: $draft.month) {
                    Text("Unknown").tag(Int?.none)
                    ForEach(1...12, id: \.self) { Text(Calendar.current.monthSymbols[$0 - 1]).tag(Optional($0)) }
                }
                .disabled(draft.unknown.contains(.date))
                Picker("Day", selection: $draft.day) {
                    Text("Unknown").tag(Int?.none)
                    ForEach(1...EditDraft.days(in: draft.month, year: Int(draft.year)), id: \.self) { Text(verbatim: "\($0)").tag(Optional($0)) }
                }
                .disabled(draft.month == nil)
                if let date = item.replaced?.date, draft.date != .some(date) {
                    ReplacedRow(before: ShelfText.longDate(date), id: "put-back-date") { draft.putBack(date) }
                }
                UnknownToggle(text: "I don’t know the date", isOn: unknown(.date), id: "unknown-date")
            } header: { Text("Date") } footer: {
                if draft.isValid { Text("Leave the month or day unknown if you aren’t sure.") } else { Text("Enter a four-digit year.").foregroundStyle(.red) }
            }
            Section {
                TextField("Venue", text: $draft.venue, prompt: Text("Unknown"))
                    .disabled(!draft.unknown.isDisjoint(with: [.venue, .place]))
                Group {
                    TextField("City", text: $draft.city, prompt: Text("Unknown"))
                    TextField("State or region", text: $draft.region, prompt: Text("Unknown"))
                    TextField("Country", text: $draft.country, prompt: Text("Unknown"))
                    UnknownToggle(text: "I don’t know the venue", isOn: unknown(.venue), id: "unknown-venue")
                }
                .disabled(draft.unknown.contains(.place))
                if let place = item.replaced?.place, let text = LookQuestions.placeText(place), !draft.isAt(place) {
                    ReplacedRow(before: text, id: "put-back-place") { draft.putBack(place) }
                }
                UnknownToggle(text: "I don’t know the place at all", isOn: unknown(.place), id: "unknown-place")
            } header: { Text("Place") } footer: { Text("What you say you don’t know stays unknown, even if your folders are read again.") }
            if saved != nil {
                Section {
                    Button("Undo All My Corrections…", role: .destructive) { isResetting = true }
                        .confirmationDialog("Undo all your corrections to this show?", isPresented: $isResetting, titleVisibility: .visible) {
                            Button("Undo Corrections", role: .destructive) {
                                app.clearEdit(for: item.id)
                                dismiss()
                            }
                        } message: { Text("It goes back to what was found in the folder.") }
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: draft.month) { if draft.month == nil { draft.day = nil } }
        .onChange(of: draft.month) { clampDay() }
        .onChange(of: draft.year) { clampDay() }
    }

    private func unknown(_ field: ShowEdit.Field) -> Binding<Bool> {
        Binding { draft.unknown.contains(field) } set: { draft.set(field, unknown: $0, original: original) }
    }

    private func clampDay() {
        if let day = draft.day { draft.day = min(day, EditDraft.days(in: draft.month, year: Int(draft.year))) }
    }

    private var songs: some View {
        List {
            if let titles = item.replaced?.titles, draft.differs(from: titles) {
                Section { ReplacedRow(before: titles.sorted { $0.key < $1.key }.map(\.value).formatted(.list(type: .and)), id: "put-back-songs") { draft.putBack(titles) } }
            }
            Section {
                ForEach($draft.songs) { $song in
                    HStack {
                        Text(verbatim: "\((draft.songs.firstIndex { $0.id == song.id } ?? 0) + 1)")
                            .font(.trackNumber).foregroundStyle(.secondary).frame(minWidth: 28, alignment: .trailing)
                        TextField("Title", text: $song.title, prompt: Text("Title unknown")).labelsHidden()
                        #if os(macOS)
                        Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary).accessibilityHidden(true)
                        #endif
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityAction(named: "Move Up") { move(song.id, by: -1) }
                    .accessibilityAction(named: "Move Down") { move(song.id, by: 1) }
                    .contextMenu {
                        Button("Move Up") { move(song.id, by: -1) }
                        Button("Move Down") { move(song.id, by: 1) }
                    }
                }
                .onMove { draft.songs.move(fromOffsets: $0, toOffset: $1) }
            } footer: { Text("Drag songs into the order they were played.") }
        }
        #if os(iOS)
        .environment(\.editMode, .constant(.active))
        #endif
    }

    private func move(_ id: Int, by step: Int) {
        guard let from = draft.songs.firstIndex(where: { $0.id == id }), draft.songs.indices.contains(from + step) else { return }
        draft.songs.swapAt(from, from + step)
    }

    private func save() {
        guard isChanged else { return dismiss() }
        guard app.show(item.id) != nil else {
            trouble = String(localized: "This show is no longer on the shelf. Its folder may have been removed or renamed.")
            return
        }
        // Song titles and order belong to files by number. New numbers would put them on the wrong songs.
        guard app.engineFiles(for: item.id) == files || draft.songs == original.songs else {
            trouble = String(localized: "The files in this show changed while you were editing. Close this and open it again to edit the songs.")
            return
        }
        app.apply(draft.edit(from: original, saved: app.savedEdit(for: item.id)), to: item.id)
        dismiss()
    }
}

/// Beside a fact the online lookup changed. Putting it back fills the field; Save keeps it, like any other correction.
private struct ReplacedRow: View {
    var before: String
    var id: String
    var putBack: () -> Void

    var body: some View {
        HStack {
            Text("Changed by the online lookup. Before: \(before)").font(.callout).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: putBack) { Text("Put Back").fingerSized(onMac: false) }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Put back \(before)"))
                .accessibilityIdentifier(id)
        }
    }
}

private struct UnknownToggle: View {
    var text: LocalizedStringKey
    @Binding var isOn: Bool
    var id: String

    var body: some View {
        // In a Mac form the words stand apart from the switch, and the switch itself had no label. Now it says them.
        Toggle(text, isOn: $isOn).accessibilityLabel(Text(text)).accessibilityIdentifier(id)
    }
}
