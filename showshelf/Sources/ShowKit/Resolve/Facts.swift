/// What most of a show's files carry in their tags.
struct TagSummary {
    var artist: String?, artistShare = 0.0
    var album: String?, albumIsCut = false, venue: String?, location: String?, date: String?, comment: String?
    var count = 0

    init(_ files: [AudioFile]) {
        count = files.count
        func most(_ get: (RawTags) -> String?) -> (String, Double)? {
            var n: [String: Int] = [:], raw: [String: String] = [:]
            for f in files { if let v = get(f.info.tags) { let t = tidy(v), k = foldKey(t); if !k.isEmpty { n[k, default: 0] += 1; if raw[k] == nil { raw[k] = t } } } }
            guard let best = n.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }), best.value * 2 >= files.count else { return nil }
            return (raw[best.key]!, Double(best.value) / Double(files.count))
        }
        let vague: Set<String> = ["unknown artist", "unknown", "various", "various artists", "artist", "va", "live", "no artist", "unbekannter interpret", "artiste inconnu", "none", "misc"]
        for v in [most(\.albumArtist), most(\.artist)] { if let (a, s) = v, !vague.contains(foldKey(a)), !["recorded by", "taped by", "taper", "transferred", "www", "http"].contains(where: { foldKey(a).hasPrefix($0) }) { artist = a; artistShare = s; break } }
        album = most(\.album)?.0
        albumIsCut = album.map { (28...30).contains($0.utf8.count) } ?? false
        // What the ripper wrote when it knew nothing, and when: "Unknown Album (3/14/2004 6:22:10 PM)"
        if let a = album {
            let k = foldKey(a), w = k.split(separator: " ")
            if ["unknown album", "unbekanntes album", "album inconnu", "album sconosciuto", "album desconocido", "onbekend album", "okant album"].contains(where: { k.hasPrefix($0) }) || w.count >= 6 && (w.last == "am" || w.last == "pm") && a.utf8.filter({ $0 == 58 }).count >= 2 { album = nil }
        }
        if let a = album, ["unknown album", "unknown", "unknown title", "live", "untitled"].contains(foldKey(a)) { album = nil }
        venue = most { $0.venue ?? $0.other["VENUE"] }?.0
        location = most { $0.location ?? $0.other["LOCATION"] ?? $0.other["CITY"] }?.0
        date = most(\.date)?.0
        comment = most { $0.comment ?? $0.other["COMMENT"] ?? $0.other["DESCRIPTION"] }?.0 ?? Self.start(files.map { tidy($0.info.tags.comment ?? "") })
    }

    /// "Etta James, S.S. President, New Orleans LA, 7/9/82. This is Tell Mama": what every comment starts with, or the first when the rest say "same".
    private static func start(_ all: [String]) -> String? {
        guard all.count > 1, all[0].utf8.count > 20 else { return nil }
        if all.dropFirst().allSatisfy({ let w = words($0); return w.isEmpty || w[0] == "same" || w[0] == "ditto" }), all.dropFirst().contains(where: { !$0.isEmpty }) { return all[0] }
        let first = Bytes(all[0].utf8)
        var n = first.count
        for c in all.dropFirst() { n = zip(first.prefix(n), c.utf8).prefix { $0 == $1 }.count }
        let same = first.prefix(n)
        guard n > 20, let end = same.lastIndex(where: { $0 == 46 || $0 == 59 || $0 == 124 }), DateScanner.scan(string(same[..<end])).contains(where: \.isComplete) else { return nil }
        return string(same[..<end])
    }
}

struct DateVote { var dates: [ShowDate]; var styles: [DateStyle]; var weight: Double; var label: String; var isAmbiguous: Bool { dates.count > 1 } }
struct PlaceVote { var place: ParsedPlace; var weight: Double; var label: String }

/// Which way a pile of numeric dates is written, learned from the ones that can only be read one way.
struct DateHabit {
    var monthFirst = 0, dayFirst = 0, yearFirst = 0
    /// "111308": month first with nothing between
    var monthInRow = 0
    /// One folder that breaks the habit, among six that keep it, is a tape somebody else named.
    func leans(_ a: Int, _ b: Int) -> Bool { a > 0 && (b == 0 || a >= b * 6) }
}

enum Facts {
    // MARK: Date

    static func date(_ votes: [DateVote], partial: [(ShowDate, String)], habit: DateHabit, place: Place?) -> (Finding<ShowDate>, [Question]) {
        guard !votes.isEmpty else {
            if let p = partial.max(by: { ($0.0.month == nil ? 0 : 1) < ($1.0.month == nil ? 0 : 1) }) {
                return (Finding(p.0, .unsure, evidence: [p.1]), [Question(.date, "Which day was this show? All we can tell: \(spoken(p.0)).")])
            }
            return (.unknown, [Question(.date, "When was this show?")])
        }
        var score: [ShowDate: Double] = [:], labels: [ShowDate: [String]] = [:], plain: [ShowDate: Double] = [:]
        for v in votes {
            for d in Set(v.dates) {
                score[d, default: 0] += v.weight
                if !v.isAmbiguous { plain[d, default: 0] += v.weight }
                if labels[d]?.contains(v.label) != true { labels[d, default: []].append(v.label) }
            }
        }
        for (p, _) in partial { for d in score.keys where d.year == p.year && (p.month == nil || p.month == d.month) { score[d]! += 0.25 } }
        let ranked = score.sorted { $0.value > $1.value || ($0.value == $1.value && $0.key < $1.key) }
        var best = ranked[0].key
        let ties = ranked.filter { ranked[0].value - $0.value < 0.01 }.map(\.key)
        let sameNumbers = ties.count > 1 && votes.contains { v in ties.allSatisfy { v.dates.contains($0) } }
        if ties.count > 1, sameNumbers {
            // One string, two readings: let the rest of the shelf, then the country, decide.
            func style(_ d: ShowDate) -> DateStyle? { for v in votes { if let i = v.dates.firstIndex(of: d), v.isAmbiguous { return v.styles[i] } }; return nil }
            let us = ties.first { style($0) == .monthFirst }, eu = ties.first { style($0) == .dayFirst }
            var pick: ShowDate?, why = ""
            let yy = ties.first { style($0) == .shortYearFirst }
            if let yy, habit.yearFirst > 0, habit.monthFirst + habit.dayFirst == 0 { pick = yy; why = "how the other folders write dates" }
            else if let us, yy != nil, eu == nil, habit.monthInRow > 0, habit.yearFirst == 0 { pick = us; why = "how the other folders write dates" }
            else if let eu, us == nil, let c = place?.country, c != "USA", c != "Canada", c != "Japan" { pick = eu; why = "the country it was played in" }
            else if let us, let eu {
                if habit.leans(habit.monthFirst, habit.dayFirst) { pick = us; why = "how the other folders write dates" }
                else if habit.leans(habit.dayFirst, habit.monthFirst) { pick = eu; why = "how the other folders write dates" }
                else if let c = place?.country ?? (place?.region != nil || place?.city.map { Gazetteer.isCity($0) && Gazetteer.foreignCountry($0) == nil } ?? false ? "USA" : nil) {
                    if c == "USA" { pick = us; why = "an American venue" } else if c != "Canada" { pick = eu; why = "the country it was played in" }
                }
            }
            guard let p = pick else {
                let choices = [us, eu].compactMap { $0 } + ties.filter { $0 != us && $0 != eu }
                return (Finding(choices[0], .unsure, evidence: labels[choices[0]] ?? []), [Question(.date, "Is this \(spoken(choices[0])) or \(spoken(choices[1]))? The date can be read both ways.", choices: choices.map(\.text))])
            }
            best = p
            return (Finding(best, .likely, evidence: (labels[best] ?? []) + [why]), [])
        }
        let against = votes.filter { !$0.dates.contains(best) }.map(\.weight).reduce(0, +)
        let mine = score[best]!
        if ties.count > 1 || against >= mine * 0.75 {
            let other = ranked.dropFirst().first { r in votes.contains { !$0.dates.contains(best) && $0.dates.contains(r.key) } }?.key ?? ranked[1].key
            return (Finding(best, .unsure, evidence: labels[best] ?? []), [Question(.date, "Is this \(spoken(best)) or \(spoken(other))? The \(labels[best]?.first ?? "folder") and the \(labels[other]?.first ?? "text file") disagree.", choices: [best.text, other.text])])
        }
        let firm = against == 0 && ((plain[best] ?? 0) >= 2 || (labels[best]?.count ?? 0) > 1)
        return (Finding(best, firm ? .sure : .likely, evidence: labels[best] ?? []), [])
    }

    private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    /// "Is May 8, 1977 right?", "Was this show in May 1977?"
    static func asked(_ d: ShowDate) -> String {
        guard let m = d.month, (1...12).contains(m) else { return "Was this show sometime in \(d.year)?" }
        return d.day == nil ? "Was this show in \(months[m - 1]) \(d.year)?" : "Is \(spoken(d)) right?"
    }
    static func spoken(_ d: ShowDate) -> String {
        guard let m = d.month, (1...12).contains(m) else { return "sometime in \(d.year)" }
        guard let day = d.day else { return "\(months[m - 1]) \(d.year), day unknown" }
        return "\(months[m - 1]) \(day), \(d.year)"
    }
}
