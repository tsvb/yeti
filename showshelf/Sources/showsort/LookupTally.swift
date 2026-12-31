import Foundation
import ShowKit

/// Where a wrong or needless answer comes from: the reader or the merge. Totals only, unless `detail` is given.
final class LookupTally {
    private typealias Topic = Question.Topic
    private static let topics: [Topic] = [.band, .date, .venue, .songs, .order, .duplicate, .grouping]
    private static let relations: [(Lookup.Relation, String)] = [(.same, "same as the app"), (.alike, "taken for the same"), (.stated, "different, stated"), (.guess, "different, a guess"), (.silent, "null")]
    private struct Fact: Hashable { var topic: Topic, relation: Lookup.Relation, isRight: Bool, a: String, b: String, c: String }
    private struct Raised: Hashable { var topic: Topic, isRight: Bool }

    private var facts: [Fact: Int] = [:], raised: [Raised: Int] = [:]
    /// Likely facts the reader found nothing for: right by the sheet, and wrong.
    private var unsupported: [Topic: (right: Int, wrong: Int)] = [:]
    private var strict = ScoreReport(), lenient = ScoreReport()

    func read(_ old: SortResult, _ was: ScoreReport, _ replies: [Int: (LookupReply, LookupRequest)], _ files: [InputFile], _ c: Corpus.Case, detail: Bool, out: (String) -> Void) {
        var alone = [old, old]
        for k in old.shows.indices { for g in 0...1 { alone[g].shows[k] = Lookup.alone(replies[k]?.0, old.shows[k], replies[k]?.1, acceptingGuesses: g == 1) } }
        let said = Scoring.score(alone[1], files: files, answers: c.answer)
        strict += Scoring.score(alone[0], files: files, answers: c.answer)
        lenient += said
        let merged = [Lookup.Disagreement.ask, .replaceWeaker, .readerLeads].map { how in
            old.shows.indices.map { k in replies[k].map { Lookup.merge($0.0, into: old.shows[k], request: $0.1, disagreement: how) } ?? old.shows[k] }
        }
        var result = old
        result.shows = merged[0]
        let now = Scoring.score(result, files: files, answers: c.answer)
        for x in was.shows {
            guard let k = old.shows.firstIndex(where: { $0.id == x.show }) else { continue }
            let show = old.shows[k], reader = said.shows.first { $0.show == x.show && $0.answer == x.answer }
            func isRight(_ t: Topic) -> Bool { reader.map { !$0.problems.contains { $0.topic == t } } ?? false }
            func did(_ new: SortedShow, _ t: Topic) -> String {
                if Lookup.value(new, t) != Lookup.value(show, t) { return "replaced" }
                return new.questions.filter { $0.topic == t } != show.questions.filter { $0.topic == t } ? "question" : "nothing"
            }
            for t in Self.topics where x.problems.contains(where: { $0.topic == t && $0.confident }) {
                let f = Fact(topic: t, relation: Lookup.relation(replies[k]?.0, show, replies[k]?.1, t), isRight: isRight(t), a: did(merged[0][k], t), b: did(merged[1][k], t), c: did(merged[2][k], t))
                facts[f, default: 0] += 1
                if detail { out("wrong fact: \(c.name) #\((x.answer ?? -1) + 1) \(t.rawValue): app “\(Lookup.value(show, t))” (\(Self.certainty(show, t))), reader “\(Lookup.value(alone[1].shows[k], t))” \(f.relation), \(f.isRight ? "right" : "not right"), A \(f.a), B \(f.b), C \(f.c)") }
            }
            if let reply = replies[k] {
                for (t, c) in [(Topic.band, show.band.certainty), (.date, show.date.certainty), (.venue, show.place.certainty), (.songs, show.tracks.map(\.title.certainty).min() ?? .unsure)]
                where c == .likely && Lookup.relation(reply.0, show, reply.1, t) == .silent {
                    if x.problems.contains(where: { $0.topic == t && $0.confident }) { unsupported[t, default: (0, 0)].wrong += 1 } else { unsupported[t, default: (0, 0)].right += 1 }
                }
            }
            guard x.outcome == .right || x.outcome == .rightlyUnknown, now.shows.first(where: { $0.show == x.show && $0.answer == x.answer })?.outcome == .askedForHelp else { continue }
            for t in Self.topics where did(merged[0][k], t) == "question" {
                raised[Raised(topic: t, isRight: isRight(t)), default: 0] += 1
                if detail { out("raised: \(c.name) #\((x.answer ?? -1) + 1) \(t.rawValue): app “\(Lookup.value(show, t))”, reader “\(Lookup.value(alone[1].shows[k], t))”, \(isRight(t) ? "right" : "wrong")") }
            }
        }
    }

    private static func certainty(_ s: SortedShow, _ t: Topic) -> String {
        switch t {
        case .band: "\(s.band.certainty) \(s.band.evidence)"
        case .date: "\(s.date.certainty) \(s.date.evidence)"
        case .venue: "\(s.place.certainty) \(s.place.evidence)"
        case .songs: Set(s.tracks.map { "\($0.title.certainty) \($0.title.evidence)" }).sorted().joined(separator: ", ")
        default: "\(s.order)"
        }
    }

    func tell(_ out: (String) -> Void) {
        func row(_ name: String, _ values: [String]) { out(name.padding(toLength: 34, withPad: " ", startingAt: 0) + values.map { String(repeating: " ", count: max(1, 11 - $0.count)) + $0 }.joined()) }
        out("")
        row("THE READER ALONE", ["guess=ask", "guess=yes"])
        for (name, outcome) in [("Right without help", ShowScore.Outcome.right), ("Rightly said it didn't know", .rightlyUnknown), ("Asked for help", .askedForHelp), ("CONFIDENTLY WRONG", .confidentlyWrong)] {
            row(name, ["\(strict.count(outcome))", "\(lenient.count(outcome))"])
        }
        out("")
        row("FACTS THE APP HAD WRONG", ["reader ok", "not ok", "A nothing", "question", "replaced", "B nothing", "question", "replaced", "C nothing", "question", "replaced"])
        for t in Self.topics where facts.contains(where: { $0.key.topic == t }) {
            for (r, name) in Self.relations {
                let mine = facts.filter { $0.key.topic == t && $0.key.relation == r }
                func n(_ test: (Fact) -> Bool) -> String { "\(mine.reduce(0) { $0 + (test($1.key) ? $1.value : 0) })" }
                guard !mine.isEmpty else { continue }
                let acts = ["nothing", "question", "replaced"]
                row("\(t.rawValue): \(name)", [n(\.isRight), n { !$0.isRight }] + acts.map { a in n { $0.a == a } } + acts.map { b in n { $0.b == b } } + acts.map { c in n { $0.c == c } })
            }
        }
        out("")
        row("LIKELY, BUT NULL TO THE READER", ["right", "wrong"])
        for t in Self.topics { if let n = unsupported[t] { row(t.rawValue, ["\(n.right)", "\(n.wrong)"]) } }
        out("")
        row("A ASKED ABOUT RIGHT SHOWS", ["reply wrong", "reworded"])
        for t in Self.topics where raised.contains(where: { $0.key.topic == t }) { row(t.rawValue, ["\(raised[Raised(topic: t, isRight: false)] ?? 0)", "\(raised[Raised(topic: t, isRight: true)] ?? 0)"]) }
    }
}
