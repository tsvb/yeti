import Foundation
import ShowKit
import Testing
@testable import ShowShelf

/// "I don’t know" is a person's answer. It settles the question, and no later scan may fill the field in again.
@MainActor struct InterfaceUnknownTests {
    @Test func nobodyKnowsIsAnAnswer() {
        var show = SortedShow.sample()
        show.questions = [Question(.band, "Who is this?"), Question(.date, "When was this?"), Question(.venue, "Where was this?")]
        let edit = ShowEdit(unknown: [.band, .date, .venue])
        let answered = edit.applied(to: show)
        #expect(answered.band.value == nil && answered.date.value == nil)
        #expect(answered.place.value == Place(city: "Ithaca", region: "NY"))
        #expect(answered.isSorted)
        #expect(LookQuestions.all(for: answered).isEmpty)
        let nowhere = ShowEdit(isConfirmed: true, unknown: [.place]).applied(to: show)
        #expect(nowhere.place.value == nil && nowhere.isSorted)
        #expect(ShowEdit(unknown: [.venue]).applied(to: .sample(place: Place(venue: "Barton Hall"))).place.value == nil)
    }

    @Test func correctionsSavedEarlierStillOpen() throws {
        let old = Data(#"{"band":"Mine","titles":{},"isConfirmed":false}"#.utf8)
        #expect(try JSONDecoder().decode(ShowEdit.self, from: old) == ShowEdit(band: "Mine"))
        var entry = ListenerEntry(folderID: UUID(), tracks: [])
        entry.band = "Mine"
        let saved = try JSONEncoder().encode(entry)
        #expect(!String(decoding: saved, as: UTF8.self).contains("unknown"))
        #expect(try JSONDecoder().decode(ListenerEntry.self, from: saved) == entry)
    }

    @Test func aRescanNeverFillsItInAgain() async throws {
        let folder = try TestFolder()
        try folder.addShow("A", songs: ["One", "Two"])
        let store = folder.store()
        try await store.addFolder(folder.root)
        let id = try #require(store.shows.first).id
        #expect(store.shows[0].show.band.value != nil, "The scan has to find a band, or this proves nothing")
        store.apply(ShowEdit(unknown: [.band, .date, .place]), to: id)
        #expect(store.shows[0].show.band.value == nil)

        try folder.write("A/3.flac", "A|Three")
        await store.rescan()
        #expect(store.shows.count == 1 && store.shows[0].show.tracks.count == 3)
        #expect(store.shows[0].show.band.value == nil && store.shows[0].show.date.value == nil && store.shows[0].show.place.value == nil)

        let relaunched = folder.store()
        await relaunched.load()
        await relaunched.rescan()
        #expect(relaunched.shows.count == 1 && relaunched.shows[0].show.band.value == nil && relaunched.shows[0].isEdited)
        relaunched.clearEdit(for: relaunched.shows[0].id)
        #expect(relaunched.shows[0].show.band.value != nil)
    }
}
