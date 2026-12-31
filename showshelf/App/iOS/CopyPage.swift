import AVFoundation
import SwiftUI
import VisionKit

/// Pair with the Mac by scanning its code, or typing it, and watch shows arrive.
struct CopyPage: View {
    @Environment(ShelfModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var camera = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var isScanning = false
    @State private var typed = ""

    var body: some View {
        Form {
            if !app.pairedDevices.isEmpty || app.syncState != .off {
                Section("Connection") {
                    SyncStatusRow()
                    if app.sync.mustStayOpen { Text("Keep this app open until the copy finishes.").font(.callout) }
                    if let notice = app.sync.notice { Text(notice).font(.callout) }
                    if !app.sync.noRoom.isEmpty { Text("\(app.sync.noRoom.count) shows did not fit on this iPhone.").font(.callout) }
                    if !app.sync.needUnlock.isEmpty {
                        Button("\(app.sync.needUnlock.count) shows need the full version…") { app.sheet = .unlock }
                    }
                    ForEach(app.sync.problems.sorted { $0.key < $1.key }, id: \.key) { Text($0.value).font(.callout) }
                    PairedDevices()
                    if !app.pairedDevices.isEmpty { Button("Copy Now", systemImage: "arrow.down.circle") { app.sync.syncNow() } }
                }
            }
            Section {
                Text("On your Mac, open \(AppInfo.name), choose iPhone in the sidebar, then Pair an iPhone.")
                scanner
            } header: { Text("Scan the Code") } footer: { Text("Both devices need to be on the same Wi-Fi network. Shows go straight from one to the other.") }
            if isAlone {
                Section("No Mac Found Yet") {
                    Label("Open \(AppInfo.name) on your Mac and keep it open.", systemImage: "macbook")
                    Label("Use the same Wi-Fi on both. Guest and hotel networks often keep devices apart.", systemImage: "wifi")
                    Label("Allow Local Network for this app in the Settings app, under Privacy & Security.", systemImage: "network")
                }
                .font(.callout)
            }
            Section("Or Type It") {
                TextField("Code from your Mac", text: $typed)
                    .font(.spineSmall)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("typed-code")
                Button("Connect") { app.sync.pair(scanned: typed.trimmingCharacters(in: .whitespacesAndNewlines)) }
                    .disabled(ShelfText.filled(typed) == nil)
                    .accessibilityIdentifier("connect")
            }
            Section {
                Button("Add a Folder…", systemImage: "folder.badge.plus") { app.isChoosingFolder = true }
            } header: { Text("No Mac?") } footer: {
                Text("This page needs \(AppInfo.name) on a Mac. Without one, add shows from Files, iCloud Drive or a USB drive.")
            }
        }
        .navigationTitle("Copy from Your Mac")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isScanning) {
            NavigationStack {
                CodeScanner { code in
                    isScanning = false
                    app.sync.pair(scanned: code)
                }
                .ignoresSafeArea()
                .navigationTitle("Point at the Code")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { isScanning = false } } }
            }
        }
        .accessibilityIdentifier("copy-page")
    }

    /// Trying, but no Mac has answered.
    private var isAlone: Bool {
        switch app.syncState {
        case .looking, .failed: true
        default: false
        }
    }

    @ViewBuilder private var scanner: some View {
        if !DataScannerViewController.isSupported {
            Label("This device can’t scan the code. Type it below.", systemImage: "camera")
        } else {
            switch camera {
            case .denied, .restricted:
                VStack(alignment: .leading, spacing: 8) {
                    Label("The camera is turned off for this app. Turn it on in Settings, or type the code below.", systemImage: "camera")
                    Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                }
            default:
                Button("Scan Code", systemImage: "qrcode.viewfinder") {
                    Task {
                        if camera == .notDetermined { _ = await AVCaptureDevice.requestAccess(for: .video) }
                        camera = AVCaptureDevice.authorizationStatus(for: .video)
                        isScanning = camera == .authorized
                    }
                }
            }
        }
    }
}

/// The system's own scanner, limited to QR codes. Reports the first code it sees.
private struct CodeScanner: UIViewControllerRepresentable {
    var found: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) { scanner.stopScanning() }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private var found: ((String) -> Void)?
        init(found: @escaping (String) -> Void) { self.found = found }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in addedItems {
                guard let payload = code.payloadStringValue else { continue }
                found?(payload)
                found = nil
                return
            }
        }
    }
}
