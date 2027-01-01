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

    static func lookupAsk(_ path: String, to folder: URL, every: Bool, doubt: Bool, out: (String) -> Void) -> Int32 {
        guard let corpus = corpus(path, out: out) else { return 1 }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        var sizes: [Int] = [], asked = 0
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (i, c) in corpus.cases.enumerated() {
                let files = c.files.map(\.input)
                for show in Doubt.sort(files, doubt).shows where every || !show.isSorted {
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

    static func lookupMerge(_ path: String, replies: URL, every: Bool, doubt: Bool, fair: Bool, detail: Bool, out: (String) -> Void) -> Int32 {
        guard let corpus = corpus(path, out: out) else { return 1 }
        let tally = LookupTally()
        var after = ScoreReport(), nowWrong = 0, nowAsked = 0
        var before = ScoreReport(), wanted = 0, merged = 0, unanswered = 0, unreadable = 0, said: [Lookup.Claim: Int] = [:], divided = 0, joined = 0
        for (i, c) in corpus.cases.enumerated() {
            let files = c.files.map(\.input), old = Doubt.sort(files, doubt)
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
            let was = Scoring.score(old, files: files, answers: c.answer, fair: fair)
            before += was
            for (k, reply, request) in pairs {
                guard let x = was.shows.first(where: { $0.show == old.shows[k].id }), let n = x.answer else { continue }
                for s in Lookup.marks(reply, old.shows[k], request, c.answer.shows[n]) { said[s, default: 0] += 1 }
            }
            if every { tally.read(old, was, Dictionary(pairs.map { ($0.0, ($0.1, $0.2)) }, uniquingKeysWith: { a, _ in a }), files, c, detail: detail, out: out) }
            var new = old, more: [SortedShow] = [], answered = Set<String>(), cut = Set<String>()
            for (k, reply, request) in pairs {
                guard let parts = Lookup.split(reply, old.shows[k], request: request, in: files) else {
                    new.shows[k] = Lookup.merge(reply, into: old.shows[k], request: request); answered.insert(new.shows[k].id)
                    continue
                }
                divided += 1
                let shows = parts.map { Lookup.merge($0.reply, into: $0.show, request: $0.request) }
                new.shows[k] = shows[0]; more += shows.dropFirst()
                cut.formUnion(shows.map(\.id))
            }
            new.shows += more
            let together = Lookup.gather(new.shows, answered: answered.union(cut), divided: cut, requests: pairs.map(\.2))
            joined += new.shows.count - together.count
            if detail { for g in together where g.from.count > 1 { out("TOGETHER \(c.name) \(g.show.folders) copies: \(g.show.duplicates.map(\.folder))") } }
            new.shows = together.map(\.show)
            let now = Scoring.score(new, files: files, answers: c.answer, fair: fair)
            after += now
            if detail {
                for y in now.shows where y.outcome == .confidentlyWrong || y.outcome == .askedForHelp {
                    out("LEFT \(y.outcome) \(c.name) #\((y.answer ?? -1) + 1) " + y.problems.map { "\($0.topic.rawValue)\($0.confident ? "!" : ""): \($0.detail)" }.joined(separator: " | "))
                }
            }
            for x in was.shows {
                guard let answer = x.answer, let y = now.shows.first(where: { $0.answer == answer }), x.outcome != y.outcome else { continue }
                if x.outcome == .right || x.outcome == .rightlyUnknown {
                    if y.outcome == .confidentlyWrong { nowWrong += 1 } else if y.outcome == .askedForHelp { nowAsked += 1 }
                }
                if detail {
                    out("\(x.outcome) -> \(y.outcome) \(c.name) #\(answer + 1)")
                    for p in y.problems { out("    \(p.topic.rawValue)\(p.confident ? "" : " (unsure)"): \(p.detail)") }
                }
            }
        }
        out("\(every ? "Shows" : "Unsure shows"): \(wanted). Replies merged: \(merged). No reply: \(unanswered). Replies that couldn't be used: \(unreadable).")
        if divided > 0 { out("Divided into several shows: \(divided).") }
        if joined > 0 { out("Found to be parts or copies of another: \(joined).") }
        out("\nBEFORE")
        let code = totals(before, unreadable: 0, out: out)
        guard code == 0 else { return code }
        out("\nAFTER")
        _ = totals(after, unreadable: 0, out: out)
        let columns = [("before", before), ("after", after)]
        func row(_ name: String, _ values: [String]) { out(name.padding(toLength: 34, withPad: " ", startingAt: 0) + values.map { String(repeating: " ", count: max(0, 8 - $0.count)) + $0 }.joined()) }
        out("")
        row("SIDE BY SIDE", columns.map(\.0))
        for (name, outcome) in [("Right without help", ShowScore.Outcome.right), ("Rightly said it didn't know", .rightlyUnknown), ("Asked for help", .askedForHelp), ("CONFIDENTLY WRONG", .confidentlyWrong)] {
            row(name, columns.map { "\($0.1.count(outcome))" })
        }
        row("Was right, now wrong", ["-", "\(nowWrong)"])
        row("Was right, now asked", ["-", "\(nowAsked)"])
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
