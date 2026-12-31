import SwiftUI
import UniformTypeIdentifiers

/// The root of both apps: decides between the first-run screen and the shelf, and owns everything that
/// can appear on top.
struct ShelfRootView: View {
    @Environment(ShelfModel.self) private var app

    var body: some View {
        @Bindable var app = app
        Group {
            if !app.isReady {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if app.isEmpty {
                #if os(iOS)
                NavigationStack { FirstRunView().shelfDestinations() }
                #else
                FirstRunView()
                #endif
            } else {
                AppShell()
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
        .sheet(item: $app.sheet) { sheet in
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
            .environment(app)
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
