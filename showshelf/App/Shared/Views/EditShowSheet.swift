import ShowKit
import SwiftUI

/// Every detail of a show, open to correction. The recordings themselves are never changed.
struct EditShowSheet: View {
    @Environment(ShelfModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let item: ShelfShow
    private let original: EditDraft
    private let saved: ShowEdit?
    @State private var draft: EditDraft
    @State private var pane = Pane.details
    @State private var isDiscarding = false
    @State private var isResetting = false

    private enum Pane: Hashable { case details, songs }

    init(item: ShelfShow, saved: ShowEdit?) {
        self.item = item
        self.saved = saved
        let start = EditDraft(show: item.show, saved: saved)
        original = start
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
        #if os(macOS)
        .frame(minWidth: 460, idealWidth: 520, minHeight: 520, idealHeight: 620)
        #endif
        .accessibilityIdentifier("edit-sheet")
    }

    private var details: some View {
        Form {
            Section("Band") {
                TextField("Band", text: $draft.band, prompt: Text("Unknown"))
                if !app.bands.isEmpty {
                    Menu("Choose from Your Shelf") {
                        ForEach(app.bands, id: \.name) { band in Button(band.name) { draft.band = band.name } }
                    }
                }
            }
            Section {
                TextField("Year", text: $draft.year, prompt: Text("Unknown"))
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                Picker("Month", selection: $draft.month) {
                    Text("Unknown").tag(Int?.none)
                    ForEach(1...12, id: \.self) { Text(Calendar.current.monthSymbols[$0 - 1]).tag(Optional($0)) }
                }
                Picker("Day", selection: $draft.day) {
                    Text("Unknown").tag(Int?.none)
                    ForEach(1...EditDraft.days(in: draft.month, year: Int(draft.year)), id: \.self) { Text(verbatim: "\($0)").tag(Optional($0)) }
                }
                .disabled(draft.month == nil)
            } header: { Text("Date") } footer: {
                if draft.isValid { Text("Leave the month or day unknown if you aren’t sure.") } else { Text("Enter a four-digit year.").foregroundStyle(.red) }
            }
            Section("Place") {
                TextField("Venue", text: $draft.venue, prompt: Text("Unknown"))
                TextField("City", text: $draft.city, prompt: Text("Unknown"))
                TextField("State or region", text: $draft.region, prompt: Text("Unknown"))
                TextField("Country", text: $draft.country, prompt: Text("Unknown"))
            }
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

    private func clampDay() {
        if let day = draft.day { draft.day = min(day, EditDraft.days(in: draft.month, year: Int(draft.year))) }
    }

    private var songs: some View {
        List {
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
        app.apply(draft.edit(from: original, saved: saved), to: item.id)
        dismiss()
    }
}
