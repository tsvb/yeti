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

    static func lookupAsk(_ path: String, to folder: URL, out: (String) -> Void) -> Int32 {
        guard let corpus = corpus(path, out: out) else { return 1 }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        var sizes: [Int] = [], unsure = 0
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (i, c) in corpus.cases.enumerated() {
                let files = c.files.map(\.input)
                for show in Sorter.sort(files).shows where !show.isSorted {
                    unsure += 1
                    guard let request = Lookup.request(for: show, in: files) else { continue }
                    let data = try encoder.encode(request)
                    try data.write(to: folder.appendingPathComponent(fileName(path, i, show)))
                    sizes.append(data.count)
                }
            }
        } catch { out("Can't write to \(folder.path): \(error)"); return 1 }
        out("Unsure shows: \(unsure)")
        out("Requests written: \(sizes.count)")
        if unsure > sizes.count { out("Too large or not sendable, so left out: \(unsure - sizes.count)") }
        sizes.sort()
        if let largest = sizes.last { out("Bytes: median \(sizes[sizes.count / 2]), 90th percentile \(sizes[(sizes.count * 9 + 9) / 10 - 1]), largest \(largest)") }
        return 0
    }

    static func lookupMerge(_ path: String, replies: URL, detail: Bool, out: (String) -> Void) -> Int32 {
        guard let corpus = corpus(path, out: out) else { return 1 }
        var before = ScoreReport(), after = ScoreReport(), unsure = 0, merged = 0, unanswered = 0, unreadable = 0
        for (i, c) in corpus.cases.enumerated() {
            let files = c.files.map(\.input), old = Sorter.sort(files)
            var new = old
            for k in new.shows.indices where !new.shows[k].isSorted {
                unsure += 1
                let file = replies.appendingPathComponent(fileName(path, i, new.shows[k]))
                guard FileManager.default.fileExists(atPath: file.path) else { unanswered += 1; continue }
                guard let request = Lookup.request(for: new.shows[k], in: files), let data = try? Data(contentsOf: file),
                      let reply = try? JSONDecoder().decode(LookupReply.self, from: data) else { unreadable += 1; continue }
                new.shows[k] = Lookup.merge(reply, into: new.shows[k], request: request)
                merged += 1
            }
            let a = Scoring.score(old, files: files, answers: c.answer), b = Scoring.score(new, files: files, answers: c.answer)
            if detail {
                for (x, y) in zip(a.shows, b.shows) where x.outcome != y.outcome {
                    out("\(x.outcome) -> \(y.outcome) \(c.name)\(y.answer.map { " #\($0 + 1)" } ?? "")")
                    for p in y.problems { out("    \(p.topic.rawValue)\(p.confident ? "" : " (unsure)"): \(p.detail)") }
                }
            }
            before += a; after += b
        }
        out("Unsure shows: \(unsure). Replies merged: \(merged). No reply: \(unanswered). Replies that couldn't be used: \(unreadable).")
        out("\nBEFORE")
        let code = totals(before, unreadable: 0, out: out)
        guard code == 0 else { return code }
        out("\nAFTER")
        return totals(after, unreadable: 0, out: out)
    }
}
