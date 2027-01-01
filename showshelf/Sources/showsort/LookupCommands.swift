import Foundation
import ShowKit

/// For measuring the online lookup on made-up cases. Nothing here goes online: the requests are written to files and the replies read from them.
extension CLI {
    /// "messy-1-007-3f2a….json": the case by its place in the corpus and the show by its id, so no name is given away.
    private static func fileName(_ corpus: String, _ index: Int, _ show: SortedShow) -> String {
        let number = "\(index + 1)"
        return "\(URL(fileURLWithPath: corpus).deletingPathExtension().lastPathComponent)-\(String(repeating: "0", count: max(0, 3 - number.count)))\(number)-\(show.id).json"
    }

    private static func corpus(_ path: String, out: (String) -> Void) -> Corpus? {
        do { return try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: URL(fileURLWithPath: path))) } catch { out("Can't read \(path): \(error)"); return nil }
    }

    static func lookupAsk(_ path: String, to folder: URL, every: Bool, out: (String) -> Void) -> Int32 {
        guard let corpus = corpus(path, out: out) else { return 1 }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        var sizes: [Int] = [], asked = 0
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (i, c) in corpus.cases.enumerated() {
                let files = c.files.map(\.input)
                for show in Sorter.sort(files).shows where every || !show.isSorted {
                    // As the app does: a question for the ear alone, whether two folders hold one tape, is not sent.
                    if !every, Lookup.isForTheEar(show) { continue }
                    asked += 1
                    guard let request = every ? Lookup.anyRequest(for: show, in: files) : Lookup.request(for: show, in: files) else { continue }
                    let data = try encoder.encode(request)
                    try data.write(to: folder.appendingPathComponent(fileName(path, i, show)))
                    sizes.append(data.count)
                }
            }
        } catch { out("Can't write to \(folder.path): \(error)"); return 1 }
        out("\(every ? "Shows" : "Unsure shows"): \(asked)")
        out("Requests written: \(sizes.count)")
        if asked > sizes.count { out("Too large or not sendable, so left out: \(asked - sizes.count)") }
        sizes.sort()
        if let largest = sizes.last { out("Bytes: median \(sizes[sizes.count / 2]), 90th percentile \(sizes[(sizes.count * 9 + 9) / 10 - 1]), largest \(largest)") }
        return 0
    }

    static func lookupMerge(_ path: String, replies: URL, every: Bool, roomGuess: Bool = false, more: URL? = nil, detail: Bool, out: (String) -> Void) -> Int32 {
        guard let corpus = corpus(path, out: out) else { return 1 }
        struct Rule { var name: String, disagreement: Lookup.Disagreement, roomGuess = false, after = ScoreReport(), nowWrong = 0, nowAsked = 0 }
        var rules = [Rule(name: "A: ask", disagreement: .ask), Rule(name: "C: reader leads", disagreement: .readerLeads)]
        if every { rules.insert(Rule(name: "B: replace", disagreement: .replaceWeaker), at: 1) }
        if roomGuess { rules.append(Rule(name: "D: C, and a guessed room in the folder's name settles", disagreement: .readerLeads, roomGuess: true)) }
        let tally = LookupTally()
        var before = ScoreReport(), wanted = 0, merged = 0, unanswered = 0, unreadable = 0, said: [Lookup.Claim: Int] = [:], divided = 0, asked = 0
        for (i, c) in corpus.cases.enumerated() {
            let files = c.files.map(\.input), old = Sorter.sort(files)
            var pairs: [(Int, LookupReply, LookupRequest)] = []
            for (k, show) in old.shows.enumerated() where every || !show.isSorted && !Lookup.isForTheEar(show) {
                wanted += 1
                let file = replies.appendingPathComponent(fileName(path, i, show))
                guard FileManager.default.fileExists(atPath: file.path) else { unanswered += 1; continue }
                guard let request = every ? Lookup.anyRequest(for: show, in: files) : Lookup.request(for: show, in: files), let data = try? Data(contentsOf: file),
                      let reply = try? JSONDecoder().decode(LookupReply.self, from: data) else { unreadable += 1; continue }
                pairs.append((k, reply, request))
                merged += 1
            }
            let was = Scoring.score(old, files: files, answers: c.answer)
            before += was
            for (k, reply, request) in pairs {
                guard let x = was.shows.first(where: { $0.show == old.shows[k].id }), let n = x.answer else { continue }
                for s in Lookup.marks(reply, old.shows[k], request, c.answer.shows[n]) { said[s, default: 0] += 1 }
            }
            if every { tally.read(old, was, Dictionary(pairs.map { ($0.0, ($0.1, $0.2)) }, uniquingKeysWith: { a, _ in a }), files, c, detail: detail, out: out) }
            for r in rules.indices {
                var new = old, parts: [SortedShow] = []
                for (k, reply, request) in pairs {
                    // Several shows after all: each is a show of its own, and is looked up by itself when it is still unsure.
                    if rules[r].disagreement == .readerLeads, let split = Lookup.split(reply, old.shows[k], request: request, in: files) {
                        if !rules[r].roomGuess { divided += 1 }
                        new.shows[k] = split[0]; parts += split.dropFirst()
                        continue
                    }
                    new.shows[k] = Lookup.merge(reply, into: new.shows[k], request: request, disagreement: rules[r].disagreement, roomGuess: rules[r].roomGuess)
                }
                new.shows += parts
                for k in new.shows.indices where !new.shows[k].isSorted && !old.shows.contains(where: { $0.id == new.shows[k].id }) {
                    let name = fileName(path, i, new.shows[k])
                    guard let request = Lookup.request(for: new.shows[k], in: files) else { continue }
                    if let data = try? Data(contentsOf: replies.appendingPathComponent(name)), let reply = try? JSONDecoder().decode(LookupReply.self, from: data) {
                        new.shows[k] = Lookup.merge(reply, into: new.shows[k], request: request, disagreement: rules[r].disagreement, roomGuess: rules[r].roomGuess)
                    } else if let more {
                        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
                        do { try FileManager.default.createDirectory(at: more, withIntermediateDirectories: true); try encoder.encode(request).write(to: more.appendingPathComponent(name)); if !rules[r].roomGuess { asked += 1 } } catch { out("Can't write to \(more.path): \(error)") }
                    }
                }
                let now = Scoring.score(new, files: files, answers: c.answer)
                rules[r].after += now
                if detail {
                    for y in now.shows where y.outcome == .confidentlyWrong || y.outcome == .askedForHelp {
                        out("LEFT \(rules[r].name.prefix(1)) \(y.outcome) \(c.name) #\((y.answer ?? -1) + 1) " + y.problems.map { "\($0.topic.rawValue)\($0.confident ? "!" : ""): \($0.detail)" }.joined(separator: " | "))
                    }
                }
                for x in was.shows {
                    guard let answer = x.answer, let y = now.shows.first(where: { $0.answer == answer }), x.outcome != y.outcome else { continue }
                    if x.outcome == .right || x.outcome == .rightlyUnknown {
                        if y.outcome == .confidentlyWrong { rules[r].nowWrong += 1 } else if y.outcome == .askedForHelp { rules[r].nowAsked += 1 }
                    }
                    if detail {
                        out("\(rules[r].name): \(x.outcome) -> \(y.outcome) \(c.name) #\(answer + 1)")
                        for p in y.problems { out("    \(p.topic.rawValue)\(p.confident ? "" : " (unsure)"): \(p.detail)") }
                    }
                }
            }
        }
        out("\(every ? "Shows" : "Unsure shows"): \(wanted). Replies merged: \(merged). No reply: \(unanswered). Replies that couldn't be used: \(unreadable).")
        if divided > 0 { out("Divided into several shows: \(divided). New requests written: \(asked).") }
        out("\nBEFORE")
        let code = totals(before, unreadable: 0, out: out)
        guard code == 0 else { return code }
        for r in rules {
            out("\n\(r.name)")
            _ = totals(r.after, unreadable: 0, out: out)
            out("Right or rightly unknown before, now WRONG: \(r.nowWrong), now asked: \(r.nowAsked)")
        }
        let columns = [("before", before)] + rules.map { (String($0.name.prefix(1)), $0.after) }
        func row(_ name: String, _ values: [String]) { out(name.padding(toLength: 34, withPad: " ", startingAt: 0) + values.map { String(repeating: " ", count: max(0, 8 - $0.count)) + $0 }.joined()) }
        out("")
        row("SIDE BY SIDE", columns.map(\.0))
        for (name, outcome) in [("Right without help", ShowScore.Outcome.right), ("Rightly said it didn't know", .rightlyUnknown), ("Asked for help", .askedForHelp), ("CONFIDENTLY WRONG", .confidentlyWrong)] {
            row(name, columns.map { "\($0.1.count(outcome))" })
        }
        row("Was right, now wrong", ["-"] + rules.map { "\($0.nowWrong)" })
        row("Was right, now asked", ["-"] + rules.map { "\($0.nowAsked)" })
        out("")
        row("THE REPLIES ALONE", Lookup.Mark.allCases.map(\.rawValue))
        for part in Lookup.Part.allCases {
            for kind in Lookup.Kind.allCases where said.contains(where: { $0.key.part == part && $0.key.kind == kind }) {
                row("\(part.rawValue): \(kind.rawValue)", Lookup.Mark.allCases.map { "\(said[.init(part: part, kind: kind, mark: $0)] ?? 0)" })
            }
        }
        if every { tally.tell(out) }
        return 0
    }
}
