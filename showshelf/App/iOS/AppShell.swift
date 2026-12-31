import ShowKit
import SwiftUI

struct AppShell: View {
    private var app: ShelfModel { .main }

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            Tab("Shows", systemImage: "books.vertical", value: ShelfModel.PhoneTab.shows) { stack(.shows) { ShowsTab() } }
                .badge(app.needsALook.count)
            Tab("Bands", systemImage: "music.mic", value: ShelfModel.PhoneTab.bands) { stack(.bands) { BandsTab() } }
            Tab("Settings", systemImage: "gearshape", value: ShelfModel.PhoneTab.settings) { stack(.settings) { SettingsTab() } }
            Tab("Search", systemImage: "magnifyingglass", value: ShelfModel.PhoneTab.search, role: .search) { stack(.search) { SearchTab() } }
        }
        .tabViewStyle(.sidebarAdaptable)
        .modifier(SystemMiniPlayer())
    }

    private func stack(_ tab: ShelfModel.PhoneTab, @ViewBuilder _ root: () -> some View) -> some View {
        NavigationStack(path: Binding { app.tabPaths[tab] ?? [] } set: { app.tabPaths[tab] = $0 }) {
            root().shelfDestinations()
        }
        .modifier(PlainMiniPlayer())
    }
}

/// The system's own slot above the tab bar, on iPhone with iOS 26.1 and later. Not on iPad, where the tabs are at the top:
/// there most touches on the slot never reached the button in it (9 of 12 lost, then 6 of 12, on iPadOS 26).
private let usesSystemSlot: Bool = {
    if #available(iOS 26.1, *) { UIDevice.current.userInterfaceIdiom == .phone } else { false }
}()

private struct SystemMiniPlayer: ViewModifier {
    private var app: ShelfModel { .main }
    func body(content: Content) -> some View {
        if #available(iOS 26.1, *), usesSystemSlot {
            content
                .tabViewBottomAccessory(isEnabled: app.player.current != nil) { MiniPlayer() }
                .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

/// Everywhere else: a plain bar at the bottom of each tab, so it never covers the tab bar.
private struct PlainMiniPlayer: ViewModifier {
    private var app: ShelfModel { .main }
    func body(content: Content) -> some View {
        if usesSystemSlot {
            content
        } else {
            content.safeAreaInset(edge: .bottom, spacing: 0) {
                if app.player.current != nil {
                    VStack(spacing: 0) { Divider(); MiniPlayer().padding(.vertical, 6) }.background(.bar)
                }
            }
        }
    }
}

struct MiniPlayer: View {
    private var app: ShelfModel { .main }

    var body: some View {
        HStack(spacing: 4) {
            Button {
                #if DEBUG
                app.playerPresses += 1
                #endif
                app.sheet = .nowPlaying
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(app.player.current?.title ?? " ").font(.subheadline.weight(.semibold))
                    Text(app.player.current.map { "\($0.band) · \($0.showLine)" } ?? " ").font(.caption).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Now Playing")
            .accessibilityIdentifier("mini-player")
            PlayPauseButton(player: app.player)
            Button("Next Song", systemImage: "forward.fill") { app.player.next() }
                .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44).disabled(!app.player.hasNext)
        }
        .buttonStyle(.borderless)
        .tint(.primary)
        .padding(.horizontal, 16)
        // The system slot has a fixed height; the full player follows the largest sizes.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

private struct ShowsTab: View {
    private var app: ShelfModel { .main }
    @State private var onlyFavorites = false

    var body: some View {
        let shows = onlyFavorites ? app.favorites : app.shows
        Group {
            if app.isEmpty {
                FirstRunView()
            } else if shows.isEmpty {
                ContentUnavailableView {
                    Label(onlyFavorites ? "No Favorites Yet" : "No Shows Yet", systemImage: onlyFavorites ? "star" : "books.vertical")
                } description: {
                    if onlyFavorites {
                        Text("Open a show and tap the star to keep it here.")
                    } else {
                        Text(app.scan == .idle ? "No live recordings were found in your folders." : "They’ll appear here as they’re sorted.")
                    }
                } actions: { if !onlyFavorites { ScanBanner() } }
            } else {
                ShelfPage(shows: shows, header: header)
            }
        }
        .navigationTitle(onlyFavorites ? "Favorites" : "Shows")
        .toolbar {
            ToolbarItemGroup {
                Toggle("Favorites Only", systemImage: onlyFavorites ? "star.fill" : "star", isOn: $onlyFavorites)
                SortMenu()
            }
        }
    }

    private var header: AnyView? {
        let waiting = app.needsALook.count
        guard !onlyFavorites, waiting > 0 || app.scan != .idle else { return nil }
        return AnyView(VStack(spacing: 0) {
            if app.scan != .idle { ScanBanner() }
            if waiting > 0 {
                NavigationLink(value: ShelfModel.Route.needsALook) {
                    LabeledContent { Text("\(waiting)").monospacedDigit() } label: { Label("Needs a Look", systemImage: "questionmark.circle") }
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("needs-a-look-row")
            }
        })
    }
}

private struct BandsTab: View {
    private var app: ShelfModel { .main }
    var body: some View {
        Group {
            if app.bands.isEmpty {
                ContentUnavailableView("No Bands Yet", systemImage: "music.mic", description: Text("They’ll appear here once shows are sorted."))
            } else {
                List(app.bands, id: \.name) { band in
                    NavigationLink(value: ShelfModel.Route.band(band.name)) {
                        LabeledContent(band.name) { Text("\(band.count) shows") }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Bands")
    }
}

private struct SearchTab: View {
    private var app: ShelfModel { .main }
    @State private var text = ""
    var body: some View {
        Group {
            if text.isEmpty {
                ContentUnavailableView("Search Your Shelf", systemImage: "magnifyingglass", description: Text("Find a band, date, venue or song."))
            } else {
                let found = app.search(text)
                if found.isEmpty { ContentUnavailableView.search(text: text) } else { ShelfPage(shows: found) }
            }
        }
        .navigationTitle("Search")
        .searchable(text: $text, prompt: "Band, date, venue or song")
    }
}

private struct SettingsTab: View {
    private var app: ShelfModel { .main }
    var body: some View {
        Form {
            Section("Library") {
                NavigationLink(value: ShelfModel.Route.folders) { Label("Folders", systemImage: "folder") }
                NavigationLink(value: ShelfModel.Route.copyFromMac) { Label("Copy from Your Mac", systemImage: "macbook.and.iphone") }
                    .accessibilityIdentifier("copy-from-mac")
            }
            Section("Purchase") { PurchaseStatus() }
            Section {
                LabeledContent("Version", value: AppInfo.version)
                HelpLinks()
            } header: { Text("About") } footer: { Text("Nothing leaves your devices. There is no account and no tracking.") }
        }
        .navigationTitle("Settings")
    }
}
