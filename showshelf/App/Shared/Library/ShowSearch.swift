import Foundation
import ShowKit

/// Finds shows by band, date in any common style, venue, city or song. Every word typed must match something.
struct ShowSearch: Sendable {
    private struct Entry: Sendable { var show: ShelfShow; var words: [UInt8]; var date: ShowDate? }
    private var entries: [String: Entry] = [:]

    /// Folding 5,000 shows takes a moment, so unchanged ones are kept.
    func updated(for shows: [ShelfShow]) -> ShowSearch {
        var next = ShowSearch()
        next.entries.reserveCapacity(shows.count)
        for show in shows {
            if let old = entries[show.id], old.show.show == show.show { next.entries[show.id] = old } else { next.update(show) }
        }
        return next
    }

    mutating func update(_ shelfShow: ShelfShow) {
        let show = shelfShow.show
        let place = show.place.value
        var parts = [show.band.value, place?.venue, place?.city, place?.region, place?.country, show.source.taper, show.source.shnid, show.showOfDay]
        parts += show.tracks.map(\.title.value)
        parts += show.tracks.map(\.note)
        switch show.source.kind {
        case .soundboard: parts.append("soundboard sbd")
        case .audience: parts.append("audience aud")
        case .matrix: parts.append("matrix")
        case .broadcast: parts.append("broadcast fm radio")
        case .official: parts.append("official")
        case .unknown: break
        }
        let words = parts.compactMap { $0 }.map(Self.fold).joined(separator: " ")
        entries[show.id] = Entry(show: shelfShow, words: Array((" " + words).utf8), date: show.date.value)
    }

    /// `shows` in their own order, keeping those that match.
    func matches(_ text: String, in shows: [ShelfShow]) -> [ShelfShow] {
        let terms = Self.terms(text)
        guard !terms.isEmpty else { return [] }
        return shows.filter { show in
            guard let entry = entries[show.id] else { return false }
            return terms.allSatisfy { $0.matches(words: entry.words, date: entry.date) }
        }
    }

    // MARK: Words

    /// Lowercase, no accents, no punctuation, single spaces. "Beyoncé & Jay-Z’s" becomes "beyonce and jay zs".
    static func fold(_ text: String) -> String {
        var out = ""
        var needsSpace = false
        for character in text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil).lowercased() {
            if character == "'" || character == "’" || character == "‘" || character == "`" { continue }
            let piece: String
            switch character {
            case "&", "+": piece = " and "
            case "ø": piece = "o"
            case "æ": piece = "ae"
            case "œ": piece = "oe"
            case "ß": piece = "ss"
            case "đ", "ð": piece = "d"
            case "ł": piece = "l"
            case "ı": piece = "i"
            default: piece = character.isLetter || character.isNumber ? String(character) : " "
            }
            for c in piece {
                if c == " " { needsSpace = !out.isEmpty; continue }
                if needsSpace { out.append(" "); needsSpace = false }
                out.append(c)
            }
        }
        return out
    }

    // MARK: Query

    struct DatePattern: Equatable, Sendable {
        var year: Int?, shortYear: Int?, decade: Int?, month: Int?, day: Int?
        func matches(_ date: ShowDate) -> Bool {
            (year == nil || date.year == year) && (shortYear == nil || date.year % 100 == shortYear)
                && (decade == nil || date.year / 10 % 10 == decade && (year == nil))
                && (month == nil || date.month == month) && (day == nil || date.day == day)
        }
    }

    /// One thing typed, with every way it could be meant.
    struct Term: Sendable {
        var needle: [UInt8]?
        var dates: [DatePattern] = []
        func matches(words: [UInt8], date: ShowDate?) -> Bool {
            if let date, dates.contains(where: { $0.matches(date) }) { return true }
            guard let needle else { return false }
            return words.contains(sequence: needle)
        }
    }

    private static let months = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"]

    private static func month(_ word: String) -> Int? {
        if word == "sept" { return 9 }
        guard word.count >= 3 else { return nil }
        return months.firstIndex { $0 == word || $0.prefix(3) == word }.map { $0 + 1 }
    }

    static func terms(_ text: String) -> [Term] {
        let tokens = text.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map(String.init)
        var terms: [Term] = []
        var index = 0
        while index < tokens.count {
            defer { index += 1 }
            let token = tokens[index]
            // "May 8, 1977", "8 May 77", "May 77": read a month and the numbers beside it together.
            if let (dates, used) = spelledDate(tokens[index...]) {
                let words = fold(tokens[index..<index + used].joined(separator: " "))
                terms.append(Term(needle: needle(words), dates: dates))
                index += used - 1
                continue
            }
            let folded = fold(token)
            let dates = numericDates(token)
            if folded.isEmpty && dates.isEmpty { continue }
            // "&" is noise when typed alone: "Medeski & Wood" should find "Medeski, Wood".
            if folded == "and" { continue }
            // An apostrophe says it outright: '77 is a year, never part of a title.
            let isYear = !dates.isEmpty && "'’‘".contains(token.first!)
            terms.append(Term(needle: isYear ? nil : needle(folded), dates: dates))
        }
        return terms
    }

    private static func needle(_ folded: String) -> [UInt8]? {
        guard !folded.isEmpty else { return nil }
        // Match from the start of a word. Scripts written without spaces have no word starts to look for.
        return Array((folded.unicodeScalars.contains { $0.value > 0x2E80 } ? folded : " " + folded).utf8)
    }

    private static func number(_ token: some StringProtocol) -> Int? {
        !token.isEmpty && token.utf8.allSatisfy { (48...57).contains($0) } ? Int(token) : nil
    }

    private static func day(_ token: String) -> Int? {
        var digits = token.lowercased()
        for ending in ["st", "nd", "rd", "th"] where digits.hasSuffix(ending) { digits.removeLast(2); break }
        return number(digits).flatMap { digits.count <= 2 && (1...31).contains($0) ? $0 : nil }
    }

    private static func year(_ token: String) -> DatePattern? {
        let isShort = token.hasPrefix("'") || token.hasPrefix("’") || token.hasPrefix("‘")
        let digits = isShort ? String(token.dropFirst()) : token
        guard let n = number(digits) else { return nil }
        if digits.count == 4, (1900...2099).contains(n) { return DatePattern(year: n) }
        return digits.count == 2 ? DatePattern(shortYear: n) : nil
    }

    private static func spelledDate(_ tokens: ArraySlice<String>) -> ([DatePattern], used: Int)? {
        let list = Array(tokens.prefix(3))
        func word(_ i: Int) -> String { list.indices.contains(i) ? fold(list[i]) : "" }
        func raw(_ i: Int) -> String { list.indices.contains(i) ? list[i] : "" }
        if let month = month(word(0)) {
            if let day = day(raw(1)), var full = year(raw(2)) { full.month = month; full.day = day; return ([full], 3) }
            var dates: [DatePattern] = []
            if let day = day(raw(1)) { dates.append(DatePattern(month: month, day: day)) }
            if var full = year(raw(1)) { full.month = month; dates.append(full) }
            return dates.isEmpty ? ([DatePattern(month: month)], 1) : (dates, 2)
        }
        if let day = day(raw(0)), let month = month(word(1)) {
            if var full = year(raw(2)) { full.month = month; full.day = day; return ([full], 3) }
            return ([DatePattern(month: month, day: day)], 2)
        }
        return nil
    }

    /// "5/8/77", "1977-05-08", "8.5.1977", "5/77", "1977", "'77", "77", "70s", "770508", "19770508".
    private static func numericDates(_ token: String) -> [DatePattern] {
        if let year = year(token) { return [year] }
        let lower = token.lowercased()
        if lower.hasSuffix("0s"), let n = number(lower.dropLast()) {
            if lower.count == 3 { return [DatePattern(decade: n / 10)] }
            if lower.count == 5 { return (0...9).map { DatePattern(year: n + $0) } }
        }
        let parts = token.split(omittingEmptySubsequences: false) { "/.-–".contains($0) }
        if parts.count == 1, let n = number(token) {
            if token.count == 8 { return valid([full(n / 10000, n / 100 % 100, n % 100)]) }
            if token.count == 6 { return valid([full(n / 10000, n / 100 % 100, n % 100), full(n % 100, n / 10000, n / 100 % 100)]) }
            return []
        }
        let numbers = parts.compactMap { number($0) }
        guard numbers.count == parts.count, parts.allSatisfy({ $0.count <= 4 }) else { return [] }
        if numbers.count == 3 {
            let (a, b, c) = (numbers[0], numbers[1], numbers[2])
            if parts[0].count == 4 { return valid([full(a, b, c)]) }
            // Month first, as American listeners write it; day first only when it can't be anything else.
            let american = valid([full(c, a, b)])
            if !american.isEmpty { return american }
            let european = valid([full(c, b, a)])
            return european.isEmpty ? valid([full(a, b, c)]) : european
        }
        if numbers.count == 2 {
            let (a, b) = (numbers[0], numbers[1])
            if parts[0].count == 4 { return valid([full(a, b, nil)]) }
            if parts[1].count == 4 { return valid([full(b, a, nil)]) }
            return valid([DatePattern(month: a, day: b), full(b, a, nil)])
        }
        return []
    }

    private static func full(_ year: Int, _ month: Int, _ day: Int?) -> DatePattern {
        year < 100 ? DatePattern(shortYear: year, month: month, day: day) : DatePattern(year: year, month: month, day: day)
    }

    private static func valid(_ dates: [DatePattern]) -> [DatePattern] {
        dates.filter { date in
            (date.year.map { (1900...2099).contains($0) } ?? true) && (date.month.map { (1...12).contains($0) } ?? true)
                && (date.day.map { (1...31).contains($0) } ?? true)
        }
    }
}

extension [UInt8] {
    /// Bytes, not characters: a search over thousands of shows has to finish between keystrokes.
    fileprivate func contains(sequence needle: [UInt8]) -> Bool {
        guard let first = needle.first, needle.count <= count else { return false }
        return withUnsafeBytes { hay in
            needle.withUnsafeBytes { pin in
                var start = 0
                let last = hay.count - pin.count
                while start <= last, let found = memchr(hay.baseAddress! + start, Int32(first), last - start + 1) {
                    if memcmp(found, pin.baseAddress!, pin.count) == 0 { return true }
                    start = UnsafeRawPointer(found) - hay.baseAddress! + 1
                }
                return false
            }
        }
    }
}
