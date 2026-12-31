import ShowKit
import SwiftUI

struct AppShell: View {
    private var app: ShelfModel { .main }
    @AppStorage("shelfLayout") private var layout: ShelfLayout = .cards
    @State private var search = ""
    @State private var isDropTarget = false

    var body: some View {
        @Bindable var app = app
        // A pushed page takes the place of the whole detail column, with anything attached to it. So what must stay in view
        // on every page (the player, the queue and its button) belongs to the window.
        VStack(spacing: 0) {
            NavigationSplitView {
                sidebar.navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 300)
            } detail: {
                NavigationStack(path: $app.path) {
                    detail
                        .safeAreaInset(edge: .top, spacing: 0) {
                            if app.scan != .idle, app.section != .folders {
                                VStack(spacing: 0) { ScanBanner(); Divider() }.background(.bar)
                            }
                        }
                        .shelfDestinations()
                }
            }
            .inspector(isPresented: $app.isQueueShown) {
                QueueList().padding(.top, 8).inspectorColumnWidth(min: 240, ideal: 300, max: 420)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Up Next", systemImage: "sidebar.trailing") { app.isQueueShown.toggle() }
                        .help(app.isQueueShown ? "Hide the queue" : "Show the queue")
                        .accessibilityIdentifier("toggle-queue")
                }
            }
            if app.player.current != nil || app.player.errorText != nil { TransportBar() }
        }
        .dropDestination(for: URL.self) { urls, _ in
            app.addFolders(urls)
            return !urls.isEmpty
        } isTargeted: { isDropTarget = $0 }
        .overlay {
            if isDropTarget {
                RoundedRectangle(cornerRadius: 10).strokeBorder(.tint, lineWidth: 3).padding(4).allowsHitTesting(false)
            }
        }
    }

    private var sidebar: some View {
        @Bindable var app = app
        return List(selection: $app.section) {
            Section("Shelf") {
                Label("Shows", systemImage: "books.vertical").tag(ShelfModel.Section.shows).accessibilityIdentifier("sidebar-shows")
                Label("Needs a Look", systemImage: "questionmark.circle").badge(app.needsALook.count)
                    .tag(ShelfModel.Section.needsALook).accessibilityIdentifier("sidebar-look")
                Label("Favorites", systemImage: "star").tag(ShelfModel.Section.favorites).accessibilityIdentifier("sidebar-favorites")
            }
            Section("Bands") {
                ForEach(app.bands, id: \.name) { band in
                    Label(band.name, systemImage: "music.mic").badge(band.count).tag(ShelfModel.Section.band(band.name))
                }
            }
            Section("Places") {
                Label("Folders", systemImage: "folder").tag(ShelfModel.Section.folders).accessibilityIdentifier("sidebar-folders")
                Label("iPhone", systemImage: "iphone").tag(ShelfModel.Section.phone).accessibilityIdentifier("sidebar-phone")
            }
        }
        .accessibilityIdentifier("sidebar")
    }

    @ViewBuilder private var detail: some View {
        switch app.section ?? .shows {
        case .shows: shelf(app.search(search), title: String(localized: "Shows"))
        case .favorites:
            if app.favorites.isEmpty {
                ContentUnavailableView("No Favorites Yet", systemImage: "star", description: Text("Open a show and choose the star to keep it here."))
                    .navigationTitle("Favorites")
            } else {
                shelf(app.favorites, title: String(localized: "Favorites"))
            }
        case .band(let name): shelf(app.shows(by: name), title: name, showsBand: false)
        case .needsALook: NeedsALookPage()
        case .folders: FoldersPage()
        case .phone: CopyPage()
        }
    }

    private func shelf(_ shows: [ShelfShow], title: String, showsBand: Bool = true) -> some View {
        @Bindable var app = app
        return Group {
            if shows.isEmpty, !search.isEmpty {
                ContentUnavailableView.search(text: search)
            } else if app.isEmpty {
                FirstRunView()
            } else if shows.isEmpty {
                ContentUnavailableView("No Shows Yet", systemImage: "books.vertical",
                                       description: Text(app.scan == .idle ? "No live recordings were found in your folders." : "They’ll appear here as they’re sorted."))
            } else {
                switch layout {
                case .cards: ShelfPage(shows: shows, showsBand: showsBand)
                case .table: ShowTable(shows: shows)
                }
            }
        }
        .navigationTitle(title)
        .navigationSubtitle(Text("\(shows.count) shows"))
        .toolbar {
            ToolbarItemGroup {
                Picker("Layout", selection: $layout) {
                    ForEach(ShelfLayout.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("layout")
                if layout == .cards { SortMenu() }
            }
        }
        .modifier(ShelfSearch(isOn: app.section == .shows, text: $search, isPresented: $app.isSearching))
    }
}

/// Search covers the whole shelf, so it lives on the Shows page only.
private struct ShelfSearch: ViewModifier {
    private var app: ShelfModel { .main }
    var isOn: Bool
    @Binding var text: String
    @Binding var isPresented: Bool
    func body(content: Content) -> some View {
        if isOn {
            content.searchable(text: $text, isPresented: $isPresented, prompt: "Band, date, venue or song")
                .onChange(of: app.wantsSearch, initial: true) { _, wanted in
                    guard wanted else { return }
                    app.wantsSearch = false
                    // Off and on again, so asking twice puts the cursor back in a field that is already open.
                    isPresented = false
                    Task {
                        try? await Task.sleep(for: .milliseconds(50))
                        // Not if a page or a sheet has covered the field meanwhile.
                        if app.section == .shows, app.path.isEmpty, app.sheet == nil { isPresented = true }
                    }
                }
        } else {
            content
        }
    }
}

enum ShelfLayout: String, CaseIterable, Identifiable {
    case cards, table
    var id: Self { self }
    var label: LocalizedStringKey { self == .cards ? "Cards" : "List" }
    var symbol: String { self == .cards ? "square.grid.2x2" : "list.bullet" }
}

/// The shelf as a sortable table.
struct ShowTable: View {
    private var app: ShelfModel { .main }
    var shows: [ShelfShow]
    @State private var selection: Set<String> = []
    @State private var order = [KeyPathComparator(\Row.band), KeyPathComparator(\Row.date)]

    struct Row: Identifiable {
        var item: ShelfShow
        var id: String { item.id }
        var date: String { ShelfText.spine(item.show.date.value) }
        var band: String { ShelfText.band(item.show) }
        var venue: String { ShelfText.venue(item.show) }
        var city: String { ShelfText.city(item.show.place.value) ?? "" }
        var length: Double { ShelfText.seconds(item.show) ?? -1 }
        var source: String { ShelfText.source(item.show.source.kind) }
    }

    var body: some View {
        Table(shows.map { Row(item: $0) }.sorted(using: order), selection: $selection, sortOrder: $order) {
            TableColumn("Date", value: \.date) { row in
                HStack(spacing: 4) {
                    Text(row.date).font(.spineSmall)
                    LikelyMark(certainty: row.item.show.date.certainty, evidence: row.item.show.date.evidence)
                }
            }
            .width(min: 110, ideal: 120)
            TableColumn("Band", value: \.band) { Text($0.band) }
            TableColumn("Venue", value: \.venue) { row in
                HStack(spacing: 4) {
                    Text(row.venue)
                    LikelyMark(certainty: row.item.show.place.certainty, evidence: row.item.show.place.evidence)
                }
            }
            TableColumn("City", value: \.city) { Text($0.city) }
            TableColumn("Length", value: \.length) { Text(ShelfText.length($0.item.show) ?? "") }.width(min: 70, ideal: 90)
            TableColumn("Source", value: \.source) { Text($0.source) }.width(min: 80, ideal: 100)
            TableColumn("") { ShowMarks(item: $0.item) }.width(60)
        }
        .contextMenu(forSelectionType: String.self) { ids in
            if ids.count == 1, let id = ids.first, let item = app.show(id) { ShowActions(item: item) }
        } primaryAction: { ids in
            if let id = ids.first { app.open(show: id) }
        }
        .accessibilityIdentifier("shelf")
    }
}
