import SwiftUI

/// The menu bar. Every action in the window is here too, so the whole app works from the keyboard.
struct ShelfCommands: Commands {
    @Bindable var app: ShelfModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add a Folder…") { app.isChoosingFolder = true }.keyboardShortcut("o")
            Button("Look for New Shows") { app.rescan() }.keyboardShortcut("r").disabled(app.folders.isEmpty || app.scan != .idle)
        }
        CommandGroup(after: .textEditing) {
            Button("Find a Show") {
                app.section = .shows
                app.path = []
                app.wantsSearch = true
            }
            .keyboardShortcut("f")
        }
        CommandGroup(before: .sidebar) {
            Button("Shows") { app.section = .shows }.keyboardShortcut("1")
            Button("Needs a Look") { app.section = .needsALook }.keyboardShortcut("2")
            Button("Favorites") { app.section = .favorites }.keyboardShortcut("3")
            Button("Folders") { app.section = .folders }.keyboardShortcut("4")
            Button("iPhone") { app.section = .phone }.keyboardShortcut("5")
            Divider()
            LayoutCommands()
            Divider()
            Button("Back") { if !app.path.isEmpty { app.path.removeLast() } }.keyboardShortcut("[").disabled(app.path.isEmpty)
            Button(app.isQueueShown ? "Hide Up Next" : "Show Up Next") { app.isQueueShown.toggle() }.keyboardShortcut("u", modifiers: [.command, .option])
            Divider()
        }
        CommandMenu("Show") {
            if let item = app.frontShow {
                ShowActions(item: item).labelStyle(.titleOnly)
            } else {
                Text("Open a show to use this menu")
            }
        }
        CommandMenu("Controls") {
            let player = app.player
            Button(player.isPlaying ? "Pause" : "Play") { player.togglePlayPause() }
                .keyboardShortcut(.space, modifiers: []).disabled(player.current == nil)
            Button("Next Song") { player.next() }.keyboardShortcut(.rightArrow).disabled(!player.hasNext)
            Button("Previous Song") { player.previous() }.keyboardShortcut(.leftArrow).disabled(player.current == nil)
            Button("Skip Ahead 15 Seconds") { player.seek(by: 15) }.keyboardShortcut(.rightArrow, modifiers: [.command, .option]).disabled(player.current == nil)
            Button("Skip Back 15 Seconds") { player.seek(by: -15) }.keyboardShortcut(.leftArrow, modifiers: [.command, .option]).disabled(player.current == nil)
            Divider()
            Button("Volume Up") { player.volume = min(1, player.volume + 0.1) }.keyboardShortcut(.upArrow)
            Button("Volume Down") { player.volume = max(0, player.volume - 0.1) }.keyboardShortcut(.downArrow)
            Button("AirPlay and Sound Output…") { SoundOutput.choose() }
            Divider()
            Toggle("Shuffle", isOn: Binding { player.isShuffled } set: { player.setShuffled($0) })
            Picker("Repeat", selection: Binding { player.repeatMode } set: { player.repeatMode = $0 }) {
                Text("Off").tag(PlayerModel.RepeatMode.off)
                Text("Queue").tag(PlayerModel.RepeatMode.all)
                Text("Song").tag(PlayerModel.RepeatMode.one)
            }
            Divider()
            Button("Go to Playing Show") { if let id = player.current?.showID { app.open(show: id) } }.keyboardShortcut("l").disabled(player.current == nil)
        }
    }
}

private struct LayoutCommands: View {
    @AppStorage("shelfLayout") private var layout: ShelfLayout = .cards
    var body: some View {
        Picker("Layout", selection: $layout) { ForEach(ShelfLayout.allCases) { Text($0.label).tag($0) } }.pickerStyle(.inline)
    }
}
