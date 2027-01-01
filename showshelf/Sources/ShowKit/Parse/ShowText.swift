struct TextTrack: Hashable, Sendable {
    var title: String
    var segue = false
    var note: String?
    var set: SetName?
    var disc: Int?
    var number: Int?
    var seconds: Double?
    var fileName: String?
    var showOfDay: String?
    var filler = false
    /// Which side of the tapes, counted from the first.
    var side: Int?
    /// Last heading above this line that wasn't a set or disc, for files holding several bands.
    var heading: String?
    var clock: Clock?
}

struct TrackList: Sendable {
    var tracks: [TextTrack]
    /// Lines carried their own positions, so the list was written per file.
    var numbered: Bool
    /// The writer's times count up from the start of the tape instead of measuring each song.
    var timesAreOffsets: Bool {
        let t = tracks.compactMap(\.seconds)
        return t.count >= 3 && t.count * 10 >= tracks.count * 8 && t[0] < 60 && zip(t, t.dropFirst()).allSatisfy { $0 < $1 } && ((t.last ?? 0) > 900 || t[0] == 0 && t.count >= 4)
    }
}

/// Everything a show's text file says, unweighed.
struct ShowText: Sendable {
    var path = ""
    var bands: [String] = []
    var bandGuess: String?
    /// "ARTISTA: AREA": the page has a line for it.
    var saysBand = false
    var date: DateHit?
    /// Every complete date anywhere in the file.
    var allDates: Set<ShowDate> = []
    var place: ParsedPlace?
    var showOfDay: String?
    var saysLive = false
    var lists: [TrackList] = []
    var source = SourceInfo()
    /// Audio MD5 (lowercase) → name the file had when the list was made.
    var hashes: [String: String] = [:]
    var fileOrder: [String] = []
    var hasBothShows = false
    /// The lines as they were read, for other ways to read them
    var page: [String] = []
    /// How many audio files stand next to the text.
    var files = 0
    /// The writer explains that the date everybody has is wrong, and gives the right one.
    var corrected: ShowDate?
    var denied: Set<ShowDate> = []
    /// "Ignore the directory name, I mislabeled it"
    var overrulesNames = false
    /// "not gwar. folder says gwar but its BURN THE PRIEST": whoever wrote this knows better than folder and tags.
    var isCorrection = false
    /// "Friday = folder ONE": which folder this part of the text is about.
    var folderName: String?
    /// The writer says they don't know the date.
    var doubtsDate = false
    /// Days it was on the air, which needn't be the day it was played
    var aired: [DateHit] = []
    /// "Saturday, June 6": a day whose year stands elsewhere.
    var monthDays: [(Int, Int)] = []
    /// Words in the header nobody could place.
    var loose: [String] = []
    /// Two unknown names around a town: which is the band and which the room is a guess.
    var rival: String?
    /// A shelf list: one line per show, date first.
    var index: [NameFacts] = []

    /// Where these words came from, as the listener would call it.
    var label = "text file"
    /// Written about a whole weekend or shelf, so only its place holds for every show there.
    var isGeneral = false

    var isShowInfo: Bool { date != nil || !lists.isEmpty || !bands.isEmpty || !monthDays.isEmpty && place?.place.city != nil }
}

enum ShowTextParser {
    private enum Mark { case set(SetName), disc(Int), list, filler, day(String), notes }

    // MARK: Lines

    private struct Line {
        var text: String; var bytes: Bytes; var key: String; var blank: Bool
        /// On a page typed without capitals
        var small = false
        /// A song that is called what headings are called ("Filler")
        var isSong = false
    }

    /// One entry per show the file describes; nearly always one.
    static func parseAll(_ raw: String, path: String, context: [String: String] = [:], stems: Set<String> = [], files: Int? = nil) -> [ShowText] {
        var hashes = ShowText(); hashes.files = files ?? stems.count
        let lines = readLines(raw, &hashes)
        let index = shelfList(raw, context)
        if let sides = sides(lines) { return sides.map { parse($0, path: path, context: context, stems: stems, hashes) } }
        let cuts = sections(lines, stems)
        if cuts.count < 2, let days = dayLists(lines) {
            let shared = Array(lines[..<days[0].at])
            return days.map { d in parse(shared + [line(d.date), line("Setlist: " + d.songs)], path: path, context: context, stems: stems, hashes) }
        }
        guard cuts.count > 1 else {
            var one = parse(lines, path: path, context: context, stems: stems, hashes)
            if index.count > 1 { one.index = index; one.date = nil; one.place = nil; one.lists = [] }
            return [one]
        }
        let shared = Array(lines[..<cuts[0]])
        return cuts.indices.map { n in
            var part = Array(lines[cuts[n]..<(n + 1 < cuts.count ? cuts[n + 1] : lines.count)])
            // "FILLER (disc 2)" opens the section; what follows is a heading, not songs yet.
            if let f = part.first, let (m, rest) = marks(f), m.contains(where: { if case .filler = $0 { true } else { false } }) { part.removeFirst(); if !rest.isEmpty { part.insert(line(rest), at: 0) } }
            // What stands above every show (the band, usually) holds for the ones that don't say.
            var t = parse(shared + part, path: path, context: context, stems: stems, hashes)
            if n > 0, shared.allSatisfy(\.blank) {
                let first = parse(Array(lines[cuts[0]..<cuts[1]]), path: path, context: context, stems: stems, hashes)
                if t.bands.isEmpty, t.bandGuess == nil { t.bands = first.bands; t.bandGuess = first.bandGuess }
            }
            return t
        }
    }

    /// "10/19  They Ran / The Bear / …" over "10/20  At Dawn / Lowdown / …": a night on every line.
    private static func dayLists(_ lines: [Line]) -> [(at: Int, date: String, songs: String)]? {
        var out: [(at: Int, date: String, songs: String)] = []
        for (n, l) in lines.enumerated() where !l.blank && l.bytes.contains(where: \.isDigit) {
            // "15th: Slow Boat / Kite / Wren" under "MARCH 15 & 16 1985"
            let d = l.bytes.prefix { $0.isDigit }
            if (1...2).contains(d.count), l.bytes.count > d.count + 4, ["st:", "nd:", "rd:", "th:"].contains(string(l.bytes[d.count..<(d.count + 3)].map(\.lower))), let v = Int(string(d)), splitSongs(string(l.bytes[(d.count + 3)...])).count >= 3,
               let date = lines[..<n].lazy.filter({ !$0.blank }).flatMap({ DateScanner.scan($0.bytes) }).flatMap(\.dates).first(where: { $0.day == v && $0.isComplete }) { out.append((n, date.text, string(trimmed(l.bytes[(d.count + 3)...])))); continue }
            guard let h = DateScanner.scan(l.bytes).first, h.range.lowerBound <= 1, h.isComplete || !h.monthDay.isEmpty else { if out.count == 1 { return nil }; continue }
            let rest = string(trimmed(l.bytes[h.range.upperBound...], "-:=)"))
            guard splitSongs(rest).count >= 3, averageWords(rest) < 6 else { continue }
            out.append((n, string(l.bytes[h.range]), rest))
        }
        return out.count > 1 && out.count < 60 ? out : nil
    }

    /// "SIDE A: One Band, Lyceum, London, 21 June 1981" over its songs, then "SIDE B: Another, …": two nights on one tape.
    private static func sides(_ lines: [Line]) -> [[Line]]? {
        guard lines.count < 1000 else { return nil }
        var starts: [(at: Int, rest: String)] = [], next = 0
        for (n, l) in lines.enumerated() where !l.blank && l.bytes.count < 200 {
            var w = l.key.split(separator: " ").map(String.init), named = false
            if let f = w.first, ["side", "seite", "face", "lato", "cara", "kant"].contains(f), w.count > 1 { w.removeFirst(); named = true }
            guard let f = w.first, let k = ["a": 0, "1": 0, "one": 0, "b": 1, "2": 1, "two": 1, "c": 2, "3": 2, "d": 3, "4": 3][f], k == next else { continue }
            guard let at = l.bytes.firstIndex(where: { $0 == 58 || $0 == 45 }), at < 12 || named && w.count == 1 else { if named, w.count == 1 { starts.append((n, "")); next += 1 }; continue }
            let rest = string(trimmed(l.bytes[(at + 1)...], " -:"))
            guard named || DateScanner.scan(rest).contains(where: \.isComplete) else { continue }
            starts.append((n, rest)); next += 1
        }
        guard starts.count > 1 else { return nil }
        var out: [[Line]] = [], seen = Set<ShowDate>(), undated = 0
        for (k, s) in starts.enumerated() {
            // "a1 Middle Mass", "b2 …": numbers from one again on every side
            let mark = Bytes("abcd".utf8)[min(k, 3)]
            let part = (s.rest.isEmpty ? [] : [line(s.rest)]) + lines[(s.at + 1)..<(k + 1 < starts.count ? starts[k + 1].at : lines.count)].map { l in l.bytes.count > 3 && l.bytes[0].lower == mark && l.bytes[1].isDigit ? line(string(l.bytes[1...])) : l }
            // "SIDE B: wiped"
            if part.count(where: { !$0.blank }) < 2 { continue }
            guard let d = part.filter({ !$0.blank }).prefix(4).lazy.compactMap({ DateScanner.scan($0.bytes).first(where: \.isComplete) }).first, seen.isDisjoint(with: d.dates) else { undated += 1; out.append(part); continue }
            seen.formUnion(d.dates); out.append(part)
        }
        return !out.isEmpty && undated == 0 ? out : nil
    }

    /// The first whole date near the top that isn't about the tape.
    static func topDate(_ raw: String) -> [ShowDate]? {
        for t in splitLines(raw).prefix(25) {
            let l = line(tidy(string(t.utf8.prefix(300))))
            if !l.blank, !isTapeTalk(l), l.bytes.contains(where: \.isDigit), let h = DateScanner.scan(l.bytes).first(where: \.isComplete) { return h.dates }
        }
        return nil
    }

    static func parse(_ raw: String, path: String, context: [String: String] = [:], stems: Set<String> = []) -> ShowText {
        var hashes = ShowText()
        let lines = readLines(raw, &hashes)
        return parse(lines, path: path, context: context, stems: stems, hashes)
    }

    /// Lines that open a show of their own: a new date with songs under it.
    private static func sections(_ lines: [Line], _ stems: Set<String>) -> [Int] {
        guard lines.count < 3000 else { return [] }
        var starts: [(at: Int, date: Set<ShowDate>)] = []
        for (n, l) in lines.enumerated() where !l.blank && l.bytes.count < 120 && l.bytes.contains(where: \.isDigit) {
            // "3. December 1963" between 2 and 4 is a song.
            if n > 0, let a = numberedTrack(lines[n - 1], stems)?.1.track, numberedTrack(l, stems, next: a + 1)?.1.track == a + 1 { continue }
            guard let h = DateScanner.scan(l.bytes).first(where: \.isComplete), !isTapeTalk(l), numberedTrack(l, stems) == nil else { continue }
            if let (kind, _) = label(l), kind == "skip" { continue }
            let d = Set(h.dates)
            if starts.contains(where: { !$0.date.isDisjoint(with: d) }) { continue }
            starts.append((n, d))
        }
        guard starts.count > 1, starts.count < 60 else { return [] }
        func hasSongs(_ a: Int, _ b: Int) -> Bool {
            var n = 0
            for l in lines[(a + 1)..<b] where !l.blank {
                if numberedTrack(l, stems) != nil { n += 1 } else if let (_, rest) = marks(l), splitSongs(rest).count > 2 { n += 3 } else if isSongLike(l), !isChat(l) { n += l.bytes.contains(44) || l.bytes.contains(62) ? splitSongs(l.text).count : 1 }
            }
            return n >= 3
        }
        var cuts: [Int] = []
        for (k, s) in starts.enumerated() {
            guard hasSongs(s.at, k + 1 < starts.count ? starts[k + 1].at : lines.count) else { continue }
            // The heading may begin a few lines above its date.
            var a = s.at
            let floor = cuts.last.map { $0 + 1 } ?? 0
            while a > floor, s.at - a < 4, !lines[a - 1].blank, numberedTrack(lines[a - 1], stems) == nil, marks(lines[a - 1]) == nil { a -= 1 }
            if a > floor, let (m, rest) = marks(lines[a - 1]), rest.isEmpty, m.contains(where: { if case .filler = $0 { true } else { false } }) { a -= 1 }
            cuts.append(a)
        }
        return cuts.count > 1 ? cuts : []
    }

    private static let tapeWords: Set<String> = ["transferred", "transfer", "uploaded", "seeded", "mastered", "remastered", "edited", "released", "encoded", "updated", "created", "ripped", "aired", "broadcast", "rebroadcast", "remade", "patched", "conversion", "dat", "cdr", "eac", "flac", "shn", "cassette", "reel", "dub", "lineage", "added", "downloaded", "torrent", "tracker", "tracked", "converted", "torrent", "burned", "posted", "received", "traded", "copied", "dubbed", "cloned", "rev", "revised", "version", "repost", "reseed"]
    private static let sourceWords: Set<String> = ["sbd", "aud", "fbd", "dat", "flac", "shn", "fm", "matrix", "soundboard", "audience", "cdr", "eac", "wav", "mics", "schoeps", "akg", "neumann", "dfc", "master", "mp3", "broadcast", "cassette", "zoom", "tascam", "sony", "dpa", "ortf"]
    /// "SBD", "FM broadcast > cassette > CDR", "AKG 480 (ORTF) > V2 > D8" standing by itself: how it was taped, not a song.
    private static func isSourceLine(_ l: Line) -> Bool {
        let w = l.key.split(separator: " ").filter { $0.utf8.contains(where: \.isLetter) }
        let known = w.filter { sourceWords.contains(String($0)) || tapeWords.contains(String($0)) || chatWords.contains(String($0)) && !softWords.contains(String($0)) }.count
        if w.count == 1 { return known == 1 && (sourceWords.contains(String(w[0])) && w[0] != "zoom" && w[0] != "cassette" && w[0] != "master") }
        return known > 0 && (known * 2 >= w.count && (known > 1 || l.bytes.contains(62)) || !isTitleCased(l, w))
    }
    private static func isSentence(_ l: Line) -> Bool {
        let w = l.text.split(separator: " ")
        return w.count > 2 && (l.bytes.last == 46 || l.bytes.last == 33) && l.bytes.first?.isDigit == false && w.dropFirst().filter { $0.utf8.first?.isLower ?? false }.count * 2 >= w.count
    }
    private static let gear: Set<String> = ["soundcard", "audition", "cdwave", "cd", "cds", "dvd", "mp2", "dvb", "tv", "radio", "minidisc", "nagra", "pcm", "vhs", "hifi", "samplitude", "itunes", "dbpoweramp", "xact", "tlh", "monitor", "preamp", "mixpre", "hdd", "wavelab", "soundforge", "audacity", "revox", "denecke", "laptop", "pc", "hd", "sd", "wave", "shntool", "tape", "deck", "adat", "satellite", "webcast", "stream", "youtube", "mc", "md", "usb", "goldwave", "reaper", "izotope", "nero", "plextor", "tapedeck", "receiver", "tuner", "mp3", "aac"]
    /// "TV audio > reel > DAT > soundcard > FLAC": the road the tape took, whatever stands beside it.
    private static func isChain(_ l: Line) -> Bool {
        guard l.bytes.contains(62) else { return false }
        let p = l.text.split(separator: ">").map { foldKey(String($0)).split(separator: " ").map(String.init) }.filter { !$0.isEmpty }
        // "Kitchen Radio > Tape Deck > Kitchen Radio" comes back to where it began, as only songs do.
        guard p.count >= 3, p.first! != p.last! else { return false }
        let known = p.filter { w in w.contains { sourceWords.contains($0) || gear.contains($0) || tapeWords.contains($0) } }.count
        return known >= 2 && known * 5 >= p.count * 2
    }
    /// "Dat Dere" isn't about a tape.
    private static func saysThat(_ l: Line) -> Bool { !l.bytes.contains(62) && l.text.split(separator: " ").contains("Dat") }
    private static func isTapeTalk(_ l: Line) -> Bool {
        if isChain(l) { return true }
        // "Civic Opera House, Chicago, Illinois, Jan. 28th, 1979, WFMT broadcast"
        if l.key.hasSuffix(" broadcast"), l.bytes.prefix(200).filter({ $0 == 44 }).count > 2, DateScanner.scan(l.bytes).contains(where: \.isComplete), PlaceParser.parse(l.text).strength > 3 { return false }
        return l.key.split(separator: " ").contains { tapeWords.contains(String($0)) && !($0 == "dat" && saysThat(l)) } || (l.bytes.contains(62) && l.bytes.contains(where: \.isDigit) && find("->", in: l.bytes) == nil && find(" > ", in: l.bytes) != nil)
    }

    /// "12/6/98    First Avenue, Minneapolis MN    SBD   1 cd": a collector's list, one show a line.
    static func shelfList(_ raw: String, _ context: [String: String]) -> [NameFacts] {
        var out: [NameFacts] = [], other = 0
        for l in splitLines(raw).prefix(6000) {
            let b = Bytes(l.utf8)
            guard b.count > 8, b.count < 300, let at = b.firstIndex(where: { $0 > 32 }) else { continue }
            guard b[at].isDigit, let h = DateScanner.scan(Bytes(b[at...])).first, h.range.lowerBound == 0, h.isComplete else { other += 1; continue }
            var columns: [String] = [], cur = Bytes(), blanks = 0
            for c in b[(at + h.range.upperBound)...] + [9] {
                if c == 9 || c == 32 { blanks += c == 9 ? 2 : 1 } else {
                    if blanks >= 2, !cur.isEmpty { columns.append(string(cur)); cur = [] } else if blanks > 0, !cur.isEmpty { cur.append(32) }
                    blanks = 0; cur.append(c)
                }
            }
            columns.append(string(cur))
            let text = columns.map { trim($0, "-,") }.filter { !$0.isEmpty && !words($0).allSatisfy { NameParser.isTechnical($0) || $0.utf8.allSatisfy(\.isDigit) } }
            let picked = text.count > 1 ? text.filter { PlaceParser.parse($0).strength > 0 } : text
            var f = NameParser.parse((picked.isEmpty ? Array(text.prefix(1)) : picked).joined(separator: ", "), context: context)
            f.date = h
            out.append(f)
        }
        return out.count >= 2 && out.count * 2 >= other ? out : []
    }

    private static func readLines(_ raw: String, _ out: inout ShowText) -> [Line] {
        var lines: [Line] = []
        var source = splitLines(raw).prefix(6000).map { $0 }
        let before = source
        (source, out.aired) = AirDates.settle(source)
        out.isCorrection = AirDates.isCorrection(before)
        // Text pasted from an email reply
        let full = source.filter { $0.utf8.contains { $0 > 32 } }
        if full.count > 3, full.filter({ $0.utf8.first == 62 }).count * 10 >= full.count * 4 {
            source = source.map { l in string(l.utf8.drop { $0 == 62 || $0 == 32 }) }
        }
        source = SourceLines.tidied(withoutMarkup(source))
        // Songs set in columns read down each column, which their numbers show.
        var table: [(Int, [String])] = []
        // "S E T   O N E"
        source = source.map { l in
            let b = Bytes(l.utf8)
            // "?", "4. ???": a song the writer couldn't name
            if b.contains(63), b.count < 40, !b.contains(where: { $0.isLetter }), b.allSatisfy({ $0 < 128 }), b.filter(\.isDigit).count < 3 { return string(b.filter { $0 != 63 && $0 != 40 && $0 != 41 }) + " Unknown" }
            guard b.count > 6, b.count < 120, b.first(where: { $0 != 32 })?.isLetter == true else { return l }
            let w = splitOn("  ", l).map { trim($0) }.filter { !$0.isEmpty }
            guard w.allSatisfy({ $0.split(separator: " ").allSatisfy { $0.utf8.count == 1 || $0.count == 1 } }), w.contains(where: { $0.split(separator: " ").count > 2 }) else { return l }
            return w.map { $0.split(separator: " ").joined() }.joined(separator: " ")
        }
        // "| 1 | Copper Kettle | 3:12 |"
        source = source.map { l in
            let t = trim(l)
            guard t.hasPrefix("|"), t.hasSuffix("|"), t.utf8.count > 4 else { return l }
            let c = t.split(separator: "|").map { trim(String($0)) }.filter { !$0.isEmpty }
            guard let n = c.first else { return "" }
            if c.allSatisfy({ $0.utf8.allSatisfy { !$0.isWord } }) || ["#", "no", "track", "nr"].contains(foldKey(n)) || n == "#" { return "" }
            return Int(n) != nil && c.count > 1 ? n + ". " + c.dropFirst().joined(separator: " ") : c.joined(separator: " | ")
        }
        func flushTable() {
            guard !table.isEmpty else { return }
            // Each column counts from one: a disc or a side apiece
            let own = table.map { $0.1.compactMap { c in Int(c.prefix { $0.isNumber }) } }
            if table.count > 1, own.allSatisfy({ $0.count > 1 && Set($0).count == 1 }) {
                for k in 0..<own.map(\.count).max()! { lines.append(line("Disc \(k + 1)")); for r in table where k < r.1.count { let c = r.1[k]; lines.append(Line(text: c, bytes: Bytes(c.utf8), key: foldKey(c), blank: false)) } }
                table.removeAll(); return
            }
            let cells = table.flatMap(\.1).map { c in (Int(c.prefix { $0.isNumber }) ?? 0, c) }
            for (_, c) in Set(cells.map(\.0)).count == cells.count ? cells.sorted(by: { $0.0 < $1.0 }) : cells { lines.append(Line(text: c, bytes: Bytes(c.utf8), key: foldKey(c), blank: false)) }
            table.removeAll()
        }
        for l in source {
            // Tabs separate columns; keep one so "Title<tab>5:32" and "Band<tab>Venue" survive.
            let short = l.utf8.count > 600 ? string(l.utf8.prefix(600)) : l
            if let cells = columns(short) {
                if let first = Int(cells[0].prefix { $0.isNumber }), cells.allSatisfy({ $0.utf8.first?.isDigit == true && $0.utf8.contains(where: \.isLetter) }) { table.append((first, cells)); continue }
                flushTable()
                let p = cells.count == 1 ? spelledOut(cells[0]) : cells.joined(separator: " | ")
                lines.append(Line(text: p, bytes: Bytes(p.utf8), key: foldKey(p), blank: false)); continue
            }
            // The left column is one longer than the right.
            if table.count >= 2, let one = Optional(tidy(short)), let c = TrackCode.parse(Bytes(one.utf8)[...]), one.utf8.first?.isDigit == true, c.track == table[table.count - 1].0 + 1, one.utf8.contains(where: \.isLetter) { table.append((c.track, [one])); continue }
            flushTable()
            let t = tidy(short)
            if let (hash, name) = checksum(t) {
                if let hash { out.hashes[hash] = name }
                out.fileOrder.append(name); continue
            }
            for p in splitLines(spelledOut(t)).flatMap(unrollNumbers) + (t.isEmpty ? [""] : []) { lines.append(Line(text: p, bytes: Bytes(p.utf8), key: foldKey(p), blank: !p.utf8.contains(where: \.isWord))) }
        }
        flushTable()
        plainLists(&lines)
        // "Filler" on a line between two other lines is a song by that name.
        for n in lines.indices.dropFirst().dropLast() where lines[n].key == "filler" && !lines[n].bytes.contains(58) && !lines[n - 1].blank && !lines[n + 1].blank && lines[n + 1].bytes[0].isDigit == false { lines[n].isSong = true }
        // "A" and "B", each alone on its line, are the sides of the tape.
        if lines.count(where: { $0.text == "A" }) == 1, lines.count(where: { $0.text == "B" }) == 1 { for n in lines.indices where lines[n].text == "A" || lines[n].text == "B" { lines[n] = line("Side " + lines[n].text) } }
        // "[illegible] ... call Rich": more of that line can't be read than can
        for n in lines.indices where lines[n].bytes.first == 91 { if let c = lines[n].bytes.firstIndex(of: 93), c + 1 < lines[n].bytes.count, TitleCleaner.isUnreadable(string(lines[n].bytes[1..<c])) { lines[n] = line("") } }
        let typed = lines.filter { !$0.blank && $0.bytes.contains(where: \.isLetter) }
        if typed.count > 4, typed.filter({ $0.bytes.first(where: \.isLetter)?.isLower == true }).count * 10 >= typed.count * 8 { for n in lines.indices { lines[n].small = true } }
        // Typed with a blank line after every line: those blanks part nothing.
        let solid = lines.indices.filter { !lines[$0].blank }
        if solid.count >= 8, zip(solid, solid.dropFirst()).filter({ $1 - $0 == 2 }).count * 10 >= solid.count * 7, zip(solid, solid.dropFirst()).allSatisfy({ $1 - $0 > 1 || $0 < 3 }) {
            lines = lines.enumerated().filter { n, l in !l.blank || (n > 0 && lines[n - 1].blank) }.map(\.element)
        }
        return lines
    }

    /// "[b]Setlist[/b]", "[i]01.[/i] Copper Kettle": forum markup, known by its closing tags.
    private static func withoutMarkup(_ source: [String]) -> [String] {
        let tags: Set<String> = ["b", "i", "u", "s", "url", "size", "color", "colour", "font", "center", "quote", "code", "list", "*", "img", "left", "right", "align", "pre", "tt", "spoiler", "hr"]
        guard source.contains(where: { find("[/", in: Bytes($0.utf8)) != nil }) else { return source }
        return source.map { l in
            guard l.utf8.contains(91) else { return l }
            let b = Bytes(l.utf8)
            var out = Bytes(), i = 0
            while i < b.count {
                if b[i] == 91, let e = b[i...].prefix(200).firstIndex(of: 93) {
                    let inner = b[(i + 1)..<e].drop { $0 == 47 }, name = string(inner.prefix { $0 != 61 }.map(\.lower))
                    if tags.contains(name) { i = e + 1; continue }
                }
                out.append(b[i]); i += 1
            }
            return string(out)
        }
    }

    private static func line(_ t: String) -> Line { Line(text: t, bytes: Bytes(t.utf8), key: foldKey(t), blank: !t.utf8.contains(where: \.isWord)) }

    /// "Loser ... Big River ... Deal" parts its songs with dots.
    private static func spelledOut(_ t: String) -> String {
        // "Copper Kettle ........ 4 minutes" is "Copper Kettle 4:00" in words.
        if let (at, sec) = TitleCleaner.spelledTime(Bytes(t.utf8)) { let s = Int(sec); return string(Bytes(t.utf8)[..<at]) + " \(s / 60):\(s % 60 < 10 ? "0" : "")\(s % 60)" }
        let b = Bytes(t.utf8)
        // "Side 1: Wren, Kite. Side 2: Long Suite"
        var cuts: [Int] = []
        for i in b.indices where i == 0 || b[i - 1] == 32 { if let (m, _, colon) = oneMark(Bytes(b[i..<min(b.count, i + 16)])), colon, b[i...].prefix(16).contains(58), case .list = m, b[i].lower == 115 || b[i].lower == 116 { cuts.append(i) } }
        if cuts.count > 1 { return zip(cuts, cuts.dropFirst() + [b.count]).map { trim(string(b[$0..<$1]), " .;") }.joined(separator: "\n") }
        for m in [" ... ", " … ", " • ", " · "] {
            let p = splitOn(m, t)
            if p.count >= 3 || p.count == 2 && t.utf8.contains(62) { return p.joined(separator: ", ") }
        }
        return t
    }

    /// Ways of numbering and marking that only the whole page gives away, rewritten the usual way.
    private static func chapter(_ l: Line) -> (Int, Int)? {
        guard let w = ["chapter", "chapitre", "kapitel", "chap", "kap", "cap", "ch"].first(where: { l.bytes.prefix($0.utf8.count).map(\.lower).elementsEqual($0.utf8) }) else { return nil }
        var i = w.utf8.count
        while i < l.bytes.count, l.bytes[i] == 32 || l.bytes[i] == 46 { i += 1 }
        let d = l.bytes[i...].prefix { $0.isDigit }
        guard (1...2).contains(d.count), i + d.count < l.bytes.count, !l.bytes[i + d.count].isWord, let v = Int(string(d)), l.bytes[(i + d.count)...].contains(where: \.isWord) else { return nil }
        return (v, i + d.count)
    }

    private static func plainLists(_ lines: inout [Line]) {
        // "[5:34] 01. Copper Kettle": the length stands before the position.
        var timed: [(Int, String)] = [], next = 1
        for (n, l) in lines.enumerated() where !l.blank && (l.bytes[0].isDigit || l.bytes[0] == 91 || l.bytes[0] == 40) {
            guard let (_, e) = TitleCleaner.time(l.bytes, 0), e < l.bytes.count, !l.bytes[e].isWord else { continue }
            let rest = trimmed(l.bytes[e...], "-|.:")
            guard rest.first?.isDigit == true, let c = TrackCode.parse(rest), c.disc == nil, c.track == next || c.track == 1, c.end < l.bytes.count, l.bytes[c.end...].contains(where: { $0.isWord || $0 == 63 }) else { continue }
            next = c.track + 1
            timed.append((n, "\(c.track). " + string(l.bytes[c.end...]) + " " + string(l.bytes[..<e])))
        }
        if timed.count >= 3 { for (n, t) in timed { lines[n] = line(t) } }
        // "Ch 01  6:01  Copper Kettle", "chapter 1 = Slow Boat"
        let chapters = lines.indices.filter { n in !lines[n].blank && chapter(lines[n]) != nil }
        if chapters.count >= 3 {
            for n in chapters { let (v, e) = chapter(lines[n])!; lines[n] = line("\(v < 10 ? "0" : "")\(v). " + string(trimmed(lines[n].bytes[e...], "-=:."))) }
            // "Title 1", "Title 2" over them are the discs
            for n in lines.indices where lines[n].bytes.count < 12 { let w = lines[n].key.split(separator: " "); if w.count == 2, w[0] == "title" || w[0] == "titel", let v = Int(w[1]) { lines[n] = line("Disc \(v)") } }
        }
        // "[A] 1. Copper Kettle"
        for (n, l) in lines.enumerated() where l.bytes.count > 6 && l.bytes[0] == 91 && l.bytes[2] == 93 && l.bytes[1].lower >= 97 && l.bytes[1].lower <= 104 {
            let r = l.bytes[3...].drop { $0 == 32 }
            if r.first?.isDigit == true { lines[n] = line(string([l.bytes[1]]) + string(r)) }
        }
        // "a1 Copper Kettle", "a2 Long Way Down", "b1 Slow Boat": sides of a tape or a record
        var sided: [(Int, String)] = [], counts: [UInt8: Int] = [:]
        for (n, l) in lines.enumerated() where l.bytes.count > 3 {
            let b = l.bytes, side = b[0].lower
            guard side >= 97, side <= 104 else { continue }
            let j = b[1] == 45 ? 2 : 1, d = b[j...].prefix(3).prefix { $0.isDigit }
            guard (1...2).contains(d.count), j + d.count < b.count, !b[j + d.count].isWord, let v = Int(string(d)), v == (counts[side] ?? 0) + 1 else { continue }
            let rest = trimmed(b[(j + d.count)...], "-.:)=")
            guard rest.contains(where: { $0.isLetter || $0 == 63 }) else { continue }
            counts[side] = v
            sided.append((n, "d\(side - 96)t\(v < 10 ? "0" : "")\(v) " + string(rest)))
        }
        if sided.count >= 3, counts[97] != nil, counts.values.contains(where: { $0 >= 3 }) { for (n, t) in sided { lines[n] = line(t) } }
        // "1Bend in the River", "2Euphoria", … "10Zombie Jamboree"
        var glued: [(Int, Int)] = [], want = 1
        for (n, l) in lines.enumerated() where !l.blank && l.bytes[0].isDigit {
            let d = l.bytes.prefix { $0.isDigit }.count
            guard d < 3, d < l.bytes.count, l.bytes[d].isLetter || l.bytes[d] == 40, Int(string(l.bytes[..<d])) == want || Int(string(l.bytes[..<d])) == 1 else { continue }
            want = Int(string(l.bytes[..<d]))! + 1; glued.append((n, d))
        }
        if glued.count >= 4 { for (n, d) in glued { lines[n] = line(string(lines[n].bytes[..<d]) + ". " + string(lines[n].bytes[d...])) } }
        // "a. Copper Kettle", "b. Long Way Down", "c. …"
        var abc: [Int] = []
        for (n, l) in lines.enumerated() where l.bytes.count > 3 && l.bytes[1] == 46 && l.bytes[2] == 32 && Int(l.bytes[0].lower) == 97 + abc.count { abc.append(n) }
        if abc.count >= 4 { for (k, n) in abc.enumerated() { lines[n] = line("\(k + 1). " + string(lines[n].bytes[3...])) } }
        // "I: A - B - C - D", "E: A - B": where the sets are parted by dashes, so is the short one.
        let dashed = lines.indices.filter { n in !lines[n].blank && find(" - ", in: lines[n].bytes) != nil && !lines[n].bytes.contains(44) && !lines[n].bytes.contains(62) && (marks(lines[n]).map { !$0.rest.isEmpty } ?? false) }
        if dashed.count >= 2, dashed.contains(where: { splitOn(" - ", lines[$0].text).count >= 3 }) { for n in dashed { lines[n] = line(splitOn(" - ", lines[n].text).joined(separator: ", ")) } }
        // "I. Help on the Way > Slipknot! …", "II. Bertha, …", "E.  Uncle John's Band"
        func roman(_ l: Line) -> (Int, Int)? {
            for (m, v) in [("i", 1), ("ii", 2), ("iii", 3), ("iv", 4), ("e", 0)] {
                let u = Bytes(m.utf8), k = u.count
                if l.bytes.count > k + 2, l.bytes[..<k].map(\.lower) == u, l.bytes[k] == 46 || l.bytes[k] == 41 || l.bytes[k] == 45, l.bytes[k + 1] == 32 { return (v, k + 1) }
            }
            return nil
        }
        var marked = lines.indices.filter { !lines[$0].blank }.compactMap { n in roman(lines[n]).map { (n, $0.0, $0.1) } }
        // "I  DIVIDED SKY, HARPUA, …" over "II ALSO SPRACH, …"
        if marked.isEmpty {
            func listed(_ l: Line) -> Bool { l.bytes.filter { $0 == 44 || $0 == 62 }.count >= 2 }
            var want = 1
            for n in lines.indices where !lines[n].blank {
                let w = lines[n].text.split(separator: " ", maxSplits: 1)
                guard w.count == 2 else { continue }
                if want < 5, w[0] == ["I", "II", "III", "IV"][want - 1], listed(lines[n]) { marked.append((n, want, w[0].utf8.count)); want += 1 } else if want > 2, w[0] == "E" { marked.append((n, 0, 1)); break }
            }
            if want < 3 { marked = [] }
        }
        if marked.contains(where: { $0.1 == 1 }), marked.contains(where: { $0.1 == 2 || $0.1 == 0 }), marked.contains(where: { let l = lines[$0.0]; return l.bytes.contains(62) || l.bytes.contains(44) || l.bytes.contains(59) }) {
            for (n, v, end) in marked { lines[n] = line((v == 0 ? "Encore:" : "Set \(v):") + string(lines[n].bytes[end...])) }
        }
        // A dash in front of every song
        let bullets = lines.indices.filter { lines[$0].bytes.count > 2 && (lines[$0].bytes[0] == 45 || lines[$0].bytes.starts(with: [0xE2, 0x80, 0xA2])) && !lines[$0].blank && lines[$0].bytes[lines[$0].bytes[0] == 45 ? 1 : 3] == 32 }
        if bullets.count >= 4 { for n in bullets { lines[n] = line(trim(string(lines[n].bytes[(lines[n].bytes[0] == 45 ? 2 : 4)...]))) } }
    }

    private static let setsRight = ["real date is", "real date:", "actual date is", "actual date:", "correct date is", "correct date:", "right date is", "true date is", "date is actually", "date is really", "date should be", "should be dated", "is actually from", "is really from", "was actually", "actually recorded on", "actually recorded", "it's actually", "it is actually", "this is actually", "is in fact"]
    private static let setsWrong = ["mislabeled", "mislabelled", "misdated", "wrongly dated", "wrongly labeled", "wrongly labelled", "incorrectly labeled", "incorrectly dated", "labeled", "labelled", "listed as", "circulates as", "circulated as", "circulating as", "often dated", "usually dated", "not from", "not"]
    private static let unsureOf = ["which night this is", "which date this is", "which of the two", "tell which this", "tell which night", "tell which date", "tell which day", "tell which show", "tell which one", "sure which night", "sure which date", "sure which show", "sure which day", "know which night", "know which date", "know which day", "sure of the date", "sure of date", "sure about the date", "sure about date", "certain of the date", "unsure of the date", "sure what date", "sure what year", "know the date", "know what date", "date unknown", "unknown date", "date uncertain", "date unsure", "date is a guess", "date may be", "date might be", "date could be", "date unconfirmed", "date not confirmed", "date in doubt", "date questionable", "date is approximate", "date approximate", "approximate date", "no idea when", "date?", "date is smudged", "label is smudged", "date smudged", "date is hard to read", "date is illegible", "can't read the date", "cannot read the date", "can't make out the date"]

    private static func positions(_ w: String, _ l: Bytes) -> [Int] {
        var out: [Int] = [], from = 0
        while out.count < 6, let i = find(w, in: l, from: from) { out.append(i); from = i + w.utf8.count }
        return out
    }

    /// What the writer says about the date itself.
    private static func remarks(_ lines: [Line], _ out: inout ShowText) {
        let t = Bytes(lines.prefix(400).filter { !$0.blank }.map(\.text).joined(separator: " ").utf8), l = t.map(\.lower)
        func dates(after phrases: [String], within: Int) -> [ShowDate] {
            phrases.flatMap { p -> [ShowDate] in
                var found: [ShowDate] = [], from = 0, tries = 0
                while tries < 20, let i = find(p, in: l, from: from) {
                    let at = i + p.utf8.count; from = at; tries += 1
                    let bit = Bytes(t[at..<min(t.count, at + within + 24)])
                    if let h = DateScanner.scan(bit, ranges: false).first, h.isComplete, h.range.lowerBound <= within { found += h.dates }
                }
                return found
            }
        }
        guard l.count > 20 else { return }
        for (k, w) in ["folder", "directory", "dir name", "filename", "file name", "dirname"].flatMap({ w in positions(w, l).map { ($0, w) } }) {
            let near = l[max(0, k - 50)..<min(l.count, k + w.utf8.count + 50)]
            if ["ignore", "disregard", "wrong", "mislabel", "misdated", "mis-dated", "typo", "incorrect", "not ", "mistake", "misnamed", "error"].contains(where: { find($0, in: Bytes(near)) != nil }), !["do not ", "don't ", "not rename", "not change"].contains(where: { find($0, in: Bytes(near)) != nil }) { out.overrulesNames = true; break }
        }
        out.doubtsDate = unsureOf.contains { find($0, in: l) != nil }
        if let d = dates(after: setsRight, within: 16).first { out.corrected = d }
        out.denied = Set(dates(after: setsWrong, within: 22))
        if let c = out.corrected { out.denied.remove(c) }
    }

    /// Cells of a line laid out with runs of blanks; nil for an ordinary line, "title     5:32" included.
    private static func columns(_ l: String) -> [String]? {
        var cells: [String] = [], cur = Bytes(), blanks = 0, widest = 0
        for c in l.utf8 {
            if c == 9 || c == 32 { blanks += c == 9 ? 3 : 1; continue }
            if blanks >= 2, !cur.isEmpty { cells.append(tidy(string(cur))); cur = []; widest = max(widest, blanks) } else if blanks > 0, !cur.isEmpty { cur.append(32) }
            blanks = 0; cur.append(c)
        }
        if !cur.isEmpty { cells.append(tidy(string(cur))) }
        // "1.   Copper Kettle      1.   Slow Boat"
        if cells.count == 4 || cells.count == 6, stride(from: 0, to: cells.count, by: 2).allSatisfy({ cells[$0] == cells[0] }), cells[0].utf8.first!.isDigit, cells[0].utf8.count < 4, cells[0].hasSuffix(".") || cells[0].hasSuffix(")") { return stride(from: 0, to: cells.count, by: 2).map { cells[$0] + " " + cells[$0 + 1] } }
        guard cells.count >= 2, cells.count < 9, !cells.contains(where: { (cells.count < 4 && !$0.utf8.contains(where: \.isLetter)) || $0.utf8.count > 70 || $0.utf8.contains(62) && cells.count == 2 }) else { return nil }
        // A label, a file name or a position in front of its value
        let a = cells[0]
        if a.hasSuffix(":") || a.hasSuffix(".") || a.hasSuffix(")") || !a.utf8.contains(32) && a.utf8.contains(where: \.isDigit) || a.utf8.contains(where: { $0 == 58 }) { return nil }
        if cells.dropFirst().contains(where: { TitleCleaner.time(Bytes($0.utf8), 0) != nil || TitleCleaner.spelledTime([120, 32, 45, 32] + Bytes($0.utf8))?.0 == 1 }) { return cells.count == 2 && cells[1].utf8.contains(where: \.isLetter) ? [cells[0] + " - " + cells[1]] : nil }
        // "1. Bertha        5. Deal"
        if cells.count == 2, let p = TrackCode.parse(Bytes(cells[0].utf8)[...]), let q = TrackCode.parse(Bytes(cells[1].utf8)[...]), cells[0].utf8.first!.isDigit, cells[1].utf8.first!.isDigit, q.track > p.track + 1 { return cells }
        if cells.count == 2 { return widest >= 3 && cells.contains { c in DateScanner.scan(c).contains(where: \.isComplete) || Gazetteer.band(c) != nil } ? cells : nil }
        return cells
    }

    /// "1: Bertha 2: Deal 3: Loser" on one line becomes three lines.
    private static func unrollNumbers(_ t: String) -> [String] {
        let b = Bytes(t.utf8)
        guard b.count > 12, b.contains(where: \.isDigit) else { return [t] }
        var at: [Int] = [], want = 1, i = 0
        while i < b.count {
            if b[i].isDigit, i == 0 || b[i - 1] == 32 || b[i - 1] == 40 || b[i - 1] == 44 {
                var j = i, v = 0
                while j < b.count, b[j].isDigit, j - i < 3 { v = v * 10 + Int(b[j] - 48); j += 1 }
                if at.isEmpty, i == 0, v > 1, v < 40, j < b.count, b[j] == 46 || b[j] == 58 || b[j] == 41 { want = v }
                // "DISC 1: 1.Shocktime 2.Almost": the list starts at the second 1.
                if v == 1, at.count == 1, want == 2, j + 1 < b.count, b[j] == 46 || b[j] == 58 || b[j] == 41 { at.removeAll(); want = 1 }
                if v == want, j + 1 < b.count, b[j] == 46 || b[j] == 58 || b[j] == 41, b[j + 1] == 32 || b[j + 1].isLetter { at.append(b[max(0, i - 1)] == 40 ? i - 1 : i); want += 1 }
                i = max(j, i + 1); continue
            }
            i += 1
        }
        // "1-Copper Kettle 2-Long Way Down", "#1 Copper Kettle #2 Long Way Down"
        if at.count < 3 {
            var more: [Int] = [], want = 1
            for i in b.indices where b[i].isDigit && (i == 0 || b[i - 1] == 32 || b[i - 1] == 35) {
                var j = i; while j < b.count, b[j].isDigit { j += 1 }
                guard j - i < 3, Int(string(b[i..<j])) == want, j + 1 < b.count, b[j] == 45 && b[j + 1].isUpper || i > 0 && b[i - 1] == 35 && b[j] == 32 else { continue }
                more.append(i > 0 && b[i - 1] == 35 ? i - 1 : i); want += 1
            }
            if more.count >= 3 {
                let front = more[0] > 0 ? [trim(string(b[..<more[0]]), ",;")] : []
                return front + zip(more, more.dropFirst() + [b.count]).enumerated().map { n, r in "\(n + 1). " + trim(string(b[r.0..<r.1].drop { $0 == 35 || $0.isDigit || $0 == 45 }), ",; ") }
            }
        }
        // "1 positive vibration 2 them belly full 3 concrete jungle", "7 Prove It All Night 8 Racing In The Street"
        if at.count < 3, b[0].isDigit, let first = Int(string(b.prefix { $0.isDigit })), first > 0, first < 60 {
            var more: [Int] = [], want = first
            for i in b.indices where b[i].isDigit && (i == 0 || b[i - 1] == 32) {
                var j = i; while j < b.count, b[j].isDigit { j += 1 }
                guard j - i < 3, Int(string(b[i..<j])) == want, j + 1 < b.count, b[j] == 32, b[j + 1].isLetter || b[j + 1] == 34 || b[j + 1] == 39 || b[j + 1] == 40 else { continue }
                more.append(i); want += 1
            }
            if more.count >= 3 || more.count == 2 && first > 2 { return zip(more, more.dropFirst() + [b.count]).enumerated().map { n, r in "\(first + n). " + trim(string(b[r.0..<r.1].drop { $0.isDigit }), ",; ") } }
        }
        guard at.count >= 3 || (at.count == 2 && at[0] == 0 && b[0] != 49 && t.utf8.count < 200) || (at.count == 2 && (3...12).contains(at[0]) && b[at[0] - 2] == 58 && oneMark(b) != nil) else { return [t] }
        var out: [String] = []
        if at[0] > 0 { out.append(trim(string(b[..<at[0]]), ",;")) }
        for (n, s) in at.enumerated() { out.append(trim(string(b[s..<(n + 1 < at.count ? at[n + 1] : b.count)]), ",;")) }
        return out
    }

    private static func parse(_ lines: [Line], path: String, context: [String: String], stems: Set<String>, _ known: ShowText) -> ShowText {
        var out = known; out.path = path; out.page = lines.map(\.text)
        for (n, l) in lines.enumerated() where !l.blank && l.bytes.contains(where: \.isDigit) && l.bytes.count < 200 {
            for h in DateScanner.scan(l.bytes) where h.isComplete { if h.dates.count == 1 { out.allDates.insert(h.dates[0]) } }
            if n > 3000 { break }
        }
        var first = firstListLine(lines, stems, known.files)
        // Rules or notes in numbers may come before the show itself.
        if first < lines.count, let d = lines[first...].firstIndex(where: { l in !l.blank && !isTapeTalk(l) && numberedTrack(l, stems) == nil && DateScanner.scan(l.bytes).contains(where: \.isComplete) && l.bytes.count < 120 }),
           !lines[..<first].contains(where: { l in DateScanner.scan(l.bytes).contains(where: \.isComplete) }) {
            var a = d
            while a > first, d - a < 4, !lines[a - 1].blank, numberedTrack(lines[a - 1], stems) == nil { a -= 1 }
            let rest = Array(lines[a...]), next = firstListLine(rest, stems)
            if a > first, next < rest.count, rest[next...].filter({ numberedTrack($0, stems) != nil || isSongLike($0) }).count >= 3 { return parse(rest, path: path, context: context, stems: stems, known) }
        }
        // Songs stand between the header and "Set 2:", and nobody wrote "Set 1:" over them.
        if first < lines.count, first > 3, let (m, _) = marks(lines[first]), m.contains(where: { switch $0 { case .set(.set(let n)): n > 1; case .set(.encore): true; case .disc(let n): n > 1; default: false } }) {
            var z = first
            // Perhaps several blocks of them, back to the one with the date or the room
            while true {
            while z > 0, lines[z - 1].blank { z -= 1 }
            var a = z; while a > 0, !lines[a - 1].blank { a -= 1 }
            guard a > 0, z - a >= (z == first || first - z < 2 ? 2 : 1), lines[a..<z].allSatisfy({ isSongLike($0) && !isChat($0) && label($0) == nil }), lines[a..<z].filter({ numberedTrack($0, stems) != nil }).count * 3 <= z - a, !lines[a..<z].contains(where: { DateScanner.scan($0.bytes).contains(where: \.isComplete) || PlaceParser.parse($0.text).place.region != nil }) else { break }
            first = a; z = a
            }
        }
        var bare = first >= lines.count ? bareList(lines, known.files, stems) : nil
        // The players' names in a row come after the songs themselves.
        if first < lines.count, first > 6, !lines[first].blank, lines[first].bytes.contains(44), marks(lines[first]) == nil, numberedTrack(lines[first], stems) == nil, known.files < 3, let b = bareList(Array(lines[..<first]), known.files, stems) { bare = b }
        if let bare { first = bare.lowerBound }
        header(wrapped(lines, first), first, context, &out)
        let keys = footnotes(lines, from: min(first, lines.count))
        lists(lines, from: headerEnd(lines, first), keys, stems, bare, &out)
        if known.files >= 4, !out.lists.contains(where: { $0.tracks.count == known.files || $0.numbered && $0.tracks.count * 2 > known.files }), let l = fitted(lines, known.files, keys) { out.lists.append(l) }
        if known.files >= 3, !out.lists.contains(where: { $0.tracks.count == known.files }) {
            // The last line or two may be talk: "Can't spell 'em all out, my hands hurt."
            func isTalk(_ t: TextTrack) -> Bool {
                if words(t.title).count > 5 || t.title.hasSuffix(".") { return true }
                guard let i = find(": ", in: Bytes(t.title.utf8)) else { return false }
                return Bytes(t.title.utf8)[i + 2].isLower
            }
            let long = out.lists.first { l in
                let more = l.tracks.count - known.files
                return !l.numbered && (more == 1 || more == 2) && l.tracks.suffix(more).allSatisfy(isTalk)
            }
            if let long { out.lists.append(TrackList(tracks: Array(long.tracks.prefix(known.files)), numbered: false)) }
        }
        for i in out.lists.indices {
            for k in TitleCleaner.clocks(out.lists[i].tracks.map(\.clock)) {
                let c = out.lists[i].tracks[k].clock!
                out.lists[i].tracks[k].title = c.text + " " + out.lists[i].tracks[k].title; out.lists[i].tracks[k].seconds = c.seconds; out.lists[i].tracks[k].clock = nil
            }
            Songs.dropClosing(&out.lists[i].tracks)
            if Songs.isOpening(out.lists[i].tracks) { out.lists[i].tracks.removeFirst() }
        }
        // "BIODTL", "PITB": when the writer shortens three or more, he surely means these.
        for i in out.lists.indices where out.lists[i].tracks.count(where: { shortened[$0.title] != nil }) >= 3 {
            for k in out.lists[i].tracks.indices { if let t = shortened[out.lists[i].tracks[k].title] { out.lists[i].tracks[k].title = t } }
        }
        footer(lines, first, context, stems, &out)
        sourceInfo(lines, &out)
        remarks(lines, &out)
        return out
    }

    /// "… live at the Vic Theatre," with the town on the next line
    private static func wrapped(_ lines: [Line], _ first: Int) -> [Line] {
        var l = lines
        for n in l.indices.prefix(8) where n + 1 < first && !l[n].blank && !l[n + 1].blank && l[n].bytes.last == 44 && l[n].bytes.count < 90 && l[n + 1].bytes.count < 90 && (find(" at ", in: l[n].bytes) != nil || find(" @ ", in: l[n].bytes) != nil) && PlaceParser.parse(l[n + 1].text).place.city != nil {
            l[n] = line(l[n].text + " " + l[n + 1].text); l[n + 1] = line("")
        }
        return l
    }

    /// "Recorded at the Vic Theatre, Chicago, IL, November 24, 1999" below the songs, when nothing above them says where
    private static func footer(_ lines: [Line], _ first: Int, _ context: [String: String], _ stems: Set<String>, _ out: inout ShowText) {
        guard first < lines.count, out.place?.place.venue == nil || out.place?.place.city == nil && out.place?.knownVenue != true, !out.lists.isEmpty || out.date != nil else { return }
        var a = lines.count, seen = 0, blank: Int?
        while a > first, seen < 10 {
            let l = lines[a - 1]
            if l.blank { blank = a } else {
                if numberedTrack(l, stems) != nil || marks(l) != nil { break }
                seen += 1
            }
            a -= 1
        }
        // Without numbers the songs end at the gap.
        guard let from = blank, from < lines.count else { return }
        let foot = lines[from...].filter { l in !l.blank && l.bytes.count < 140 }
        var found: ParsedPlace?, when: DateHit?
        for (n, l) in foot.enumerated() where n < 8 {
            let low = l.bytes.map(\.lower)
            // Another night, another tape
            if ["next", "previous", "another", "also ", "earlier", "later", "same tour", "see ", "filler", "mail", "trade", "patch"].contains(where: { find($0, in: low) != nil }) { continue }
            let f = NameParser.parse(l.text, context: context)
            if when == nil, let h = f.date, h.isComplete { when = h }
            guard found == nil, let p = f.place, p.place.venue != nil, p.knownCity, p.place.region != nil || p.place.country != nil || p.knownVenue, !isTapeTalk(l) || p.place.region != nil || p.place.country != nil else { continue }
            found = p
        }
        guard let found else { return }
        if let w = when, let d = out.date, d.isComplete, Set(d.dates).isDisjoint(with: w.dates) { return }
        if let c = out.place?.place.city, !(out.place?.cityFilled ?? false), let mine = found.place.city, !PlaceResolver.sameCity(c, mine) { return }
        out.place = found
        // The foot of the page had been read as songs.
        if out.lists.count > 1, let z = out.lists.last, !z.numbered, let v = found.place.venue, z.tracks.contains(where: { find(foldKey(v), in: Bytes(foldKey($0.title).utf8)) != nil }) { out.lists.removeLast() }
        if out.date?.isComplete != true, let when { out.date = when }
    }

    /// "d41d8…  *name.flac", "name.flac:d41d8…", "[shntool] …": (hash or nil, file name).
    private static func checksum(_ t: String) -> (String?, String)? {
        let b = Bytes(t.utf8)
        guard b.count > 33 else { return nil }
        var i = 0
        while i + 32 <= b.count {
            if b[i].isHex, i == 0 || !b[i - 1].isWord {
                var j = i
                while j < b.count, b[j].isHex { j += 1 }
                if j - i == 32, j >= b.count || !b[j].isWord {
                    let hash = string(b[i..<j].map(\.lower))
                    let after = string(trimmed(b[j...], "*:=")), before = string(trimmed(b[..<i], "*:=[]"))
                    let name = after.utf8.count > before.utf8.count ? after : before
                    // "[shntool]  gd77…d1t01.flac"
                    let clean = name.hasPrefix("[") ? trim(splitOn("]", name).dropFirst().joined(separator: "]")) : name
                    return (hash, splitPath(splitOn("\\", clean).joined(separator: "/")).last ?? clean)
                }
                i = j
            }
            i += 1
        }
        return nil
    }

    static func parseHashList(_ raw: String) -> (hashes: [String: String], order: [String]) {
        var h: [String: String] = [:], order: [String] = []
        for l in splitLines(raw) { if let (hash, name) = checksum(trim(l)) { if let hash { h[hash] = name }; order.append(name) } }
        return (h, order)
    }

    // MARK: Markers

    /// Reads "Set 1:", "Disc Two (Set II)", "E:", "Encore", "First Set" at the front of a line.
    private static func marks(_ l: Line) -> (marks: [Mark], rest: String)? {
        var found: [Mark] = []
        if l.isSong { return nil }
        var b = Bytes(trimmed(l.bytes[...], "-=*~_[]#+<>.{}|"))
        while true {
            b = Bytes(trimmed(b[...], "-=*~_[#+<.{|/,(&"))
            guard let (m, used, colon) = oneMark(b) else { break }
            // "Encore: Encore Nights"
            if let f = found.first, case .set(.encore) = f, case .set(.encore) = m, used < b.count { break }
            found.append(m)
            b = Bytes(b[used...])
            // "1st set (52 min): "
            if !colon, let o = b.first(where: { $0 != 32 }), o == 40 || o == 91, let e = b.prefix(30).firstIndex(of: o + (o == 40 ? 1 : 2)), e + 1 < b.count, b[e + 1] == 58, b[..<e].contains(where: \.isDigit) { b = Bytes(b[(e + 2)...]); break }
            if colon {
                let next = Bytes(trimmed(b[...], "-=*~_[#+<.{|/,("))
                if let (_, _, c) = oneMark(next), c || next.count < 14 { continue }
                break
            }
            if b.isEmpty { break }
        }
        // "Encore w/ guest:"
        if l.bytes.last == 58, l.bytes.count < 60, l.bytes.filter({ $0 == 58 }).count == 1, let w = l.key.split(separator: " ").first, ["encore", "encores", "enc"].contains(String(w)) { return ([.set(.encore(1))], "") }
        guard !found.isEmpty else { return nil }
        var rest = string(trimmed(b[...], "-:.=~_|,*"))
        if rest.first == ")" || rest.first == "]" { rest = trim(rest, ")]:-.") }
        // "Songs: Ohia at Second Story, Bloomington, Indiana" is a band, not a list.
        if case .list = found[0], found.count == 1, l.key.hasPrefix("songs"), !rest.isEmpty, PlaceParser.parse(rest).strength >= 3 { return nil }
        let k = foldKey(rest)
        if k.isEmpty || k == "cont" || k == "continued" || k.hasPrefix("total") && isTotal(k) || k.hasPrefix("cont ") || k.hasPrefix("continued ") { return (found, "") }
        if let (_, e) = TitleCleaner.time(Bytes(rest.utf8), 0), e == rest.utf8.count { return (found, "") }
        // "Set 2 - 9:45 PM"
        if Pages.isJustClock(rest) { return (found, "") }
        return (found, rest)
    }

    /// The set or disc a line opens, and what else it says
    static func heading(_ s: String) -> (set: SetName?, disc: Int?, rest: String) {
        guard let (m, rest) = marks(line(s)) else { return (nil, nil, s) }
        var set: SetName?, disc: Int?
        for x in m { switch x { case .set(let n): set = n; case .disc(let d): disc = d; default: break } }
        return (set, disc, rest)
    }
    static func couldBeSung(_ s: String) -> Bool { let l = line(s); return isSongLike(l) && !isChat(l) && !isSourceLine(l) }

    /// "Total time 78:44", "total: 63 min", but not "Total Eclipse"
    private static func isTotal(_ k: String) -> Bool {
        let w = k.split(separator: " ")
        return w.first == "total" && (w.count == 1 || w[1].utf8.allSatisfy(\.isDigit) || ["time", "running", "length", "playing", "disc", "disk", "cd", "set", "show", "duration"].contains(w[1]))
    }

    private static func oneMark(_ b: Bytes) -> (Mark, Int, Bool)? {
        // Up to four short tokens are all a marker needs.
        var toks: [(String, Int)] = [], i = 0
        while i < b.count, toks.count < 4 {
            if b[i] == 32 || b[i] == 35 || (b[i] == 45 && toks.count == 1) || (b[i] == 46 && toks.count == 1) { i += 1; continue }
            guard b[i].isWord else { break }
            var j = i
            let digit = b[i].isDigit
            while j < b.count, b[j].isWord, b[j].isDigit == digit || (digit && j - i <= 2 && !b[i...].isEmpty && isSuffix(b, j)) { j += 1; if j - i > 12 { return nil } }
            toks.append((string(b[i..<j].map(\.lower)), j)); i = j
        }
        guard let t0 = toks.first else { return nil }
        let whole = toks.count <= 2 && b[toks[toks.count - 1].1...].allSatisfy { !$0.isWord }
        let t1 = toks.count > 1 ? toks[1] : ("", 0)
        func done(_ m: Mark, _ end: Int, needs: Bool = false) -> (Mark, Int, Bool)? {
            var k = end
            while k < b.count, b[k] == 32 || b[k] == 41 || b[k] == 93 { k += 1 }
            if k >= b.count { return (m, b.count, true) }
            if b[k] == 58 || b[k] == 59 || b[k] == 61 { return (m, k + 1, true) }
            if b[k] == 45 || b[k] == 46 && end == k || b[k] == 45 || b[k] == 124 { return (m, k + 1, true) }
            if b[k] == 40 || b[k] == 91 || b[k] == 47 || b[k] == 44 || (b[k] == 43 || b[k] == 38) && oneMark(Bytes(trimmed(b[(k + 1)...]))) != nil { return (m, k, false) }
            if needs { return nil }
            let tail = Bytes(b[k...]), key = foldKey(string(tail))
            if key.hasPrefix("cont") || key.hasPrefix("total") || key.hasPrefix("of ") || key.isEmpty || oneMark(tail) != nil { return (m, k, false) }
            if b[end - 1] != 32, b[k] == 9 { return (m, k, true) }
            // "Set 1 Bertha, Jack Straw > …": only a list can follow without punctuation
            if tail.contains(44) || tail.contains(62) { return (m, k, true) }
            if Pages.isJustClock(string(tail)) { return (m, b.count, true) }
            return nil
        }
        switch t0.0 {
        case "set":
            if t1.0 == "list" { return done(.list, t1.1) }
            if let n = smallNumber(t1.0), n < 9 { return done(.set(.set(max(n, 1))), t1.1) }
            // "Set the First"
            if t1.0 == "the", toks.count > 2, let n = smallNumber(toks[2].0), n > 0, n < 9 { return done(.set(.set(n)), toks[2].1) }
        case "main" where t1.0 == "set": return done(.set(.set(1)), t1.1)
        case "tape" where t1.0 == "side", "cassette" where t1.0 == "side": return (.list, b.count, true)
        case "primo" where t1.0 == "tempo" || t1.0 == "set", "prima" where t1.0 == "parte", "erstes" where t1.0 == "set", "erster" where t1.0 == "teil", "primera" where t1.0 == "parte", "première" where t1.0 == "partie", "premiere" where t1.0 == "partie", "eerste" where t1.0 == "set": return done(.set(.set(1)), t1.1)
        case "secondo" where t1.0 == "tempo" || t1.0 == "set", "seconda" where t1.0 == "parte", "zweites" where t1.0 == "set", "zweiter" where t1.0 == "teil", "segunda" where t1.0 == "parte", "deuxième" where t1.0 == "partie", "deuxieme" where t1.0 == "partie", "tweede" where t1.0 == "set": return done(.set(.set(2)), t1.1)
        case "teil", "parte", "partie": if whole, let n = smallNumber(t1.0), n < 9 { return (.set(.set(n)), b.count, true) }
        case "setlist", "tracklist", "tracklisting", "tracks", "songs", "temas", "canciones", "titres", "chansons", "titelliste", "titel", "lieder", "stucke", "stücke", "canzoni", "brani", "scaletta", "musicas", "músicas", "nummers", "utwory", "låtar", "låter", "skladby", "repertorio", "セットリスト", "曲目": return done(.list, t0.1)
        case "real", "correct", "actual", "right", "true": // "Real songs:"
            if ["songs", "titles", "setlist", "tracks", "tracklist", "tracklisting", "order", "list"].contains(t1.0) { return done(.list, t1.1) }
        case "track" where t1.0 == "list" || t1.0 == "listing": return done(.list, t1.1)
        case "song" where t1.0 == "list": return done(.list, t1.1)
        case "played", "songs played", "they": if t0.0 == "played", t0.1 < b.count, b[t0.1] == 58 { return (.list, t0.1 + 1, true) }
        case "side", "face", "seite", "lado", "strona", "lato", "kant", "sida": // "Side B: Like a Road, Deal", "side one - Wren / Kite"
            if t1.0.utf8.count == 1 || smallNumber(t1.0) != nil, t1.1 + 2 < b.count, b[t1.1] == 32, b[t1.1 + 1] == 45, b[t1.1 + 2] == 32 { return (.list, t1.1 + 2, true) }
            if whole, toks.count == 2, t1.0.utf8.count == 1 || smallNumber(t1.0) != nil { return (.list, b.count, true) }
            if t1.0.utf8.count == 1 || smallNumber(t1.0) != nil, t1.1 < b.count, b[t1.1] == 58 { return (.list, t1.1 + 1, true) }
        case "a", "b", "c": // "A: Enter Sandman, Creeping Death, …": sides of a tape
            if t0.1 < b.count, b[t0.1] == 58, b[(t0.1 + 1)...].contains(44) || b[(t0.1 + 1)...].contains(62) { return (.list, t0.1 + 1, true) }
        case "s": if let n = Int(t1.0), n > 0, n < 6 { return done(.set(.set(n)), t1.1, needs: true) }
        case "encore", "encores", "enc", "zugabe", "zugaben", "rappel", "bis", "toegift", "アンコール":
            if let n = smallNumber(t1.0), n < 9, n > 0 { return done(.set(.encore(n)), t1.1) }
            if let d = done(.set(.encore(1)), t0.1) { return d }
            // "Encore Johnny B. Goode"
            return t0.1 < b.count && b[t0.1] == 32 && t0.0 == "encore" && t1.0 != "break" && !(t1.0.isEmpty) ? (.set(.encore(1)), t0.1, true) : nil
        case "e":
            if let n = Int(t1.0), n < 6 { return done(.set(.encore(max(n, 1))), t1.1, needs: true) }
            if t0.1 < b.count, b[t0.1] == 58 || (b[t0.1] == 45 && t0.1 + 1 < b.count && b[t0.1 + 1] == 32) { return (.set(.encore(1)), t0.1 + 1, true) }
            return nil
        case "disc", "disk", "cd", "cdr", "d", "tape", "reel", "dvd":
            guard let n = smallNumber(t1.0), n > 0, n < 40 else { return nil }
            if t0.0 == "d" || t0.0 == "tape" || t0.0 == "reel" { if t1.1 < b.count, b[t1.1] == 116 || b[t1.1] == 84 { return nil } }
            var end = t1.1
            if toks.count > 3, toks[2].0 == "of", Int(toks[3].0) != nil { end = toks[3].1 }
            return done(.disc(n), end)
        case "soundcheck": return done(.set(.soundcheck), t0.1)
        case "sound" where t1.0 == "check": return done(.set(.soundcheck), t1.1)
        case "filler", "fillers", "bonus": return done(.filler, t0.0 == "bonus" && t1.0.hasPrefix("track") ? t1.1 : t0.1)
        case "early", "late", "matinee":
            if t1.0 == "set", whole || t1.1 < b.count && b[t1.1] == 58 { return done(.set(.set(t0.0 == "late" ? 2 : 1)), t1.1) }
            if t1.0 == "show" { return done(.day(t0.0 == "late" ? "late" : "early"), t1.1) }
        case "acoustic", "electric":
            if t1.0 == "set" { return done(.set(.set(t0.0 == "acoustic" ? 1 : 2)), t1.1) }
        case "notes", "note", "source", "lineage", "comments", "personnel", "lineup", "transfer", "taper": return done(.notes, t0.1, needs: true)
        case "i", "ii", "iii", "iv", "1st", "2nd", "3rd": if toks.count == 1, whole, let n = smallNumber(t0.0) { return (.set(.set(n)), b.count, true) }
            if t0.0.utf8.last?.isLetter == true, t1.0 == "set", let n = smallNumber(t0.0) { return done(.set(.set(n)), t1.1) }
            if t1.0 == "show", t0.0 == "1st" || t0.0 == "2nd" { return done(.day(t0.0 == "1st" ? "early" : "late"), t1.1) }
            if t0.1 < b.count, b[t0.1] == 58, let n = smallNumber(t0.0) { return (.set(.set(n)), t0.1 + 1, true) }
        default:
            if let n = smallNumber(t0.0), n > 0, n < 9 {
                // "one: Copper Kettle, Slow Boat", "first: …"
                if t0.0.utf8.first?.isLetter == true, n < 5, t0.1 < b.count, b[t0.1] == 58 || b[t0.1...].starts(with: [32, 45, 32]), b[t0.1...].contains(44) || b[t0.1...].contains(62) { return (.set(.set(n)), b[t0.1] == 58 ? t0.1 + 1 : t0.1 + 2, true) }
                if t1.0 == "set" { return done(.set(.set(n)), t1.1) }
                if t1.0 == "show", n < 3 { return done(.day(n == 1 ? "early" : "late"), t1.1) }
                if t1.0 == "encore" { return done(.set(.encore(n)), t1.1) }
                if t1.0 == "disc" || t1.0 == "disk" || t1.0 == "cd" { return Int(t0.0) == nil ? done(.disc(n), t1.1) : nil }
            }
        }
        return nil
    }

    private static func isSuffix(_ b: Bytes, _ j: Int) -> Bool {
        var s = j
        while s > 0, b[s - 1].isLetter, j - s < 1 { s -= 1 }
        guard s + 1 < b.count else { return false }
        return ["st", "nd", "rd", "th"].contains(string([b[s].lower, b[s + 1].lower])) && (s + 2 >= b.count || !b[s + 2].isWord)
    }

    // MARK: Header

    private static let labels: [String: String] = [
        "band": "band", "artist": "band", "group": "band", "performer": "band", "act": "band", "artists": "band", "artist name": "band", "artist band": "band", "band artist": "band", "artist s": "band", "band name": "band", "who": "band", "bands": "band", "kunstler": "band", "banda": "band", "grupo": "band", "artista": "band", "interprete": "band", "gruppo": "band", "groupe": "band", "artiste": "band", "gruppe": "band", "interpret": "band", "zespol": "band", "skupina": "band", "artiest": "band", "orchestra": "band", "headliner": "band",
        "date": "date", "show date": "date", "performance date": "date", "concert date": "date", "when": "date", "recording date": "date", "date recorded": "date", "recorded": "date", "datum": "date", "day": "date", "date of show": "date", "recorded on": "date",
        "fecha": "date", "data": "date", "dato": "date", "paiva": "date", "wann": "date", "concert": "any", "lugar": "venue", "luogo": "venue", "lieu": "venue", "salle": "venue", "sala": "venue", "veranstaltungsort": "venue", "halle": "venue", "plaats": "venue", "locatie": "venue", "zaal": "venue", "sted": "venue", "plats": "venue", "miejsce": "venue", "wo": "venue", "recinto": "venue",
        "ciudad": "city", "citta": "city", "ville": "city", "stadt": "city", "stad": "city", "cidade": "city", "miasto": "city", "mesto": "city", "pais": "city", "land": "city", "pays": "city", "paese": "city",
        "venue": "venue", "place": "venue", "where": "venue", "hall": "venue", "venue location": "venue", "club": "venue", "venue name": "venue", "site": "venue", "место": "venue", "площадка": "venue", "клуб": "venue", "зал": "venue", "концертный зал": "venue", "город": "city", "страна": "city", "дата": "date", "группа": "band", "исполнитель": "band", "helyszin": "venue", "misto": "venue", "misto konani": "venue", "paikka": "venue", "spillested": "venue", "local": "venue", "local do show": "venue", "spielort": "venue", "auftrittsort": "venue", "mekan": "venue", "lokal": "venue", "konzertort": "venue",
        "city": "city", "town": "city", "city state": "city", "state": "city", "country": "city", "venue city": "city", "city country": "city", "ort": "city",
        "location": "location", "show": "any", "title": "any", "album": "any", "event": "any", "performance": "any"]
    /// What a column headed by this word holds
    static func labelKind(_ s: String) -> String? { labels[foldKey(s)] }
    private static let notShowLabels: Set<String> = ["week of air", "air week", "week of", "broadcast week", "channel", "shown", "streamed", "first shown", "station", "network", "repeated", "label", "matrix no", "catalog", "catalogue", "cat no", "etiqueta", "sello", "casa", "transfer", "transferred", "transferred by", "transfer date", "lineage", "source", "sources", "source info", "taper", "taped by", "recorded by", "recording", "recording info", "notes", "note",
        "conversion", "equipment", "gear", "mics", "microphones", "processing", "editing", "mastering", "mastered by", "seeded by", "uploaded", "uploaded by", "upload date", "generation", "comments", "released", "release date", "encoded",
        "file info", "info", "lineup", "line up", "personnel", "players", "musicians", "the band", "members", "band members", "the musicians", "the players", "performers", "featuring", "who s who", "whos who", "cast", "extraction", "tracked by", "tracking", "remaster", "patched", "mix", "mixed by", "taper location", "mic location", "location of mics", "thanks", "artwork", "md5", "shntool", "quality", "sound quality", "rating", "genre", "format", "length", "total time", "total", "duration", "tour", "website", "www", "url", "etree", "torrent", "produced by", "engineer"]

    private static func label(_ l: Line) -> (String, String)? {
        // "artist ..... Some Band"
        if let i = find("..", in: l.bytes), i > 2, i < 24, let e = l.bytes[(i + 1)...].firstIndex(where: { $0 != 46 && $0 != 58 && $0 != 32 }) {
            let k = foldKey(string(l.bytes[..<i])), v = string(l.bytes[e...])
            if let kind = labels[k] ?? (k == "rec date" ? "date" : nil) { return (kind, v) }
            if notShowLabels.contains(k) || ["aired", "tracks", "size", "songs", "encoder", "bitrate", "ripper", "store date"].contains(k) { return ("skip", v) }
        }
        guard let c = l.bytes.prefix(40).firstIndex(of: 58), c > 1, c + 1 >= l.bytes.count || !(l.bytes[c - 1].isDigit && l.bytes[c + 1].isDigit) else {
            // "Venue - Barton Hall"
            for k in ["venue", "date", "band", "artist", "city", "location"] where l.key.hasPrefix(k + " ") {
                let r = l.bytes[k.utf8.count...]
                if r.starts(with: [32, 45, 32]) || r.starts(with: [32, 61]) { return (labels[k]!, string(trimmed(r, "-="))) }
            }
            for k in ["taper", "tapers", "source", "lineage", "transfer", "taped by", "recorded by"] where l.key.hasPrefix(k + " ") {
                if l.bytes[k.utf8.count...].starts(with: [32, 45, 32]) { return ("skip", string(trimmed(l.bytes[k.utf8.count...], "-"))) }
            }
            return nil
        }
        let k = foldKey(string(l.bytes[..<c]))
        guard k.split(separator: " ").count <= 4 else { return nil }
        let v = string(trimmed(l.bytes[(c + 1)...]))
        if let kind = labels[k] { return (kind, v) }
        if notShowLabels.contains(k) || k.hasPrefix("source") || k.hasPrefix("transfer") || k.hasPrefix("lineage") || k.hasPrefix("taper") || k.hasPrefix("taped") { return ("skip", v) }
        return nil
    }

    private static let chatWords: Set<String> = ["taper", "taped", "tapers", "source", "transfer", "transferred", "lineage", "thanks", "please", "enjoy", "recorded", "recording", "recorder", "http", "https", "www", "com", "org", "seeded", "uploaded", "upload", "trade",
        "sell", "sold", "khz", "mics", "microphones", "microphone", "flac", "shn", "wav", "cdr", "dat", "eac", "mastered", "remastered", "remaster", "md5", "checksum", "fileset", "download", "torrent", "generation", "gen", "nakamichi", "schoeps", "akg", "neumann", "sennheiser",
        "sony", "tascam", "zoom", "soundboard", "audience", "sbd", "aud", "matrix", "edited", "tracked", "disclaimer", "copyright", "encoded", "encoding", "db", "hz", "bit", "mp3", "converted", "soundforge", "wavelab", "audacity", "shntool", "shnid", "cassette", "reel", "disc", "discs", "minutes", "total"]

    /// "You Enjoy Myself", "Please Please Me": a word of thanks may also stand in a title.
    private static func isTitleCased(_ l: Line, _ w: [Substring]) -> Bool {
        guard let f = w.first, w.count > 1, l.bytes.last != 33, l.bytes.last != 46, f != "enjoy", f != "thanks", !isTotal(l.key), f != "source", f != "recorded", f != "taped", f != "transfer",
              !(f == "please" && ["enjoy", "do", "trade", "support", "note", "seed", "share", "email", "visit"].contains(w[1])), !l.bytes.contains(58), !l.bytes.contains(64) else { return false }
        if splitSongs(l.text).count >= 3 { return true }
        let small: Set<Substring> = ["the", "a", "an", "of", "and", "in", "on", "to", "for", "at", "is", "it", "by", "from", "with"]
        return w.count <= 6 && !l.text.split(separator: " ").contains { ($0.utf8.first?.isLower ?? false) && !small.contains($0) }
    }
    private static let softWords: Set<String> = ["source", "enjoy", "please", "thanks", "trade", "sell", "sold", "generation", "zoom", "reel", "minutes", "total", "transfer", "recorded", "disc", "audience", "com"]

    private static func isChat(_ l: Line) -> Bool {
        let w = l.key.split(separator: " ")
        if w.count > 14 || l.bytes.count > 110 { return true }
        if w.contains(where: { chatWords.contains(String($0)) && !softWords.contains(String($0)) && !($0 == "dat" && saysThat(l)) }) || w.contains(where: { softWords.contains(String($0)) }) && !isTitleCased(l, w) { return true }
        if l.bytes.contains(64) && find("@ ", in: l.bytes) == nil && find(".", in: l.bytes) != nil { return true }
        let lowers = l.small && w.count < 10 ? 0 : l.text.split(separator: " ").filter { $0.utf8.first?.isLower ?? false }.count
        if w.count >= 6, lowers * 2 > w.count { return true }
        return l.bytes.last == 46 && w.count > 5 && lowers >= 3
    }

    /// Index of the first line that belongs to the list of songs.
    private static func firstListLine(_ lines: [Line], _ stems: Set<String>, _ files: Int = 0) -> Int {
        for (n, l) in lines.enumerated() where !l.blank {
            if numberedTrack(l, stems)?.2 != nil, stems.count < 3 || lines[(n + 1)...].contains(where: { !$0.blank && numberedTrack($0, stems)?.2 != nil }) { return n }
            // "Bertha / Deal / Loser / Sugaree": nothing but songs, and nothing above them needed
            if find(" / ", in: l.bytes) != nil || find(" > ", in: l.bytes) != nil, !isTapeTalk(l), splitSongs(l.text).count >= 5, averageWords(l.text) < 5, !DateScanner.scan(l.bytes).contains(where: \.isComplete), PlaceParser.parse(l.text).place.region == nil { return n }
            // "A - B - C - D - E", "A/B/C/D/E"
            if n > 1, !l.bytes.contains(44), !l.bytes.contains(62), !l.bytes.contains(58), l.bytes.contains(45) || l.bytes.contains(47), !isTapeTalk(l), splitSongs(l.text).count >= 5, averageWords(l.text) < 5, DateScanner.scan(l.bytes).isEmpty, PlaceParser.parse(l.text).place.region == nil { return n }
            // The same with commas, when another such line or nothing at all comes after
            if n > 1, l.bytes.contains(44), splitCommas(l.text).count >= 5 || files >= 3 && splitCommas(l.text).count == files && !lines[(n + 1)...].contains(where: { !$0.blank }), averageWords(l.text) < 5, label(l) == nil, !isTapeTalk(l), !isChat(Line(text: "", bytes: [], key: l.key.split(separator: " ").prefix(12).joined(separator: " "), blank: false)), !DateScanner.scan(l.bytes).contains(where: \.isComplete), PlaceParser.parse(l.text).place.region == nil { return n }
            // Four or more cells side by side under a heading are songs.
            if n > 0, l.text.utf8.filter({ $0 == 124 }).count >= 3, splitOn(" | ", l.text).count >= 4, !DateScanner.scan(l.bytes).contains(where: \.isComplete), PlaceParser.parse(l.text).place.region == nil { return n }
            if let (m, _) = marks(l), !isEncoreTitle(lines, n, stems) {
                for one in m {
                    switch one {
                    case .set, .disc, .list, .filler: return n
                    case .day, .notes: break
                    }
                }
            }
            if let c = TrackCode.parse(l.bytes[...]), c.track <= 1 || c.track == 101 || c.explicit || runsOn(lines, n, c), c.end < l.bytes.count, c.firm || isSongLike(l),
               !isNameWithTime(l.bytes, c.end), !DateScanner.scan(l.bytes).contains(where: { $0.range.lowerBound == 0 && ($0.isComplete || !c.firm) }), looksLikeListStart(lines, n) { return n }
        }
        return lines.count
    }

    /// 7, 8, 9: a list that carries on from an earlier one.
    private static func runsOn(_ lines: [Line], _ n: Int, _ c: TrackCode) -> Bool {
        guard c.track < 60, c.firm || lines[n].bytes.first == 48 else { return false }
        var want = c.track + 1, hits = 0
        for l in lines[(n + 1)...].prefix(6) where !l.blank {
            guard let d = TrackCode.parse(l.bytes[...]), d.track == want else { break }
            hits += 1; want += 1
            if hits == 2 { return true }
        }
        return hits == 1 && !lines[(n + 2)...].contains { !$0.blank }
    }

    /// "Encore Nights" with half a set still to come is a song.
    private static func isEncoreTitle(_ lines: [Line], _ n: Int, _ stems: Set<String>) -> Bool {
        let l = lines[n]
        guard l.key.hasPrefix("encore ") else { return false }
        let t = Bytes(TitleCleaner.clean(l.text, footnotes: [:]).title.utf8)
        guard !t.contains(58), find("- ", in: t) == nil, !t.contains(44), t.split(separator: 32).count <= 4, t.split(separator: 32).count > 1 else { return false }
        // Another set, or the real encore, comes later.
        if lines[(n + 1)...].contains(where: { m in guard !m.blank, let (k, rest) = marks(m), rest.isEmpty || m.bytes.contains(58) else { return false }; return k.contains { if case .set = $0 { true } else { false } } }) { return true }
        return lines[(n + 1)...].prefix(3).filter { !$0.blank && marks($0) == nil && isSongLike($0) && !isChat($0) }.count >= 2
    }

    private static func looksLikeListStart(_ lines: [Line], _ n: Int) -> Bool {
        guard let a = TrackCode.parse(lines[n].bytes[...]) else { return false }
        for l in lines[(n + 1)...].prefix(4) where !l.blank {
            if let c = TrackCode.parse(l.bytes[...]), c.track == a.track + 1 || (c.track == a.track && c.sub == a.sub + 1) { return true }
        }
        return a.explicit
    }

    /// Songs without numbers or headings: the longest block of short lines, below whatever dates and places head it.
    private static func bareList(_ lines: [Line], _ files: Int, _ stems: Set<String>) -> Range<Int>? {
        // "* with a fiddler" explains the "*" behind a title further up.
        var marksSeen: Set<Bytes> = []
        func explains(_ l: Line) -> Bool {
            let m = Bytes(l.bytes.prefix { $0 == 42 || $0 == 94 || $0 == 35 || $0 == 64 })
            if !m.isEmpty, marksSeen.contains(m) { return true }
            let tail = Bytes(l.bytes.reversed().prefix { $0 == 42 || $0 == 94 || $0 == 35 || $0 == 64 })
            if !tail.isEmpty, tail.count < l.bytes.count { marksSeen.insert(tail) }
            return numberedTrack(l, stems)?.2 != nil
        }
        // One long file: each line with the time its song begins, up from zero
        if files < 3 {
            func begins(_ l: Line) -> Double? { l.blank || l.bytes.count > 100 ? nil : TitleCleaner.time(l.bytes, 0)?.0 ?? TitleCleaner.clean(l.text).seconds }
            let zeros = lines.indices.prefix(200).filter { begins(lines[$0]) == 0 }
            if zeros.count == 1, let n = zeros.first {
                var e = n + 1, last = 0.0
                while e < lines.count, let t = begins(lines[e]), t > last { last = t; e += 1 }
                if e - n >= 3 { return n..<e }
            }
        }
        var best: Range<Int>?, start: Int?, runs: [Range<Int>] = []
        let dated = lines.firstIndex { !$0.blank && DateScanner.scan($0.bytes).contains(where: \.isComplete) } ?? lines.count
        let roomed = lines.prefix(60).firstIndex { !$0.blank && PlaceParser.parse($0.text).strength >= 3 } ?? lines.count
        for (n, l) in (lines + [Line(text: "", bytes: [], key: "", blank: true)]).prefix(1000).enumerated() {
            // The length or place in front of a title is none of its words.
            func size(_ l: Line) -> Int { l.key.split(separator: " ").count - (TitleCleaner.time(l.bytes, 0) != nil ? 2 : 0) }
            func sung(_ l: Line) -> Bool { !l.blank && isSongLike(l) && !isChat(l) && size(l) <= 9 }
            // One long title in small letters between two songs is a song too.
            let ok = !explains(l) && (sung(l) || start != nil && !l.blank && n + 1 < lines.count && sung(lines[n + 1]) && isSongLike(l) && l.key.split(separator: " ").count <= 9 && l.bytes[0].isUpper && !l.key.split(separator: " ").contains { chatWords.contains(String($0)) })
            if ok, start == nil { start = n }
            if !ok, let s = start {
                var a = s
                // Once the date has been given, a town in a title is only a title.
                let headed = dated < s
                if headed {
                    for k in s..<n where DateScanner.scan(lines[k].bytes).contains(where: \.isComplete) || roomed >= s && k - s < 4 && PlaceParser.parse(lines[k].text).strength >= 4 { a = k + 1 }
                }
                else { for k in s..<n where DateScanner.scan(lines[k].bytes).contains(where: { $0.isComplete || k - s < 4 && k - s < n - k }) || (k - s < 4 && PlaceParser.parse(lines[k].text).strength >= 4) { a = k + 1 } }
                // The first line of all names the band, unless every line is needed for a file.
                if n - s == files, files >= 4, !lines[s..<n].contains(where: { !DateScanner.scan($0.bytes).isEmpty }) { a = s }
                else if a == s, s > 0 || n - s > 5, !lines[..<s].contains(where: { !$0.blank }) { a = s + 1 }
                if n > a + 1, lines[a].bytes.last == 58 { a += 1 }
                if n > a { runs.append(a..<n) }
                // "Maneige, Québec, 1975 (summer?)" and right below it one line for every file
                let isUnder = n - a == files && files > 3 && a > 0 && !lines[a - 1].blank && DateScanner.scan(lines[a - 1].bytes).contains { !$0.readings.isEmpty } && !lines[..<(a - 1)].contains { !$0.blank }
                if best == nil, isUnder { best = a..<n }
                if n - a >= max(5, (best?.count ?? 0) + 1) || (best == nil && n - s == files && s > 2 || headed && best?.count != files) && files >= 3 && n - a == files { best = a..<n }
                start = nil
            }
        }
        // Sets parted by nothing but a blank line: neighbors that add up to a song for every file
        if best?.count != files {
            for i in runs.indices {
                var n = runs[i].count, k = i
                while k + 1 < runs.count, n < files, lines[runs[k].upperBound..<runs[k + 1].lowerBound].allSatisfy(\.blank), runs[k + 1].lowerBound - runs[k].upperBound <= 2 { k += 1; n += runs[k].count }
                if k > i, n == files, n >= 4 { return runs[i].lowerBound..<runs[k].upperBound }
            }
        }
        return best
    }

    /// Below the date, a block (or a few in a row) with exactly one line for every file is the list, however odd its lines look.
    private static func fitted(_ lines: [Line], _ files: Int, _ keys: [String: String]) -> TrackList? {
        guard let top = lines.prefix(40).firstIndex(where: { !$0.blank && DateScanner.scan($0.bytes).contains(where: \.isComplete) }) else { return nil }
        var blocks: [[Line]] = [[]]
        for l in lines[top...].prefix(600) { if l.blank { if !blocks[blocks.count - 1].isEmpty { blocks.append([]) } } else { blocks[blocks.count - 1].append(l) } }
        func songs(_ b: [Line]) -> [TextTrack]? {
            var out: [TextTrack] = [], set: SetName?
            for l in b {
                if let (m, rest) = marks(l), rest.isEmpty { if case .set(let s)? = m.first { set = s }; continue }
                if l.bytes.last == 58 || isTotal(l.key) { continue }
                guard l.bytes.count < 100, l.key.split(separator: " ").count <= 12, !isTapeTalk(l), label(l) == nil, !DateScanner.scan(l.bytes).contains(where: \.isComplete), !isFootnoteLine(l, keys, []), !isSentence(l), !NameParser.isPlayer(l.text) else { return nil }
                let c = TitleCleaner.clean(numberedTrack(l)?.0 ?? l.text, footnotes: keys)
                guard c.title.utf8.contains(where: \.isWord) else { return nil }
                out.append(TextTrack(title: c.title, segue: c.segue, note: c.note, set: set, seconds: c.seconds))
            }
            return out
        }
        let each = blocks.dropFirst().map(songs)
        for i in each.indices {
            var sum: [TextTrack] = []
            for k in i..<each.endIndex { guard let s = each[k] else { break }; sum += s; if sum.count == files { return TrackList(tracks: sum, numbered: false) }; if sum.count > files { break } }
        }
        return nil
    }

    private static let shortened: [String: String] = [
        "BIODTL": "Beat It on Down the Line", "PITB": "Playing in the Band", "GDTRFB": "Goin' Down the Road Feeling Bad", "OMSN": "One More Saturday Night", "TLEO": "They Love Each Other", "FOTD": "Friend of the Devil", "NMB": "New Minglewood Blues",
        "NFA": "Not Fade Away", "FOTM": "Fire on the Mountain", "UJB": "Uncle John's Band", "WRS": "Weather Report Suite", "LLR": "Looks Like Rain", "TOO": "The Other One", "SOTM": "Standing on the Moon", "HOTW": "Help on the Way", "YEM": "You Enjoy Myself", "DWD": "Down with Disease", "CDT": "Chalk Dust Torture", "BOAF": "Birds of a Feather", "SOAMS": "Split Open and Melt"]

    private static func headerEnd(_ lines: [Line], _ first: Int) -> Int { first < lines.count ? first : 0 }

    /// "SIDE A: THE FALL, Riley Smith Hall, Leeds" says the same without the side.
    private static func onSide(_ l: Line) -> Line {
        for m in ["side a: ", "side b: ", "both sides: ", "side one: ", "side two: ", "side 1: ", "side 2: "] where l.bytes.count > m.utf8.count + 3 && l.bytes.prefix(m.utf8.count).map(\.lower) == Array(m.utf8) { return line(string(l.bytes.dropFirst(m.utf8.count))) }
        return l
    }

    private static func header(_ lines: [Line], _ first: Int, _ context: [String: String], _ out: inout ShowText) {
        var placeLines: [String] = [], labelled = Set<String>(), pending: String?
        var unlabelled = 0, skipping = false, blankRun = 0
        var labelVenue: [String] = [], labelCity: [String] = [], weak: [String] = []
        func takeDate(_ h: DateHit?, strong: Bool) {
            if let h, !h.monthDay.isEmpty, out.monthDays.isEmpty { out.monthDays = h.monthDay }
            guard let h, h.isComplete || !(h.readings.isEmpty) else { return }
            if out.date == nil || (strong && !labelled.contains("date")) || (!(out.date!.isComplete) && h.isComplete) { out.date = h }
        }
        for (n, whole) in lines.prefix(400).enumerated() {
            let l = onSide(whole)
            if l.blank { blankRun += 1; if blankRun > 0, skipping { skipping = false }; continue }
            let inHeader = n < first
            // "C90 112  TDK AD   Dolby B in"
            if inHeader, case let w = Set(words(l.text)), !w.isDisjoint(with: ["tdk", "maxell", "basf", "memorex", "dolby", "xlii", "xl2"]), !DateScanner.scan(l.bytes).contains(where: \.isComplete), !l.bytes.contains(44) || w.contains("dolby") { continue }
            // The heads of a forwarded mail
            if inHeader, l.bytes.count < 200, let c = l.bytes.firstIndex(of: 58), c < 8, ["subject", "fwd", "fw", "re", "cc", "to"].contains(foldKey(string(l.bytes[..<c]))) || l.key.hasPrefix("from ") && (l.bytes.contains(34) || l.bytes.contains(64)) { continue }
            defer { blankRun = 0 }
            if inHeader, NameParser.isPlayer(l.text) { pending = nil; continue }
            // "Fleetwood Mac tribute" under the name of the band that does it
            if inHeader, !out.loose.isEmpty || out.bandGuess != nil || !out.bands.isEmpty, NameParser.isAboutAct(l.text) { continue }
            // "311" on top of the page
            if inHeader, unlabelled == 0, l.key.utf8.allSatisfy(\.isDigit), let b = Gazetteer.band(l.text) { out.bands = [b.name]; unlabelled += 1; continue }
            if let kind = pending {
                pending = nil
                apply(kind, l.text)
                continue
            }
            if let (kind, value) = label(l) {
                if kind == "skip" { skipping = inHeader; continue }
                // Labels below the songs still count when nothing above said it.
                if value.isEmpty { if inHeader { pending = kind }; continue }
                apply(kind, value); skipping = false
                continue
            }
            guard inHeader, !skipping, unlabelled < 12 else { continue }
            if let d = NameParser.showOfDay(l.key), l.key.split(separator: " ").count <= 3 { out.showOfDay = d; continue }
            // A long gap, or the tale of the tape, ends the header.
            if out.date != nil, !placeLines.isEmpty, blankRun > 0, unlabelled >= 3 { continue }
            // "Friday = folder ONE: June 7, 2013"
            if let k = find("folder ", in: l.bytes.map(\.lower)), let h = DateScanner.scan(l.bytes).first(where: \.isComplete), h.range.upperBound <= k || h.range.lowerBound > k {
                let name = trimmed(l.bytes[(k + 7)..<(h.range.lowerBound > k ? h.range.lowerBound : l.bytes.count)], " :-=\"'()[],.")
                if name.count < 40, !name.isEmpty { out.folderName = foldKey(string(name)); takeDate(h, strong: false); continue }
            }
            // "wednesday (the band, not the day)": no need to wonder.
            if unlabelled == 0, out.bands.isEmpty, let who = NameParser.sworn(l.text) { out.bands = [Gazetteer.band(who)?.name ?? context[Gazetteer.bandKey(who)] ?? who]; unlabelled += 1; takeDate(DateScanner.scan(l.bytes.drop { $0 != 41 }.map { $0 }).first, strong: false); continue }
            // "Cold Beer on a Hot Night": what the bootleg is called
            if l.bytes.first == 34, l.bytes.last == 34 || l.bytes.last == 44, Gazetteer.venue(trim(l.text, "\",")) == nil, !Gazetteer.hasVenueWord([l.key.split(separator: " ").last.map(String.init) ?? ""]), l.key.split(separator: " ").count > 1, find(" with ", in: l.bytes) == nil, unlabelled > 0 || lines[(n + 1)...].prefix(4).contains(where: { !DateScanner.scan($0.bytes).isEmpty }) { continue }
            // "Thad Jones / Mel Lewis Orchestra"
            if unlabelled == 0, out.bands.isEmpty, l.bytes.count < 70, case let two = splitOn("/", l.text), two.count == 2, let e = words(two[1]).last, ["orchestra", "quartet", "quintet", "sextet", "trio", "group", "band", "duo"].contains(e), DateScanner.scan(l.bytes).isEmpty, two.allSatisfy({ words($0).count > 1 && PlaceParser.parse($0).strength == 0 }) { out.bands = [Gazetteer.band(l.text)?.name ?? l.text]; unlabelled += 1; continue }
            // "Mark", signing off
            if inHeader, unlabelled > 0, blankRun > 0, !l.bytes.contains(32), !lines[(n + 1)...].contains(where: { !$0.blank }), Gazetteer.venue(l.text) == nil, !Gazetteer.isCity(l.text), DateScanner.scan(l.bytes).isEmpty, lines[..<n].contains(where: { !$0.blank && ($0.bytes.last == 44 || isSentence($0)) }) { continue }
            // "Hey Dave,"
            if inHeader, l.bytes.last == 44 || l.bytes.last == 33 || l.key.split(separator: " ").count < 3, l.key.split(separator: " ").count < 5, let h = l.key.split(separator: " ").first, ["hey", "hi", "hello", "dear"].contains(h), Gazetteer.band(l.text) == nil { continue }
            // "1420 Main Street" under the room's name
            if inHeader, unlabelled > 1 || !out.loose.isEmpty, l.bytes[0].isDigit, !l.bytes.contains(44), case let w = l.key.split(separator: " "), w.count > 2, w.count < 6, ["street", "st", "avenue", "ave", "road", "rd", "blvd", "boulevard", "drive", "lane", "highway", "hwy"].contains(w[w.count - 1]), DateScanner.scan(l.bytes).isEmpty, Gazetteer.venue(l.text) == nil { continue }
            // "LRB = Lonesome River Band" heads one band's songs, not the page.
            if inHeader, unlabelled > 0, find(" = ", in: l.bytes) != nil, DateScanner.scan(l.bytes).isEmpty { continue }
            // "Dev: ok here's what we played sat"
            if inHeader, let c = l.bytes.prefix(14).firstIndex(of: 58), c > 1, c + 2 < l.bytes.count, l.bytes[c + 1] == 32, l.bytes[c + 2].isLower, !l.bytes[..<c].contains(32), l.bytes[0].isUpper, l.key.split(separator: " ").count > 4, !DateScanner.scan(l.bytes).contains(where: \.isComplete) { continue }
            var gearless = l.bytes.contains(62) ? NameParser.withoutGear(l.text) : l.text
            if l.bytes.first == 34, l.bytes.last == 34 { gearless = trim(gearless, "\"") }
            // "Bijou Theatre, Knoxville, TN - taped by A. Person"
            for m in ["taped by ", "recorded by ", "taper: ", "source: ", "recording by "] { if let i = find(m, in: Bytes(gearless.utf8).map(\.lower)), i > 12 { gearless = trim(string(Bytes(gearless.utf8)[..<i]), " -|,/(;") } }
            // "Bill Graham Presents" says who sold the tickets.
            if unlabelled < 3, l.key.hasSuffix(" presents") || l.key.hasSuffix(" present") { continue }
            // "Low; The Copper Lantern; Asheville; 2/22/02"
            if gearless.utf8.filter({ $0 == 59 }).count > 1 { gearless = splitOn(";", gearless).map { trim($0) }.joined(separator: ", ") }
            var f = NameParser.parse(gearless, context: context)
            // "Bill Monroe's Bean Blossom Festival, Bean Blossom, Indiana" under a name: the folder was called after the place.
            if f.bands.count == 1, !f.fromInitials, Gazetteer.band(f.bands[0]) == nil, unlabelled > 0, !out.loose.isEmpty || out.bandGuess != nil || !out.bands.isEmpty, Gazetteer.bandKey(gearless) != Gazetteer.bandKey(f.bands[0]), l.bytes.contains(44), !out.bands.contains(f.bands[0]) {
                f = NameParser.parse(gearless, settled: true)
            }
            // "Marlow Pines (Chicago, IL)" on top: who, and where they are from unless nothing below says otherwise.
            if unlabelled == 0, f.date == nil, l.bytes.last == 41 || l.bytes.last == 93, let o = l.bytes.lastIndex(where: { $0 == 40 || $0 == 91 }), o > 2 {
                var home = string(l.bytes[(o + 1)..<(l.bytes.count - 1)])
                if home.hasPrefix("from ") { home = String(home.dropFirst(5)) }
                let p = PlaceParser.parse(home), who = trim(string(l.bytes[..<o]))
                func roomBelow() -> Bool { lines[(n + 1)...].prefix(4).contains { !$0.blank && { g in g.place.map { $0.place.city != nil && ($0.place.venue != nil || g.bandGuess != nil || !g.unplaced.isEmpty) } ?? false }(NameParser.parse($0.text)) } }
                if p.place.venue == nil, p.place.city != nil, p.place.region != nil && home.utf8.contains(44) || roomBelow(), PlaceParser.parse(who).strength == 0 { f = NameParser.parse(who, context: context); if f.bands.isEmpty, f.bandGuess == nil { f.bandGuess = who; f.unplaced = [] }; weak.append(home) }
            }
            // "North Plains, OR": a town, though the folder's name made it look like a band
            if f.bands.count == 1, Gazetteer.band(f.bands[0]) == nil, l.bytes.contains(44) {
                let p = PlaceParser.parse(l.text)
                if p.place.region != nil, let c = p.place.city, foldKey(c) == foldKey(f.bands[0]) { f.bands = []; f.place = p }
            }
            // "Room 237" on top of the page sounds like a room, but that line is where the band goes.
            if unlabelled == 0, f.date == nil, f.bands.isEmpty, f.bandGuess == nil, let p = f.place, p.strength <= 2, !p.knownVenue, !p.knownCity, p.place.region == nil, !l.bytes.contains(44), let w = words(l.text).last, !Gazetteer.hasVenueWord([w]), w != "festival", !f.saysLive {
                out.loose.append(l.text); unlabelled += 1; continue
            }
            // "Nueva York, NY, 1 de julio": a state right behind it makes it a town.
            if let g = f.bandGuess, let p = f.place, p.place.venue == nil, p.place.city == nil, p.place.region != nil, l.text.hasPrefix(g + ", ") { f.bandGuess = nil; f.place = PlaceParser.parse(l.text); if f.place?.place.city == nil { f.place?.place = Place(city: g, region: p.place.region, country: p.place.country) } }
            if let g = f.bandGuess, NameParser.isEventTalk(g) || !g.utf8.contains(where: { $0.isWord || $0 >= 0x80 }) { f.bandGuess = nil }
            // "18.12.1983 DORTMUND (D) WESTFALENHALLE" under the band's name
            if let g = f.bandGuess, Gazetteer.isCity(g), f.date != nil, !out.loose.isEmpty || !out.bands.isEmpty || out.bandGuess != nil {
                f.bandGuess = nil
                if f.place == nil { f.place = PlaceParser.parse(g) } else if f.place?.place.city == nil { f.place?.place.city = Gazetteer.cityName(g) }
            }
            // "Ornstead-Bly Quartet" on top is who, whatever the folder's words made of the next line.
            if unlabelled == 0, f.date == nil, f.bands.isEmpty, f.bandGuess == nil, f.place == nil, f.unplaced.count == 1, let w = words(l.text).last, ["quartet", "quintet", "trio", "sextet", "septet", "octet", "orchestra", "ensemble", "duo", "band"].contains(w), words(l.text).count > 1 { f.bandGuess = f.unplaced.removeLast() }
            let plain = f.date?.isComplete != true && f.bands.isEmpty
            if plain, isSentence(l), !f.saysLive, f.place?.place.region == nil { continue }
            // All in small letters, but a room, a town and a state: that's no chatter.
            let placed = (f.place?.strength ?? 0) >= 4 && l.bytes.count <= 110 && !l.key.split(separator: " ").contains { chatWords.contains(String($0)) }
            // The top line, right above a room or a date, names the band however small its letters.
            let names = !placed && n + 1 < first && !lines[n + 1].blank && !lines[..<n].contains(where: { !$0.blank }) && l.bytes.count < 60 && l.bytes.last != 46
                && !l.key.split(separator: " ").contains { chatWords.contains(String($0)) || ["i", "is", "it", "this", "my", "was", "were", "that", "from", "for", "you", "here", "one", "not", "have", "has", "got", "me", "we"].contains(String($0)) }
                && (!DateScanner.scan(lines[n + 1].bytes).isEmpty || PlaceParser.parse(lines[n + 1].text).strength >= 3)
            // "Memorial Aud., Burlington, VT", "Recorded at Lincoln Theatre, Raleigh, NC"
            let spelledOut = l.bytes.count <= 110 && (f.place.map { $0.knownCity && $0.place.region != nil && $0.place.venue != nil && ($0.venueWord || $0.knownVenue) } ?? false)
            if plain, !placed && !names && !spelledOut && isChat(l) || isTapeTalk(l) && !(f.place.map { $0.knownCity && $0.place.region != nil && $0.place.venue != nil } ?? false) { continue }
            // "The date should be 5/23/17": a word about the date, not who and when
            let low = l.bytes.map(\.lower)
            if setsRight.contains(where: { find($0, in: low) != nil }) || unsureOf.contains(where: { find($0, in: low) != nil }) || find("mislabel", in: low) != nil {
                // "June 3rd 2008. Ignore the directory name, I mislabeled it"
                if f.date?.isComplete == true, find("director", in: low) != nil || find("folder", in: low) != nil || find("file name", in: low) != nil { takeDate(f.date, strong: false) }
                continue
            }
            if f.date?.isComplete == true, isTapeTalk(gearless == l.text ? l : Line(text: gearless, bytes: Bytes(gearless.utf8), key: foldKey(gearless), blank: false)), !["taped ", "recorded "].contains(where: { l.key.hasPrefix($0) }) { continue }
            // A name before this line's town and date is the room when the band already stood above.
            if f.bands.isEmpty, let g = f.bandGuess, let p = f.place, p.place.venue == nil || !p.knownVenue, !out.bands.isEmpty || out.bandGuess != nil || !out.loose.isEmpty {
                f.bandGuess = nil
                var q = PlaceParser.parse([g, p.place.venue, p.place.city, p.place.region, p.place.country].compactMap { $0 }.joined(separator: ", "))
                if q.place.venue == nil { q.place.venue = g }
                f.place = q
            }
            unlabelled += 1
            if f.saysLive { out.saysLive = true }
            if let s = f.showOfDay { out.showOfDay = s }
            if let s = f.shnid, out.source.shnid == nil { out.source.shnid = s }
            if f.kind != .unknown, out.source.kind == .unknown { out.source.kind = f.kind }
            takeDate(f.date, strong: false)
            // A town that is also a band ("Boston") is a town once the band is known.
            if f.bands.count == 1, !f.fromInitials, Gazetteer.isCity(l.text), !out.bands.isEmpty || out.bandGuess != nil || !out.loose.isEmpty { placeLines.append(l.text); continue }
            if !labelled.contains("band") {
                if out.bands.isEmpty || (f.bands.count == 1 && out.bands.count > 1) { if !f.bands.isEmpty, out.bandGuess == nil || !out.bands.isEmpty || Gazetteer.band(f.bands[0]) != nil || f.fromInitials { out.bands = f.bands } }
                if out.bandGuess == nil, let g = f.bandGuess { out.bandGuess = g }
            }
            if let p = f.place, p.strength > 0 || f.date != nil || f.saysLive {
                if placeLines.isEmpty, !out.loose.isEmpty, p.place.venue == nil, out.loose.count > 1 || !out.bands.isEmpty || out.bandGuess != nil { placeLines.append(out.loose.removeLast()) }
                if p.strength == 0, f.date != nil { weak.append(p.place.venue ?? ""); continue }
                placeLines.append([p.place.venue, p.cityFilled ? nil : p.place.city, p.cityFilled ? nil : p.place.region, p.cityFilled ? nil : p.place.country].compactMap { $0 }.joined(separator: ", "))
            }
            for u in f.unplaced { out.loose.append(u) }
        }
        func apply(_ kind: String, _ value: String) {
            let f = NameParser.parse(value, context: context)
            switch kind {
            case "band":
                guard !labelled.contains("band"), !foldKey(value).hasPrefix("various"), !foldKey(value).hasPrefix("unknown") else { return }
                labelled.insert("band"); out.saysBand = true
                let value = NameParser.afterCorrection(value)
                if let b = Gazetteer.band(value) { out.bands = [b.name]; out.bandGuess = nil }
                else if let c = context[Gazetteer.bandKey(value)] { out.bands = []; out.bandGuess = c }
                else { out.bands = f.date == nil ? [] : f.bands; out.bandGuess = f.date == nil ? value : f.bandGuess ?? value }
            case "date":
                guard let h = DateScanner.scan(value).first(where: \.isComplete) ?? DateScanner.scan(value).first(where: { !$0.readings.isEmpty }) else { return }
                takeDate(h, strong: true); if h.isComplete { labelled.insert("date") }
                // "Recorded: 5 June 2004 at the Thomaskirche, Leipzig"
                if labelVenue.isEmpty, let i = find(" at ", in: Bytes(value.utf8)) ?? find(" @ ", in: Bytes(value.utf8)), i >= h.range.upperBound - 1 {
                    let room = trim(string(value.utf8.dropFirst(i + 3))), p = PlaceParser.parse(room)
                    if p.place.venue != nil, p.knownCity || p.knownVenue || p.place.region != nil { labelVenue.append(room) }
                }
                if let d = f.showOfDay { out.showOfDay = d }
            case "venue": if labelVenue.isEmpty { labelVenue.append(value) }; if let d = f.showOfDay { out.showOfDay = d }
            case "city": if !labelVenue.contains(value), labelCity.count < 3 { labelCity.append(value) }
            case "location":
                let p = PlaceParser.parse(value), w = words(value)
                if !w.contains(where: { ["row", "fob", "dfc", "section", "feet", "ft", "stage", "balcony", "center", "mic", "mics", "tapers"].contains($0) }) || p.place.region != nil {
                    if labelVenue.isEmpty, p.place.venue != nil { labelVenue.append(value) } else if labelCity.isEmpty { labelCity.append(value) }
                }
            default:
                takeDate(f.date, strong: false)
                if out.bands.isEmpty { out.bands = f.bands }
                if let p = f.place, p.strength > 1, placeLines.isEmpty { placeLines.append([p.place.venue, p.place.city, p.place.region, p.place.country].compactMap { $0 }.joined(separator: ", ")) }
            }
        }

        // "Harbor Lights, The Earl, Atlanta, GA": four parts are who, room, town and state, unless the folder names somebody else.
        if out.bands.isEmpty, out.bandGuess == nil, out.loose.isEmpty, labelVenue.isEmpty, let top = lines.prefix(first).first(where: { !$0.blank }), let c = splitOn(", ", top.text).first, c != top.text {
            let rest = PlaceParser.parse(string(top.bytes.dropFirst(c.utf8.count + 2))), key = Gazetteer.bandKey(c), one = PlaceParser.parse(c)
            let mine = context.isEmpty || context[key] != nil || context.keys.contains { NameParser.initialsMatch($0, key) }
            if mine, DateScanner.scan(c).isEmpty, !DateScanner.isDayName(foldKey(c)), rest.place.venue != nil, rest.place.city != nil, splitOn(", ", top.text).count > 3 || rest.knownVenue, one.strength == 0 && !one.venueWord || context.keys.contains(where: { NameParser.initialsMatch($0, key) }), !["stage", "room", "tent", "hall", "level", "floor"].contains(words(c).last ?? "") {
                out.bandGuess = c
                if let i = placeLines.firstIndex(where: { foldKey($0).hasPrefix(foldKey(c)) }) { placeLines[i] = string(top.bytes.dropFirst(c.utf8.count + 2)) }
            }
        }
        // "Berlin", then a hall in San Francisco: the first town is who.
        if out.bands.isEmpty, out.bandGuess == nil, out.loose.isEmpty, placeLines.count > 1, Gazetteer.isCity(placeLines[0]) {
            let rest = PlaceParser.parse(placeLines.dropFirst().joined(separator: ", "))
            if rest.place.venue != nil, let c = rest.place.city, foldKey(Gazetteer.cityName(c)) != foldKey(Gazetteer.cityName(placeLines[0])) { out.bandGuess = placeLines.removeFirst() }
        }
        // "Café Tacvba" sounds like a room, but the room comes next.
        if out.bands.isEmpty, out.bandGuess == nil, out.loose.isEmpty, placeLines.count > 1 {
            let a = PlaceParser.parse(placeLines[0]), b = PlaceParser.parse(placeLines[1])
            if a.strength <= 2, !a.knownVenue, !a.knownCity, a.place.region == nil, b.place.venue != nil, b.strength >= a.strength { out.bandGuess = placeLines.removeFirst() }
        }
        if placeLines.isEmpty, labelVenue.isEmpty, out.loose.count < 2, let w = weak.first { placeLines.append(w) }
        // "Radio: KBCO", "Mixer: Bob": a label and what it says, and neither is who played. "LISE VANDOREN: NIGHT PIECES" on top is a name.
        if !out.loose.isEmpty {
            let labels = lines.prefix(first).compactMap { l -> (String, String)? in
                guard l.bytes.count < 120, let i = l.bytes.firstIndex(of: 58), i + 1 < l.bytes.count, l.bytes[i + 1] == 32 else { return nil }
                return (foldKey(string(Bytes(l.bytes[..<i]))), foldKey(string(Bytes(l.bytes[(i + 1)...]))))
            }
            let top = lines.first { !$0.blank }?.key ?? ""
            for (label, value) in labels where !(label.utf8.contains(32) && top.hasPrefix(label)) && out.loose.contains(where: { foldKey($0) == label }) && (labels.count > 1 || out.loose.contains { foldKey($0) == value }) { out.loose.removeAll { foldKey($0) == label || foldKey($0) == value } }
        }
        // An unknown band stands on the first line; an unknown room follows it.
        if out.bands.isEmpty, out.bandGuess == nil, !out.loose.isEmpty {
            out.bandGuess = out.loose.removeFirst()
            if labelVenue.isEmpty, out.loose.count == 1, let p = placeLines.first.map(PlaceParser.parse), placeLines.count == 1, p.place.city != nil, p.place.venue == nil { out.rival = out.loose[0] }
        }
        // "2/22/02 - The Copper Lantern - Asheville, NC" above a band we know: the other name is the room.
        if labelVenue.isEmpty, let b = out.bands.first, out.bands.count == 1, Gazetteer.band(b)?.isCommonWord == false, let g = out.bandGuess, Gazetteer.band(g) == nil, !Facts.related(g, b), placeLines.count < 3, let p = join(placeLines), p.knownCity, p.place.venue.map({ foldKey($0) == foldKey(b) }) ?? true {
            placeLines = [([g, p.place.city, p.place.region, p.place.country] as [String?]).compactMap { $0 }.joined(separator: ", ")]; out.bandGuess = nil
        }
        if !labelVenue.isEmpty || !labelCity.isEmpty {
            var all = labelVenue
            let venueSays = PlaceParser.parse(labelVenue.first ?? "")
            for c in labelCity where venueSays.place.city.map({ foldKey(c).hasPrefix(foldKey($0)) && venueSays.place.region != nil }) != true { all.append(c) }
            if labelVenue.isEmpty, let v = placeLines.first, PlaceParser.parse(v).place.venue != nil, PlaceParser.parse(v).place.city == nil { all.insert(v, at: 0) }
            else if labelVenue.isEmpty, placeLines.isEmpty, let v = out.loose.first { all.insert(v, at: 0) }
            out.place = join(all)
        } else if !placeLines.isEmpty {
            out.place = join(placeLines)
            if out.place?.place.venue == nil, let v = out.loose.first { out.place = join([v] + placeLines); out.loose.removeFirst() }
        } else if let v = out.loose.first, out.date != nil { out.place = PlaceParser.parse(v); out.loose.removeFirst() }
    }

    /// Lines are read top to bottom until room and town are both known; the rest is talk.
    private static func join(_ lines: [String]) -> ParsedPlace? {
        var used: [String] = [], best: ParsedPlace?
        for l in lines.prefix(4) {
            if let b = best, b.place.venue != nil, b.place.city != nil, !b.cityFilled, b.place.region != nil || b.place.country != nil { break }
            let p = PlaceParser.parse((used + [l]).joined(separator: ", "))
            if let b = best, b.place.city != nil, !b.cityFilled, p.place.city == nil || (p.place.venue ?? "").utf8.count > (b.place.venue ?? "").utf8.count + 40 { continue }
            // City first, room second is as common as the reverse.
            if let b = best, b.place.venue == nil, b.place.city != nil {
                let v = PlaceParser.parse(l)
                if v.place.venue != nil { var q = b; q.place.venue = v.place.venue; q.venueWord = v.venueWord; PlaceParser.fill(&q); best = q; used.insert(l, at: 0); continue }
            }
            used.append(l); best = p
        }
        return best?.place == Place() ? nil : best
    }

    // MARK: Songs

    private static func isSongLike(_ l: Line) -> Bool {
        guard !l.blank, l.bytes.count <= 90 || l.bytes.count < 400 && splitSongs(l.text).count >= 4, label(l) == nil else { return false }
        let w = l.key.split(separator: " "), spoken = l.text.split(separator: " ").count
        // A set written on one line has as many words as it likes.
        guard spoken <= 13 || (l.bytes.contains(44) || l.bytes.contains(62) || find(" / ", in: l.bytes) != nil) && splitSongs(l.text).count * 6 >= spoken else { return false }
        if w.contains(where: { ["thanks", "enjoy", "please", "recorded", "transfer"].contains($0) }), !isTitleCased(l, w) { return false }
        if w.contains(where: { ["http", "https", "www", "transferred", "lineage", "taper", "taped", "khz", "seeded", "uploaded", "md5", "shntool", "mastered", "remastered", "fileset", "mics", "microphones"].contains($0) }) { return false }
        if isChain(l) { return false }
        if isTotal(l.key) || w.first == "source" && (w.count < 3 || l.bytes.contains(58) && find(": ", in: l.bytes) != nil || isTapeTalk(l) || !["of", "in", "for", "and", "to"].contains(w[1])) || (w.first == "running" && w.contains("time")) || w.first == "notes" && (w.count == 1 || l.bytes.contains(58)) { return false }
        if l.bytes.last == 46, spoken > 5 { return false }
        if DateScanner.scan(l.bytes).contains(where: \.isComplete) { return false }
        let lowers = l.text.split(separator: " ").filter { $0.utf8.first?.isLower ?? false }.count
        return !(w.count >= 7 && lowers * 10 > w.count * 7 && l.bytes.first?.isUpper == true)
    }

    private static let noteChars: Set<UInt8> = [42, 94, 35, 64, 126, 37, 38, 43, 36, 33, 91, 40]

    /// "* with Branford Marsalis", "[1] first time played", "^ = tease"
    private static func footnotes(_ lines: [Line], from: Int) -> [String: String] {
        var keys: [String: String] = [:]
        for l in lines[from...] where !l.blank {
            let b = l.bytes
            guard let c = b.first else { continue }
            var mark = "", at = 0
            if noteChars.contains(c) {
                if c == 91 || c == 40 {
                    guard let e = b.prefix(6).firstIndex(of: c == 91 ? 93 : 41), e > 1 else { continue }
                    mark = string(b[1..<e]); at = e + 1
                    guard mark.utf8.allSatisfy({ $0.isDigit || !$0.isWord }) else { continue }
                } else {
                    while at < b.count, b[at] == c { at += 1 }
                    mark = string(b[..<at])
                }
            } else if c >= 0xC2, let u = l.text.unicodeScalars.first, [0x2020, 0x2021, 0xA7, 0xB9, 0xB2, 0xB3].contains(u.value) {
                mark = u.value == 0xB9 ? "1" : u.value == 0xB2 ? "2" : u.value == 0xB3 ? "3" : String(u); at = String(u).utf8.count
            } else { continue }
            let text = string(trimmed(b[at...], "-=:"))
            guard text.utf8.count > 2, text.utf8.count < 160, TrackCode.parse(Bytes(text.utf8)[...]).map({ $0.explicit || $0.firm }) != true else { continue }
            if keys[mark] == nil { keys[mark] = text }
        }
        return keys
    }

    private static let bulletBytes: Set<UInt8> = [42, 45, 43]

    private static func lists(_ lines: [Line], from: Int, _ keys: [String: String], _ stems: Set<String>, _ bare: Range<Int>?, _ out: inout ShowText) {
        var heading: String?
        var numbered: [TextTrack] = [], withLoose: [TextTrack] = [], whole: [TextTrack] = [], split: [TextTrack] = [], perLine: [TextTrack] = []
        var set: SetName?, disc: Int?, day: String?, filler = false
        var narrativeSet = false, previous: (disc: Int?, track: Int, sub: Int)?
        var side: Int?
        var ends: [Int] = []
        var active = from > 0, sawMark = false, gap = false, inline = false, sinceSong = 0
        var days: Set<String> = []

        func track(_ text: String, number: Int? = nil, file: String? = nil) -> TextTrack? {
            var c = TitleCleaner.clean(text, footnotes: keys)
            // "????? (instrumental)"
            if !c.title.utf8.contains(where: \.isWord), c.title.utf8.contains(63) { c.title = "Unknown" }
            if TitleCleaner.isUnreadable(c.title) || TitleCleaner.isRemark(text) { c.title = "Unknown" }
            guard !c.title.isEmpty, c.title.utf8.contains(where: \.isWord) else { return nil }
            // "Sleeping Giant (NOT HERE, drive died before I copied it)"
            let b = Bytes(c.title.utf8)
            if b.last == 41, let o = b.lastIndex(of: 40), o > 2, case let k = foldKey(string(b[(o + 1)...])), ["not here", "missing", "not recorded", "incomplete"].contains(where: { k == $0 || k.hasPrefix($0 + " ") }) { c.title = trim(string(b[..<o])); c.note = c.note ?? string(b[(o + 1)..<(b.count - 1)]) }
            return TextTrack(title: c.title, segue: c.segue, note: c.note, set: set, disc: disc, number: number, seconds: c.seconds, fileName: file, showOfDay: day, filler: filler, side: side, heading: heading, clock: c.clock)
        }
        func addSplit(_ text: String) {
            let c = TitleCleaner.clean(text, footnotes: keys)
            if c.segueBefore, !split.isEmpty { split[split.count - 1].segue = true; if !whole.isEmpty { whole[whole.count - 1].segue = true } }
            let items = splitSongs(text)
            if let t = track(text) { perLine.append(t) }
            for (n, i) in items.enumerated() {
                // "Uncle John's Band, e: Touch of Grey"
                // "Good Lovin', enc U.S. Blues"
                if n > 0, n == items.count - 1, let m = ["enc ", "enc. ", "Enc ", "encore ", "Encore "].first(where: { i.hasPrefix($0) }), i.utf8.count > m.utf8.count + 2, m.utf8.first != 69 || m != "Encore " || i.dropFirst(m.count).first?.isUppercase == true && items.count > 2 {
                    set = .encore(1)
                    if let t = track(String(i.dropFirst(m.count))) { split.append(t) }
                    continue
                }
                if n > 0, i.utf8.prefix(9).contains(58), let (ms, rest) = marks(Line(text: i, bytes: Bytes(i.utf8), key: foldKey(i), blank: false)), !rest.isEmpty, case .set(let s)? = ms.first {
                    set = s
                    if let t = track(rest) { split.append(t) }
                    continue
                }
                if let t = track(i) { split.append(t) } else if n == 0, i.utf8.contains(62), !split.isEmpty { split[split.count - 1].segue = true }
            }
            if items.count > 1 { ends.append(split.count - 1) }
            if items.count > 1, text.utf8.contains(44) || !text.utf8.contains(62) { for i in splitCommas(text) { if let t = track(["enc ", "enc. "].first(where: i.hasPrefix).map { String(i.dropFirst($0.count)) } ?? i) { whole.append(t) } } }
            else if let t = track(text) { whole.append(t) }
        }

        if let bare { for l in lines[bare] where !l.blank { addSplit(l.text) } }
        // The name right above the first list, set off by a gap, may be the band's own block.
        if from > 1, from < lines.count, !lines[from - 1].blank, lines[from - 2].blank, marks(lines[from - 1]) == nil, !isSentence(lines[from - 1]), lines[from - 1].key.split(separator: " ").count <= 6 { heading = lines[from - 1].text }
        for (at, l) in bare != nil ? [] : Array(lines.enumerated())[min(from, lines.count)...] {
            if l.blank { gap = true; if inline { inline = false }; continue }
            defer { gap = false }
            if gap || heading == nil, !isTotal(l.key), !isSentence(l), numberedTrack(l, stems) == nil, marks(l) == nil {
                let w = l.key.split(separator: " ").count
                // A longer line heads a block when its numbers follow at once.
                if w <= 6 || w <= 12 && at + 1 < lines.count && numberedTrack(lines[at + 1], stems)?.1.track == 1 { heading = l.text }
            }
            // A position and a title
            if let (t, code, file) = numberedTrack(l, stems, next: previous.map { $0.track + 1 }), !isNumberedRemark(l, lines) {
                // "track 6 has a tick" once song six has its name
                if code.explicit, code.disc == nil, code.set == nil, file == nil, l.key.hasPrefix("t"), numbered.count >= 2, isTrackRemark(t, small: l.small, known: numbered.contains { $0.number == code.track && $0.disc == disc }) { active = false; continue }
                let follows: Bool = {
                    guard let p = previous else { return code.track <= 1 || code.track == 101 || code.explicit || (split.isEmpty && runsOn(lines, at, code)) }
                    if code.explicit { return true }
                    if code.track == p.track + 1 || (code.track == p.track && code.sub == p.sub + 1) { return true }
                    if code.track == 1 || (code.track % 100 == 1 && code.track > 100 && code.track > p.track) { return true }
                    return code.firm && code.track > p.track && code.track <= p.track + 4
                }()
                // "Disc 1 track 4 has some static", down among the notes
                if follows, !(!active && numbered.count >= 3 && Bytes(t.utf8).first(where: \.isWord)?.isLower == true && (!l.small || numbered.contains { $0.number == code.track && $0.disc == code.disc ?? disc })) {
                    if narrativeSet { set = nil; narrativeSet = false }
                    let keepDisc = disc, keepSet = set
                    if let d = code.disc { disc = d } else if code.track > 100, code.track < 1000 { disc = code.track / 100 }
                    if let s = code.set { set = s }
                    var t = t
                    // "12. E: Bold As Love"
                    if let (ms, rest) = marks(Line(text: t, bytes: Bytes(t.utf8), key: foldKey(t), blank: false)), !rest.isEmpty, case .set(let s)? = ms.first, t.utf8.prefix(12).contains(58) { t = rest; set = s; if case .encore = s {} else { } }
                    if var item = track(t, number: code.track > 100 && code.disc == nil && code.track % 100 > 0 ? code.track % 100 : code.track, file: file) {
                        item.disc = disc
                        if TitleCleaner.clean(t, footnotes: keys).segueBefore, !numbered.isEmpty { numbered[numbered.count - 1].segue = true }
                        numbered.append(item); withLoose.append(item)
                        previous = (code.disc, code.track, code.sub); sinceSong = 0
                        // A page may begin with its first song.
                        if from == 0, numbered.count == 1 { active = true }
                    }
                    if code.disc != nil { disc = keepDisc }
                    if code.set != nil { set = keepSet }
                    continue
                }
            }
            if let (ms, rest) = marks(l), !isEncoreTitle(lines, at, stems) {
                var isSet = false, stop = false
                for m in ms {
                    switch m {
                    case .set(let s): if !isSet { set = s }; isSet = true; filler = false
                    case .disc(let d): if d != disc { disc = d }; if previous != nil, !ms.contains(where: { if case .set = $0 { true } else { false } }) { filler = false }
                    case .list: isSet = true; if ["side", "tape", "cassette", "face", "seite", "lato", "a", "b", "c", "d"].contains(l.key.split(separator: " ").first ?? "") { side = (side ?? 0) + 1 }
                    case .filler: filler = true; isSet = true
                    case .day(let d): day = d; days.insert(d); set = nil; disc = nil
                    case .notes: stop = true
                    }
                }
                if stop { active = false; continue }
                active = true; sawMark = true; inline = false; narrativeSet = false
                if rest.isEmpty { continue }
                // "Disc 2: Another Band" over numbered songs names who is on it.
                if !isSet, splitSongs(NameParser.afterCorrection(rest)).count == 1, rest.utf8.count < 90, let next = lines[(at + 1)...].first(where: { !$0.blank }), let c = numberedTrack(next, stems)?.1, c.track == 1 { heading = NameParser.afterCorrection(rest); continue }
                // "e: s2t07. Hot Tea"
                if let (t, code, file) = numberedTrack(Line(text: rest, bytes: Bytes(rest.utf8), key: foldKey(rest), blank: false), stems), code.explicit || code.firm {
                    if var item = track(t, number: code.track, file: file) {
                        if let d = code.disc { item.disc = d }
                        numbered.append(item); withLoose.append(item); previous = (code.disc, code.track, code.sub); sinceSong = 0
                        continue
                    }
                }
                if isSet {
                    let isRemark = rest.first == "(" && splitSongs(rest).count < 2
                    if !isRemark {
                        addSplit(rest); inline = true; narrativeSet = true
                        if case .encore? = set, !numbered.isEmpty, let t = track(rest) { withLoose.append(t) }
                    }
                } else if case .disc = ms[0], splitSongs(rest).count > 1 { addSplit(rest); inline = true }
                continue
            }
            if active, label(l) != nil { active = false; continue }
            if !active { continue }
            if isFootnoteLine(l, keys, split) { if gap { active = false }; continue }
            if inline {
                // "typed from the j card 2011" under sets whose songs begin with capitals
                if !l.small, l.bytes.first(where: \.isLetter)?.isLower == true, at > 0, let c = lines[at - 1].bytes.last, c != 44, c != 62, splitSongs(l.text).count == 1, l.key.split(separator: " ").count > 2, split.filter({ $0.title.utf8.first?.isLower == true }).count * 4 < split.count { inline = false; active = false; continue }
                // "SBD > DAT > CDR" under the set is no part of it.
                if gap, isTapeTalk(l) || isChat(l) && !isTitleCased(l, l.key.split(separator: " ")) { inline = false; active = false; continue }
                // The name of the next band or the next night's place
                if gap, !l.bytes.contains(44), !l.bytes.contains(62), lines[(at + 1)...].first(where: { !$0.blank }).flatMap({ numberedTrack($0, stems) }) != nil { inline = false; continue }
                // A wrapped line of a comma-separated set
                if split.last != nil, l.bytes.contains(44) || l.bytes.contains(62) || true, isSongLike(l) || l.bytes.contains(44) { addSplit(l.text) } else { inline = false; active = false }
                continue
            }
            if gap, !split.isEmpty, isSourceLine(l) { active = false; continue }
            // "Great show, small crowd."
            if gap, !split.isEmpty, isSentence(l) { active = false; continue }
            // "typed from the j card 2011" under sets written out on their lines
            if gap, !ends.isEmpty, !l.small, l.bytes.first(where: \.isLetter)?.isLower == true, splitSongs(l.text).count == 1, l.key.split(separator: " ").count > 2, split.filter({ $0.title.utf8.first?.isLower == true }).count * 4 < split.count { active = false; continue }
            guard isSongLike(l), !(gap && !sawMark && !split.isEmpty && split.count >= 5) else { if gap || !split.isEmpty { active = false }; continue }
            if gap, !split.isEmpty, l.key.split(separator: " ").count > 7 { active = false; continue }
            var text = l.text
            if let c = l.bytes.first, bulletBytes.contains(c), l.bytes.count > 2, l.bytes[1] == 32 { text = string(l.bytes[2...]) }
            addSplit(text)
            sinceSong += 1
        }

        // No marker and no numbers: the longest run of short lines is the set list.
        if numbered.isEmpty, split.isEmpty {
            if let at = lines.firstIndex(where: { !$0.blank && $0.bytes.count < 600 && !isChain($0) && !DateScanner.scan($0.bytes).contains(where: \.isComplete) && splitSongs($0.text).count >= 5 && !isChat(Line(text: "", bytes: [], key: "", blank: true)) && label($0) == nil && averageWords($0.text) < 5 }) {
                addSplit(lines[at].text)
                // The next set is on the next line.
                for l in lines[(at + 1)...].prefix(6) {
                    guard !l.blank, l.bytes.count < 600, splitSongs(l.text).count >= 3, averageWords(l.text) < 5, label(l) == nil, !DateScanner.scan(l.bytes).contains(where: \.isComplete) else { break }
                    addSplit(l.text)
                }
            }
        }
        // "t01" twice names a place in the list, not a file.
        let named = numbered.compactMap(\.fileName)
        if Set(named).count < named.count, named.allSatisfy({ $0.utf8.count < 6 }) { for i in numbered.indices { numbered[i].fileName = nil } }
        out.hasBothShows = days.count > 1
        // Numbers that start over without a disc or set to explain it: each run may be the list.
        let restarts = numbered.indices.filter { $0 > 0 && numbered[$0].number == 1 && numbered[$0].disc == numbered[$0 - 1].disc && numbered[$0].set == numbered[$0 - 1].set }
        if !restarts.isEmpty, restarts.count < 12 {
            let edges = [0] + restarts + [numbered.count]
            for (a, z) in zip(edges, edges.dropFirst()) where z - a >= 3 { out.lists.append(TrackList(tracks: Array(numbered[a..<z]), numbered: true)) }
        }
        if numbered.count >= 2 || (numbered.count == 1 && split.count <= 1) { out.lists.append(TrackList(tracks: numbered, numbered: true)) }
        if withLoose.count > numbered.count, numbered.count >= 2 { out.lists.append(TrackList(tracks: withLoose, numbered: true)) }
        if !split.isEmpty, split.count >= 2 || numbered.isEmpty { out.lists.append(TrackList(tracks: split, numbered: false)) }
        if !whole.isEmpty, whole.count != split.count { out.lists.append(TrackList(tracks: whole, numbered: false)) }
        // One song a line, and a few have commas of their own: "What's the Frequency, Kenneth?"
        if perLine.count >= 4 || perLine.count == out.files && perLine.count > 1, perLine.count < split.count, perLine.count != whole.count { out.lists.append(TrackList(tracks: perLine, numbered: false)) }
        // "Scarlet > Fire" written as one numbered entry though the files are two
        if numbered.contains(where: { splitSongs($0.title).count > 1 }) {
            var more: [TextTrack] = []
            for t in numbered {
                let s = splitSongs(t.title)
                for (n, piece) in s.enumerated() {
                    let c = TitleCleaner.clean(piece, footnotes: keys)
                    var u = t; u.title = c.title; u.segue = c.segue || (n < s.count - 1 && t.title.utf8.contains(62)) || (n == s.count - 1 && t.segue)
                    if n < s.count - 1 { u.note = nil }; u.seconds = nil; u.number = nil
                    more.append(u)
                }
            }
            out.lists.append(TrackList(tracks: more, numbered: false))
        }
        // "…, Blue Dog and Slow Boat": perhaps one title, perhaps the last two
        if split.count >= 3, let l = split.last, let i = find(" and ", in: Bytes(l.title.utf8)), i > 2 {
            var a = l, z = l
            a.title = string(Bytes(l.title.utf8)[..<i]); z.title = string(Bytes(l.title.utf8)[(i + 5)...])
            if z.title.utf8.first?.isUpper == true || z.title.utf8.first?.isDigit == true { out.lists.append(TrackList(tracks: split.dropLast() + [a, z], numbered: false)) }
        }
        // "…, Harvest Song and Blue Dog" at the end of set after set
        if ends.count > 1 {
            var all: [TextTrack] = []
            for (n, t) in split.enumerated() {
                if ends.contains(n), let i = find(" and ", in: Bytes(t.title.utf8)), i > 2, case let z = string(Bytes(t.title.utf8)[(i + 5)...]), z.utf8.first?.isUpper == true || z.utf8.first?.isDigit == true {
                    var a = t, b = t; a.title = string(Bytes(t.title.utf8)[..<i]); a.segue = false; b.title = z; all += [a, b]
                } else { all.append(t) }
            }
            if all.count > split.count + 1 { out.lists.append(TrackList(tracks: all, numbered: false)) }
        }
        for i in out.lists.indices { dropFronts(&out.lists[i]); dropCredits(&out.lists[i]) }
        // Songs that were played but aren't on the tape, by the writer's own word
        for l in out.lists {
            let there = l.tracks.filter { t in !(t.note.map { splitOn("; ", $0).contains(where: TitleCleaner.saysAbsent) } ?? false) }
            if there.count < l.tracks.count, there.count > 1 { out.lists.append(TrackList(tracks: there, numbered: l.numbered)) }
        }
        // "Copper Kettle is not on this recording (taper arrived late)." below the list
        for l in lines.prefix(600) where !l.blank && l.bytes.count < 200 && ["not on", "missing", "not recorded", "not here", "not included", "isnt here", "isnt on", "wasnt recorded", "wasnt taped"].contains(where: { find($0, in: Bytes(l.key.utf8)) != nil }) {
            let w = l.key.split(separator: " ")
            guard !w.contains(where: { ["first", "last", "start", "beginning", "intro", "end", "ending", "minute", "minutes", "second", "seconds", "few", "part", "partially", "nothing"].contains($0) }) else { continue }
            let said = Bytes((" " + l.key + " ").utf8)
            for i in out.lists.indices.prefix(3) {
                let there = out.lists[i].tracks.filter { t in let k = foldKey(t.title); return !(k.utf8.count > 3 && find(" " + k + " ", in: said) != nil && k != l.key) }
                if there.count < out.lists[i].tracks.count, there.count > 1, out.lists[i].tracks.count - there.count < 4 { out.lists.append(TrackList(tracks: there, numbered: false)) }
            }
        }
        // "They played Copper Kettle, Slow Boat, … Last Bus and closed with Cold Coffee."
        if numbered.isEmpty, split.count >= 4, let told = told(split) { out.lists.append(told) }
    }

    /// Songs strung together in a sentence, without the words around them.
    private static func told(_ songs: [TextTrack]) -> TrackList? {
        var out: [TextTrack] = [], cut = false
        for (n, t) in songs.enumerated() {
            var b = Bytes(t.title.utf8)
            if n == 0 { for m in [" played ", " opened with ", " started with ", " began with ", " kicked off with ", " did ", " heard ", " included "] { if let i = find(m, in: b), i + m.utf8.count < b.count, b[i + m.utf8.count].isLetter, !b[i + m.utf8.count].isLower { b = Bytes(b[(i + m.utf8.count)...]); cut = true; break } } }
            for m in ["and then ", "and finally ", "then ", "followed by ", "and "] where b.starts(with: Bytes(m.utf8)) && b.count > m.utf8.count && !b[m.utf8.count].isLower { b = Bytes(b[m.utf8.count...]); cut = true; break }
            var tail: Bytes?
            for m in [" and closed with ", " and finished with ", " and ended with ", " before closing with ", " and encored with ", " with an encore of ", " and then ", " and finally ", " followed by ", " and for the encore "] { if let i = find(m, in: b), i > 1 { tail = Bytes(b[(i + m.utf8.count)...]); b = Bytes(b[..<i]); cut = true; break } }
            var a = t; a.title = string(b); out.append(a)
            if let tail, tail.contains(where: \.isWord) { var z = t; z.title = string(trimmed(tail[...], ".!")); out.append(z) }
        }
        return cut ? TrackList(tracks: out, numbered: false) : nil
    }

    /// What still stands before every title when a page counts or labels its songs in a way nobody foresaw.
    static func dropFronts(_ l: inout TrackList) {
        let n = l.tracks.count
        guard n >= 3 else { return }
        // "CUT 1 Copper Kettle", "file 2 Slow Boat"
        let cuts = l.tracks.enumerated().compactMap { i, t -> (String, Int)? in
            let w = t.title.split(separator: " ", omittingEmptySubsequences: true)
            guard w.count > 2, let v = Int(w[1].filter(\.isNumber)), v == i + 1, w[1].utf8.count < 4 else { return nil }
            return (foldKey(String(w[0])), v)
        }
        if cuts.count == n, Set(cuts.map(\.0)).count == 1 { for i in l.tracks.indices { l.tracks[i].title = trim(l.tracks[i].title.split(separator: " ").dropFirst(2).joined(separator: " "), " -:.") } }
        // "1 - Copper Kettle", "2 - Slow Boat"
        var want = 1, at: [Int?] = [], hits = 0
        for t in l.tracks {
            let b = Bytes(t.title.utf8)
            if let c = TrackCode.parse(b[...]), c.track == want || c.track == 1 && want > 1, c.end < b.count, b[c.end...].contains(where: \.isWord) { at.append(c.end); want = c.track + 1; hits += 1 } else { at.append(nil); want += 1 }
        }
        if hits * 10 >= n * 8 { for i in l.tracks.indices { if let e = at[i] { l.tracks[i].title = trim(string(Bytes(l.tracks[i].title.utf8)[e...])) } } }
        // "Song: Copper Kettle", "TT - Slow Boat"
        guard n >= 4, let first = l.tracks.first?.title, let cut = first.utf8.firstIndex(where: { $0 == 58 || $0 == 61 || $0 == 32 }) else { return }
        var lead = String(first[..<cut])
        guard !lead.isEmpty, lead.utf8.count < 24 else { return }
        for m in [" - ", ": ", " = ", " : ", "- "] where first.hasPrefix(lead + m) { lead += m; break }
        guard lead.utf8.last == 32, l.tracks.allSatisfy({ $0.title.hasPrefix(lead) && $0.title.utf8.count > lead.utf8.count && !["part", "pt", "movement", "no"].contains(words(String($0.title.dropFirst(lead.count))).first ?? "") }) else { return }
        for i in l.tracks.indices { l.tracks[i].title = String(l.tracks[i].title.dropFirst(lead.count)) }
    }

    private static let writers: Set<String> = ["dylan", "hendrix", "beatles", "lennon", "mccartney", "lennon mccartney", "harrison", "jagger richards", "stones", "cash", "haggard", "hunter", "garcia", "hunter garcia", "garcia hunter", "weir", "marley", "neil young", "petty", "prine", "cohen", "waits", "dixon", "traditional", "monroe", "hank williams", "van morrison", "townes van zandt", "van zandt", "guthrie", "parsons", "springsteen", "zeppelin", "floyd", "bowie", "coltrane", "monk", "ellington", "gershwin", "instrumental", "new song"]

    /// "River Bend (Marlow)", "Copper Wire (Dylan)": brackets behind nearly every title are credits or remarks, not titles.
    private static func dropCredits(_ l: inout TrackList) {
        func cut(_ s: String) -> Int? { let b = Bytes(s.utf8); guard b.last == 41, let o = b.lastIndex(of: 40), o > 2, b[o - 1] == 32 else { return nil }; return o }
        // "(Kern)", "(Miles Davis)", "(with Dana Wells)", not "(To the River)" or "(Part II)"
        func isCredit(_ s: String) -> Bool {
            guard let o = cut(s) else { return false }
            let w = string(Bytes(s.utf8)[(o + 1)...].dropLast()).split(separator: " ").map(String.init), k = w.map(foldKey)
            if ["part", "pt", "reprise", "to", "the", "in", "of", "on", "a", "i", "my", "for", "and"].contains(k.first ?? "") { return false }
            return ["with", "w", "by", "feat", "ft"].contains(k.first ?? "") || !w.contains { $0.utf8.first?.isLower == true && !["and", "arr", "de", "van", "von"].contains(foldKey($0)) } || w.count > 1 && !(w[0].utf8.first?.isUpper ?? false)
        }
        let with = l.tracks.filter { isCredit($0.title) }.count
        // Where others are credited, a lone surname is one more credit.
        let credited = l.tracks.contains { t in let k = foldKey(cut(t.title).map { string(Bytes(t.title.utf8)[($0 + 1)...]) } ?? t.note ?? ""); return k.hasPrefix("trad") || k.hasSuffix(" cover") || k.hasPrefix("orig ") || writers.contains(k) }
        // One cover among originals: "Little Wing (Hendrix)", "Ripple (Grateful Dead cover)"
        for i in l.tracks.indices { if let o = cut(l.tracks[i].title) {
            let b = Bytes(l.tracks[i].title.utf8), inner = string(b[(o + 1)..<(b.count - 1)]), k = foldKey(inner)
            let name = credited && inner.utf8.first?.isUpper == true && !inner.utf8.contains(32) && !inner.utf8.contains(where: \.isDigit) && !["reprise", "jam", "intro", "outro", "acoustic", "electric", "live", "slow", "fast", "medley"].contains(k)
            if name || writers.contains(k) || k.hasSuffix(" cover") || k.hasPrefix("trad") || Gazetteer.band(inner).map({ !$0.isCommonWord && inner.utf8.count > 4 }) ?? false { l.tracks[i].title = trim(string(b[..<o])); l.tracks[i].note = l.tracks[i].note ?? inner }
        } }
        guard with >= 4, with * 10 >= l.tracks.count * 6 else { return }
        for i in l.tracks.indices { if let o = cut(l.tracks[i].title) {
            let b = Bytes(l.tracks[i].title.utf8), inner = string(b[(o + 1)..<(b.count - 1)]), k = foldKey(inner)
            if k == "reprise" || k.hasPrefix("part ") || k.hasPrefix("pt ") { continue }
            l.tracks[i].title = trim(string(b[..<o])); l.tracks[i].note = l.tracks[i].note ?? inner
        } }
    }

    /// The numbered songs cut wherever a new heading stands or the numbers start again.
    static func blocks(_ t: ShowText) -> [[TextTrack]] {
        guard let l = t.lists.filter(\.numbered).max(by: { $0.tracks.count < $1.tracks.count }) else { return [] }
        var out: [[TextTrack]] = []
        for x in l.tracks {
            if let p = out.last?.last, x.heading == p.heading, !((x.number ?? 2) == 1 && x.disc == p.disc) { out[out.count - 1].append(x) } else { out.append([x]) }
        }
        return out
    }

    private static func averageWords(_ s: String) -> Int {
        let p = splitSongs(s)
        return p.isEmpty ? 99 : words(s).count / p.count
    }

    private static let remarkVerbs: Set<String> = ["has", "is", "was", "fades", "fade", "cuts", "cut", "skips", "skip", "starts", "ends", "contains", "may", "might", "and", "appears", "sounds", "seems", "missing", "clips", "drops", "had", "needs", "patched", "from", "comes", "features", "with", "are", "were", "should", "includes", "spliced", "at", "to", "through"]
    private static func isTrackRemark(_ t: String, small: Bool, known: Bool) -> Bool {
        guard let w = t.split(separator: " ").first else { return true }
        return remarkVerbs.contains(foldKey(String(w))) && w.utf8.first?.isLower == true && (known || !small)
    }

    /// "So Ready (1), All I Need" somewhere above makes "(1) unfinished" a remark, not song number one.
    private static func isNumberedRemark(_ l: Line, _ lines: [Line]) -> Bool {
        guard let c = l.bytes.first, c == 40 || c == 91, let e = l.bytes.prefix(5).firstIndex(of: c == 40 ? 41 : 93), e > 1, l.bytes[1..<e].allSatisfy(\.isDigit) else { return false }
        let mark = string(l.bytes[...e])
        return lines.prefix(1500).contains { m in guard let i = find(mark, in: m.bytes), i > 0 else { return false }; return m.bytes[..<i].contains(where: \.isLetter) }
    }

    private static func isFootnoteLine(_ l: Line, _ keys: [String: String], _ sofar: [TextTrack]) -> Bool {
        guard let c = l.bytes.first, noteChars.contains(c) || c >= 0xC2 else { return false }
        for (mark, text) in keys where l.text.hasSuffix(text) {
            _ = mark
            return !(c == 42 && l.bytes.count > 1 && l.bytes[1] == 32 && sofar.isEmpty)
        }
        // "(I Can't) Sleep (11:33)" closes its first bracket long before the end.
        return c == 40 && l.bytes.firstIndex(of: 41) == l.bytes.count - 1
    }

    /// "Track 29  3:01": nothing but a length behind the number.
    private static func isNameWithTime(_ b: Bytes, _ end: Int) -> Bool {
        let figure = trimmed(b[end...], " ([-*^").prefix { $0 != 32 }
        return b[0].isLetter && figure.contains(58) && figure.first?.isDigit == true
    }

    /// Set-list line with its own position: title, position, and the file name if one was written.
    private static func numberedTrack(_ l: Line, _ stems: Set<String> = [], next: Int? = nil) -> (String, TrackCode, String?)? {
        var b = l.bytes
        guard b.count > 1 else { return nil }
        // "Set 1 - 8:00 PM" and "Set 1: 72:30" are no eighth and no 72nd song.
        if b[0].isLetter, b.contains(where: \.isDigit), let m = marks(l), m.rest.isEmpty, case .set = m.marks[0] { return nil }
        if bulletBytes.contains(b[0]), b.count > 2, b[1] == 32 { b = Bytes(b[2...]) }
        let word = b.firstIndex(of: 32) ?? b.count
        if !stems.isEmpty, word < b.count, marks(l) == nil {
            for m in [" = ", ": ", " - ", " -> ", " > "] { if let i = find(m, in: b), i > word, i < 60, case let name = string(b[..<i]), stems.contains(name.lowercased()), b[i...].contains(where: \.isLetter), splitSongs(string(b[(i + m.utf8.count)...])).count < 3 {
                var c = FileNames.parse([name]).first?.code ?? TrackCode(track: 1)
                c.explicit = true
                return (string(trimmed(b[(i + m.utf8.count)...])), c, name)
            } }
        }
        // The first word is the name of one of the files here.
        if word < b.count, !stems.isEmpty {
            let token = trim(string(b[..<word]), ".:)-"), name = stem(token).0
            if stems.contains(name.lowercased()), name.utf8.contains(where: \.isLetter) || name.utf8.count > 3 {
                var c = FileNames.parse([name]).first?.code ?? TrackCode(track: 1)
                c.explicit = true
                return (string(trimmed(b[word...], "-=:")), c, name)
            }
        }
        // "gd77-05-08d1t01.shn  Minglewood Blues"
        if word > 5, let dot = b[..<word].lastIndex(of: 46), ["shn", "flac", "wav", "mp3", "m4a"].contains(string(b[(dot + 1)..<word].map(\.lower))) {
            let name = string(b[..<dot])
            guard let code = FileNames.parse([name]).first?.code, word < b.count else { return nil }
            var c = code; c.explicit = true
            let rest = string(trimmed(b[word...], "-=:"))
            return rest.utf8.contains(where: \.isLetter) ? (rest, c, string(b[..<word])) : nil
        }
        // "gd77-05-08d1t01 - Minglewood Blues"
        if b[0].isLetter, word > 8, word < b.count, let f = FileNames.parse([string(b[..<word])]).first, f.date != nil, let code = f.code {
            var c = code; c.explicit = true
            return (string(trimmed(b[word...], "-=:")), c, string(b[..<word]))
        }
        guard let c = TrackCode.parse(b[...]), c.end < b.count else { return nil }
        let timed = b.lastIndex(of: 58).flatMap { k in b[..<k].lastIndex { !$0.isDigit } }
        if !c.explicit, c.track != next, let d = DateScanner.scan(Bytes(b[..<(timed ?? b.count)]), ranges: false).first, d.range.lowerBound == 0, d.isComplete { return nil }
        let rest = Bytes(b[c.end...])
        guard rest.contains(where: \.isWord) else { return nil }
        // "Track 29  3:01" is a song by that name, or tells nothing.
        if isNameWithTime(b, c.end) { return nil }
        let w = foldKey(string(rest)).split(separator: " ")
        // "02 Disc Jockey Blues"
        let named = w.count > 1 && rest.first(where: \.isWord)?.isUpper == true && !w[1].utf8.allSatisfy(\.isDigit) && w[1] != "set"
        if let u = w.first, !(named && ["disc", "cd", "hours", "songs", "tracks"].contains(u) && (b[0] == 48 || c.firm || u == "disc" || u == "cd")), ["bit", "khz", "hz", "kbps", "tracks", "discs", "cds", "cdrs", "minutes", "mins", "min", "th", "gb", "mb", "db", "songs", "channel", "ch", "hours", "sets", "disc", "cd"].contains(u) && !(c.firm && w.count > 1 && rest.first(where: \.isWord)?.isUpper == true) || (!c.firm && foldKey(string(rest.prefix { $0 != 40 })).split(separator: " ").count > 10) { return nil }
        return (string(rest), c, nil)
    }

    /// Splits "A, B > C -> D" at commas and segues outside brackets, leaving ">" on the song it follows.
    static func splitSongs(_ s: String) -> [String] { if let p = barred(s) { return p.flatMap { cut($0, commas: false, segues: true) } }; return cut(slashes(s), commas: true, segues: true) }
    static func splitCommas(_ s: String) -> [String] { if let p = barred(s) { return p }; if splitOn("; ", s).count > 2 { return splitOn(";", s).map { trim($0) }.filter { $0.utf8.contains(where: \.isWord) } }; return cut(slashes(s), commas: true, segues: false) }

    /// "River's Rising / Hot Corn, Cold Corn / Better": where strokes part the songs, a comma is part of a title.
    private static func barred(_ s: String) -> [String]? {
        guard s.utf8.contains(47), s.utf8.contains(44) else { return nil }
        let p = splitOn(" / ", s).map { trim($0, ",") }.filter { !$0.isEmpty }
        return p.count >= 3 && s.utf8.filter { $0 == 44 }.count < p.count ? p : nil
    }

    /// "Speak // Smoothie Song // Reasons Why" and "Lover Man / Fire / Red House" when nothing else parts the songs
    private static func slashes(_ s: String) -> String {
        guard s.utf8.contains(47) || s.utf8.contains(124) || s.utf8.contains(45) else { return s }
        for m in [" // ", " | ", " / "] {
            // A double slash among single ones only marks the tape's turn.
            let p = splitOn(m, m == " / " ? splitOn(" // ", s).joined(separator: " / ") : s)
            if m == " // ", find(" / ", in: Bytes(s.utf8)) != nil { continue }
            if p.count >= (m == " / " && !p.allSatisfy({ $0.utf8.first?.isUpper == true }) ? 4 : 3), m != " / " || (!s.utf8.contains(44) && !s.utf8.contains(62)) { return p.joined(separator: ", ") }
        }
        // "A - B - C" and "A/B/C/D/E" when nothing else parts them
        guard !s.utf8.contains(44), !s.utf8.contains(62), !s.utf8.contains(59) else { return s }
        for (m, least) in [(" - ", 3), ("/", 5)] {
            let p = splitOn(m, s).map { trim($0) }
            if p.count >= least, p.allSatisfy({ let b = Bytes($0.utf8); return b.count > 1 && b.contains(where: \.isLetter) && b.first(where: \.isLetter)?.isUpper == true }) { return p.joined(separator: ", ") }
        }
        return s
    }

    private static func cut(_ s: String, commas: Bool, segues: Bool) -> [String] {
        let b = Bytes(tidy(s).utf8)
        var out: [String] = [], cur = Bytes(), depth = 0, i = 0
        func flush() { let t = trim(string(cur), ",;"); if t.utf8.contains(where: \.isWord) { out.append(t) }; cur.removeAll() }
        while i < b.count {
            let c = b[i]
            if c == 40 || c == 91 { depth += 1 } else if c == 41 || c == 93 { depth = max(0, depth - 1) }
            if depth == 0, commas, c == 44 || c == 59 {
                // "10,000" and "Crosby, Stills" can't be told apart; numbers can.
                let next = string(b[(i + 1)..<min(b.count, i + 9)].map(\.lower))
                let sameTitle = c == 44 && (i + 1 < b.count && b[i + 1].isDigit && i > 0 && b[i - 1].isDigit || next.hasPrefix(" pt. ") || next.hasPrefix(" pt ") || next.hasPrefix(" part ") && !next.hasPrefix(" part o") || next.hasPrefix(" vol. "))
                if !sameTitle { flush(); i += 1; continue }
            }
            if depth == 0, segues, c == 62 || (c == 45 && i + 1 < b.count && b[i + 1] == 62) {
                var j = i
                while j < b.count, b[j] == 62 || b[j] == 45 { j += 1 }
                cur.append(contentsOf: [32, 62]); flush(); i = j
                // A mark can trail the arrow: "Dark Star >*", "Dark Star ->[1] [8:39]"
                let tail = b[i...].drop { $0 == 32 }
                if let c = tail.first, c == 91 || c == 40 || c == 42 || c == 94, !tail.contains(where: \.isLetter) { if let l = out.popLast() { cur = Bytes(l.utf8) + tail }; break }
                continue
            }
            cur.append(c); i += 1
        }
        flush()
        return out
    }

    // MARK: Source

    private static func sourceInfo(_ lines: [Line], _ out: inout ShowText) {
        var votes: [SourceKind: Int] = [:]
        for l in lines.prefix(1500) where !l.blank {
            let w = l.key.split(separator: " ").map(String.init)
            if out.source.shnid == nil, let at = w.firstIndex(where: { $0 == "shnid" || $0 == "shnid#" }), at + 1 < w.count, w[at + 1].utf8.allSatisfy(\.isDigit) { out.source.shnid = w[at + 1] }
            let colon = l.bytes.firstIndex(of: 58)
            let k = colon.map { foldKey(string(l.bytes[..<$0])) } ?? ""
            let v = colon.map { string(trimmed(l.bytes[($0 + 1)...])) } ?? ""
            if out.source.taper == nil {
                if ["taper", "taped by", "recorded by", "recording by", "tapers"].contains(k), !v.isEmpty { out.source.taper = v }
                else if k.isEmpty, l.key.hasPrefix("taped by ") || l.key.hasPrefix("recorded by "), w.count < 9 { out.source.taper = trim(string(l.bytes[(l.key.hasPrefix("taped") ? 9 : 12)...]), ".:") }
            }
            if out.source.lineage == nil, k == "lineage" || k == "transfer" || k == "source" || k == "conversion", v.utf8.contains(62) { out.source.lineage = v }
            let weight = k.hasPrefix("source") || k == "lineage" || k == "recording" ? 5 : 1
            if w.count < 40 { for t in w { if let s = NameParser.sourceKind(t), s != .unknown, t != "board", t != "radio", t != "stream", t != "tv", t != "dicks", t != "official" || weight == 5 { votes[s, default: 0] += weight } } }
        }
        if out.source.kind == .unknown {
            if votes[.matrix] != nil { out.source.kind = .matrix }
            else if let best = votes.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key.rawValue < $1.key.rawValue) }) { out.source.kind = best.key }
        }
    }
}
