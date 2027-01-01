/// One text about several shows, cut into a page for each: "4/18 …" over the folder "0418", "n2 = …" over "n2 Chattanooga", "JD = …" over "JD1.wav".
enum Pages {
    struct Part { var page: String; var files: Range<Int>?; var side: Int?; var showOfDay: String?; var songs = 0; var date: ShowDate?; var start: Int? }

    private static let folderTalk: Set<String> = ["folder", "folders", "files", "file", "names", "dir", "directory"]

    /// What a folder may be called at the front of a line.
    static func keys(_ folder: String) -> (words: [String], day: (Int, Int)?) {
        let k = foldKey(folder), w = k.split(separator: " ").map(String.init)
        var out: [String] = []
        if k.utf8.count > 1, k.utf8.count < 60 { out.append(k) }
        if let f = w.first, w.count > 1, f.utf8.count < 6, f.utf8.contains(where: \.isDigit), f.utf8.contains(where: \.isLetter) { out.append(f) }
        var day: (Int, Int)?
        if let d = DateScanner.scan(folder).first, !d.isComplete, d.monthDay.count == 1 { day = d.monthDay[0] }
        else if folder.utf8.count == 4, let n = Int(folder), (1...12).contains(n / 100), (1...31).contains(n % 100) { day = (n / 100, n % 100) }
        return (out, day)
    }

    /// A page for every folder the text has an entry for; fewer than two entries and it isn't that kind of text.
    static func cut(_ text: String, _ folders: [String]) -> [String?] {
        let none = [String?](repeating: nil, count: folders.count)
        guard folders.count > 1, folders.count < 400, text.utf8.count < 200_000 else { return none }
        let lines = splitLines(text).prefix(3000).map { trim($0) }, folded = lines.map { foldKey($0) }
        let days = lines.map { l -> DateHit? in
            guard l.utf8.count < 200, l.utf8.prefix(12).contains(where: \.isDigit), let h = DateScanner.scan(Bytes(l.utf8.prefix(24))).first, !h.isComplete, !h.monthDay.isEmpty, h.range.lowerBound < 6 else { return nil }
            return h
        }
        var starts: [Int?] = [], used = Set<Int>()
        for f in folders {
            let k = keys(f)
            var at = folded.firstIndex { l in k.words.contains { !l.isEmpty && (l == $0 || l.hasPrefix($0 + " ")) } }
            // A sentence that begins with the band's name is no entry.
            if let a = at, lines[a].utf8.count > 160 || folded[a] == foldKey(folders[0]) && a == 0 && folders.count > 1 && !lines[a].utf8.contains(61) { at = nil }
            if at == nil, let d = k.day { at = days.firstIndex { h in h?.monthDay.contains { $0 == d } ?? false } }
            if let a = at, !used.insert(a).inserted { return none }
            starts.append(at)
        }
        let marks = starts.compactMap { $0 }.sorted()
        guard marks.count > 1, let top = marks.first else { return none }
        let single = zip(marks, marks.dropFirst()).contains { $1 == $0 + 1 }
        let head = lines[..<top].filter { !$0.isEmpty && folderTalk.isDisjoint(with: words($0)) }.prefix(6)
        let year = onlyYear(head.joined(separator: " "))
        var out: [String?] = []
        for (n, s) in starts.enumerated() {
            guard let s else { out.append(nil); continue }
            var end = s + 1
            if !single { while end < lines.count, !marks.contains(end), days[end] == nil { end += 1 } }
            var first = lines[s]
            let k = keys(folders[n])
            if let w = k.words.first(where: { folded[s] == $0 || folded[s].hasPrefix($0 + " ") }) { first = dropWords(first, w.split(separator: " ").count) }
            out.append(page(Array(head), [first] + lines[(s + 1)..<end], year))
        }
        return out
    }

    /// Files called "JD1", "LRB2", "SCENE3" under a page with a section for each label.
    static func cut(_ text: String, labels: [String]) -> [String?] {
        let none = [String?](repeating: nil, count: labels.count), keys = labels.map { foldKey($0) }
        guard labels.count > 1, labels.count < 20, keys.allSatisfy({ $0.utf8.count > 1 && $0.utf8.count < 16 }), text.utf8.count < 200_000 else { return none }
        let lines = splitLines(text).prefix(3000).map { trim($0) }
        func owner(_ l: String) -> (Int, Bool)? {
            guard let f = l.split(whereSeparator: { $0 == " " || $0 == "=" || $0 == ":" || $0 == "." || $0 == "-" || $0 == "_" || $0 == "\t" }).first.map(String.init) else { return nil }
            let k = foldKey(f)
            if let i = keys.firstIndex(of: k) { return (i, true) }
            let bare = String(k.prefix { !$0.isNumber })
            return bare != k && !bare.isEmpty ? keys.firstIndex(of: trim(bare)).map { ($0, false) } : nil
        }
        var starts = [Int?](repeating: nil, count: labels.count), named = Set<Int>()
        for (n, l) in lines.enumerated() where !l.isEmpty && l.utf8.count < 300 {
            guard let (i, name) = owner(l), starts[i] == nil else { continue }
            var a = n
            if name { named.insert(i) } else { while a > 0, n - a < 4, !lines[a - 1].isEmpty, owner(lines[a - 1]) == nil { a -= 1 } }
            starts[i] = a
        }
        let marks = starts.compactMap { $0 }.sorted()
        guard marks.count == labels.count, Set(marks).count == marks.count, let top = marks.first else { return none }
        let head = lines[..<top].filter { !$0.isEmpty }.prefix(6), year = onlyYear(head.joined(separator: " "))
        return starts.enumerated().map { i, s in
            let s = s!, end = marks.first { $0 > s } ?? lines.count
            var body = Array(lines[s..<end])
            if named.contains(i) { body[0] = dropWords(body[0], 1) }
            // "SD1 HOLD ON IM COMIN": the label goes, its number stays.
            body = body.map { l in
                guard let (k, name) = owner(l), k == i, !name else { return l }
                return trim(string(Bytes(l.utf8).dropFirst(labels[i].utf8.count)), " _-")
            }
            // "1 Sorry County Blues, 2 Am I a Fool, …" stays as it is; the band stands on a line of its own.
            return page([], [body[0]] + head + [""] + body.dropFirst(), year)
        }
    }

    /// "SHARK WEEK (files 01-06) …" over "MUNICIPAL WASTE (files 07-14): …"
    static func ranges(_ text: String, files: Int) -> [Part] {
        guard files > 3, text.utf8.count < 100_000 else { return [] }
        let lines = splitLines(text).prefix(1000).map { trim($0) }
        var found: [(at: Int, name: String, rest: String, files: Range<Int>)] = []
        for (n, l) in lines.enumerated() where l.utf8.count < 400 && l.utf8.contains(45) {
            let b = Bytes(l.utf8), low = b.map(\.lower)
            for w in ["files ", "file ", "tracks ", "trks ", "tks "] {
                guard let i = find(w, in: low), i > 2 else { continue }
                var j = i + w.utf8.count, a = 0, z = 0
                while j < b.count, b[j].isDigit, a < 1000 { a = a * 10 + Int(b[j] - 48); j += 1 }
                while j < b.count, b[j] == 32 || b[j] == 45 { j += 1 }
                while j < b.count, b[j].isDigit, z < 1000 { z = z * 10 + Int(b[j] - 48); j += 1 }
                guard a > 0, z >= a, z <= files else { break }
                let name = trim(string(b[..<i]), " -:([=,"), w = Set(words(name))
                guard name.utf8.contains(where: \.isLetter), name.utf8.count < 60, w.isDisjoint(with: ["set", "disc", "cd", "side", "encore", "tape", "reel", "on", "from", "first", "second", "source", "all", "filler", "note"]) else { break }
                found.append((n, name, trim(string(b[j...]), " )]:-,"), (a - 1)..<z)); break
            }
        }
        guard found.count > 1, let top = found.first, top.files.lowerBound == 0, found.last!.files.upperBound == files, zip(found, found.dropFirst()).allSatisfy({ $0.files.upperBound == $1.files.lowerBound }),
              Set(found.map { foldKey($0.name) }).count == found.count else { return [] }
        let head = Array(lines[..<top.at].filter { !$0.isEmpty }.prefix(6))
        return found.enumerated().map { k, f in
            let next = k + 1 < found.count ? found[k + 1].at : lines.count
            var songs = f.rest
            for l in lines[(f.at + 1)..<next] { if l.isEmpty || !songs.hasSuffix(",") { break }; songs += " " + l }
            let list = splitOn(",", songs).map { trim($0) }.filter { !$0.isEmpty }
            let body = list.count == f.files.count ? [""] + list.enumerated().map { "\($0 + 1). \($1)" } : []
            return Part(page: ([f.name] + head + body).joined(separator: "\n"), files: f.files)
        }
    }

    /// "side A = X    side B = THE BLASTERS   both 9.1.83 Olympic Auditorium, Los Angeles", then "A1 …", "B1 …"
    static func sides(_ text: String) -> [Part] {
        guard text.utf8.count < 100_000 else { return [] }
        if let two = twoSides(text) { return two }
        let lines = splitLines(text).prefix(500).map { trim($0) }
        for (n, l) in lines.prefix(12).enumerated() {
            let b = Bytes(l.utf8), low = b.map(\.lower)
            guard b.count < 300, let i = find("side a", in: low), let j = find("side b", in: low), i < j else { continue }
            func name(_ from: Int, _ to: Int) -> (String, String)? {
                let raw = string(b[from..<to]), s = trim(raw, " =:-")
                guard s != trim(raw) else { return nil }
                let p = splitOn("  ", s).map { trim($0) }.filter { !$0.isEmpty }
                return p.first.map { ($0, p.dropFirst().joined(separator: ", ")) }
            }
            guard let x = name(i + 6, j), let y = name(j + 6, b.count), foldKey(x.0) != foldKey(y.0), x.0.utf8.count < 60, y.0.utf8.count < 60 else { continue }
            var shared = trim([x.1, y.1].filter { !$0.isEmpty }.joined(separator: ", "))
            for w in ["both ", "same day ", "all "] where shared.lowercased().hasPrefix(w) { shared = trim(String(shared.dropFirst(w.count))) }
            let head = lines[..<n].filter { !$0.isEmpty }
            return [x.0, y.0].enumerated().map { k, band in
                let mark: UInt8 = k == 0 ? 97 : 98
                let songs = lines[(n + 1)...].compactMap { l -> String? in let u = Bytes(l.utf8); return u.count > 3 && u[0].lower == mark && u[1].isDigit ? string(u[1...]) : nil }
                return Part(page: ([band] + [shared] + head + [""] + songs).joined(separator: "\n"), side: k + 1)
            }
        }
        return []
    }

    /// "Side A:  AFGHAN WHIGS   Sudsy Malone's   2/22/92" over "Side B:  BREEDERS   Newport Music Hall   6-11-92", with the songs below in two columns or under each line
    private static func twoSides(_ text: String) -> [Part]? {
        let raw = splitLines(text).prefix(300).map { splitOn("\t", $0).joined(separator: "    ") }, low = raw.map { trim($0).lowercased() }
        func told(_ side: String) -> Int? { low.firstIndex { l in l.hasPrefix(side) && DateScanner.scan(l).contains(where: \.isComplete) && !l.contains(side == "side a" ? "side b" : "side a") } }
        guard let a = told("side a"), let b = told("side b"), a < b, case let x = DateScanner.scan(raw[a]).first(where: \.isComplete)!, case let y = DateScanner.scan(raw[b]).first(where: \.isComplete)! else { return nil }
        // "a1 …", "b1 …" is read below.
        if low.contains(where: { l in let u = Bytes(l.utf8.prefix(3)); return u.count == 3 && (u[0] == 97 || u[0] == 98) && u[1].isDigit }) { return nil }
        func head(_ i: Int) -> [String] { splitOn("  ", trim(String(trim(raw[i]).dropFirst(6)), " =:-")).map { trim($0) }.filter { !$0.isEmpty } }
        guard let one = head(a).first, let two = head(b).first, foldKey(one) != foldKey(two), !Set(x.dates).contains(y.dates[0]) || words(one).first != words(two).first else { return nil }
        var songs: [[String]] = [[], []]
        if let c = low.firstIndex(where: { $0.hasPrefix("side a") && $0.contains("side b") }), let at = find("side b", in: Bytes(raw[c].utf8).map(\.lower)) {
            for l in raw[(c + 1)...] {
                let u = Bytes(l.utf8)
                if trim(l).isEmpty { if songs[0].isEmpty { continue }; break }
                songs[0].append(trim(string(u.prefix(at)))); if u.count > at { songs[1].append(trim(string(u[at...]))) }
            }
        } else if b > a + 1 { songs = [Array(raw[(a + 1)..<b]), Array(raw[(b + 1)...])] }
        return [a, b].enumerated().map { k, i in Part(page: (head(i) + [""] + songs[k].filter { !$0.isEmpty }).joined(separator: "\n"), side: k + 1) }
    }

    /// "Tape 1: Grateful Dead, Red Rocks 7/8/78" with "a: …" and "b: …" below: a page for each number asked for, nil where the list has none
    static func tapes(_ text: String, _ numbers: [Int]) -> [String?] {
        let none = [String?](repeating: nil, count: numbers.count)
        guard text.utf8.count < 200_000 else { return none }
        func entry(_ l: String) -> (Int, String)? {
            let w = splitOn(" ", trim(l)).filter { !$0.isEmpty }
            guard w.count > 2, ["tape", "reel", "cassette", "cd", "disc", "disk", "md", "dat", "cdr", "cd-r", "dvd", "no.", "#"].contains(w[0].lowercased()), case let d = w[1].prefix(while: \.isNumber), let n = Int(d), n < 10_000, w[1].dropFirst(d.count).allSatisfy({ ":.)-=".contains($0) }) else { return nil }
            return (n, trim(w[2...].joined(separator: " "), " -:="))
        }
        var pages: [Int: [String]] = [:], at: Int?
        for l in splitLines(text).prefix(5000) {
            if let (n, rest) = entry(l) { guard pages[n] == nil else { return none }; at = n; pages[n] = [rest, ""]; continue }
            guard let n = at, !trim(l).isEmpty else { continue }
            let t = trim(l), b = Bytes(t.utf8)
            // "a: Bertha, Good Lovin', Dire Wolf"
            if b.count > 4, b[0].lower >= 97, b[0].lower <= 98, b[1] == 58 || b[1] == 41 || b[1] == 61 {
                pages[n]! += ["Side \(b[0].lower == 97 ? "A" : "B")"] + splitOn(",", string(b[2...])).map { trim($0) }.reduce(into: []) { out, s in if s.first?.isLowercase == true, let p = out.popLast() { out.append(p + ", " + s) } else { out.append(s) } }
            } else { pages[n]!.append(t) }
        }
        let out = numbers.map { pages[$0]?.joined(separator: "\n") }
        return out.count(where: { $0 != nil }) > 1 && out.count(where: { $0 != nil }) * 2 > out.count ? out : none
    }

    private static let early: Set<String> = ["early", "early show", "first show", "1st show", "matinee", "afternoon show", "afternoon"]
    private static let late: Set<String> = ["late", "late show", "second show", "2nd show", "evening show", "evening"]

    /// "E = 8 pm show" and "L = 11 pm show"
    static func explainsLetters(_ text: String) -> Bool {
        guard text.utf8.count < 20_000 else { return false }
        let heads = splitLines(text).prefix(200).map { words($0).prefix(5) }.filter { $0.contains("show") || $0.contains("set") || $0.contains("early") || $0.contains("late") }.compactMap(\.first)
        return heads.contains("e") && heads.contains("l")
    }

    /// "Set 1 - 2:00 PM" and "Set 2 (starts 9:30 pm)": the headings that say when a set began, in minutes of that day, in the order of the page.
    static func starts(_ text: String) -> [(line: Int, at: Int)] {
        guard text.utf8.count < 100_000 else { return [] }
        var out: [(line: Int, at: Int)] = []
        for (i, l) in splitLines(text).prefix(500).enumerated() {
            let w = words(l)
            guard w.count > 1, w.count < 12, w.contains(where: ["set", "show", "session", "performance", "matinee"].contains), !w.contains(where: notStarts.contains), let t = clock(Bytes(l.utf8)) else { continue }
            out.append((i, t))
        }
        // "1:15 am" comes after "9 pm".
        for k in out.indices.dropFirst() where out[k].at < 360 && out[k - 1].at > 720 { out[k].at += 1440 }
        return out
    }
    private static let notStarts: Set<String> = ["doors", "door", "soundcheck", "check", "interview", "opener", "opening", "support", "ends", "ended", "curfew", "both", "sets", "shows", "posted", "sent", "sunset"]

    /// "(starts 9:30 pm)", "8:00 PM - 9:05 PM": nothing but when it was.
    static func isJustClock(_ s: String) -> Bool {
        s.utf8.count < 40 && words(s).allSatisfy { $0.utf8.allSatisfy { $0.isDigit } || ["am", "pm", "a", "p", "m", "h", "hrs", "uhr", "start", "starts", "started", "starting", "at", "to", "til", "till", "until", "ca", "approx", "about", "time"].contains($0) || $0.utf8.first!.isDigit && ($0.hasSuffix("pm") || $0.hasSuffix("am")) } && clock(Bytes(s.utf8)) != nil
    }

    /// The first time of day in a line: "2 PM", "9.30pm", "21:00 h", "at 14:30". "Set 1: 72:30" and "Set 2 (58:12)" are lengths.
    private static func clock(_ b: Bytes) -> Int? {
        var i = 0
        while i < b.count {
            guard b[i].isDigit, i == 0 || !b[i - 1].isWord else { i += 1; continue }
            var e = i, hour = 0
            while e < b.count, b[e].isDigit, e - i < 3 { hour = hour * 10 + Int(b[e] - 48); e += 1 }
            var minute: Int?
            if e + 2 < b.count, b[e] == 58 || b[e] == 46, b[e + 1].isDigit, b[e + 2].isDigit, e + 3 == b.count || !b[e + 3].isDigit { minute = Int(b[e + 1] - 48) * 10 + Int(b[e + 2] - 48); e += 3 }
            let after = b[e...].drop { $0 == 32 }.prefix(4).map(\.lower).filter { $0 != 46 }, before = words(string(Bytes(b[..<i]))).last
            if hour < 25, minute ?? 0 < 60 {
                if (1...12).contains(hour), after.count > 1, after[0] == 97 || after[0] == 112, after[1] == 109, after.count < 3 || !after[2].isLetter { return (hour % 12 + (after[0] == 112 ? 12 : 0)) * 60 + (minute ?? 0) }
                if let minute, hour > 11, after.first == 104 && (after.count < 2 || !after[1].isLetter) || after.starts(with: [117, 104, 114]) || ["at", "start", "starts", "started", "starting"].contains(before) { return hour * 60 + minute }
            }
            i = max(e, i + 1)
        }
        return nil
    }

    /// "EARLY" and "LATE" standing over their own songs
    static func twoShows(_ text: String) -> [Part] {
        guard text.utf8.count < 100_000 else { return [] }
        let lines = splitLines(text).prefix(500).map { trim($0) }, keys = lines.map { foldKey($0) }
        var a = keys.indices.filter { early.contains(keys[$0]) }, z = keys.indices.filter { late.contains(keys[$0]) }, from: Int?, to: Int?
        if a.isEmpty || z.isEmpty, case let t = starts(text), t.count == 2 { a = [t[0].line]; z = [t[1].line]; from = t[0].at; to = t[1].at }
        guard a.count == 1, z.count == 1, a[0] < z[0], a[0] > 0 else { return [] }
        let head = lines[..<a[0]]
        func songs(_ r: Range<Int>) -> [String] {
            var k = 0
            return lines[r].map { l in
                // Numbers that run on from the early show begin again.
                let d = l.prefix { $0.isNumber }
                guard !d.isEmpty, d.count < 3, l.dropFirst(d.count).first.map({ ". )-".contains($0) }) ?? false else { return l }
                k += 1; return "\(k)" + l.dropFirst(d.count)
            }
        }
        return [Part(page: (head + [""] + songs((a[0] + 1)..<z[0])).joined(separator: "\n"), showOfDay: "early", start: from), Part(page: (head + [""] + songs((z[0] + 1)..<lines.count)).joined(separator: "\n"), showOfDay: "late", start: to)]
    }

    /// A page with a dated heading over every night's songs: one part each, its songs numbered, so that the files can be dealt out in order.
    /// "7/6/82 On Broadway, San Francisco" and "2/18/83 Schlachthof, Bremen" on one page: each night's lines go to its files.
    static func cut(_ text: String, days: [[ShowDate]]) -> [String?] {
        let none = [String?](repeating: nil, count: days.count)
        guard days.count > 1, days.count < 200, text.utf8.count < 100_000 else { return none }
        let lines = splitLines(text).prefix(3000).map { trim($0) }
        var marks = lines.enumerated().compactMap { i, l -> (at: Int, dates: [ShowDate])? in
            guard let h = DateScanner.scan(Bytes(l.utf8.prefix(60))).first(where: \.isComplete), h.range.lowerBound < 12 else { return nil }
            return (i, h.dates)
        }
        // "10/23 metro, chicago il" and "11/8 irving plaza nyc" on a page about one year
        if marks.count < 2, let year = days.first?.first?.year, days.allSatisfy({ $0.contains { $0.year == year } }) {
            marks = lines.enumerated().compactMap { i, l in
                guard let h = DateScanner.scan(Bytes(l.utf8.prefix(60))).first, h.range.lowerBound < 3, !h.isComplete, !h.monthDay.isEmpty else { return nil }
                return (i, h.monthDay.compactMap { DateScanner.make(year, $0.0, $0.1) })
            }
        }
        guard marks.count > 1 else { return none }
        let head = lines[..<marks[0].at].joined(separator: "\n")
        let out = days.map { d -> String? in
            // A page may give one night twice, early and late.
            let hit = marks.indices.filter { !Set(marks[$0].dates).isDisjoint(with: d) }
            guard hit.count == 1, let n = hit.first else { return nil }
            return head + "\n" + lines[marks[n].at..<(n + 1 < marks.count ? marks[n + 1].at : lines.count)].joined(separator: "\n")
        }
        return out.count(where: { $0 != nil }) * 2 > out.count && Set(out.compactMap { $0 }).count == out.count(where: { $0 != nil }) ? out : none
    }

    /// A log with a paragraph for each file, found by the name on the paragraph's first line.
    static func cut(_ text: String, names: [String]) -> [String?] {
        let none = [String?](repeating: nil, count: names.count)
        guard names.count > 1, names.count < 200, names.allSatisfy({ $0.utf8.count > 3 }), Set(names).count == names.count, text.utf8.count < 100_000 else { return none }
        var blocks: [[String]] = [[]]
        for l in splitLines(text).prefix(3000) { if trim(l).isEmpty { if !blocks[blocks.count - 1].isEmpty { blocks.append([]) } } else { blocks[blocks.count - 1].append(l) } }
        let first = blocks.map { " " + foldKey($0.first ?? "") + " " }
        let own = names.map { n in first.indices.filter { first[$0].contains(" " + n + " ") } }
        guard let top = own.compactMap(\.first).min() else { return none }
        let head = blocks[..<top].flatMap { $0 }.joined(separator: "\n")
        return own.map { $0.count == 1 ? ([blocks[$0[0]][0]] + [head] + blocks[$0[0]].dropFirst()).joined(separator: "\n") : nil }
    }

    /// "n1 = 11/20/98, n2 = 11/21/98" beside a folder called "Hampton 98 n2"
    static func night(_ text: String, _ folder: String) -> DateHit? {
        func number(_ w: ArraySlice<String>) -> Int? {
            guard let a = w.first else { return nil }
            if a.utf8.count == 2, a.hasPrefix("n"), let n = Int(a.dropFirst()) { return n }
            guard ["night", "nite", "day"].contains(a), let b = w.dropFirst().first else { return nil }
            return Int(b) ?? ["one": 1, "two": 2, "three": 3, "four": 4][b]
        }
        let f = words(folder)
        guard let mine = f.indices.lazy.compactMap({ number(f[$0...]) }).first, text.utf8.count < 50_000 else { return nil }
        var found: [Int: DateHit] = [:]
        for l in splitLines(text).prefix(200) { for bit in splitOn(",", l).flatMap({ splitOn(";", $0) }) {
            let two = splitOn("=", bit).count == 2 ? splitOn("=", bit) : splitOn(":", bit)
            if two.count == 2, let n = number(words(two[0])[...]), let h = DateScanner.scan(tidy(two[1])).first(where: \.isComplete), h.range.lowerBound < 12, found[n] == nil { found[n] = h }
        } }
        return found.count > 1 ? found[mine] : nil
    }

    /// "% first time played since 2/18/06"
    private static func isFootnote(_ l: String) -> Bool {
        guard let c = l.utf8.first else { return true }
        if "%^#$&@+~!".utf8.contains(c), l.utf8.dropFirst().first == 32 { return true }
        let k = " " + foldKey(l) + " "
        return [" since ", " first time ", " last played ", " last time ", " debut ", " tease ", " teases ", " bustout "].contains { k.contains($0) }
    }

    static func nights(_ text: String) -> [Part] {
        guard text.utf8.count < 100_000 else { return [] }
        let lines = splitLines(text).prefix(500).map { trim($0) }
        var marks: [(at: Int, date: ShowDate, rest: String)] = []
        let whole = lines.enumerated().compactMap { i, l -> (at: Int, date: ShowDate, rest: String)? in
            guard l.utf8.count < 140, l.utf8.count(where: \.isDigit) > 2, l.first?.isLowercase != true || l.utf8.contains(where: \.isDigit), !isFootnote(l) else { return nil }
            let h = DateScanner.scan(l).filter(\.isComplete)
            return h.count == 1 && h[0].dates.count == 1 && !h[0].isRange && h[0].lastDay == nil ? (i, h[0].dates[0], "") : nil
        }
        var head: [String] = []
        if Set(whole.map(\.date)).count > 1, Set(whole.map(\.date)).count == whole.count {
            marks = whole; head = Array(lines[..<whole[0].at])
        } else if let t = lines.firstIndex(where: { !DateScanner.scan($0).filter(\.isComplete).isEmpty }), let hit = DateScanner.scan(lines[t]).first(where: \.isComplete), let first = hit.dates.first {
            // "MARCH 15 & 16 1985" on top, then "15th: …" and "16th: …"
            for i in lines.indices.dropFirst(t + 1) {
                let l = lines[i], d = l.prefix { $0.isNumber }
                guard (1...2).contains(d.count), let day = Int(d), day <= DateScanner.daysIn(first.month ?? 1, first.year) else { continue }
                let r = l.dropFirst(d.count).lowercased()
                guard let suffix = ["st", "nd", "rd", "th"].first(where: r.hasPrefix), let c = r.dropFirst(suffix.count).first, ":-–=".contains(c) else { continue }
                marks.append((i, ShowDate(first.year, first.month ?? 1, day), trim(String(l.dropFirst(d.count + 3)), " :-–=")))
            }
            guard marks.count > 1, Set(marks.map(\.date)).count == marks.count, marks[0].date == first else { return [] }
            var b = Bytes(lines[t].utf8); b.removeSubrange(hit.range)
            // What is left of the range the dates stood in belongs to nobody.
            head = Array(lines[..<t]) + [splitOn(",", string(b)).map { trim($0, " &-–") }.filter { p in p.utf8.contains { $0.isLetter || $0 > 127 } && !words(p).allSatisfy { DateScanner.monthNumber($0) != nil || Int($0) != nil } }.joined(separator: ", ")]
        }
        guard (2...12).contains(marks.count) else { return [] }
        return marks.enumerated().map { n, m in
            let end = n + 1 < marks.count ? marks[n + 1].at : lines.count
            var body = m.rest.isEmpty ? Array(lines[(m.at + 1)..<end].drop(while: \.isEmpty).prefix { !$0.isEmpty }) : [m.rest]
            if body.count == 1 { let s = body[0].contains(" / ") ? " / " : ", "; let p = splitOn(s, body[0]); if p.count > 2 { body = p } }
            // "f1 …, f2 …": what counts up along the list is no part of the names; the 40 of "40 Acres" is.
            let marks = body.map { l -> (Int, Int)? in
                let a = l.prefix { $0.isLetter }, d = l.dropFirst(a.count).prefix { $0.isNumber }
                guard a.count < 3, let n = Int(d), n < 400, let c = l.dropFirst(a.count + d.count).first, ". )-:=".contains(c) else { return nil }
                return (n, a.count + d.count)
            }
            let counts = body.count > 1 && zip(marks, marks.dropFirst()).allSatisfy { a, b in a != nil && b != nil && b!.0 == a!.0 + 1 }
            let songs = body.enumerated().map { i, l in "\(i + 1). " + (counts ? trim(String(l.dropFirst(marks[i]!.1)), " .)-:=") : trim(l)) }
            let title = m.rest.isEmpty ? [lines[m.at]] : [m.date.text]
            // Another band's name may stand over its night's line.
            let above = n == 0 || !m.rest.isEmpty ? [] : Array(lines[..<m.at].reversed().prefix { !$0.isEmpty }.prefix(3).reversed())
            if let f = above.first, !f.hasSuffix(":"), f.first?.isNumber != true, !f.contains(where: \.isLowercase) || Gazetteer.band(f) != nil { return Part(page: (above + title + [""] + songs).joined(separator: "\n"), songs: songs.count, date: m.date) }
            return Part(page: (head + title + [""] + songs).joined(separator: "\n"), songs: songs.count, date: m.date)
        }
    }

    private static func onlyYear(_ s: String) -> Int? {
        let y = Set(DateScanner.scan(s).filter { !$0.readings.isEmpty }.map { $0.readings[0].date.year })
        return y.count == 1 ? y.first : nil
    }

    private static func dropWords(_ s: String, _ n: Int) -> String {
        var b = Bytes(s.utf8)[...]
        for _ in 0..<n { b = b.drop { !$0.isWord }.drop { $0.isWord } }
        return trim(string(b), " =:-.)\t")
    }

    private static func page(_ head: [String], _ body: [String], _ year: Int?) -> String {
        var body = body
        for i in body.indices.prefix(3) { if let y = year { body[i] = DateScanner.withYear(body[i], y) } }
        // "Pot Kettle Black, War on War, …" under the line that says where
        if let i = body.indices.dropFirst().first(where: { !body[$0].isEmpty }), !body[i].hasPrefix("("), body[i].first?.isNumber == false, splitOn(",", body[i]).count > 2, PlaceParser.parse(body[i]).strength < 3 { body[i] = "Setlist: " + body[i] }
        // The band's line on top would otherwise give the whole tour's year for the date.
        return (head.map { h in year.map { y in trim(h.replacingYear(y)) } ?? h } + [""] + body).joined(separator: "\n")
    }
}

private extension String {
    /// "WILCO, SPRING 2002" → "WILCO"; the year has gone to the day it belongs to.
    func replacingYear(_ y: Int) -> String {
        guard !DateScanner.scan(self).contains(where: \.isComplete), let i = find("\(y)", in: Bytes(utf8)) else { return self }
        var b = Bytes(utf8); b.removeSubrange(i..<(i + 4))
        let seasons: Set<String> = ["spring", "summer", "fall", "autumn", "winter", "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december", "tour"]
        return splitOn(",", string(b)).filter { p in let w = words(p); return !w.isEmpty && !w.allSatisfy(seasons.contains) }.map { trim($0) }.joined(separator: ", ")
    }
}
