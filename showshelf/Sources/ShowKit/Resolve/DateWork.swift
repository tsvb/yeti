/// Dates no single line gives in full: the year in the tags and the day in the notes, a weekday that settles which number is
/// the month, "Saturday" inside a festival's three days.
extension Draft {
    /// `nights`: complete dates that folders beside this one, or notes above it, give.
    func workOut(_ votes: inout [DateVote], _ partial: [(ShowDate, String)], nights: Set<ShowDate>) {
        let comps = splitPath(unit.folder)
        let day = weekdayNamed()
        // "11/9/89" and "Saturday night": only one way to read it is a Saturday.
        if let day {
            for i in votes.indices where votes[i].isAmbiguous {
                let fit = votes[i].dates.indices.filter { DateScanner.weekday(votes[i].dates[$0]) == day.0 }
                if fit.count == 1 { votes[i].styles = [.named]; votes[i].dates = [votes[i].dates[fit[0]]] }
            }
        }
        // "Pine Fest June 10-12 1994/Saturday/…", or the days of the festival in the notes
        if let day {
            let named = day.isFolder ? Self.span(comps.suffix(3).joined(separator: " / ")) : nil
            let noted = named == nil ? unit.texts.first { !$0.isSidecar && $0.bytes.count < 100_000 }.flatMap { t in splitLines(t.string).prefix(20).lazy.filter { $0.utf8.count < 200 }.compactMap(Self.span).first } : nil
            if let (a, n) = named ?? noted, named != nil || votes.allSatisfy({ $0.dates.contains(a) }) {
                let all = (0...n).compactMap { Self.after(a, $0) }, d = all.first { DateScanner.weekday($0) == day.0 }
                votes.removeAll { v in d.map { a != $0 && v.dates.contains(a) } ?? !Set(v.dates).isDisjoint(with: all) }
                if let d { votes.append(DateVote(dates: [d], styles: [.named], weight: 3, label: named == nil ? "text file" : "folder names")) }
                // "Thursday" at a festival that began on Friday: no day of it, and none near it.
                return
            }
        }
        if let day, day.isFolder {
            // Another day of the festival is known: this one is at most a few days off.
            if votes.isEmpty, !nights.isEmpty {
                var near = Set<ShowDate>()
                for n in nights {
                    let around: [ShowDate] = (-4...4).compactMap { k in k < 0 ? DateScanner.before(n, -k) : Self.after(n, k) }
                    guard let d = around.first(where: { DateScanner.weekday($0) == day.0 }) else { continue }
                    if partial.isEmpty || partial.contains(where: { $0.0.year == d.year }) { near.insert(d) }
                }
                if near.count == 1, let d = near.first { votes.append(DateVote(dates: [d], styles: [.named], weight: 2.5, label: "folder names")); return }
            }
        }
        guard votes.isEmpty else { return }
        var partial = partial
        // Every song's comment carries the night, and nothing about when the copy was made.
        if let c = tags.comment, unit.texts.allSatisfy(\.isSidecar), words(c).allSatisfy({ !Self.copying.contains($0) }) {
            let hits = DateScanner.scan(tidy(String(c.prefix(300)))), whole = hits.filter { $0.isComplete && !$0.isRange }
            if whole.count == 1, hits.count == 1 { votes.append(DateVote(dates: whole[0].dates, styles: whole[0].dates.map { d in whole[0].readings.first { $0.date == d }!.style }, weight: 2, label: "tags")); return }
            // "june 96. the 22nd": the year in the date tag is when somebody ripped it.
            if whole.isEmpty, hits.count == 1, let d = hits[0].readings.first?.date, d.month != nil { partial = [(d, "tags")] }
        }
        // A phone stamps the hour, past midnight or in another zone; the year holds.
        if partial.isEmpty {
            let stamps = Set(unit.files.map { $0.info.tags.date.flatMap { Int($0.prefix(4)) } ?? 0 })
            if stamps.count == 1, let y = stamps.first, DateScanner.years.contains(y) { partial = [(ShowDate(y), "tags")] }
        }
        let years = Set(partial.map(\.0.year)), months = Set(partial.compactMap { p in p.0.month.map { ShowDate(p.0.year, $0) } })
        // The month and the year in one place, "the 22nd" in another
        if months.count == 1, let m = months.first, let month = m.month {
            let days = Set(lines().flatMap(Self.ordinals)).compactMap { DateScanner.make(m.year, month, $0) }.filter { d in day.map { DateScanner.weekday(d) == $0.0 } ?? true }
            if days.count == 1 { votes.append(DateVote(dates: days, styles: [.named], weight: 2.5, label: texts.first?.label ?? "tags")) }
            return
        }
        guard years.count == 1, let year = years.first else { return }
        var from: [([(Int, Int)], String)] = texts.filter { !$0.monthDays.isEmpty }.map { ($0.monthDays, $0.label) }
        for f in [own, lead, parents.first] { if let md = f?.date?.monthDay, !md.isEmpty { from.append((md, "folder name")) } }
        if let md = album?.date?.monthDay, !md.isEmpty { from.append((md, "tags")) }
        if from.isEmpty, let md = Self.daysInNames(unit.files) { from.append(([md], "file names")) }
        guard let (md, label) = from.first else { return }
        var dates = md.compactMap { DateScanner.make(year, $0.0, $0.1) }
        if let day, case let fit = dates.filter({ DateScanner.weekday($0) == day.0 }), !fit.isEmpty { dates = fit }
        if !dates.isEmpty { votes.append(DateVote(dates: dates, styles: dates.indices.map { dates.count == 1 ? .named : $0 == 0 ? .monthFirst : .dayFirst }, weight: 2.5, label: label)) }
    }

    /// "June 10-12, 1994": the first day, and how many more there were. Not a whole tour.
    private static func span(_ s: String) -> (ShowDate, Int)? {
        let hits = DateScanner.scan(tidy(s)).filter(\.isComplete)
        if let h = hits.first(where: { $0.isRange && $0.lastDay != nil }), let a = h.dates.first, let last = h.lastDay, let from = a.day { return (1..<7).contains(last - from) ? (a, last - from) : nil }
        if hits.count == 2, let a = hits[0].dates.first, let b = hits[1].dates.first, let n = (1...6).first(where: { after(a, $0) == b }) { return (a, n) }
        return nil
    }

    /// The names or the notes say that the days in the names are when it was broadcast.
    var datesAreAirings: Bool {
        namesAir || unit.texts.contains { t in
            guard !t.isSidecar, t.bytes.count < 100_000 else { return false }
            let k = " " + foldKey(String(decoding: Bytes(t.string.utf8.prefix(1500)), as: UTF8.self)) + " "
            return [" file date is ", " file dates are ", " dates are air ", " dates are broadcast ", " date is the air ", " date is the broadcast ", " air dates not "].contains { k.contains($0) }
        }
    }

    var namesAir: Bool { AirDates.saysAired(splitPath(unit.folder).last ?? "") || !unit.files.isEmpty && unit.files.allSatisfy { AirDates.saysAired($0.stem) } }

    private static let copying: Set<String> = ["transferred", "transfer", "ripped", "rip", "encoded", "burned", "burnt", "mastered", "remastered", "uploaded", "seeded", "digitized", "tracked", "edited", "converted", "copied", "traded", "downloaded", "eac", "aired", "broadcast", "rebroadcast", "released", "tour"]

    static func after(_ d: ShowDate, _ days: Int) -> ShowDate? {
        guard var m = d.month, var k = d.day else { return nil }
        var y = d.year
        for _ in 0..<days { k += 1; if k > DateScanner.daysIn(m, y) { k = 1; m += 1; if m > 12 { m = 1; y += 1 } } }
        return DateScanner.make(y, m, k)
    }

    /// The one weekday the folder's names or the head of the notes give; two of them say nothing.
    private func weekdayNamed() -> (Int, isFolder: Bool)? {
        let names = Set(splitPath(unit.folder).suffix(2).flatMap { n in words(n).compactMap(DateScanner.dayNumber) })
        if names.count == 1, let d = names.first { return (d, true) }
        guard names.isEmpty else { return nil }
        var seen = Set<Int>()
        for l in lines() where l.utf8.count < 60 && !l.utf8.contains(where: \.isDigit) {
            let w = words(l)
            // "Saturday night", "Sat.", not "Saturday Night Special"
            guard let i = w.firstIndex(where: { DateScanner.dayNumber($0) != nil }), w.count == 1 || w.count < 5 && w.indices.allSatisfy({ $0 == i || ["night", "nite", "evening", "afternoon", "late", "early", "show", "set", "matinee", "the"].contains(w[$0]) }) else { continue }
            seen.insert(DateScanner.dayNumber(w[i])!)
        }
        return seen.count == 1 ? (seen.first!, false) : nil
    }

    private func lines() -> [String] {
        [tags.album, tags.comment.map { String($0.prefix(300)) }].compactMap { $0 } + texts.prefix(1).flatMap { $0.page.prefix(12) }.filter { $0.utf8.count < 200 }
    }

    /// "the 22nd", "22nd june", but not "22nd Street" or "the 3rd set"
    private static func ordinals(_ line: String) -> [Int] {
        let w = words(line)
        return w.indices.compactMap { i in
            guard w[i].utf8.first?.isDigit == true, let d = DateScanner.ordinalValue(w[i]) else { return nil }
            let next = i + 1 < w.count ? w[i + 1] : ""
            return ["street", "st", "ave", "avenue", "floor", "row", "gen", "generation", "set", "show", "annual", "anniversary", "birthday", "night", "row", "time", "song", "disc", "cd", "tape", "encore", "of", "infantry", "grade", "century"].contains(next) ? nil : d
        }
    }

    /// "lf1016t01" on every file
    private static func daysInNames(_ files: [AudioFile]) -> (Int, Int)? {
        var seen: (Int, Int)?
        for f in files {
            let b = Bytes(f.stem.utf8), a = b.prefix { !$0.isDigit }.count, n = b[a...].prefix(while: \.isDigit)
            guard a > 0, a < 6, n.count == 4, a + 4 < b.count, !b[a + 4].isDigit, let v = Int(string(n)), let d = DateScanner.make(2000, v / 100, v % 100), let m = d.month, let k = d.day else { return nil }
            if let s = seen, s != (m, k) { return nil }
            seen = (m, k)
        }
        return files.count > 1 ? seen : nil
    }

    /// Complete dates by the folder that holds the shows, for `workOut`.
    static func nights(_ units: [Unit]) -> [String: Set<ShowDate>] {
        var out: [String: Set<ShowDate>] = [:]
        for u in units {
            let c = splitPath(u.folder)
            guard c.count > 1, c.suffix(2).contains(where: { words($0).contains { DateScanner.dayNumber($0) != nil } }) else { continue }
            var dates = DateScanner.scan(tidy(c.last!)).first { $0.isComplete && !$0.isRange }?.dates
            for t in u.texts + u.shared where dates == nil && !t.isSidecar && t.bytes.count < 100_000 { dates = ShowTextParser.topDate(t.string) }
            // A year folder holds many festivals.
            guard let d = dates, d.count == 1 else { continue }
            out[c.dropLast().joined(separator: "/"), default: []].insert(d[0])
            if c.count > 2, words(c[c.count - 2]).contains(where: { DateScanner.dayNumber($0) != nil }) { out[c.dropLast(2).joined(separator: "/"), default: []].insert(d[0]) }
        }
        return out
    }
}
