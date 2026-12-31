import Foundation
import ShowKit

/// One plain question about one show, with answers that can be tapped.
struct LookQuestion: Hashable, Identifiable {
    struct Choice: Hashable { var label: String; var answer: Answer }
    enum Answer: Hashable {
        case band(String), date(ShowDate), place(Place)
        /// One title for each song on screen, or the numbers on screen in a new order.
        case titles([String]), order([Int])
    }
    var id: Int
    var topic: Question.Topic
    var text: String
    var choices: [Choice]
}

enum LookQuestions {
    /// The engine's own questions first, then one for anything it left unsure without asking.
    static func all(for show: SortedShow) -> [LookQuestion] {
        var asked = show.questions
        let topics = Set(asked.map(\.topic))
        if show.band.certainty == .unsure, !topics.contains(.band) {
            asked.append(Question(.band, String(localized: "Who is playing?"), choices: [show.band.value].compactMap(\.self)))
        }
        if show.date.certainty == .unsure, !topics.contains(.date) {
            asked.append(Question(.date, String(localized: "When was this show?"), choices: [show.date.value?.text].compactMap(\.self)))
        }
        if show.place.certainty == .unsure, !topics.contains(.venue) {
            asked.append(Question(.venue, String(localized: "Where was this show?"), choices: [placeText(show.place.value)].compactMap(\.self)))
        }
        if !topics.contains(.songs), show.tracks.contains(where: { $0.title.certainty == .unsure }) {
            asked.append(Question(.songs, String(localized: "Are these song titles right?")))
        }
        if show.order == .unsure, !topics.contains(.order) {
            asked.append(Question(.order, String(localized: "Are the songs in the right order?")))
        }
        return asked.enumerated().map { index, question in
            LookQuestion(id: index, topic: question.topic, text: question.text, choices: question.choices.compactMap { choice in
                answer(choice, topic: question.topic, show: show).map { .init(label: label(choice, $0), answer: $0) }
            })
        }
    }

    /// Nil when an answer is only words: the screen then offers "right as it is" or the full editor, and never
    /// a button that would do nothing.
    static func answer(_ choice: String, topic: Question.Topic, show: SortedShow) -> LookQuestion.Answer? {
        switch topic {
        case .band: ShelfText.filled(choice).map { .band($0) }
        case .date: date(choice).map { .date($0) }
        case .venue: place(choice, near: show.place.value).map { .place($0) }
        case .songs: titles(choice, show: show).map { .titles($0) }
        case .order: order(choice, show: show).map { .order($0) }
        case .duplicate, .grouping: nil
        }
    }

    /// "Opener / Closer": only when there is one title for every song.
    private static func titles(_ choice: String, show: SortedShow) -> [String]? {
        let titles = choice.components(separatedBy: " / ").compactMap(ShelfText.filled)
        return titles.count == show.tracks.count ? titles : nil
    }

    /// The same songs, by title or file name, in another order. Nil when two songs share a name: which is which is a person's guess.
    private static func order(_ choice: String, show: SortedShow) -> [Int]? {
        let names = show.tracks.map { $0.title.value ?? ($0.file as NSString).lastPathComponent }
        let numbers = Dictionary(zip(names, show.tracks.map(\.number)), uniquingKeysWith: { first, _ in first })
        let order = choice.components(separatedBy: " / ").compactMap { numbers[$0] }
        return numbers.count == names.count && order.count == names.count && Set(order).count == order.count ? order : nil
    }

    static func apply(_ answer: LookQuestion.Answer, to edit: inout ShowEdit) {
        switch answer {
        case .band(let name): edit.band = name; edit.unknown?.remove(.band)
        case .date(let date): edit.date = date; edit.unknown?.remove(.date)
        case .place(let place): edit.place = place; edit.unknown?.subtract([.place, .venue])
        case .titles(let titles):
            // Corrections are kept by the engine's own numbers, which differ from the ones on screen once songs were moved.
            for (index, title) in titles.enumerated() { edit.titles[edit.order.flatMap { $0.indices.contains(index) ? $0[index] : nil } ?? index + 1] = title }
        case .order(let numbers):
            let engine = edit.order
            edit.order = numbers.map { number in engine.flatMap { $0.indices.contains(number - 1) ? $0[number - 1] : nil } ?? number }
        }
        if edit.unknown?.isEmpty == true { edit.unknown = nil }
    }

    /// What "I don’t know" means for a question, or nil for one about songs or files. A known city stays.
    static func field(for topic: Question.Topic, in show: SortedShow) -> ShowEdit.Field? {
        switch topic {
        case .band: .band
        case .date: .date
        case .venue: ShelfText.city(show.place.value) == nil ? .place : .venue
        case .songs, .order, .duplicate, .grouping: nil
        }
    }

    static func applyUnknown(_ field: ShowEdit.Field, to edit: inout ShowEdit) {
        switch field {
        case .band: edit.band = nil
        case .date: edit.date = nil
        case .place: edit.place = nil
        case .venue: edit.place?.venue = nil
        }
        edit.unknown = (edit.unknown ?? []).union([field])
    }

    private static func label(_ choice: String, _ answer: LookQuestion.Answer) -> String {
        if case .date(let date) = answer { ShelfText.longDate(date) } else { choice }
    }

    /// "1977-05-08", "1977-05-??", "1977", "May 8, 1977".
    static func date(_ text: String) -> ShowDate? {
        let text = text.trimmingCharacters(in: .whitespaces)
        let parts = text.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        if let year = parts.first.flatMap(Int.init), (1900...2100).contains(year), parts.count <= 3 {
            func part(_ index: Int, _ range: ClosedRange<Int>) -> Int?? {
                guard index < parts.count, !parts[index].allSatisfy({ $0 == "?" || $0 == "x" || $0 == "X" }) else { return .some(nil) }
                guard let number = Int(parts[index]), range.contains(number) else { return nil }
                return number
            }
            guard let month = part(1, 1...12), let day = part(2, 1...31) else { return nil }
            return ShowDate(year, month, month == nil ? nil : day)
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .gmt
        for format in ["MMMM d, yyyy", "MMM d, yyyy", "MMMM yyyy"] {
            formatter.dateFormat = format
            guard let instant = formatter.date(from: text) else { continue }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            let found = calendar.dateComponents([.year, .month, .day], from: instant)
            guard let year = found.year else { continue }
            return ShowDate(year, found.month, format.contains("d,") ? found.day : nil)
        }
        return nil
    }

    /// "Barton Hall, Ithaca, NY". A venue on its own keeps the city already found.
    static func place(_ text: String, near known: Place?) -> Place? {
        let parts = text.split(separator: ",").compactMap { ShelfText.filled(String($0)) }
        guard let venue = parts.first else { return nil }
        if parts.count == 1 { return Place(venue: venue, city: known?.city, region: known?.region, country: known?.country) }
        // A venue name may hold commas itself; the last one or two parts are the city and state.
        if parts.count == 2 { return Place(venue: venue, city: parts[1]) }
        return Place(venue: parts.dropLast(2).joined(separator: ", "), city: parts[parts.count - 2], region: parts[parts.count - 1])
    }

    static func placeText(_ place: Place?) -> String? {
        guard let venue = ShelfText.filled(place?.venue) else { return nil }
        return [venue, ShelfText.city(place)].compactMap(\.self).joined(separator: ", ")
    }
}
