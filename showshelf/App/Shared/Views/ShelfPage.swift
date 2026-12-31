import ShowKit
import SwiftUI

/// The shelf: shows under headings. Rows where it is narrow, labeled cards where it is wide.
struct ShelfPage: View {
    private var app: ShelfModel { .main }
    var shows: [ShelfShow]
    /// Off on a band's own page, where the band is the title.
    var showsBand = true
    var header: AnyView?
    /// Shown in place of the cards when there are none. It shares their scrolling view, which must stay; see ShowPage.
    var empty: AnyView?

    @AppStorage("shelfSort") private var sort: ShelfSort = .band
    @AppStorage("shelfNewestFirst") private var newestFirst = false
    @FocusState private var focused: String?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var width
    #endif

    private var grouping: ShelfSort { !showsBand && sort == .band ? .date : sort }
    private var sections: [ShelfSection] { ShelfOrder.sections(shows, by: grouping, newestFirst: newestFirst) }

    var body: some View {
        #if os(iOS)
        if width == .compact { rows } else { grid }
        #else
        grid
        #endif
    }

    private var rows: some View {
        List {
            SampleBanner().listRowSeparator(.hidden)
            if let header { header }
            if shows.isEmpty, let empty { empty.listRowSeparator(.hidden) }
            ForEach(sections) { section in
                Section {
                    ForEach(section.shows) { item in
                        NavigationLink(value: ShelfModel.Route.show(item.id)) {
                            ShowLabel(item: item, showsBand: showsBand && grouping != .band)
                        }
                        .contextMenu { ShowActions(item: item) }
                        .swipeActions(edge: .leading) {
                            Button("Favorite", systemImage: item.isFavorite ? "star.slash" : "star") { app.setFavorite(!item.isFavorite, item.id) }
                                .tint(.accentColor)
                        }
                        .accessibilityIdentifier("show-\(item.id)")
                    }
                } header: { heading(section) }
            }
        }
        .listStyle(.plain)
        .accessibilityIdentifier("shelf")
    }

    private var grid: some View {
        let sections = sections
        return GeometryReader { frame in
            let columns = max(1, Int((frame.size.width - 40 + 14) / (230 + 14)))
            ScrollViewReader { scroller in
                ScrollView {
                    if shows.isEmpty, let empty {
                        empty.frame(maxWidth: .infinity, minHeight: frame.size.height)
                    } else {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            SampleBanner()
                            if let header { header }
                            ForEach(sections) { section in
                                Section {
                                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: columns), spacing: 14) {
                                        ForEach(section.shows) { item in card(item) }
                                    }
                                    .padding(.bottom, 14)
                                } header: { heading(section).padding(.top, 6) }
                            }
                        }
                        .padding(20)
                    }
                }
                .onMoveCommandIfMac { step in
                    guard let next = ShelfOrder.neighbor(of: focused, step: step, in: sections.map { $0.shows.map(\.id) }, columns: columns) else { return }
                    focused = next
                    scroller.scrollTo(next)
                }
            }
        }
        .accessibilityIdentifier("shelf")
    }

    private func card(_ item: ShelfShow) -> some View {
        Button { app.open(show: item.id) } label: {
            ShowLabel(item: item, showsBand: showsBand && grouping != .band, isRuled: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
                .card()
        }
        .buttonStyle(.plain)
        .focusable()
        .focused($focused, equals: item.id)
        .onKeyPress(.return) {
            app.open(show: item.id)
            return .handled
        }
        .contextMenu { ShowActions(item: item) }
        .id(item.id)
        .accessibilityIdentifier("show-\(item.id)")
    }

    private func heading(_ section: ShelfSection) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(section.title).font(.title3.weight(.semibold)).foregroundStyle(.primary)
            Spacer()
            Text("\(section.shows.count) shows").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Arrow keys between cards. The iPad moves focus by itself.
    @ViewBuilder func onMoveCommandIfMac(_ move: @escaping (ShelfOrder.Step) -> Void) -> some View {
        #if os(macOS)
        onMoveCommand { direction in
            switch direction {
            case .left: move(.left)
            case .right: move(.right)
            case .up: move(.up)
            case .down: move(.down)
            @unknown default: break
            }
        }
        #else
        self
        #endif
    }
}

struct SortMenu: View {
    @AppStorage("shelfSort") private var sort: ShelfSort = .band
    @AppStorage("shelfNewestFirst") private var newestFirst = false

    var body: some View {
        Menu("Sort", systemImage: "arrow.up.arrow.down") {
            Picker("Sort By", selection: $sort) { ForEach(ShelfSort.allCases) { Text($0.label).tag($0) } }.pickerStyle(.inline)
            Picker("Dates", selection: $newestFirst) {
                Text("Oldest First").tag(false)
                Text("Newest First").tag(true)
            }
            .pickerStyle(.inline)
        }
        .accessibilityIdentifier("sort")
    }
}

/// One band's shows.
struct BandPage: View {
    private var app: ShelfModel { .main }
    var band: String

    var body: some View {
        let shows = app.shows(by: band)
        ShelfPage(shows: shows, showsBand: false, empty: AnyView(
            ContentUnavailableView("No Shows", systemImage: "music.mic", description: Text("Nothing on the shelf by \(band)."))))
        .navigationTitle(band)
    }
}
