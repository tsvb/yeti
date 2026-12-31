import SwiftUI

/// The first screen, once: what the app does, and the one thing to do next.
struct FirstRunView: View {
    @Environment(ShelfModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your live recordings, sorted.").font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Text("Choose the folder where you keep your shows. \(AppInfo.name) works out the band, date, venue and songs.")
                        .font(.title3).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 16) {
                    point("Your files stay as they are", "Nothing is moved, renamed or deleted.", "folder")
                    point("One question at a time", "If something isn’t clear, you’re asked. Guesses are marked.", "questionmark.circle")
                    point("Nothing leaves your devices", "No account, and no internet needed.", "lock")
                }
                Button { app.isChoosingFolder = true } label: {
                    Text("Add a Folder").frame(maxWidth: .infinity, minHeight: 28)
                }
                .mainAction()
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("add-folder")
                Button { app.addSamples() } label: { Text("Try the Sample Shows").frame(maxWidth: .infinity, minHeight: 28) }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .padding(.top, -16)
                    .accessibilityIdentifier("try-samples")
                #if os(iOS)
                NavigationLink("Copy shows from your Mac instead", value: ShelfModel.Route.copyFromMac)
                    .frame(maxWidth: .infinity, minHeight: 44)
                #else
                Text("You can also drop a folder on this window.").font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                #endif
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 460, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center)
        .accessibilityIdentifier("first-run")
    }

    private func point(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(.secondary)
            }
        } icon: { Image(systemName: symbol).foregroundStyle(.tint) }
        .accessibilityElement(children: .combine)
    }
}
