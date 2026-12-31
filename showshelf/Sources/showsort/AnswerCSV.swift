import Foundation
import ShowKit

/// The answer sheet as a spreadsheet: one row per recording, so each song is tied to its file and nothing can be left
/// out unnoticed. Faults give row numbers only, never what a cell says.
enum AnswerCSV {
    static let columns = ["Show", "Folder", "File", "Song", "Band", "Year", "Month", "Day", "Venue", "City", "State or country", "Early or late", "Copy of show", "Starts at"]
    static let help = """
        Open it in Numbers or Excel and fill it in by hand, without looking at what the app says:
          - Song: on every row. "unknown" if the folder doesn't tell you, "not a song" for intros, talking and tuning,
            "repeat" for the same track a second time.
          - Band, Year, Month (1 to 12), Day, Venue, City, State or country: once, on the show's first row.
            Write "unknown" for anything the folder doesn't tell you. A blank stops the score.
          - Two answers equally right? Write both with OR in capitals: Red Rocks OR Red Rocks Amphitheatre.
            If only you know it and the folder doesn't say: unknown OR Morrison.
          - Rows must be in playing order. Move a row if the files are named out of order.
          - Show: rows of one show share a number. Change numbers to split or join shows. Write "none" on every row of
            something that isn't a concert, such as a studio album. Never delete a row.
          - Early or late: only when the band played two shows that day.
          - Copy of show: for a second copy of the same recording, the number of the show to keep. Its other cells may
            stay blank. Another person's recording of the same night is not a copy.
          - One file with several songs: insert a row for each, with the same Show, Folder and File. Starts at
            (minutes:seconds) is only for these, and may stay blank.
        Save or export it as CSV (in Excel: "CSV UTF-8"), then run: showsort score <folder> <sheet.csv>
        """

    static func isName(_ path: String) -> Bool { path.lowercased().hasSuffix(".csv") }

    /// "t2" before "t10".
    static func before(_ a: String, _ b: String) -> Bool { a.compare(b, options: [.numeric, .caseInsensitive]) == .orderedAscending }

    // MARK: Writing

    /// `shows`: each show's (folder, file) rows, in order.
    static func blank(_ shows: [[(String, String)]]) -> Data {
        var rows = [columns]
        for (i, files) in shows.enumerated() {
            for (folder, file) in files { rows.append(["\(i + 1)", folder, file] + Array(repeating: "", count: columns.count - 3)) }
        }
        // Excel reads UTF-8 only behind this mark.
        return Data(("\u{FEFF}" + rows.map { $0.map(quoted).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n").utf8)
    }

    private static func quoted(_ s: String) -> String {
        s.unicodeScalars.contains { "\",;\t\r\n".unicodeScalars.contains($0) } || s.first == " " || s.last == " " ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
    }

    // MARK: Reading

    struct Reading {
        var sheet = AnswerSheet(shows: [])
        var labels: [String] = []
        var faults: [String] = []
    }

    private struct Row {
        var line: Int, cells: [String: String]
        subscript(_ column: String) -> String { cells[column] ?? "" }
        /// Folder and file names keep their spaces.
        var path: String { let d = cells["raw folder"]!, f = cells["raw file"]!; return d.isEmpty ? f : d + "/" + f }
    }

    static func read(_ data: Data) -> Reading {
        var out = Reading()
        guard let text = String(data: data, encoding: .utf8) else {
            out.faults = ["The file isn't CSV in UTF-8. Export it again as CSV (in Excel: \"CSV UTF-8\")"]
            return out
        }
        guard let table = parse(text), let head = table.first else { out.faults = ["The file isn't CSV: a quotation mark is never closed, or it is empty"]; return out }
        func key(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let names = head.map(key), needed = columns.map(key)
        guard Set(needed).isSubset(of: names), names.count(where: { needed.contains($0) }) == needed.count else {
            out.faults = ["The first row must hold the column names as they were written: \(columns.joined(separator: ", "))"]
            return out
        }
        var shows: [Int: [Row]] = [:], order: [Int] = [], aside: Set<String> = [], used: Set<String> = []
        for (n, cells) in table.enumerated().dropFirst() where cells.contains(where: { !key($0).isEmpty }) {
            var row = Row(line: n + 1, cells: [:])
            for (name, cell) in zip(names, cells) where needed.contains(name) {
                row.cells[name] = cell.trimmingCharacters(in: .whitespacesAndNewlines)
                if name == "folder" || name == "file" { row.cells["raw " + name] = cell }
            }
            guard cells.count >= names.count || cells.count > (names.firstIndex(of: "file") ?? 0), !row["file"].isEmpty else { out.faults.append("Row \(n + 1): no file name"); continue }
            row.cells["raw folder"] = row.cells["raw folder"] ?? ""
            let number = row["show"]
            if number.lowercased() == "none" { aside.insert(row.path); continue }
            // Some spreadsheets write 3 as 3.0.
            guard let show = Int(number.hasSuffix(".0") ? String(number.dropLast(2)) : number) else { out.faults.append("Row \(n + 1): Show must be a number, or \"none\""); continue }
            if shows[show] == nil { order.append(show) }
            shows[show, default: []].append(row)
            used.insert(row.path)
        }
        if !aside.isDisjoint(with: used) { out.faults.append("\(aside.intersection(used).count) files are on one row as a show and on another as \"none\"") }
        out.sheet.notShows = aside.sorted()

        for number in order {
            let rows = shows[number]!, first = rows[0].line
            out.labels.append("Show \(number) (row \(first))")
            out.sheet.shows.append(show(number, rows, shows, &out.faults))
        }
        return out
    }

    private static func show(_ number: Int, _ rows: [Row], _ all: [Int: [Row]], _ faults: inout [String]) -> AnswerShow {
        let first = rows[0].line
        /// The show's one value for a column, wherever on its rows it is.
        func fact(_ column: String, needed: Bool) -> String {
            let given = rows.filter { !$0[column].isEmpty }
            if needed, given.isEmpty { faults.append("Row \(first): \(column) is blank. Write \"unknown\" if the folder doesn't say") }
            if let odd = given.first(where: { $0[column] != given[0][column] }) { faults.append("Row \(odd.line): \(column) differs from the same show's row \(given[0].line)") }
            return given.first?[column] ?? ""
        }
        func isUnknown(_ s: String) -> Bool { s.lowercased() == "unknown" }
        func answers(_ column: String) -> (String?, [String]?) {
            let all = fact(column, needed: true).components(separatedBy: " OR ").map { $0.trimmingCharacters(in: .whitespaces) }
            let also = all.dropFirst().filter { !isUnknown($0) }
            return (isUnknown(all[0]) || all[0].isEmpty ? nil : all[0], also.isEmpty ? nil : Array(also))
        }

        var seen: Set<String> = [], folders: [String] = []
        for r in rows where !folders.contains(r["raw folder"]) { folders.append(r["raw folder"]) }
        for r in rows { seen.insert(r.path) }
        var show = AnswerShow(folders: folders, files: seen.sorted())

        let songs = rows.filter { $0["song"].lowercased() != "repeat" }
        let titles = songs.map { r in ["unknown", "not a song"].contains(r["song"].lowercased()) ? nil : r["song"] }
        let copyOf = fact("copy of show", needed: false)
        if !copyOf.isEmpty {
            guard let kept = Int(copyOf.hasSuffix(".0") ? String(copyOf.dropLast(2)) : copyOf), kept != number, let target = all[kept], target.allSatisfy({ $0["copy of show"].isEmpty }) else {
                faults.append("Row \(first): Copy of show must be the number of another show that is not itself a copy")
                return show
            }
            show.duplicateOf = target[0].path
            if !songs.contains(where: { $0["song"].isEmpty }) { show.songs = titles; show.songFiles = songs.map(\.path) }
            return show
        }

        (show.band, show.bandAlso) = answers("band")
        (show.venue, show.venueAlso) = answers("venue")
        (show.city, show.cityAlso) = answers("city")
        (show.region, show.regionAlso) = answers("state or country")
        let parts = ["year", "month", "day"].map { c -> Int? in
            let v = fact(c, needed: true)
            if v.isEmpty || isUnknown(v) { return nil }
            guard let n = Int(v.hasSuffix(".0") ? String(v.dropLast(2)) : v), c != "year" || (1000...9999).contains(n), c == "year" || (1...31).contains(n) else {
                faults.append("Row \(first): \(c) must be a number\(c == "year" ? " with four digits" : ""), or \"unknown\"")
                return nil
            }
            return n
        }
        if let y = parts[0] {
            func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
            if let m = parts[1], let d = parts[2] { show.date = "\(y)-\(two(m))-\(two(d))" } else { show.partialDate = "\(y)" + (parts[1].map { "-" + two($0) } ?? "") }
        }
        let day = fact("early or late", needed: false).lowercased()
        if !day.isEmpty { show.day = day }

        for r in rows where r["song"].isEmpty { faults.append("Row \(r.line): Song is blank. Write \"unknown\" if the folder doesn't say") }
        for r in rows where r["song"].lowercased() == "repeat" && !rows.contains(where: { $0["song"].lowercased() != "repeat" }) { faults.append("Row \(r.line): a show can't be only repeats"); break }
        let talk = songs.indices.filter { songs[$0]["song"].lowercased() == "not a song" }
        // Any plain wording will do for these; a song title won't.
        show.songs = songs.indices.map { talk.contains($0) ? "Not a song" : titles[$0] }
        show.notSongs = talk.isEmpty ? nil : talk
        if show.songs!.allSatisfy({ $0 == nil }) { show.songs = nil }
        else { show.songFiles = songs.map(\.path) }

        let split = Set(Dictionary(grouping: songs, by: \.path).filter { $0.value.count > 1 }.keys)
        var starts: [Double?] = []
        for r in songs {
            let v = r["starts at"]
            if v.isEmpty { starts.append(split.contains(r.path) ? nil : 0); continue }
            let p = v.split(separator: ":", omittingEmptySubsequences: false).map { Double($0) }
            guard (2...3).contains(p.count), p.allSatisfy({ $0 != nil && $0! >= 0 }) else { faults.append("Row \(r.line): Starts at must look like 12:30"); starts.append(nil); continue }
            let seconds = p.reduce(0) { $0 * 60 + $1! }
            // Spreadsheets like to turn 12:30 into 12:30:00. No show runs twelve hours.
            starts.append(p.count == 3 && seconds >= 36000 ? seconds / 60 : seconds)
        }
        if !split.isEmpty, !starts.contains(nil) { show.starts = starts.map { $0! } }
        return show
    }

    /// Rows of cells. Takes commas, semicolons or tabs, whichever the first row uses. nil if a quote never closes.
    static func parse(_ text: String) -> [[String]]? {
        var s = Array(text.unicodeScalars)
        if s.first == "\u{FEFF}" { s.removeFirst() }
        let head = s.prefix { $0 != "\n" && $0 != "\r" }
        let comma = [",", ";", "\t"].max { a, b in head.count { $0 == a } < head.count { $0 == b } } ?? ","
        var rows: [[String]] = [], row: [String] = [], cell = String.UnicodeScalarView(), inQuotes = false, i = 0
        func endCell() { row.append(String(cell)); cell = .init() }
        while i < s.count {
            let c = s[i]
            if inQuotes {
                if c == "\"" { if i + 1 < s.count, s[i + 1] == "\"" { cell.append(c); i += 1 } else { inQuotes = false } } else { cell.append(c) }
            } else if c == "\"", cell.isEmpty { inQuotes = true }
            else if c == comma { endCell() }
            else if c == "\n" || c == "\r" {
                if c == "\r", i + 1 < s.count, s[i + 1] == "\n" { i += 1 }
                endCell(); rows.append(row); row = []
            } else { cell.append(c) }
            i += 1
        }
        if inQuotes { return nil }
        if !cell.isEmpty || !row.isEmpty { endCell(); rows.append(row) }
        return rows
    }
}
