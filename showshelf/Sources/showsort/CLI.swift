import Foundation
import ShowKit

enum CLI {
    static let usage = """
        showsort: sorts a folder of live recordings, and marks the sorting against an answer sheet.

          showsort scan <folder> [--json]            show what the sorter makes of the folder
          showsort answers <folder> -o sheet.csv     write a blank answer sheet to fill in with Numbers or Excel
          showsort answers <folder> -o sheet.json    the same as JSON (--csv or --json decides for any other name)
          showsort score <folder> <sheet>            totals only; never prints a show, song or file name
          showsort score-corpus <cases.json>... [--detail] [--guesses]   made-up cases; --detail names the ones that failed, --guesses accepts every guess first
          showsort lookup-ask <cases.json> --out <dir>                one request file for each show it isn't sure of
          showsort lookup-merge <cases.json> --replies <dir> [--detail]   the score before and after the replies, which have the requests' names: rule A asks about each disagreement, C lets the reply lead, as the app does; then how many facts of the replies alone are right, wrong, or not in the sheet
            A folder the reply calls several shows is divided where the files' names say how; --out <dir> writes a request for each new show that is unsure.
          --room-guess adds rule D, on trial: a guessed room settles the question when the folder's name holds all its words.
          With --every, for measuring only, both take sorted shows too, and lookup-merge adds rule B: better evidence replaces a likely fact.

        Nothing in the folder is ever changed.
        """

    /// Returns the exit code: 0 done, 1 couldn't, 2 bad answer sheet or usage.
    static func run(_ arguments: [String], out: (String) -> Void) -> Int32 {
        var args = arguments
        func flag(_ name: String) -> Bool { if let i = args.firstIndex(of: name) { args.remove(at: i); return true }; return false }
        let json = flag("--json"), csv = flag("--csv"), detail = flag("--detail"), guesses = flag("--guesses"), every = flag("--every"), roomGuess = flag("--room-guess")
        var output: String?
        if let i = args.firstIndex(of: "-o"), i + 1 < args.count { output = args[i + 1]; args.removeSubrange(i...i + 1) }
        func folder(_ name: String) -> URL? {
            guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
            defer { args.removeSubrange(i...i + 1) }
            return URL(fileURLWithPath: args[i + 1], isDirectory: true)
        }
        let requests = folder("--out"), replies = folder("--replies")
        guard let command = args.first else { out(usage); return 2 }
        args.removeFirst()
        switch (command, args.count) {
        case ("scan", 1): return scan(args[0], json: json, out: out)
        case ("answers", 1):
            guard let output else { out(usage); return 2 }
            return answers(args[0], to: output, csv: csv || !json && AnswerCSV.isName(output), out: out)
        case ("score", 2): return score(args[0], args[1], csv: csv || !json && AnswerCSV.isName(args[1]), out: out)
        case ("signals", 1...): return signals(args, out: out)
        case ("likely", 1...): return likely(args, out: out)
        // For scripts/names.py: each line of the input as the tables look it up.
        case ("rooms", 1): out(NameLookup.rooms(args[0])); return 0
        case ("coverage", 1...): return coverage(args, out: out)
        case ("keys", 1): while let l = readLine() { out(NameLookup.key(l, args[0])) }; return 0
        case ("score-corpus", 1...): return scoreCorpus(args, detail: detail, settle: guesses ? .sure : nil, out: out)
        case ("lookup-ask", 1):
            guard let requests else { out(usage); return 2 }
            return lookupAsk(args[0], to: requests, every: every, out: out)
        case ("lookup-merge", 1):
            guard let replies else { out(usage); return 2 }
            return lookupMerge(args[0], replies: replies, every: every, roomGuess: roomGuess, more: requests, detail: detail, out: out)
        case ("help", _), ("--help", _), ("-h", _): out(usage); return 0
        default: out(usage); return 2
        }
    }

    /// Every answer given with the same confidence: all guesses accepted, or none.
    private static func settled(_ result: SortResult, _ to: Certainty) -> SortResult {
        var r = result
        for i in r.shows.indices {
            r.shows[i].band.certainty = r.shows[i].band.value == nil ? .unsure : to; r.shows[i].place.certainty = r.shows[i].place.value == nil ? .unsure : to
            r.shows[i].date.certainty = r.shows[i].date.value?.isComplete == true ? to : .unsure
            r.shows[i].order = to; r.shows[i].questions = []
            for t in r.shows[i].tracks.indices where r.shows[i].tracks[t].title.value != nil { r.shows[i].tracks[t].title.certainty = to }
        }
        return r
    }

    /// Of the shows it asked about: how many would be right if every guess were accepted, and by kind, how often the guess is right.
    struct Guesses {
        var asked = 0, right = 0
        var kinds: [Question.Topic: (asked: Int, right: Int)] = [:]

        mutating func add(_ now: ScoreReport, _ accepted: ScoreReport) {
            for (n, a) in zip(now.shows, accepted.shows) where n.outcome == .askedForHelp {
                asked += 1; if a.outcome == .right || a.outcome == .rightlyUnknown { right += 1 }
                for t in Set(n.problems.map(\.topic)) { kinds[t, default: (0, 0)].asked += 1; if !a.problems.contains(where: { $0.topic == t }) { kinds[t]!.right += 1 } }
            }
        }
    }

    private static func tell(_ g: Guesses, out: (String) -> Void) {
        guard g.asked > 0 else { return }
        out("")
        out("Asked, but right if every guess were accepted: \(g.right) of \(g.asked)")
        for t in [Question.Topic.band, .date, .venue, .songs, .order, .duplicate, .grouping] { if let k = g.kinds[t] { out("  " + t.rawValue.padding(toLength: 19, withPad: " ", startingAt: 0) + pad(k.right) + " of " + "\(k.asked)") } }
    }

    // MARK: likely

    /// What it would cost and bring to ask about every show in which one kind of fact is only likely.
    private static func likely(_ paths: [String], out: (String) -> Void) -> Int32 {
        struct Row { var right = 0, wrong = 0, own = 0 }
        let topics: [(String, Question.Topic, (SortedShow) -> Bool)] = [
            ("band", .band, { $0.band.certainty == .likely }), ("date", .date, { $0.date.certainty == .likely }),
            ("venue", .venue, { $0.place.certainty == .likely && $0.place.value?.venue != nil }), ("town", .venue, { $0.place.certainty == .likely && $0.place.value?.city != nil }),
            ("songs", .songs, { $0.tracks.contains { $0.title.certainty == .likely } })]
        out("set\tshows\tsorted right\tsorted wrong\t" + topics.map { "\($0.0): right shows sent / wrong ones caught (wrong in this fact)" }.joined(separator: "\t"))
        for path in paths {
            guard let d = FileManager.default.contents(atPath: path), let corpus = try? JSONDecoder().decode(Corpus.self, from: d) else { out("Can't read \(path)"); return 1 }
            var total = 0, right = 0, wrong = 0, rows = topics.map { _ in Row() }
            for c in corpus.cases {
                let files = c.files.map(\.input), result = Sorter.examine(files, askingLikelyBands: false).result
                for n in Scoring.score(result, files: files, answers: c.answer).shows {
                    if n.answer != nil { total += 1 }
                    guard let s = result.shows.first(where: { $0.id == n.show }), s.isSorted, n.outcome == .right || n.outcome == .confidentlyWrong else { continue }
                    let isWrong = n.outcome == .confidentlyWrong
                    if isWrong { wrong += 1 } else { right += 1 }
                    for (i, t) in topics.enumerated() where t.2(s) {
                        if isWrong { rows[i].wrong += 1; if n.problems.contains(where: { $0.topic == t.1 }) { rows[i].own += 1 } } else { rows[i].right += 1 }
                    }
                }
            }
            out("\((path as NSString).lastPathComponent)\t\(total)\t\(right)\t\(wrong)\t" + rows.map { "\($0.right) / \($0.wrong) (\($0.own))" }.joined(separator: "\t"))
        }
        return 0
    }

    // MARK: signals

    /// One line per show and fact, for scripts/trust.py: what the evidence looked like, whether stating the value would be right, and whether the folder reveals it at all.
    private static func signals(_ paths: [String], out: (String) -> Void) -> Int32 {
        for path in paths {
            guard let d = FileManager.default.contents(atPath: path), let corpus = try? JSONDecoder().decode(Corpus.self, from: d) else { out("Can't read \(path)"); return 1 }
            for c in corpus.cases {
                let files = c.files.map(\.input), (result, signals) = Sorter.examine(files)
                let now = Scoring.score(result, files: files, answers: c.answer).shows, stated = Scoring.score(settled(result, .sure), files: files, answers: c.answer).shows, asked = Scoring.score(settled(result, .unsure), files: files, answers: c.answer).shows
                let base = (path as NSString).lastPathComponent
                for ((n, s), a) in zip(zip(now, stated), asked) {
                    guard let id = s.show, let mine = signals[id], s.answer != nil else { out([base, c.name, "\(n.answer ?? -1)", "lost", "\(n.outcome)", "", "", ""].joined(separator: "\t")); continue }
                    for t in [Question.Topic.band, .date, .venue, .songs, .order, .grouping, .duplicate] {
                        let wrong = s.problems.contains { $0.topic == t && $0.confident }, wanted = a.problems.contains { $0.topic == t }
                        let open = n.problems.contains { $0.topic == t && !$0.confident } || n.admitted.contains(t), bad = n.problems.contains { $0.topic == t && $0.confident }
                        out([base, c.name, "\(n.answer ?? -1)", t.rawValue, wrong ? "wrong" : "right", wanted ? "wanted" : "-", bad ? "bad" : open ? "open" : "ok", mine[t] ?? ""].joined(separator: "\t"))
                    }
                }
            }
        }
        return 0
    }

    /// How many of the bands and rooms on the answer sheets the hand-written lists know, and how many the tables do. Prints no name.
    private static func coverage(_ paths: [String], out: (String) -> Void) -> Int32 {
        for path in paths {
            guard let d = FileManager.default.contents(atPath: path), let corpus = try? JSONDecoder().decode(Corpus.self, from: d) else { out("Can't read \(path)"); return 1 }
            let shows = corpus.cases.flatMap(\.answer.shows)
            func tell(_ what: String, _ all: Set<String>, _ old: (String) -> Bool, _ new: (String) -> Bool) {
                let n = max(1, all.count)
                out("\((path as NSString).lastPathComponent)\t\(what)\t\(all.count)\told \(all.count(where: old) * 100 / n)%\tnew \(all.count(where: new) * 100 / n)%\teither \(all.count { old($0) || new($0) } * 100 / n)%")
            }
            tell("bands", Set(shows.compactMap(\.band)), { NameLookup.isKnown(band: $0, listed: false) }, { NameLookup.isKnown(band: $0, listed: true) })
            tell("rooms", Set(shows.compactMap { s in s.venue.map { "\($0)|\(s.city ?? "")" } }), { NameLookup.isKnown(room: String($0.split(separator: "|")[0]), city: nil) },
                 { let p = $0.split(separator: "|", omittingEmptySubsequences: false).map(String.init); return NameLookup.isKnown(room: p[0], city: p[1]) })
            tell("songs", Set(shows.flatMap { s in (s.songs ?? []).compactMap { $0 }.map { "\($0)|\(s.band ?? "")" } }), { _ in false }, { let p = $0.split(separator: "|", omittingEmptySubsequences: false).map(String.init); return NameLookup.isKnown(song: p[0], band: p[1]) })
            // Runs of words in folder names that are a listed band but not one that played: why a hit is no proof.
            var runs = Set<String>()
            for c in corpus.cases {
                let bands = Set(c.answer.shows.compactMap(\.band).map { NameLookup.key($0, "band") })
                for p in Set(c.answer.shows.flatMap(\.folders)) { for part in p.split(separator: "/").suffix(2) {
                    let w = NameLookup.key(String(part), "plain").split(separator: " ")
                    for i in w.indices { for n in 1...4 where i + n <= w.count { let k = w[i..<(i + n)].joined(separator: " "); if !bands.contains(where: { $0.contains(k) || k.contains($0) }) { runs.insert(k) } } }
                } }
            }
            tell("folder words that are no band here", runs, { NameLookup.isKnown(band: $0, listed: false) }, { NameLookup.isKnown(band: $0, listed: true) })
        }
        return 0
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
    private static func answers(_ folder: String, to path: String, csv: Bool, out: (String) -> Void) -> Int32 {
        guard let scan = FolderScan(folder) else { out("Can't read that folder."); return 1 }
        guard !FileManager.default.fileExists(atPath: path) else { out("That file already exists. Choose another name, so no filled-in sheet is lost."); return 1 }
        func real(_ p: String) -> String { URL(fileURLWithPath: p).resolvingSymlinksInPath().standardizedFileURL.path }
        let home = real(folder), target = real(URL(fileURLWithPath: path).deletingLastPathComponent().path)
        guard target != home, !target.hasPrefix(home.hasSuffix("/") ? home : home + "/") else { out("Choose a place outside the recordings folder, so nothing in it changes."); return 1 }
        // Files the app can't read are listed too: leaving them out would hide its failures.
        var groups: [String: [String: [String]]] = [:]
        for f in scan.files where Scoring.isAudio(f) {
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
        if scan.closedFolders > 0 { out("Warning: \(scan.closedFolders) folders inside couldn't be opened, so their files are missing from this sheet.") }
        if csv {
            let entries = groups.sorted { AnswerCSV.before($0.key, $1.key) }.map { _, folders in
                folders.sorted { AnswerCSV.before($0.key, $1.key) }.flatMap { dir, names in names.sorted(by: AnswerCSV.before).map { (dir, $0) } }
            }
            guard (try? AnswerCSV.blank(entries).write(to: URL(fileURLWithPath: path), options: .withoutOverwriting)) != nil else { out("Can't write the sheet."); return 1 }
            out("Wrote a blank sheet: \(shows.count) shows, one row for every recording.\n" + AnswerCSV.help)
            return 0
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
              - "day": "early" or "late", only when the band played two shows that date;
              - "songFiles": one file per song, if you can; without it, titles on the wrong files can't be seen;
              - folders that aren't concerts, such as studio albums: take out their entries and list the folders in "notShows",
                beside "shows". Files on neither list stop the score.
            """)
        return 0
    }

    // MARK: score

    private static func score(_ folder: String, _ sheet: String, csv: Bool, out: (String) -> Void) -> Int32 {
        guard let scan = FolderScan(folder) else { out("Can't read that folder."); return 1 }
        guard let data = FileManager.default.contents(atPath: sheet) else { out("Can't read that answer sheet."); return 1 }
        let answers: AnswerSheet
        var labels: [String]?
        if csv {
            let read = AnswerCSV.read(data)
            guard read.faults.isEmpty else { return refuse(read.faults, out: out) }
            answers = read.sheet
            labels = read.labels
        } else {
            // The decoder's own message can quote the sheet, so it isn't passed on.
            guard let sheet = try? JSONDecoder().decode(AnswerSheet.self, from: data) else {
                out("The answer sheet can't be read. If it is a spreadsheet, export it as CSV first. If it is JSON, check its commas, quotes and brackets.")
                return 2
            }
            answers = sheet
        }
        let result = Sorter.sort(scan.files)
        var report = Scoring.score(result, files: scan.files, answers: answers, labels: labels), guesses = Guesses()
        guesses.add(report, Scoring.score(settled(result, .sure), files: scan.files, answers: answers, labels: labels))
        if report.uncovered > 0 {
            report.sheetFaults.append("\(report.uncovered) recordings in the folder are nowhere on the sheet. Give them a show, or mark them as not a concert (\(csv ? "\"none\" in the Show column" : "notShows"))")
        }
        if scan.closedFolders > 0 { report.sheetFaults.append("\(scan.closedFolders) folders inside couldn't be opened. Allow reading them first") }
        let code = totals(report, unreadable: scan.unreadable.count, out: out)
        if code == 0 { tell(guesses, out: out); verdict(report, out: out) }
        return code
    }

    private static func refuse(_ faults: [String], out: (String) -> Void) -> Int32 {
        out("NO SCORE. The answer sheet needs fixing first (\(faults.count) things):")
        for f in faults.prefix(20) { out("  \(f)") }
        if faults.count > 20 { out("  ...and \(faults.count - 20) more") }
        return 2
    }

    /// The release gate, in whole numbers so nothing is rounded into a pass.
    static func verdict(_ r: ScoreReport, out: (String) -> Void) {
        let right = r.count(.right), wrong = r.count(.confidentlyWrong), reached = right * 100 >= r.total * 95
        out("")
        out("95% right without help: \(reached ? "REACHED" : "NOT REACHED") (\(right) of \(r.total); needs \((r.total * 95 + 99) / 100))")
        out("Confident wrong answers: \(wrong)\(wrong == 0 ? "" : " (each one is a failure)")")
        if r.total < 100 { out("Only \(r.total) shows. Under 100 this is a trial run, not the final check.") }
    }

    private static func scoreCorpus(_ paths: [String], detail: Bool, settle: Certainty? = nil, out: (String) -> Void) -> Int32 {
        var all = ScoreReport(), guesses = Guesses()
        for path in paths {
            let corpus: Corpus
            do { corpus = try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: URL(fileURLWithPath: path))) } catch { out("Can't read \(path): \(error)"); return 1 }
            for c in corpus.cases {
                let files = c.files.map(\.input)
                let result = settle.map { settled(Sorter.sort(files), $0) } ?? Sorter.sort(files)
                var report = Scoring.score(result, files: files, answers: c.answer)
                guesses.add(report, Scoring.score(settled(result, .sure), files: files, answers: c.answer))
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
        let code = totals(all, unreadable: 0, out: out)
        if code == 0 { tell(guesses, out: out) }
        return code
    }

    static func totals(_ r: ScoreReport, unreadable: Int, out: (String) -> Void) -> Int32 {
        guard r.sheetFaults.isEmpty else { return refuse(r.sheetFaults, out: out) }
        guard r.shows.contains(where: { $0.answer != nil }) else { out("NO SCORE. The sheet lists no shows."); return 2 }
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
        if r.untied > 0 { out("Titles not checked against their files: \(r.untied) shows (the sheet doesn't say which song is on which file)") }
        if r.regionUnchecked > 0 { out("State or country not checked: \(r.regionUnchecked) shows (not on the sheet)") }
        if r.setAside > 0 { out("Left out as not concerts, by the sheet: \(r.setAside) recordings") }
        if r.askedAboutNonShows > 0 { out("Asked about, though not concerts: \(r.askedAboutNonShows)") }
        if unreadable > 0 { out("Files that couldn't be read as audio: \(unreadable)") }
        return 0
    }
    /// Rounded down, so 94.99 never reads as 95.
    private static func percent(_ n: Int, _ of: Int) -> String { "\(n * 1000 / of / 10).\(n * 1000 / of % 10)%" }
    private static func pad(_ n: Int) -> String { String(repeating: " ", count: max(0, 5 - "\(n)".count)) + "\(n)" }
}
