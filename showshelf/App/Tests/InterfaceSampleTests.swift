import Foundation
import ShowKit
import Testing
@testable import ShowShelf

/// The samples are the first thing a new listener may see, so the real library has to get them all right.
@MainActor @Test func bundledSamplesSortThemselves() async throws {
    let bundled = try #require(Bundle.main.url(forResource: "Samples", withExtension: nil), "The build made no samples")
    let records = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let folder = records.appending(path: SampleShows.folderName)
    defer { try? FileManager.default.removeItem(at: records) }
    try FileManager.default.createDirectory(at: records, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: bundled, to: folder)

    let library = LibraryStore(directory: records.appending(path: "Records"))
    try await library.addFolder(folder, isAppOwned: true)
    #expect(library.folders.first.map(SampleShows.isSampleFolder) == true)
    #expect(library.needsALook.isEmpty)
    #expect(library.loose.isEmpty)
    let shows = library.shows.map(\.show).sorted { ($0.date.value ?? ShowDate(0)) < ($1.date.value ?? ShowDate(0)) }
    #expect(shows.map { $0.band.value } == ["Gristmill Telegraph", "Low Pines Committee"])
    #expect(shows.map { $0.date.value?.text } == ["1994-08-12", "2011-03-05"])
    #expect(shows.map { $0.place.value?.venue } == ["Tamarack Grange Hall", "Quillback Hall"])
    #expect(shows.first?.tracks.map { $0.title.value } == ["Slow Canal", "Eleven Bridges", "Salt and Kerosene", "Barley in the Snow"])
    #expect(shows.first?.tracks.map(\.segue) == [false, true, false, false])
}
