import Foundation
import ShowKit

/// One plain question about one show, with answers that can be tapped.
struct LookQuestion: Hashable, Identifiable {
    struct Choice: Hashable { var label: String; var answer: Answer }
    /// `regroup`: take this show apart, or put it back together.
    enum Answer: Hashable { case band(String), date(ShowDate), place(Place), regroup }
    var id: Int
    var topic: Question.Topic
    var text: String
    var choices: [Choice]
}

enum LookQuestions {
    /// The engine's own questions first, then one for anything it left unsure without asking.
    /// `shelf`: the shows beside it, where a question without an answer to tap may find one. An answer offered is never taken as given.
    static func all(for show: SortedShow, beside shelf: [ShelfShow] = []) -> [LookQuestion] {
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
            var choices = question.choices.compactMap { choice in
                answer(choice, topic: question.topic, show: show).map { LookQuestion.Choice(label: label(choice, $0), answer: $0) }
            }
            if choices.isEmpty { choices = candidates(for: question.topic, show, beside: shelf) }
            return LookQuestion(id: index, topic: question.topic, text: question.text, choices: choices)
        }
    }

    /// What can be tapped where the engine asks without offering anything: what it did find out, or what it is sure of for the same night
    /// in the folder beside this one.
    private static func candidates(for topic: Question.Topic, _ show: SortedShow, beside shelf: [ShelfShow]) -> [LookQuestion.Choice] {
        func others(_ isSame: (SortedShow) -> Bool) -> [SortedShow] { shelf.lazy.map(\.show).filter { $0.id != show.id && isSame($0) } }
        func few(_ found: [LookQuestion.Choice]) -> [LookQuestion.Choice] { Array(found.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }.prefix(3)) }
        let night = show.date.value.flatMap { $0.isComplete ? $0 : nil }
        switch topic {
        case .band:
            if let own = ShelfText.filled(show.band.value) { return [.init(label: own, answer: .band(own))] }
            guard let night, let room = show.place.value, room.venue != nil else { return [] }
            return few(others { $0.date.value == night && $0.place.value == room && $0.band.certainty > .unsure }.compactMap { other in
                ShelfText.filled(other.band.value).map { .init(label: $0, answer: .band($0)) }
            })
        case .date:
            return show.date.value.map { [.init(label: ShelfText.longDate($0), answer: .date($0))] } ?? []
        case .venue:
            if let own = show.place.value, let text = placeText(own) { return [.init(label: text, answer: .place(own))] }
            guard let night, let band = ShelfText.filled(show.band.value) else { return [] }
            return few(others { $0.date.value == night && $0.band.value == band && $0.place.certainty > .unsure }.compactMap { other in
                guard let place = other.place.value, let text = placeText(place) else { return nil }
                return .init(label: text, answer: .place(place))
            })
        case .grouping:
            return show.origin.map { [.init(label: ShelfText.regroup($0), answer: .regroup)] } ?? []
        case .songs, .order, .duplicate: return []
        }
    }

    /// Nil when an answer is only words: the screen then offers "right as it is" or the full editor, and never
    /// a button that would do nothing.
    static func answer(_ choice: String, topic: Question.Topic, show: SortedShow) -> LookQuestion.Answer? {
        switch topic {
        case .band: ShelfText.filled(choice).map { .band($0) }
        case .date: date(choice).map { .date($0) }
        case .venue: place(choice, near: show.place.value).map { .place($0) }
        case .songs, .order, .duplicate, .grouping: nil
        }
    }

    /// Not for `regroup`, which corrects nothing in the show itself.
    static func apply(_ answer: LookQuestion.Answer, to edit: inout ShowEdit) {
        switch answer {
        case .band(let name): edit.band = name; edit.unknown?.remove(.band)
        case .date(let date): edit.date = date; edit.unknown?.remove(.date)
        case .place(let place): edit.place = place; edit.unknown?.subtract([.place, .venue])
        case .regroup: break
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
