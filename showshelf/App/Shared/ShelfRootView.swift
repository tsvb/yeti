import ShowKit
import SwiftUI

struct ShelfRootView: View {
    var body: some View {
        ContentUnavailableView(AppInfo.name, systemImage: "music.note.list", description: Text("Add a folder of shows to begin."))
    }
}
