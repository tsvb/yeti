import ShowKit

/// `--doubt`, for measuring only and off unless asked for: what if a fact that is only likely, or a venue that nobody set down by itself, were a question too?
/// The app has no such switch.
enum Doubt {
    static func sort(_ files: [InputFile], _ isOn: Bool) -> SortResult {
        var r = Sorter.sort(files)
        if isOn { for i in r.shows.indices { r.shows[i] = doubted(r.shows[i], files) } }
        return r
    }

    static func doubted(_ show: SortedShow, _ files: [InputFile]) -> SortedShow {
        var s = show
        func ask(_ topic: Question.Topic, _ text: String, _ choice: String) {
            if !s.questions.contains(where: { $0.topic == topic }) { s.questions.append(Question(topic, text, choices: [choice])) }
        }
        if s.band.certainty == .likely, let v = s.band.value { s.band.certainty = .unsure; ask(.band, "Did \(v) play this show?", v) }
        if s.date.certainty == .likely, let v = s.date.value { s.date.certainty = .unsure; ask(.date, "Was this show on \(v.text)?", v.text) }
        if s.place.certainty > .unsure, let p = s.place.value, s.place.certainty == .likely || p.venue.map({ !Lookup.isWrittenAlone($0, show, files) }) ?? false {
            s.place.certainty = .unsure
            let text = [p.venue, p.city, p.region].compactMap(\.self).joined(separator: ", ")
            ask(.venue, "Was this show at \(text)?", text)
        }
        return s
    }
}
