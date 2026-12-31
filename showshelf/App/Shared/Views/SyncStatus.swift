import SwiftUI

struct SyncStatusRow: View {
    @Environment(ShelfModel.self) private var app

    var body: some View {
        switch app.syncState {
        case .off: Label("Not connected", systemImage: "wifi.slash").foregroundStyle(.secondary)
        case .waitingForPhone: progress("Waiting for your iPhone")
        case .looking: progress("Looking for your Mac")
        case .connected(let name): Label("Connected to \(name)", systemImage: "checkmark.circle")
        case .copying(let show, let done, let total):
            ProgressView(value: Double(done), total: Double(max(total, done, 1))) { Text("Copying \(show)") } currentValueLabel: {
                Text("\(done.formatted(.byteCount(style: .file))) of \(total.formatted(.byteCount(style: .file)))").monospacedDigit()
            }
        case .failed(let reason): Label(reason, systemImage: "exclamationmark.triangle")
        }
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(text)
        }
    }
}

struct PairedDevices: View {
    @Environment(ShelfModel.self) private var app
    @State private var forgetting: String?

    var body: some View {
        ForEach(app.pairedDevices, id: \.self) { name in
            LabeledContent(name) { Button("Forget…") { forgetting = name }.buttonStyle(.borderless).frame(minHeight: 44) }
        }
        .confirmationDialog("Forget \(forgetting ?? "")?", isPresented: Binding { forgetting != nil } set: { if !$0 { forgetting = nil } },
                            titleVisibility: .visible, presenting: forgetting) { name in
            Button("Forget", role: .destructive) { app.sync.forget(device: name) }
        } message: { _ in Text("You’ll need to scan the code again to connect. Shows already copied stay where they are.") }
    }
}
