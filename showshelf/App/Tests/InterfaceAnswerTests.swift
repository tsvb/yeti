import Foundation
import ShowKit
import Testing
@testable import ShowShelf

/// What can be tapped under a question.
@Suite struct GroupingQuestions {
    private func asked(_ topic: Question.Topic, _ change: (inout SortedShow) -> Void, beside shelf: [ShelfShow] = []) -> [LookQuestion.Choice] {
        var show = SortedShow.sample()
        change(&show)
        show.questions = [Question(topic, "?")]
        return LookQuestions.all(for: show, beside: shelf).first { $0.topic == topic }?.choices ?? []
    }

    @Test func aQuestionAboutGroupingOffersTheOneThingToDo() {
        #expect(asked(.grouping) { $0.origin = ShowOrigin(.joined, parts: [["a"], ["b"], ["c"]]) } == [.init(label: "Separate into 3 Shows", answer: .regroup)])
        #expect(asked(.grouping) { $0.origin = ShowOrigin(.divided, parts: [["a"], ["b"]]) } == [.init(label: "Put Back as One Show", answer: .regroup)])
        #expect(asked(.grouping) { _ in }.isEmpty)
    }

    @Test func whatIsKnownCanBeTapped() {
        #expect(asked(.date) { $0.date = Finding(ShowDate(1977, 5), .unsure) }.map(\.answer) == [.date(ShowDate(1977, 5))])
        #expect(asked(.date) { $0.date = .unknown }.isEmpty)
        #expect(asked(.venue) { $0.place = Finding(Place(city: "Ithaca"), .unsure) }.isEmpty)
    }

    @Test func anotherTapeOfTheNightLendsItsVenueOrBand() {
        let tape = SortedShow.sample(id: "tape")
        var guess = tape
        guess.id = "guess"; guess.place = Finding(Place(venue: "Nowhere"), .unsure)
        let shelf = [ShelfShow.sample(tape), .sample(guess)]
        #expect(asked(.venue, { $0.place = .unknown }, beside: shelf).map(\.label) == ["Barton Hall, Ithaca, NY"])
        #expect(asked(.band, { $0.band = .unknown }, beside: shelf).map(\.label) == ["The Lamplighters"])
        #expect(asked(.venue, { $0.place = .unknown; $0.date = Finding(ShowDate(1977), .unsure) }, beside: shelf).isEmpty)
        // Offered, and no more than that.
        var open = SortedShow.sample(place: nil)
        open.questions = [Question(.venue, "?")]
        _ = LookQuestions.all(for: open, beside: shelf)
        #expect(open.place.value == nil && !open.isSorted)
    }
}
