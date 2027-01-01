/// Signs that a day written down is not the day of the show, whatever language they are in.
enum DateDoubts {
    /// "anoche", "the label is wrong", "twee weken eerder": the day on the page is another one than the show's. Songs and headings don't count,
    /// so only a line with more on it than the phrase does.
    static func speaksOfAnotherDay(_ text: String) -> Bool {
        let lines = splitLines(String(decoding: Bytes(text.utf8.prefix(8000)), as: UTF8.self)).prefix(80)
        return lines.contains { l in
            if squeezed.contains(where: l.contains) { return true }
            let w = words(l)
            guard w.count > 3, w.count < 80, !isNumbered(l) else { return false }
            let k = " " + w.joined(separator: " ") + " "
            if shifts.contains(where: { k.contains(" \($0) ") }) { return true }
            // "On the box it says 3 November, but that is wrong"
            // A folder's or a tag's mistake is put right where the notes are read.
            return !w.contains { ["folder", "directory", "file", "filename", "txt", "text", "tags", "venue", "zaal", "naam", "name", "names"].contains($0) } && wrong.contains { k.contains(" \($0) ") } && DateScanner.scan(Bytes(l.utf8)).contains { !$0.dates.isEmpty || !$0.monthDay.isEmpty }
        }
    }

    /// "the right day is", "misprint", "yesterday", "the night before" in a language that writes no spaces
    private static let squeezed = ["正しくは", "ミスプリント", "間違い", "誤り", "昨日", "昨夜", "前日", "昨晚", "前一天", "어제", "전날"]

    private static func isNumbered(_ l: String) -> Bool { let t = trim(l); return t.utf8.first?.isDigit == true && t.utf8.prefix(4).contains { $0 == 46 || $0 == 41 || $0 == 58 } }

    private static let shifts = [
        "the night before the", "this is the night before", "the day before the", "days earlier", "days before", "weeks earlier", "weeks before", "last night at", "yesterday at",
        "anoche", "ayer", "dias antes", "semanas antes", "ontem", "gisteren", "gisteravond", "dagen eerder", "weken eerder", "gestern", "gestern abend", "tage vorher", "tage zuvor", "wochen vorher", "wochen zuvor",
        "hier soir", "la veille", "jours avant", "semaines avant", "jours plus tot", "ieri sera", "giorni prima", "settimane prima", "wczoraj", "dni wczesniej", "igar", "i gar", "dagar tidigare", "dage tidligere", "dager tidligere", "vcera", "eilen", "tegnap",
    ]
    private static let wrong = [
        "is wrong", "was wrong", "are wrong", "not right", "isn t right", "isnt right", "incorrect", "mislabeled", "klopt niet", "stimmt nicht", "ist falsch", "esta mal", "no es correcta", "esta errada", "esta errado", "e sbagliata", "est fausse", "n est pas la bonne", "nie zgadza", "stammer inte", "stemmer ikke",
    ]

    /// "9 nov (2019? or the year before)"
    static func doubtsYear(_ text: String, _ year: Int) -> Bool {
        splitLines(text).prefix(12).contains { l in l.utf8.count < 200 && l.contains("\(year)?") }
    }

    /// "11 or 12 june 2001", "12 ou 13 mai": the writer leaves two days open.
    static func leavesTwoDays(_ s: String) -> Bool {
        let w = words(s)
        guard w.count > 3 else { return false }
        func day(_ x: String) -> Bool { DateScanner.dayNumber(x) != nil || x.utf8.count < 3 && Int(x).map { (1...31).contains($0) } == true }
        return (1..<(w.count - 2)).contains { i in
            guard ["or", "oder", "ou", "of", "eller", "lub", "albo", "nebo", "u", "o", "tai"].contains(w[i]), day(w[i - 1]), day(w[i + 1]) else { return false }
            return [w[i + 2], w[i - 2 < 0 ? i + 2 : i - 2]].contains { DateScanner.monthNumber($0) != nil }
        }
    }

    /// "AUD-20190622-WA0003", "PTT-20170805-WA0002": a messenger writes the day it was sent.
    static func isSent(_ stem: String) -> Bool {
        let b = Bytes(stem.utf8).map(\.lower)
        if b.starts(with: "whatsapp ".utf8) { return b.contains(where: \.isDigit) }
        guard let i = find("-wa", in: b), i >= 8, i + 3 < b.count, b[i + 3].isDigit else { return false }
        return b[(i - 8)..<i].allSatisfy(\.isDigit)
    }

    /// "… [qZ3x_TmPa8c]": what a downloader calls a film, whose tags hold the day it was put on line.
    static func isDownload(_ stem: String) -> Bool {
        let b = Bytes(trim(stem).utf8)
        guard b.count > 13, b.last == 93, b[b.count - 13] == 91 else { return false }
        let id = b[(b.count - 12)..<(b.count - 1)]
        return id.allSatisfy { $0.isLetter && $0 < 128 || $0.isDigit || $0 == 45 || $0 == 95 } && id.contains { $0 == 45 || $0 == 95 || $0.isLetter && $0 < 91 }
    }
}
