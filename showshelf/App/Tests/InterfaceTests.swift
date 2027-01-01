#if os(macOS)
import AppKit
#endif
import Foundation
import ShowKit
import Testing
@testable import ShowShelf

private func show(_ id: String = "a", band: String? = "Velvet Tollbooth", date: ShowDate? = ShowDate(1981, 5, 8),
                  venue: String? = "Alder Street Ballroom", tracks: Int = 3, certainty: Certainty = .sure) -> SortedShow {
    SortedShow(id: id, band: Finding(band, certainty), date: Finding(date, certainty),
               place: Finding(venue.map { Place(venue: $0, city: "Fenwick", region: "OR") }, certainty),
               tracks: (0..<tracks).map { n in SortedTrack(number: n + 1, title: Finding("Song \(n + 1)", .sure), file: "\(n + 1).flac", seconds: 60) },
               order: .sure, folders: [])
}

private func shelf(_ show: SortedShow) -> ShelfShow {
    ShelfShow(folderID: UUID(), show: show, isEdited: false, addedAt: .distantPast, isFavorite: false, isAvailable: true)
}

@Suite struct InterfaceText {
    private let us = Locale(identifier: "en_US")

    @Test func datesSayWhatIsMissing() {
        #expect(ShelfText.spine(ShowDate(1981, 5)) == "1981-05-??")
        #expect(ShelfText.spine(nil).count == 10)
        #expect(ShelfText.longDate(ShowDate(1981, 5, 8), locale: us) == "May 8, 1981")
        #expect(ShelfText.longDate(ShowDate(1981, 5), locale: us) == "May 1981")
        #expect(ShelfText.longDate(ShowDate(1981), locale: us) == "1981")
        #expect(ShelfText.longDate(nil) == "Date unknown")
    }

    @Test func blankCountsAsUnknown() {
        #expect(ShelfText.band(show(band: "  ")) == "Band unknown")
        #expect(ShelfText.venue(show(venue: nil)) == "Venue unknown")
        #expect(ShelfText.city(Place(venue: "Somewhere")) == nil)
    }

    @Test func thePagesSayNothingIsCollected() {
        for page in [HelpPage.privacy, .support] { #expect(page.html.contains("We collect no data from the app")) }
    }

    @Test func clocks() {
        #expect(ShelfText.clock(461.9) == "7:41")
        #expect(ShelfText.clock(3723) == "1:02:03")
        #expect(ShelfText.clock(nil) == "–:––")
        #expect(ShelfText.clock(.nan) == "–:––")
    }

    @Test func aPartlyKnownLengthIsNotShown() {
        var one = show()
        #expect(ShelfText.seconds(one) == 180)
        one.tracks[1].seconds = nil
        #expect(ShelfText.length(one) == nil)
    }

    @Test func headingsNeverReorderSongs() {
        var tracks = show(tracks: 6).tracks
        for (index, set) in [SetName.set(1), .set(1), .set(2), nil, .encore(1), .encore(2)].enumerated() { tracks[index].set = set }
        let groups = ShelfText.groups(tracks)
        #expect(groups.map(\.title) == ["Set 1", "Set 2", "Songs", "Encore 1", "Encore 2"])
        #expect(groups.flatMap(\.tracks) == tracks)
        #expect(ShelfText.groups(Array(tracks[...4])).last?.title == "Encore")
        #expect(ShelfText.groups([]).isEmpty)
    }
}

@Suite struct InterfaceOrder {
    @Test func unknownsGoLastBothWays() {
        let shows = [show("x", date: nil), show("b", date: ShowDate(1990)), show("c", date: ShowDate(1979))].map(shelf)
        #expect(ShelfOrder.sections(shows, by: .date, newestFirst: false).map(\.title) == ["1979", "1990", "Date unknown"])
        #expect(ShelfOrder.sections(shows, by: .date, newestFirst: true).map(\.title) == ["1990", "1979", "Date unknown"])
        #expect(ShelfOrder.sections(shows, by: .band, newestFirst: false).first?.shows.map(\.id) == ["c", "b", "x"])
    }

    @Test func arrowKeysKeepTheColumn() {
        let sections = [["a", "b", "c", "d", "e"], ["f"], ["g", "h", "i"]]
        func move(_ id: String?, _ step: ShelfOrder.Step) -> String? { ShelfOrder.neighbor(of: id, step: step, in: sections, columns: 3) }
        #expect(move(nil, .down) == "a")
        #expect(move("b", .down) == "e")
        #expect(move("c", .down) == "e")
        #expect(move("e", .down) == "f")
        #expect(move("f", .down) == "g")
        #expect(move("f", .up) == "d")
        #expect(move("e", .right) == "f")
        #expect(move("a", .left) == "a")
        #expect(move("i", .down) == "i")
    }
}

@Suite struct InterfaceQuestions {
    @Test func datesInEveryShapeTheEngineWrites() {
        #expect(LookQuestions.date("1981-05-08") == ShowDate(1981, 5, 8))
        #expect(LookQuestions.date("1981-05-??") == ShowDate(1981, 5))
        #expect(LookQuestions.date("1981-??-??") == ShowDate(1981))
        #expect(LookQuestions.date("May 8, 1981") == ShowDate(1981, 5, 8))
        #expect(LookQuestions.date("May 1981") == ShowDate(1981, 5))
        #expect(LookQuestions.date("1981-13-08") == nil)
        #expect(LookQuestions.date("some time in spring") == nil)
    }

    @Test func aVenueAloneKeepsTheCity() {
        let known = Place(venue: "Old", city: "Fenwick", region: "OR")
        #expect(LookQuestions.place("Alder Hall", near: known) == Place(venue: "Alder Hall", city: "Fenwick", region: "OR"))
        #expect(LookQuestions.place("Alder Hall, Fenwick, OR", near: nil) == Place(venue: "Alder Hall", city: "Fenwick", region: "OR"))
    }

    @Test func everyUnsureShowGetsAQuestion() {
        var one = show(band: nil, certainty: .unsure)
        one.order = .unsure
        one.tracks[0].title = .unknown
        #expect(LookQuestions.all(for: one).map(\.topic) == [.band, .date, .venue, .songs, .order])
        #expect(LookQuestions.all(for: show()).isEmpty)
    }

    @Test func noButtonThatDoesNothing() {
        var one = show()
        one.questions = [Question(.duplicate, "Same tape?", choices: ["Yes", "No"]), Question(.band, "Who?", choices: ["Orchard Static"])]
        let asked = LookQuestions.all(for: one)
        #expect(asked[0].choices.isEmpty)
        #expect(asked[1].choices.map(\.label) == ["Orchard Static"])
    }
}

@Suite struct InterfaceEditing {
    @Test func savesOnlyWhatChanged() {
        let start = EditDraft(show: show(), saved: nil)
        #expect(start.edit(from: start, saved: nil) == ShowEdit())
        var draft = start
        draft.songs[1].title = "Slow Canal"
        draft.day = nil
        let edit = draft.edit(from: start, saved: nil)
        #expect(edit.titles == [2: "Slow Canal"])
        #expect(edit.date == ShowDate(1981, 5))
        #expect(edit.band == nil && edit.place == nil && edit.order == nil)
    }

    @Test func emptyingAFieldSaysNobodyKnows() {
        let start = EditDraft(show: show(), saved: nil)
        var draft = start
        draft.band = " "; draft.year = ""; draft.venue = ""
        let edit = draft.edit(from: start, saved: nil)
        #expect(edit == ShowEdit(unknown: [.band, .date, .venue]))
        draft.city = ""; draft.region = ""
        #expect(draft.edit(from: start, saved: nil).unknown == [.band, .date, .place])
    }

    @Test func nobodyKnowsCanBeSaidOfAnEmptyFieldAndTakenBack() {
        let start = EditDraft(show: show(band: nil), saved: nil)
        #expect(start.edit(from: start, saved: nil).unknown == nil)
        var draft = start
        draft.set(.band, unknown: true, original: start)
        let saved = draft.edit(from: start, saved: nil)
        #expect(saved == ShowEdit(unknown: [.band]))
        let again = EditDraft(show: show(band: nil), saved: saved)
        #expect(again.edit(from: again, saved: saved) == saved)
        draft = again
        draft.set(.band, unknown: false, original: again)
        #expect(draft.edit(from: again, saved: saved).isEmpty)
        draft.band = "Orchard Static"
        #expect(draft.edit(from: again, saved: saved) == ShowEdit(band: "Orchard Static"))
    }

    @Test func turningItOffBringsBackWhatWasThere() {
        let start = EditDraft(show: show(), saved: nil)
        var draft = start
        for field in [ShowEdit.Field.band, .date, .venue, .place] { draft.set(field, unknown: true, original: start) }
        #expect(draft.edit(from: start, saved: nil).unknown == [.band, .date, .place])
        for field in [ShowEdit.Field.band, .date, .venue, .place] { draft.set(field, unknown: false, original: start) }
        #expect(draft == start)
    }

    @Test func anUnknownVenueReplacesOneTypedBefore() {
        let saved = ShowEdit(place: Place(venue: "Alder Hall", city: "Fenwick", region: "OR"))
        let start = EditDraft(show: saved.applied(to: show()), saved: saved)
        var draft = start
        draft.set(.venue, unknown: true, original: start)
        #expect(draft.edit(from: start, saved: saved) == ShowEdit(place: Place(city: "Fenwick", region: "OR"), unknown: [.venue]))
    }

    @Test func iDontKnowSettlesAQuestionAndAnAnswerReplacesIt() {
        let one = show(certainty: .unsure)
        #expect(LookQuestions.field(for: .venue, in: one) == .venue)
        #expect(LookQuestions.field(for: .venue, in: show(venue: nil)) == .place)
        #expect(LookQuestions.field(for: .songs, in: one) == nil)
        var edit = ShowEdit(band: "Old Answer")
        LookQuestions.applyUnknown(.band, to: &edit)
        #expect(edit == ShowEdit(unknown: [.band]))
        #expect(!LookQuestions.all(for: edit.applied(to: one)).map(\.topic).contains(.band))
        LookQuestions.apply(.band("Orchard Static"), to: &edit)
        #expect(edit == ShowEdit(band: "Orchard Static"))
    }

    @Test func titlesFollowTheSongAfterReordering() {
        var saved = ShowEdit()
        saved.order = [3, 1, 2]
        let start = EditDraft(show: show(), saved: saved)
        var draft = start
        draft.songs[0].title = "Eleven Bridges"
        let edit = draft.edit(from: start, saved: saved)
        #expect(edit.titles == [3: "Eleven Bridges"])
        #expect(edit.order == [3, 1, 2])
    }

    @Test func impossibleDatesAreCaught() {
        var draft = EditDraft(show: show(), saved: nil)
        draft.month = 2; draft.day = 31
        #expect(draft.date == .some(ShowDate(1981, 2, 28)))
        draft.year = "81"
        #expect(!draft.isValid)
        draft.year = ""
        #expect(draft.isValid)
    }
}

#if os(macOS)
@MainActor @Suite struct InterfaceSoundOutput {
    @Test func theSoundSettingsExist() { #expect(NSWorkspace.shared.urlForApplication(toOpen: SoundOutput.settings) != nil) }
}
#endif
