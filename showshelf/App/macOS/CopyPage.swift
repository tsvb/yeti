import SwiftUI

/// Pair an iPhone and choose which shows go to it.
struct CopyPage: View {
    @Environment(ShelfModel.self) private var app

    /// The samples stay out: the iPhone app has its own.
    private var shows: [ShelfShow] {
        app.shows.filter { !app.isSample($0) }.sorted { ShelfOrder.precedes($0, $1, newestFirst: false) }
    }

    var body: some View {
        List {
            Section {
                SyncStatusRow()
                if let notice = app.sync.notice { Text(notice).font(.callout) }
                PairedDevices()
            } header: { Text("Connection") } footer: { Text("Your Mac and iPhone need to be on the same Wi-Fi network. Shows go straight from one to the other.") }
            if let payload = app.pairingPayload {
                Section("Pair an iPhone") {
                    HStack(alignment: .top, spacing: 24) {
                        PairingSquare(payload: payload).frame(width: 180, height: 180)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("1. Open \(AppInfo.name) on your iPhone.")
                            Text("2. In Settings, choose Copy from Your Mac.")
                            Text("3. Point the camera at this code.")
                            Text("No camera? Type this instead:").foregroundStyle(.secondary).padding(.top, 6)
                            Text(app.pairingCode ?? payload).font(.spineSmall).textSelection(.enabled).accessibilityIdentifier("pairing-code")
                        }
                    }
                    .padding(.vertical, 8)
                    Text("Nothing happens here until an iPhone scans or types the code. The code works once, for ten minutes. If the iPhone can’t find this Mac, check that both are on the same Wi-Fi and that Local Network is allowed in Privacy & Security on each.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            } else {
                Section { Button(app.pairedDevices.isEmpty ? "Pair an iPhone" : "Pair Another iPhone") { app.beginPairing() }.accessibilityIdentifier("pair") }
            }
            Section {
                if shows.isEmpty { Text("Add a folder first.").foregroundStyle(.secondary) }
                ForEach(shows) { item in
                    Toggle(isOn: Binding { app.wantedOnPhone.contains(item.id) } set: { app.setWanted($0, item.id) }) {
                        HStack {
                            Text(ShelfText.spine(item.show.date.value)).font(.spineSmall)
                            Text(ShelfText.band(item.show))
                            Text(ShelfText.venue(item.show)).foregroundStyle(.secondary)
                            Spacer()
                            if app.onPhone.contains(item.id) {
                                Label("On iPhone", systemImage: "checkmark.circle").font(.callout).foregroundStyle(.secondary)
                            }
                        }
                        .lineLimit(1)
                    }
                    .disabled(!item.isAvailable && !app.wantedOnPhone.contains(item.id))
                }
            } header: { Text("Shows to Copy") } footer: { Text("Turning a show off removes only the copy on the iPhone.") }
        }
        .onDisappear { app.sync.endPairing() }
        .navigationTitle("iPhone")
        .accessibilityIdentifier("phone-page")
    }
}
