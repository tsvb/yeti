import SwiftUI

struct MacSettings: View {
    @Environment(ShelfModel.self) private var app

    var body: some View {
        @Bindable var app = app
        TabView {
            Form {
                Section("Purchase") { PurchaseStatus() }
                Section {
                    LabeledContent("Version", value: AppInfo.version)
                    HelpLinks()
                } header: { Text("About") } footer: { Text("Nothing leaves your devices. There is no account and no tracking.") }
            }
            .formStyle(.grouped)
            .tabItem { Label("General", systemImage: "gearshape") }
            FoldersPage()
                .fileImporter(isPresented: $app.isChoosingFolder, allowedContentTypes: [.folder], allowsMultipleSelection: true) { result in
                    if case .success(let urls) = result { app.addFolders(urls) }
                }
                .tabItem { Label("Folders", systemImage: "folder") }
        }
        .frame(width: 520, height: 420)
        .accessibilityIdentifier("settings")
    }
}
