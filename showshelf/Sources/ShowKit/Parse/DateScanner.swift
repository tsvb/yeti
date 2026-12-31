enum DateStyle: Hashable, Sendable { case iso, monthFirst, dayFirst, shortYearFirst, named, compact }

struct DateReading: Hashable, Sendable { var date: ShowDate; var style: DateStyle }

/// One date-looking stretch of text and every way it can honestly be read.
struct DateHit: Sendable {
    var range: Range<Int>
    var readings: [DateReading] = []
    /// "05-08" with no year: every (month, day) it could be, month-first reading first.
    var monthDay: [(Int, Int)] = []
    var isRange = false
    /// "April 24-27": 27
    var lastDay: Int?
    /// The text names a day of the week that no reading falls on.
    var weekdayConflict = false
    var weekdayAgreed = false

    var isComplete: Bool { readings.first?.date.isComplete ?? false }
    var isYearOnly: Bool { readings.count == 1 && readings[0].date.month == nil }
    /// Readings that name different days.
    var dates: [ShowDate] {
        var out: [ShowDate] = []
        for r in readings where !out.contains(r.date) { out.append(r.date) }
        return out
    }
}

enum DateScanner {
    static let years = 1930...2035

    static func fullYear(_ n: Int, digits: Int) -> Int? {
        if digits == 4 { return years.contains(n) ? n : nil }
        guard digits == 2 else { return nil }
        return n >= 36 ? 1900 + n : 2000 + n
    }

    static func daysIn(_ m: Int, _ y: Int) -> Int {
        switch m {
        case 2: (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    static func make(_ y: Int?, _ m: Int, _ d: Int) -> ShowDate? {
        guard let y, m >= 1, m <= 12, d >= 1, d <= daysIn(m, y) else { return nil }
        return ShowDate(y, m, d)
    }

    static func before(_ d: ShowDate, _ days: Int) -> ShowDate? {
        guard var m = d.month, var k = d.day else { return nil }
        var y = d.year
        for _ in 0..<days { k -= 1; if k < 1 { m -= 1; if m < 1 { m = 12; y -= 1 }; k = daysIn(m, y) } }
        return make(y, m, k)
    }

    /// 0 = Sunday.
    static func weekday(_ date: ShowDate) -> Int? {
        guard let m = date.month, let d = date.day, m >= 1, m <= 12 else { return nil }
        let t = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
        let y = m < 3 ? date.year - 1 : date.year
        return (y + y / 4 - y / 100 + y / 400 + t[m - 1] + d) % 7
    }

    static func monthNumber(_ w: String) -> Int? { w.utf8.count > 2 ? monthNames[w] : nil }
    private static let monthNames: [String: Int] = {
        var t: [String: Int] = [:]
        let rows = ["january jan januar janvier enero gennaio januari janeiro stycznia ledna января Ιανουαρίου ιανουαρίου", "february feb febr februar fevrier febrero febbraio februari fevereiro lutego unora февраля Φεβρουαρίου φεβρουαρίου",
                    "march mar marz mars marzo maart mrz marco marts marca brezna марта Μαρτίου μαρτίου", "april apr avril abril aprile kwietnia dubna апреля Απριλίου απριλίου", "may mai mayo maggio mei maio maj maja kvetna мая Μαΐου μαΐου Μαίου", "june jun juni juin junio giugno junho czerwca cervna июня Ιουνίου ιουνίου",
                    "july jul juli juillet julio luglio julho lipca cervence июля Ιουλίου ιουλίου", "august aug aout agosto augustus augusti sierpnia srpna августа Αυγούστου αυγούστου", "september sep sept septembre septiembre settembre setembro wrzesnia zari сентября Σεπτεμβρίου σεπτεμβρίου",
                    "october oct okt oktober octobre octubre ottobre outubro pazdziernika rijna октября Οκτωβρίου οκτωβρίου", "november nov novembre noviembre novembro listopada listopadu ноября Νοεμβρίου νοεμβρίου", "december dec dez dezember decembre diciembre dicembre dezembro grudnia prosince декабря Δεκεμβρίου δεκεμβρίου"]
        for (i, row) in rows.enumerated() { for w in row.split(separator: " ") { t[foldKey(String(w))] = i + 1 } }
        return t
    }()

    /// "Feburary 9, 1999", "12 Magio 1987": one slip in a long month name, with a year not far behind it.
    private static func misspelled(_ w: String, _ b: Bytes, _ end: Int) -> Int? {
        guard w.utf8.count >= 5, w.utf8.count <= 11, end + 5 <= b.count, !["match", "marsh", "larch", "mayor", "jules", "julie", "april s"].contains(w) else { return nil }
        var i = end, digits = 0, year = false
        while i < b.count, i < end + 11 {
            if b[i].isDigit { digits += 1; year = year || digits == 4 } else { digits = 0; if b[i].isLetter, !["s", "n", "r", "t"].contains(string([b[i].lower])), !["d", "h"].contains(string([b[i].lower])) { return nil } }
            i += 1
        }
        guard year else { return nil }
        let a = Bytes(w.utf8)
        var found = Set<Int>()
        for (n, m) in monthNames where n.utf8.count >= 5 && abs(n.utf8.count - a.count) <= 1 && n.utf8.first == a.first { if oneSlip(a, Bytes(n.utf8)) { found.insert(m) } }
        return found.count == 1 ? found.first : nil
    }

    private static func oneSlip(_ a: Bytes, _ b: Bytes) -> Bool {
        var i = 0
        while i < a.count, i < b.count, a[i] == b[i] { i += 1 }
        if a.count == b.count {
            if a[(i + 1)...].elementsEqual(b[(i + 1)...]) { return true }
            return i + 1 < a.count && a[i] == b[i + 1] && a[i + 1] == b[i] && a[(i + 2)...].elementsEqual(b[(i + 2)...])
        }
        return a.count > b.count ? a[(i + 1)...].elementsEqual(b[i...]) : b[(i + 1)...].elementsEqual(a[i...])
    }

    private static let dayNames: [String: Int] = {
        var t: [String: Int] = [:]
        let rows = ["sunday sun sonntag dimanche domingo domenica zondag sondag niedziela κυριακη воскресенье 日 nedele", "monday mon montag lundi lunes lunedi maandag mandag poniedzialek δευτερα понедельник 月 pondeli", "tuesday tue tues dienstag mardi martes martedi dinsdag tirsdag tisdag wtorek τριτη вторник 火 utery",
                    "wednesday wed weds mittwoch mercredi miercoles mercoledi woensdag onsdag sroda τεταρτη среда 水 streda", "thursday thu thur thurs donnerstag jeudi jueves giovedi donderdag torsdag czwartek πεμπτη четверг 木 ctvrtek",
                    "friday fri freitag vendredi viernes venerdi vrijdag fredag piatek παρασκευη пятница 金 patek", "saturday sat samstag samedi sabado sabato zaterdag lordag sobota σαββατο суббота 土"]
        for (i, row) in rows.enumerated() { for w in row.split(separator: " ") { t[foldKey(String(w))] = i } }
        return t
    }()

    /// Short forms too, for cleaning up around a date ("zo 11 feb", "Fr. 3.10.").
    /// "Fall 03", "Winter 01-02", "New Years Run 01", "Summer Tour '94": the year of the days filed below, by half of the year.
    static func seasonYears(_ name: String) -> (Int, Int)? {
        let w = words(name), talk: Set<String> = ["spring", "summer", "fall", "autumn", "winter", "tour", "run", "nye", "years", "holiday"]
        guard !talk.isDisjoint(with: w), !name.utf8.contains(where: { $0 == 47 }) else { return nil }
        let n = w.reversed().prefix { $0.utf8.allSatisfy(\.isDigit) }.reversed().compactMap { s in Int(s).flatMap { fullYear($0, digits: s.utf8.count) } }
        guard let a = n.first, years.contains(a), n.count < 3 else { return nil }
        return n.count == 2 ? (n[1] == a + 1 ? (a, n[1]) : nil) : (a, a)
    }

    static func isDayName(_ w: String) -> Bool {
        dayNames[w] != nil || ["so", "mo", "di", "mi", "do", "fr", "sa", "za", "zo", "vr", "wo", "ma", "lun", "mar", "mer", "gio", "ven", "sab", "dom", "jeu", "sam", "dim", "th", "sunda", "terca", "quarta", "quinta", "sexta", "segunda"].contains(w)
    }
    /// 0 = Sunday, from a full or short name.
    static func dayNumber(_ w: String) -> Int? { dayNames[w] }
    static func isFullDayName(_ w: String) -> Bool { dayNames[w] != nil && w.utf8.count > 3 }

    private struct Num { var value: Int; var digits: Int; var end: Int; var unknown = false }

    private static func number(_ b: Bytes, _ i: Int) -> Num? {
        var j = i, v = 0
        while j < b.count, b[j].isDigit, j - i < 9 { v = v * 10 + Int(b[j] - 48); j += 1 }
        return j > i ? Num(value: v, digits: j - i, end: j) : nil
    }

    /// "xx" or "??" standing in for a part nobody knows.
    private static func numberOrUnknown(_ b: Bytes, _ i: Int) -> Num? {
        if let n = number(b, i) { return n }
        guard i + 1 < b.count, b[i] == b[i + 1], b[i] == 63 || b[i].lower == 120,
              i + 2 >= b.count || !b[i + 2].isLetter else { return nil }
        return Num(value: 0, digits: 2, end: i + 2, unknown: true)
    }

    private static func word(_ b: Bytes, _ i: Int) -> (String, Int)? {
        var j = i
        while j < b.count, b[j].isLetter, j - i < 26 { j += 1 }
        guard j > i, j >= b.count || !b[j].isLetter else { return nil }
        return (foldKey(string(b[i..<j])), j)
    }

    /// 1996年3月30日
    private static func eastAsian(_ b: Bytes, _ i: Int) -> DateHit? {
        let marks = [Bytes("年".utf8), Bytes("月".utf8), Bytes("日".utf8)]
        var at = i, parts: [Int] = []
        for m in marks {
            while at < b.count, b[at] == 32 { at += 1 }
            guard let n = number(b, at), n.end + 3 <= b.count else { return nil }
            at = n.end
            while at < b.count, b[at] == 32 { at += 1 }
            guard at + 3 <= b.count, Bytes(b[at..<(at + 3)]) == m else { return nil }
            parts.append(n.value); at += 3
            // "昭和49年(1974年)7月7日"
            if parts.count == 1, at < b.count, b[at] == 41 { at += 1 } else if parts.count == 1, b[at...].starts(with: [0xEF, 0xBC, 0x89]) { at += 3 }
        }
        guard years.contains(parts[0]), let d = make(parts[0], parts[1], parts[2]) else { return nil }
        return DateHit(range: i..<at, readings: [.init(date: d, style: .iso)])
    }

    private static func isSep(_ c: UInt8) -> Bool { c == 45 || c == 46 || c == 47 || c == 95 || c == 32 || c == 92 }

    /// Skips the filler people put between the parts of a written-out date.
    private static func gap(_ b: Bytes, _ i: Int) -> Int {
        var j = i
        while j < b.count, j - i < 4, isSep(b[j]) || b[j] == 44 || b[j] == 39 { j += 1 }
        return j
    }

    private static func ordinal(_ b: Bytes, _ i: Int) -> Int {
        guard i + 1 < b.count else { return i }
        let two = string([b[i].lower, b[i + 1].lower])
        guard ["st", "nd", "rd", "th"].contains(two), i + 2 >= b.count || !b[i + 2].isLetter else { return i }
        return i + 2
    }

    static func scan(_ s: String, ranges: Bool = true) -> [DateHit] { scan(Bytes(s.utf8), ranges: ranges) }

    private static let numberWords: [String: Int] = {
        var t: [String: Int] = [:]
        for (i, w) in "first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth thirteenth fourteenth fifteenth sixteenth seventeenth eighteenth nineteenth twentieth".split(separator: " ").enumerated() { t[foldKey(String(w))] = i + 1 }
        for (i, w) in "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty".split(separator: " ").enumerated() { t[foldKey(String(w))] = i + 1 }
        for (i, w) in "thirty forty fifty sixty seventy eighty ninety".split(separator: " ").enumerated() { t[foldKey(String(w))] = i * 10 + 30 }
        t["thirtieth"] = 30
        return t
    }()

    /// "the twenty-first of September, nineteen eighty-four" → "21 of September, 1984"
    private static func inFigures(_ toks: [String]) -> Bytes? {
        guard toks.count < 30, toks.contains(where: { numberWords[$0] != nil }), toks.contains(where: { monthNames[$0] != nil && $0.utf8.count > 2 }) else { return nil }
        var out: [String] = [], n: Int?
        func flush() { if let v = n { out.append("\(v)") }; n = nil }
        for t in toks {
            if let v = numberWords[t] {
                if let m = n { if m >= 1000 { n = m + v } else if m >= 20, m < 100, m % 10 == 0, v < 10 { n = m + v } else if m >= 13, m <= 20, v >= 20 { n = m * 100 + v } else if m >= 1900, m % 100 >= 20, v < 10 { n = m + v } else { flush(); n = v } }
                else { n = v }
            } else if t == "thousand", let m = n { n = m * 1000 } else if t == "hundred", let m = n { n = m * 100 } else if t == "and", n != nil, n! >= 100 { continue }
            else { flush(); out.append(t) }
        }
        flush()
        return Bytes(out.joined(separator: " ").utf8)
    }

    static func scan(_ b: Bytes, ranges: Bool = true) -> [DateHit] {
        let hits = scanFigures(b, ranges)
        guard b.count > 8, b.count < 300, !hits.contains(where: \.isComplete) else { return hits }
        let toks = foldKey(string(b)).split(separator: " ").map(String.init)
        // Both end in a year: one in figures, the other in words.
        if b.contains(where: \.isDigit), let d = namedDay(toks) { return [DateHit(range: 0..<b.count, readings: [.init(date: d, style: .named)])] }
        if b.count > 12, let s = inFigures(toks), let h = scanFigures(s, ranges).first(where: \.isComplete) {
            var whole = h; whole.range = 0..<b.count
            return [whole]
        }
        return hits
    }

    private static func scanFigures(_ b: Bytes, _ ranges: Bool) -> [DateHit] {
        var hits: [DateHit] = [], days: [(at: Int, day: Int)] = []
        var i = 0
        while i < b.count {
            let c = b[i]
            if c.isDigit {
                if let hit = eastAsian(b, i) ?? fromDigit(b, i, ranges) { hits.append(hit); i = max(hit.range.upperBound, i + 1); continue }
                while i < b.count, b[i].isDigit { i += 1 }
                continue
            }
            if c.isLetter {
                if let (w, end) = word(b, i) {
                    if let hit = holiday(b, i, w, end) { hits.append(hit); i = hit.range.upperBound; continue }
                    if let m = monthNames[w] ?? misspelled(w, b, end), let hit = fromMonth(b, i, end, m) { hits.append(hit); i = hit.range.upperBound; continue }
                    if let d = dayNames[w] { days.append((i, d)) }
                    i = end
                } else { while i < b.count, b[i].isLetter { i += 1 } }
                continue
            }
            i += 1
        }
        // "Labor Day weekend 1999, Sunday Sept 5"
        if b.count < 200, hits.count < 5, !hits.contains(where: \.isComplete), case let y = hits.filter(\.isYearOnly), y.count == 1, case let m = hits.indices.filter({ !hits[$0].monthDay.isEmpty }), m.count == 1, b[hits[m[0]].range].contains(where: \.isLetter) {
            hits[m[0]].readings = hits[m[0]].monthDay.compactMap { md in make(y[0].readings[0].date.year, md.0, md.1).map { DateReading(date: $0, style: .named) } }
        }
        for h in hits.indices {
            guard let near = days.filter({ $0.at <= hits[h].range.lowerBound ? hits[h].range.lowerBound - $0.at < 14 : $0.at - hits[h].range.upperBound < 5 })
                .min(by: { abs($0.at - hits[h].range.lowerBound) < abs($1.at - hits[h].range.lowerBound) }) else { continue }
            guard hits[h].isComplete else { continue }
            let fits = hits[h].readings.filter { weekday($0.date) == near.day }
            if fits.isEmpty { hits[h].weekdayConflict = true } else { hits[h].readings = fits; hits[h].weekdayAgreed = true }
        }
        return hits
    }

    /// "Halloween 2003", "New Year's Eve '99", "NYE 2002"
    private static func holiday(_ b: Bytes, _ i: Int, _ w: String, _ end: Int) -> DateHit? {
        let day: (Int, Int), from: Int
        if w == "halloween" { day = (10, 31); from = end }
        else if w == "nye" { day = (12, 31); from = end }
        else if w == "new", case let l = b[i..<min(b.count, i + 16)].map(\.lower), let e = find("eve", in: l), e < 12, find("year", in: l) == 4 { day = (12, 31); from = i + e + 3 }
        else { return nil }
        let k = gap(b, from)
        guard k > from, let y = number(b, k), boundary(b, y.end), y.digits == 4 || y.digits == 2 && (b[k - 1] == 39 || y.end >= b.count), y.end >= b.count || !b[y.end].isLetter, let d = make(fullYear(y.value, digits: y.digits), day.0, day.1) else { return nil }
        return DateHit(range: i..<y.end, readings: [.init(date: d, style: .named)])
    }

    /// The `n`th `day` of a month; `n` = 9 for the last one.
    static func nth(_ n: Int, _ day: Int, _ m: Int, _ y: Int) -> ShowDate? {
        guard let first = make(y, m, 1), let w = weekday(first) else { return nil }
        let d = 1 + (day - w + 7) % 7
        return n == 9 ? make(y, m, d + 28) ?? make(y, m, d + 21) : make(y, m, d + (n - 1) * 7)
    }

    /// "the second Sunday in May 1977", "Christmas Eve 1994", "Labor Day '82", "March the 9th, 2007"
    private static func namedDay(_ w: [String]) -> ShowDate? {
        func year(from i: Int, within: Int) -> Int? {
            for k in i..<min(w.count, i + within) where w[k].utf8.count == 4 || w[k].utf8.count == 2 && k == i {
                if let v = Int(w[k]), let y = fullYear(v, digits: w[k].utf8.count), years.contains(y) { return y }
            }
            return nil
        }
        func count(_ s: String) -> Int? {
            if let i = ["first", "second", "third", "fourth", "fifth"].firstIndex(of: s) ?? ["1st", "2nd", "3rd", "4th", "5th"].firstIndex(of: s) { return i + 1 }
            return s == "last" ? 9 : nil
        }
        for i in w.indices {
            if i + 3 < w.count, let n = count(w[i]), let day = dayNames[w[i + 1]], case let k = ["of", "in"].contains(w[i + 2]) ? i + 3 : i + 2, let m = monthNumber(w[k]), let y = year(from: k + 1, within: 1) { return nth(n, day, m, y) }
            if i + 3 < w.count, let m = monthNumber(w[i]), w[i + 1] == "the", let d = ordinalValue(w[i + 2]), let y = year(from: i + 3, within: 1) { return make(y, m, d) }
            guard feastStarts.contains(w[i]) else { continue }
            for (name, m, d) in feasts { let n = name.count; if i + n < w.count, Array(w[i..<(i + n)]) == name, let y = year(from: i + n, within: 1) { return d > 0 ? make(y, m, d) : nth(-d / 10, -d % 10, m, y) } }
        }
        return nil
    }
    static func ordinalValue(_ s: String) -> Int? {
        let d = s.utf8.prefix(while: \.isDigit).count
        if d > 0, d < 3, ["st", "nd", "rd", "th"].contains(String(s.dropFirst(d))) { return Int(s.prefix(d)).flatMap { (1...31).contains($0) ? $0 : nil } }
        return d == 0 && (s.hasSuffix("th") || s.hasSuffix("st") || s == "second" || s == "third") ? numberWords[s] : nil
    }
    /// A negative day is a count and a weekday: -44 is the fourth Thursday, -91 the last Monday.
    private static let feasts: [([String], Int, Int)] = [(["christmas", "eve"], 12, 24), (["xmas", "eve"], 12, 24), (["christmas", "day"], 12, 25), (["xmas", "day"], 12, 25), (["boxing", "day"], 12, 26), (["new", "year", "s", "day"], 1, 1), (["new", "years", "day"], 1, 1),
        (["valentine", "s", "day"], 2, 14), (["valentines", "day"], 2, 14), (["st", "patrick", "s", "day"], 3, 17), (["st", "patricks", "day"], 3, 17), (["st", "paddy", "s", "day"], 3, 17), (["groundhog", "day"], 2, 2),
        (["thanksgiving"], 11, -44), (["thanksgiving", "day"], 11, -44), (["labor", "day"], 9, -11), (["memorial", "day"], 5, -91)]

    private static let feastStarts = Set(feasts.map { $0.0[0] })

    /// A day without a year, given the year it must be: "Fri 8/5" in 2011
    static func withYear(_ s: String, _ y: Int) -> String {
        let b = Bytes(s.utf8), hits = scan(b)
        guard !hits.contains(where: \.isComplete), let h = hits.first(where: { !$0.monthDay.isEmpty }) else { return s }
        var days = h.monthDay.compactMap { make(y, $0.0, $0.1) }
        let named = words(string(b[..<h.range.lowerBound])).suffix(2).compactMap { dayNumber($0) }.last
        if let named, case let fit = days.filter({ weekday($0) == named }), !fit.isEmpty { days = fit }
        guard let d = days.first else { return s }
        let text = days.count == 1 ? "\(d.year)-\(d.month! < 10 ? "0" : "")\(d.month!)-\(d.day! < 10 ? "0" : "")\(d.day!)" : string(b[h.range]) + "/\(y)"
        return string(b[..<h.range.lowerBound]) + text + string(b[h.range.upperBound...])
    }

    private static func boundary(_ b: Bytes, _ i: Int) -> Bool { i >= b.count || !b[i].isDigit }

    /// "30 X 1965"
    private static func roman(_ b: Bytes, _ i: Int, _ a: (value: Int, digits: Int, end: Int)) -> DateHit? {
        guard a.digits < 3, (1...31).contains(a.value), a.end < b.count, b[a.end] == 32 || b[a.end] == 46, a.end + 1 < b.count, case let c = b[a.end + 1], c == 73 || c == 86 || c == 88 else { return nil }
        let w = b[(a.end + 1)...].prefix { $0 == 73 || $0 == 86 || $0 == 88 }, k = a.end + 1 + w.count
        guard let m = ["I": 1, "II": 2, "III": 3, "IV": 4, "V": 5, "VI": 6, "VII": 7, "VIII": 8, "IX": 9, "X": 10, "XI": 11, "XII": 12][string(Bytes(w))], k < b.count, b[k] == 32 || b[k] == 46, let y = number(b, k + 1), y.digits == 4, years.contains(y.value), let d = make(y.value, m, a.value) else { return nil }
        return DateHit(range: i..<y.end, readings: [.init(date: d, style: .named)])
    }

    private static func fromDigit(_ b: Bytes, _ i: Int, _ ranges: Bool) -> DateHit? {
        guard let a = number(b, i) else { return nil }
        if let r = roman(b, i, (a.value, a.digits, a.end)) { return r }
        // 19770508, or 770508 right after a band's initials
        if a.digits == 8, boundary(b, a.end) {
            if let d = make(fullYear(a.value / 10000, digits: 4), a.value / 100 % 100, a.value % 100) { return DateHit(range: i..<a.end, readings: [.init(date: d, style: .iso)]) }
            var out: [DateReading] = []
            let y = fullYear(a.value % 10000, digits: 4)
            if let d = make(y, a.value / 1_000_000, a.value / 10000 % 100) { out.append(.init(date: d, style: .monthFirst)) }
            if let d = make(y, a.value / 10000 % 100, a.value / 1_000_000) { out.append(.init(date: d, style: .dayFirst)) }
            return out.isEmpty ? nil : DateHit(range: i..<a.end, readings: out)
        }
        if a.digits == 6, boundary(b, a.end) {
            // "HL 061309 Atlanta": month first, when no other reading is a date
            if i == 0 || b[i - 1] == 32, a.end >= b.count || b[a.end] == 32, b.count > 9, make(fullYear(a.value / 10000, digits: 2), a.value / 100 % 100, a.value % 100) == nil, let d = make(fullYear(a.value % 100, digits: 2), a.value / 10000, a.value / 100 % 100), !string(b[..<i].map(\.lower)).contains("shnid"), !b[..<i].contains(35) {
                return DateHit(range: i..<a.end, readings: [.init(date: d, style: .monthFirst)])
            }
            // "030816-leftover-ogden", "leftover salmon 030816": figures at either end, read every way that makes a date
            let next = a.end < b.count ? b[a.end] : 32, starts = i == 0 && b.count > a.end && (next == 45 || next == 32 || next == 95 || next.lower == 116 && a.end + 1 < b.count && b[a.end + 1].isDigit)
            if starts || i > 3 && b[i - 1] == 32 && a.end == b.count || i == 0 && a.end == b.count {
                let x = a.value / 10000, m = a.value / 100 % 100, z = a.value % 100
                var out: [DateReading] = []
                if let d = make(fullYear(x, digits: 2), m, z) { out.append(.init(date: d, style: .shortYearFirst)) }
                if let d = make(fullYear(z, digits: 2), x, m), !out.contains(where: { $0.date == d }) { out.append(.init(date: d, style: .monthFirst)) }
                // "030816t01": a date with a track stuck to it is written year first.
                if next.lower == 116, out.count > 1 { out.removeLast() }
                if out.count > 1 || !out.isEmpty && (x != 0 || next.lower == 116) { return DateHit(range: i..<a.end, readings: out) }
            }
            // Alone it could be any number, so only years that can't be mistaken count.
            guard (i > 0 && b[i - 1].isLetter) || (a.value >= 600_000 && (a.end >= b.count || !b[a.end].isLetter)), let d = make(fullYear(a.value / 10000, digits: 2), a.value / 100 % 100, a.value % 100) else { return nil }
            return DateHit(range: i..<a.end, readings: [.init(date: d, style: .compact)])
        }
        guard a.digits <= 4, a.digits != 3 else { return nil }
        // 8 May 1977, 8th of May '77, 1977 May 8
        var j = ordinal(b, a.end)
        let hadOrdinal = j > a.end
        j = gap(b, j)
        if j < b.count, b[j].isLetter, j > a.end || hadOrdinal || a.digits == 4 || true, var (w, end) = word(b, j) {
            if w == "of" || w == "de", let next = word(b, gap(b, end)) { w = next.0; end = next.1 }
            if let m = monthNames[w] ?? misspelled(w, b, end), !(a.digits == 4 && !years.contains(a.value)) {
                var k = gap(b, end)
                if let (of, e) = word(b, k), of == "de" || of == "of" || of == "del" { k = gap(b, e) }
                if a.digits == 4 {
                    if let d = number(b, k), d.digits <= 2, let date = make(a.value, m, d.value) {
                        return DateHit(range: i..<ordinal(b, d.end), readings: [.init(date: date, style: .named)])
                    }
                    return DateHit(range: i..<end, readings: [.init(date: ShowDate(a.value, m), style: .named)])
                }
                if let y = number(b, k), boundary(b, y.end), y.digits == 4 || y.digits == 2, let date = make(fullYear(y.value, digits: y.digits), m, a.value) {
                    return DateHit(range: i..<y.end, readings: [.init(date: date, style: .named)])
                }
                if a.value >= 1, a.value <= 31, a.digits <= 2 { return DateHit(range: i..<end, monthDay: [(m, a.value)]) }
            }
        }
        guard a.end < b.count, isSep(b[a.end]), let second = numberOrUnknown(b, a.end + 1) else { return yearOnly(b, i, a) }
        let sep = b[a.end]
        if second.digits <= 2, second.end < b.count, isSep(b[second.end]), b[second.end] == sep || a.digits == 4 {
            var at = second.end + 1
            if at < b.count, b[at] == 39 { at += 1 }
            if let third = numberOrUnknown(b, at), boundary(b, third.end), third.digits == 2 || third.digits == 1 || third.digits == 4,
               let hit = triple(b, i, a, second, third, sep, ranges) { return hit }
        }
        guard second.digits <= 2 else { return yearOnly(b, i, a) }
        if a.digits == 4 {
            guard years.contains(a.value) else { return nil }
            if !second.unknown, second.digits == 2, second.value >= 1, second.value <= 12, sep != 32, boundary(b, second.end),
               second.end >= b.count || !b[second.end].isLetter {
                return DateHit(range: i..<second.end, readings: [.init(date: ShowDate(a.value, second.value), style: .iso)])
            }
            return yearOnly(b, i, a)
        }
        if !second.unknown, boundary(b, second.end), sep != 32, a.digits <= 2, second.end >= b.count || !(b[second.end] == 58 || b[second.end] == 39) {
            var out: [(Int, Int)] = []
            if a.value >= 1, a.value <= 12, second.value >= 1, second.value <= 31 { out.append((a.value, second.value)) }
            if second.value >= 1, second.value <= 12, a.value >= 1, a.value <= 31, a.value != second.value { out.append((second.value, a.value)) }
            if !out.isEmpty { return DateHit(range: i..<second.end, monthDay: out) }
        }
        return nil
    }

    private static func yearOnly(_ b: Bytes, _ i: Int, _ a: Num) -> DateHit? {
        guard a.digits == 4, years.contains(a.value), i == 0 || !b[i - 1].isLetter || true, a.end >= b.count || !b[a.end].isLetter else { return nil }
        return DateHit(range: i..<a.end, readings: [.init(date: ShowDate(a.value), style: .iso)])
    }

    private static func triple(_ b: Bytes, _ i: Int, _ a: Num, _ m: Num, _ c: Num, _ sep: UInt8, _ ranges: Bool) -> DateHit? {
        var out: [DateReading] = [], end = c.end, isRange = false
        func add(_ d: ShowDate?, _ s: DateStyle) { if let d { out.append(.init(date: d, style: s)) } }
        if a.digits == 4 {
            guard years.contains(a.value), c.digits <= 2 else { return nil }
            if sep == 32, m.digits < 2 || c.digits < 2 { return nil }
            let noMonth = m.unknown || m.value == 0, noDay = c.unknown || c.value == 0
            if noMonth { return DateHit(range: i..<end, readings: [.init(date: ShowDate(a.value), style: .iso)]) }
            if noDay {
                guard m.value <= 12 else { return nil }
                return DateHit(range: i..<end, readings: [.init(date: ShowDate(a.value, m.value), style: .iso)])
            }
            add(make(a.value, m.value, c.value), .iso)
            if out.isEmpty { add(make(a.value, c.value, m.value), .iso) }
        } else {
            guard a.digits <= 2, !m.unknown else {
                if a.digits == 2, m.unknown, c.unknown, a.value > 31, let y = fullYear(a.value, digits: 2) {
                    return DateHit(range: i..<end, readings: [.init(date: ShowDate(y), style: .shortYearFirst)])
                }
                return nil
            }
            if c.unknown {
                guard let y = fullYear(a.value, digits: a.digits), a.value > 31, m.value >= 1, m.value <= 12 else { return nil }
                return DateHit(range: i..<end, readings: [.init(date: ShowDate(y, m.value), style: .shortYearFirst)])
            }
            if c.digits == 1 { guard a.digits == 2, a.value > 31 else { return nil } }
            if sep == 32, c.digits != 4, a.digits < 2 || m.digits < 2 || (a.value <= 31 && c.value <= 31) { return nil }
            let attached = i > 0 && b[i - 1].isLetter && a.digits == 2 && m.digits == 2 && c.digits == 2
            let first = make(fullYear(a.value, digits: a.digits), m.value, c.value)
            if attached, let first { add(first, .shortYearFirst) }
            else {
                let y = fullYear(c.value, digits: c.digits)
                // "04.07.1972": dots are how day-first countries write it.
                if sep == 46 { add(make(y, m.value, a.value), .dayFirst); add(make(y, a.value, m.value), .monthFirst) }
                else { add(make(y, a.value, m.value), .monthFirst); add(make(y, m.value, a.value), .dayFirst) }
                if c.digits == 2, a.digits == 2, m.digits == 2 || (m.digits == 1 && a.value > 31) {
                    if a.value > 31 { out.removeAll() }
                    if c.value <= 31 { add(first, .shortYearFirst) }
                }
            }
        }
        guard !out.isEmpty else { return nil }
        if ranges, end + 2 < b.count, b[end] == 45, let r = number(b, end + 1), r.digits == 2, r.value > c.value, r.value <= 31, a.digits == 4 || a.value > 31,
           r.end >= b.count || !(b[r.end].isDigit || b[r.end] == 46 || b[r.end] == 45) { end = r.end; isRange = true }
        return DateHit(range: i..<end, readings: out, isRange: isRange, lastDay: isRange ? Int(string(b[(end - 2)..<end])) : nil)
    }

    private static func fromMonth(_ b: Bytes, _ i: Int, _ end: Int, _ m: Int) -> DateHit? {
        let j = gap(b, end)
        guard let d = number(b, j) else { return nil }
        if d.digits == 4 {
            guard years.contains(d.value) else { return nil }
            return DateHit(range: i..<d.end, readings: [.init(date: ShowDate(d.value, m), style: .named)])
        }
        // "June 94", "June '77"
        if d.digits == 2, d.value > 31 || b[j - 1] == 39, d.end >= b.count || !(b[d.end].isWord || b[d.end] == 58), let y = fullYear(d.value, digits: 2) {
            return DateHit(range: i..<d.end, readings: [.init(date: ShowDate(y, m), style: .named)])
        }
        guard d.digits <= 2, d.value >= 1, d.value <= 31 else { return nil }
        // "Viña del Mar, 12-02-1983"
        if j > end, b[end..<j].contains(44), d.end < b.count, b[d.end] == 45 || b[d.end] == 47 || b[d.end] == 46, let x = number(b, d.end + 1), x.digits < 3, x.end < b.count, b[x.end] == b[d.end], number(b, x.end + 1) != nil { return nil }
        let e = ordinal(b, d.end)
        var isRange = false, lastDay: Int?
        var k = gap(b, e)
        // "May 8-9, 1977"
        if k > e, let r = number(b, k), r.digits <= 2, r.value > d.value, r.value <= 31 {
            let k2 = gap(b, ordinal(b, r.end))
            if let y = number(b, k2), y.digits == 4 { k = k2; isRange = true; lastDay = r.value }
        }
        if let y = number(b, k), k > e, boundary(b, y.end), y.digits == 4 || y.digits == 2, let date = make(fullYear(y.value, digits: y.digits), m, d.value) {
            return DateHit(range: i..<y.end, readings: [.init(date: date, style: .named)], isRange: isRange, lastDay: lastDay)
        }
        return DateHit(range: i..<e, monthDay: [(m, d.value)])
    }
}
