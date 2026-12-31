import SwiftUI

struct FoldersPage: View {
    @Environment(ShelfModel.self) private var app
    @State private var removing: LibraryFolder?

    var body: some View {
        List {
            Section {
                ForEach(app.folders) { row($0) }
                if app.folders.isEmpty { Text("No folders yet.").foregroundStyle(.secondary) }
            } footer: { Text("Folders are only read. Nothing in them is moved, renamed or deleted.") }
            Section {
                Button("Add a Folder…", systemImage: "folder.badge.plus") { app.isChoosingFolder = true }
                Button("Look for New Shows", systemImage: "arrow.clockwise") { app.rescan() }
                    .disabled(app.folders.isEmpty || app.scan != .idle)
                if app.sampleFolder == nil { Button("Add the Sample Shows", systemImage: "sparkles") { app.addSamples() } }
            }
            if app.scan != .idle { Section { ScanBanner() } }
            if !app.loose.isEmpty {
                Section {
                    ForEach(app.loose) { file in
                        HStack {
                            Text(file.path).font(.callout).textSelection(.enabled)
                            Spacer()
                            Button("Play \(file.path)", systemImage: "play.circle") { app.play(file) }
                                .labelStyle(.iconOnly).buttonStyle(.borderless).frame(minWidth: 44, minHeight: 44)
                        }
                    }
                } header: { Text("Not Part of a Show") } footer: { Text("Audio that doesn’t seem to belong to any live show.") }
            }
        }
        .navigationTitle("Folders")
        .confirmationDialog("Remove “\(removing?.name ?? "")” from the shelf?", isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } },
                            titleVisibility: .visible, presenting: removing) { folder in
            Button("Remove Folder", role: .destructive) { app.removeFolder(folder.id) }
        } message: { folder in
            if folder.id == app.sampleFolder?.id {
                Text("The sample shows are deleted from this device. You can add them again here.")
            } else {
                Text("Its shows leave the shelf. The files stay where they are.")
            }
        }
        .accessibilityIdentifier("folders")
    }

    private func row(_ folder: LibraryFolder) -> some View {
        let shows = app.shows.filter { $0.folderID == folder.id }
        let isMissing = !shows.isEmpty && shows.allSatisfy { !$0.isAvailable }
        return HStack {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(folder.name)
                    Group {
                        if isMissing { Text("Not connected. \(shows.count) shows") } else { Text("\(shows.count) shows") }
                    }
                    .font(.footnote).foregroundStyle(.secondary)
                    if app.unreadable(folder.id) > 0 {
                        Text("\(app.unreadable(folder.id)) files could not be read").font(.footnote).foregroundStyle(.secondary)
                    }
                    if app.waitingInCloud(folder.id) > 0 {
                        Text("\(app.waitingInCloud(folder.id)) files are still in the cloud").font(.footnote).foregroundStyle(.secondary)
                        Button("Download Them") { app.downloadMissing(folder.id) }.buttonStyle(.borderless).font(.footnote)
                    }
                }
            } icon: { Image(systemName: isMissing ? "externaldrive.badge.xmark" : folder.id == app.sampleFolder?.id ? "sparkles" : folder.isAppOwned ? "iphone" : "folder") }
            Spacer()
            if !folder.isAppOwned || folder.id == app.sampleFolder?.id {
                Button("Remove \(folder.name)…", systemImage: "minus.circle") { removing = folder }
                    .labelStyle(.iconOnly).buttonStyle(.borderless).frame(minWidth: 44, minHeight: 44)
            }
        }
    }
}
