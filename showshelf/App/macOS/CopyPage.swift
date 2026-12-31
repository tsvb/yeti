import SwiftUI

/// Pair an iPhone and choose which shows go to it.
struct CopyPage: View {
    @Environment(ShelfModel.self) private var app

    var body: some View {
        List {
            Section {
                SyncStatusRow()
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
                            Text(payload).font(.spineSmall).textSelection(.enabled).accessibilityIdentifier("pairing-code")
                        }
                    }
                    .padding(.vertical, 8)
                }
            } else {
                Section { Button(app.pairedDevices.isEmpty ? "Pair an iPhone" : "Pair Another iPhone") { app.beginPairing() }.accessibilityIdentifier("pair") }
            }
            Section {
                if app.shows.isEmpty { Text("Add a folder first.").foregroundStyle(.secondary) }
                ForEach(app.shows.sorted { ShelfOrder.precedes($0, $1, newestFirst: false) }) { item in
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
        .navigationTitle("iPhone")
        .accessibilityIdentifier("phone-page")
    }
}
