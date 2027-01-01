import Foundation
import ShowKit
import Testing
@testable import ShowShelf

/// What can be tapped under a question.
@Suite struct GroupingQuestions {
    private func asked(_ topic: Question.Topic, _ change: (inout SortedShow) -> Void) -> [LookQuestion.Choice] {
        var show = SortedShow.sample()
        change(&show)
        show.questions = [Question(topic, "?")]
        return LookQuestions.all(for: show).first { $0.topic == topic }?.choices ?? []
    }

    @Test func aQuestionAboutGroupingOffersTheOneThingToDo() {
        #expect(asked(.grouping) { $0.origin = ShowOrigin(.joined, parts: [["a"], ["b"], ["c"]]) } == [.init(label: "Separate into 3 Shows", answer: .regroup)])
        #expect(asked(.grouping) { $0.origin = ShowOrigin(.divided, parts: [["a"], ["b"]]) } == [.init(label: "Put Back as One Show", answer: .regroup)])
        #expect(asked(.grouping) { _ in }.isEmpty)
    }
}
