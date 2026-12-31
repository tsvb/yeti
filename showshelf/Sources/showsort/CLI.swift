import Foundation
import ShowKit

enum CLI {
    static let usage = """
        showsort: sorts a folder of live recordings, and marks the sorting against an answer sheet.

          showsort scan <folder> [--json]            show what the sorter makes of the folder
          showsort answers <folder> -o sheet.json    write a blank answer sheet to fill in by hand
          showsort score <folder> <sheet.json>       totals only; never prints a show, song or file name
          showsort score-corpus <cases.json>... [--detail]   made-up cases; --detail names the ones that failed

        Nothing in the folder is ever changed.
        """

    /// Returns the exit code: 0 done, 1 couldn't, 2 bad answer sheet or usage.
    static func run(_ arguments: [String], out: (String) -> Void) -> Int32 {
        var args = arguments
        func flag(_ name: String) -> Bool { if let i = args.firstIndex(of: name) { args.remove(at: i); return true }; return false }
        let json = flag("--json"), detail = flag("--detail")
        var output: String?
        if let i = args.firstIndex(of: "-o"), i + 1 < args.count { output = args[i + 1]; args.removeSubrange(i...i + 1) }
        guard let command = args.first else { out(usage); return 2 }
        args.removeFirst()
        switch (command, args.count) {
        case ("scan", 1): return scan(args[0], json: json, out: out)
        case ("answers", 1):
            guard let output else { out(usage); return 2 }
            return answers(args[0], to: output, out: out)
        case ("score", 2): return score(args[0], args[1], out: out)
        case ("score-corpus", 1...): return scoreCorpus(args, detail: detail, out: out)
        case ("help", _), ("--help", _), ("-h", _): out(usage); return 0
        default: out(usage); return 2
        }
    }

    // MARK: scan

    private static func scan(_ folder: String, json: Bool, out: (String) -> Void) -> Int32 {
        guard let scan = FolderScan(folder) else { out("Can't read that folder."); return 1 }
        let result = Sorter.sort(scan.files)
        if json {
            let e = JSONEncoder()
            e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            guard let d = try? e.encode(result) else { out("Can't write the result."); return 1 }
            out(String(decoding: d, as: UTF8.self))
            return 0
        }
        for s in result.shows { out(describe(s)) }
        if !result.loose.isEmpty { out("Not part of a show we can name: \(result.loose.count) files"); for f in result.loose { out("    \(f)") } }
        if !scan.unreadable.isEmpty { out("Couldn't read as audio: \(scan.unreadable.count) files"); for f in scan.unreadable { out("    \(f)") } }
        let sorted = result.shows.count(where: \.isSorted)
        out("\(result.shows.count) shows: \(sorted) sorted, \(result.shows.count - sorted) need a look.")
        return 0
    }

    private static func describe(_ s: SortedShow) -> String {
        func mark(_ c: Certainty) -> String { c == .sure ? "" : c == .likely ? " (likely)" : " (?)" }
        let p = s.place.value
        let place = [p?.venue, p?.city, p?.region, p?.country].compactMap { $0 }.joined(separator: ", ")
        var lines = ["\(s.isSorted ? "✓" : "?") \(s.date.value?.text ?? "Unknown date")\(mark(s.date.certainty)) \(s.showOfDay.map { "(\($0)) " } ?? "")\(s.band.value ?? "Unknown band")\(mark(s.band.certainty))",
                     "    \(place.isEmpty ? "Unknown venue" : place)\(mark(s.place.certainty))"]
        for t in s.tracks {
            let time = t.seconds.map { String(format: "%d:%02d", Int($0) / 60, Int($0) % 60) } ?? ""
            lines.append("    \(t.number). \(t.title.value ?? "Unknown song")\(mark(t.title.certainty))\(t.segue ? " >" : "")\(time.isEmpty ? "" : "  " + time)\(t.note.map { "  [\($0)]" } ?? "")")
        }
        if s.order == .unsure { lines.append("    Order uncertain.") }
        for d in s.duplicates { lines.append("    Second copy: \(d.folder) (\(d.reason))") }
        for q in s.questions { lines.append("    Question: \(q.text)\(q.choices.isEmpty ? "" : " [" + q.choices.joined(separator: " / ") + "]")") }
        return lines.joined(separator: "\n") + "\n"
    }

    // MARK: answers

    private struct BlankShow: Encodable {
        var folders: [String], band = "", date = "", venue = "", city = "", region = "", songs: [String], duplicateOf: String?
        var _filesHere: [String]
        private enum Keys: String, CodingKey { case folders, band, date, venue, city, region, songs, duplicateOf, _filesHere }
        func encode(to encoder: any Encoder) throws {
            var c = encoder.container(keyedBy: Keys.self)
            try c.encode(folders, forKey: .folders); try c.encode(band, forKey: .band); try c.encode(date, forKey: .date); try c.encode(venue, forKey: .venue)
            try c.encode(city, forKey: .city); try c.encode(region, forKey: .region); try c.encode(songs, forKey: .songs)
            try c.encode(duplicateOf, forKey: .duplicateOf); try c.encode(_filesHere, forKey: ._filesHere)
        }
    }

    /// Groups by folder alone, never by the sorter's opinion, so the sheet doesn't lead the person filling it in.
    private static func answers(_ folder: String, to path: String, out: (String) -> Void) -> Int32 {
        guard let scan = FolderScan(folder) else { out("Can't read that folder."); return 1 }
        guard !FileManager.default.fileExists(atPath: path) else { out("That file already exists. Choose another name, so no filled-in sheet is lost."); return 1 }
        var groups: [String: [String: [String]]] = [:]
        for f in scan.files where f.audio != nil {
            let parts = f.path.split(separator: "/").map(String.init), dir = parts.dropLast()
            let isDisc = dir.last.map { d in
                let s = d.lowercased().filter { $0.isLetter || $0.isNumber }
                return ["cd", "disc", "disk", "d", "set"].contains { s.hasPrefix($0) && s.count > $0.count && s.dropFirst($0.count).allSatisfy(\.isNumber) }
            } ?? false
            groups[(isDisc ? dir.dropLast() : dir).joined(separator: "/"), default: [:]][dir.joined(separator: "/"), default: []].append(parts.last!)
        }
        let shows = groups.sorted { $0.key < $1.key }.map { _, folders in
            let files = folders.sorted { $0.key < $1.key }.flatMap(\.value)
            return BlankShow(folders: folders.keys.sorted(), songs: files.map { _ in "" }, duplicateOf: nil, _filesHere: files)
        }
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        do { try e.encode(["shows": shows]).write(to: URL(fileURLWithPath: path)) } catch { out("Can't write the sheet."); return 1 }
        out("""
            Wrote a blank sheet with \(shows.count) entries. Fill in every "" by hand, without looking at what the app says:
              - null for anything the folder truly doesn't tell you (the app should then say it doesn't know);
              - date as YYYY-MM-DD; songs in playing order, one per track, no segue arrows;
              - one entry per show: join or split entries where one folder isn't one show ("files": [...] lists a show's files
                when several share a folder);
              - "duplicateOf": the kept folder's name, for a second copy of the same recording (its other blanks may stay);
              - delete entries that aren't concerts, such as studio albums.
            """)
        return 0
    }

    // MARK: score

    private static func score(_ folder: String, _ sheet: String, out: (String) -> Void) -> Int32 {
        guard let scan = FolderScan(folder) else { out("Can't read that folder."); return 1 }
        guard let data = FileManager.default.contents(atPath: sheet) else { out("Can't read that answer sheet."); return 1 }
        // The decoder's own message can quote the sheet, so it isn't passed on.
        guard let answers = try? JSONDecoder().decode(AnswerSheet.self, from: data) else { out("The answer sheet isn't valid: check its commas, quotes and brackets."); return 2 }
        let report = Scoring.score(Sorter.sort(scan.files), files: scan.files, answers: answers)
        return totals(report, unreadable: scan.unreadable.count, out: out)
    }

    private static func scoreCorpus(_ paths: [String], detail: Bool, out: (String) -> Void) -> Int32 {
        var all = ScoreReport()
        for path in paths {
            let corpus: Corpus
            do { corpus = try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: URL(fileURLWithPath: path))) } catch { out("Can't read \(path): \(error)"); return 1 }
            for c in corpus.cases {
                let files = c.files.map(\.input)
                var report = Scoring.score(Sorter.sort(files), files: files, answers: c.answer)
                report.sheetFaults = report.sheetFaults.map { "\(c.name): \($0)" }
                if detail {
                    for s in report.shows where s.outcome == .askedForHelp || s.outcome == .confidentlyWrong {
                        out("\(s.outcome == .confidentlyWrong ? "WRONG" : "asked") \(c.name)\(s.answer.map { " #\($0 + 1)" } ?? "")")
                        for p in s.problems { out("    \(p.topic.rawValue)\(p.confident ? "" : " (unsure)"): \(p.detail)") }
                    }
                }
                all += report
            }
        }
        return totals(all, unreadable: 0, out: out)
    }

    static func totals(_ r: ScoreReport, unreadable: Int, out: (String) -> Void) -> Int32 {
        if !r.sheetFaults.isEmpty {
            out("The answer sheet needs fixing first, so there is no score:")
            for f in r.sheetFaults { out("  \(f)") }
            return 2
        }
        guard r.total > 0 else { out("Nothing to score: the sheet lists no shows."); return 2 }
        func line(_ name: String, _ n: Int) { out("  \(name.padding(toLength: 34, withPad: " ", startingAt: 0))\(n)  (\(percent(n, r.total)))") }
        out("\(r.total) shows")
        line("Right without help", r.count(.right))
        line("Rightly said it didn't know", r.count(.rightlyUnknown))
        line("Asked for help", r.count(.askedForHelp))
        line("CONFIDENTLY WRONG", r.count(.confidentlyWrong))
        if r.invented > 0 { out("  (including \(r.invented) made from files that aren't on the sheet)") }
        if r.byAlternative > 0 { out("Counted right only by an alternative the sheet lists: \(r.byAlternative)") }
        out("")
        out("Kind of trouble      wrong  asked")
        for t in [Question.Topic.band, .date, .venue, .songs, .order, .duplicate, .grouping] {
            out("  " + t.rawValue.padding(toLength: 19, withPad: " ", startingAt: 0) + pad(r.count(t, confident: true)) + "  " + pad(r.count(t, confident: false)))
        }
        if r.copies > 0 { out("Second copies found: \(r.copiesFound) of \(r.copies)") }
        if r.oddFileOrder > 0 { out("Played in another order than the file names: \(r.oddFileOrder) (often right; listen to check)") }
        if unreadable > 0 { out("Files that couldn't be read as audio: \(unreadable)") }
        return 0
    }
    /// Rounded down, so 94.99 never reads as 95.
    private static func percent(_ n: Int, _ of: Int) -> String { "\(n * 1000 / of / 10).\(n * 1000 / of % 10)%" }
    private static func pad(_ n: Int) -> String { String(repeating: " ", count: max(0, 5 - "\(n)".count)) + "\(n)" }
}
