import SwiftUI
import UniformTypeIdentifiers

/// The root of both apps: decides between the first-run screen and the shelf, and owns everything that
/// can appear on top.
struct ShelfRootView: View {
    private var app: ShelfModel { .main }
    /// Once the shelf has been on screen it stays, even with nothing left on it. Taking the whole split view, toolbar and search
    /// field away at once makes SwiftUI update parts that are gone, which crashes on the Mac (see InterfaceSwapTests).
    @State private var hasShownShelf = false
    /// The sheet on screen. It follows the model one step later, so it never opens or closes in the same update as a page,
    /// the queue or the search field. macOS 27 can crash when they all move at once.
    @State private var sheet: ShelfModel.Sheet?
    /// The sheet whose content really appeared.
    @State private var shown: ShelfModel.Sheet?
    @State private var lastRequest = Date.distantPast

    var body: some View {
        @Bindable var app = app
        Group {
            if !app.isReady {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if app.isEmpty, !hasShownShelf {
                #if os(iOS)
                NavigationStack { FirstRunView().shelfDestinations() }
                #else
                FirstRunView()
                #endif
            } else {
                AppShell().onAppear { hasShownShelf = true }
            }
        }
        .task { await app.start() }
        // Also when a correction could not be saved: it is on screen now but would be gone after a relaunch.
        .onChange(of: app.library.recordsProblem) { _, trouble in if let trouble { app.problem = trouble } }
        .fileImporter(isPresented: $app.isChoosingFolder, allowedContentTypes: [.folder], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): app.addFolders(urls)
            case .failure(let error): app.problem = error.localizedDescription
            }
        }
        .onChange(of: app.sheetRequests, initial: true) {
            // A quick second tap is not a new request; the sheet is still on its way.
            let isLate = lastRequest.timeIntervalSinceNow < -1.5
            lastRequest = .now
            Task {
                // Asked for before, but it never appeared: take it back first, or asking again would change nothing.
                if isLate, let wanted = app.sheet, wanted == sheet, shown != wanted {
                    sheet = nil
                    try? await Task.sleep(for: .milliseconds(100))
                }
                sheet = app.sheet
            }
        }
        #if DEBUG
        .background {
            if app.demo != nil {
                Text(verbatim: "show requests \(app.showRequests), pages \(app.pages), presses \(app.playerPresses), wanted \(String(describing: app.sheet)), set \(String(describing: sheet)), shown \(String(describing: shown)), openings \(app.playerOpenings), queue flips \(app.queueFlips)")
                    .font(.system(size: 1)).opacity(0.02).accessibilityIdentifier("sheet-state")
            }
        }
        #endif
        .sheet(item: Binding { sheet } set: { next in
            if next == nil, app.sheet == sheet { app.sheet = nil }
            sheet = next
        }) { sheet in
            Group {
                switch sheet {
                case .unlock: UnlockSheet()
                case .edit(let id): EditSheetHost(id: id)
                case .nowPlaying:
                    #if os(iOS)
                    NowPlayingSheet()
                    #else
                    EmptyView()
                    #endif
                }
            }
            .onAppear { shown = sheet }
            .onDisappear { if shown == sheet { shown = nil } }
        }
        .alert("Something Went Wrong", isPresented: Binding { app.problem != nil } set: { if !$0 { app.problem = nil } }) {
            Button("OK") {}
        } message: { Text(app.problem ?? "") }
        #if DEBUG
        .preferredColorScheme(DemoShelf.appearance.map { $0 == "dark" ? .dark : .light })
        #endif
    }
}

extension View {
    func shelfDestinations() -> some View {
        navigationDestination(for: ShelfModel.Route.self) { route in
            switch route {
            case .show(let id): ShowPage(showID: id)
            case .band(let name): BandPage(band: name)
            case .needsALook: NeedsALookPage()
            case .folders: FoldersPage()
            case .copyFromMac: CopyPage()
            }
        }
    }
}
