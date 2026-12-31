import SwiftUI

/// Shown when the free shows are used up. Says what it costs, what it gives, and what stays free.
struct UnlockSheet: View {
    private var app: ShelfModel { .main }
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Play your whole shelf").font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                        Group {
                            if app.freeShowsLeft == 0 {
                                Text("You’ve used your \(UnlockStore.freeShows) free shows. One purchase opens the rest, on your Mac and your iPhone. No subscription.")
                            } else {
                                Text("Your first \(UnlockStore.freeShows) shows are free, and you have \(app.freeShowsLeft) left. One purchase opens the rest, on your Mac and your iPhone. No subscription.")
                            }
                        }
                        .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Play every show you own", systemImage: "play.circle")
                        Label("Copy any show to your iPhone", systemImage: "iphone")
                        Label("Both devices, paid once", systemImage: "checkmark.circle")
                        if app.lookup != nil { Label("An optional online lookup for shows that need a look", systemImage: "text.magnifyingglass") }
                    }
                    PurchaseButtons()
                    Text("Always free: sorting, browsing and fixing your whole collection, and your first \(UnlockStore.freeShows) shows.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 460, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Not Now") { dismiss() } } }
        }
        #if os(macOS)
        .frame(width: 520, height: 520)
        #endif
        .onChange(of: app.isUnlocked) { if app.isUnlocked { dismiss() } }
        .accessibilityIdentifier("unlock-sheet")
    }
}

/// Buy and Restore, with every state the App Store can leave them in.
struct PurchaseButtons: View {
    private var app: ShelfModel { .main }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let price = app.price {
                Button { app.buy() } label: {
                    Text("Unlock for \(price)").frame(maxWidth: .infinity, minHeight: 28)
                }
                .mainAction()
                .controlSize(.large)
                .accessibilityIdentifier("buy")
            } else if app.unlock.isPriceMissing {
                Label("The App Store can’t be reached. Check your connection and try again.", systemImage: "wifi.slash").font(.callout)
                Button("Try Again") { Task { await app.unlock.loadPrice() } }.controlSize(.large)
            } else {
                ProgressView("Asking the App Store for the price").frame(maxWidth: .infinity)
            }
            if app.unlock.isPending { Label("Waiting for approval. It unlocks by itself.", systemImage: "hourglass").font(.callout) }
            if let error = app.unlock.errorText { Label(error, systemImage: "exclamationmark.triangle").font(.callout) }
            HStack {
                Button("Restore Purchase") { app.restore() }.buttonStyle(.borderless).frame(minHeight: 44).accessibilityIdentifier("restore")
                if app.unlock.isWorking { ProgressView().controlSize(.small) }
            }
        }
        .disabled(app.unlock.isWorking)
        .task { if app.price == nil { await app.unlock.loadPrice() } }
    }
}

/// For Settings: where the listener stands.
struct PurchaseStatus: View {
    private var app: ShelfModel { .main }
    /// Its own sheet, because the Mac's Settings is a window of its own.
    @State private var isUnlocking = false

    var body: some View {
        if app.isUnlocked {
            Label("Everything is unlocked. Thank you.", systemImage: "checkmark.circle")
        } else {
            LabeledContent("Free shows left") { Text("\(app.freeShowsLeft) of \(UnlockStore.freeShows)").monospacedDigit() }
            Button("Unlock Everything…") { isUnlocking = true }
                .accessibilityIdentifier("unlock-from-settings")
                .sheet(isPresented: $isUnlocking) { UnlockSheet() }
            Button("Restore Purchase") { app.restore() }.disabled(app.unlock.isWorking).accessibilityIdentifier("restore")
            if let error = app.unlock.errorText { Label(error, systemImage: "exclamationmark.triangle").font(.callout) }
        }
    }
}
