struct CleanTitle: Hashable, Sendable {
    var title = ""
    var segue = false
    /// ">" stood in front: the song before runs into this one.
    var segueBefore = false
    var note: String?
    /// Footnote marks taken off the end: "*", "^", "1".
    var marks: [String] = []
    var seconds: Double?
    /// The time that stood in front, in case it is part of the name: "7:30 Train"
    var clock: Clock?
    mutating func putBack() { if let c = clock { title = trim(c.text + " " + title); seconds = c.seconds; clock = nil } }
}
struct Clock: Hashable, Sendable {
    var text: String
    /// The length behind the name, if there is one too
    var seconds: Double?
}

enum TitleCleaner {
    static func clean(_ raw: String, footnotes: [String: String] = [:]) -> CleanTitle {
        var out = CleanTitle(), notes: [String] = []
        var b = Bytes(tidy(raw).utf8)
        func set(_ s: ArraySlice<UInt8>) { b = Bytes(trimmed(s)) }

        // Front: segue, time, stray punctuation
        // "crowd / Tube", "instrumental > Pretty Polly": the talk before a song isn't its name
        for m in [" / ", " > ", " -> ", "/"] {
            guard let i = find(m, in: b), i < 24, let k = Optional(foldKey(string(b[..<i]))), beforeSong.contains(k), b[(i + m.utf8.count)...].first(where: { $0.isWord })?.isLower == false, Self.time(Bytes(trimmed(b[(i + m.utf8.count)...], "[(")), 0) == nil else { continue }
            notes.append(k); set(b[(i + m.utf8.count)...]); break
        }
        // "Set was Copper Kettle, …", "Setlist (II): Slow Boat"
        for m in ["set was ", "setlist was ", "set list was ", "ii): ", "i): ", "songs: "] where b.count > m.utf8.count + 1 && b.prefix(m.utf8.count).map(\.lower) == Bytes(m.utf8) && !b[m.utf8.count].isLower { set(b[m.utf8.count...]); break }
        // "Long Suite   ** one track, no clean place to cut **"
        if b.count > 8, b.suffix(2) == [42, 42], let i = find(" **", in: b), i > 2, i + 6 < b.count, b[(i + 3)...].contains(32) { notes.append(string(trimmed(b[(i + 3)..<(b.count - 2)]))); set(b[..<i]) }
        // 'TITLE "Copper Kettle"', "Copper Kettle.flac"
        if b.count > 8, b.prefix(5).map(\.lower) == Bytes("title".utf8), let q = b.prefix(9).firstIndex(of: 34), b[5..<q].allSatisfy({ !$0.isWord }) { set(b[q...]) }
        if b.count > 6, let d = b.lastIndex(of: 46), b.count - d <= 5, ["flac", "mp3", "wav", "shn", "m4a", "ape", "ogg", "aif", "aiff"].contains(string(b[(d + 1)...].map(\.lower))) { set(b[..<d]) }
        // "Copper Kettle ........ 4 minutes", "Copper Kettle - 4 min. 20 sec."
        if let (at, sec) = spelledTime(b), at > 1 { out.seconds = sec; set(b[..<at]) }
        var again = true
        while again, !b.isEmpty {
            again = false
            if b.starts(with: [45, 62]) { out.segueBefore = true; set(b[2...]); again = true }
            // "1º Lumiar", with the number already taken
            else if b.starts(with: [0xC2, 0xBA]) || b.starts(with: [0xC2, 0xAA]) { set(b[2...]); again = true }
            else if b[0] == 62 { out.segueBefore = true; set(b[1...]); again = true }
            else if b.starts(with: [47, 47]) { notes.append("cut"); set(b[2...]); again = true }
            else if b[0] == 45 || b[0] == 44 || b[0] == 58 || b[0] == 59 || b[0] == 61 { set(b[1...]); again = true }
            // "3:05 AM Blues"
            else if let (_, end) = time(b, 0), end < b.count, b[end] == 32, ["am", "pm", "a m", "p m", "o clock"].contains(where: { foldKey(string(b[end...])) == $0 || foldKey(string(b[end...])).hasPrefix($0 + " ") }) { break }
            else if let (sec, end) = time(b, 0), end >= b.count || !b[end].isWord { if out.clock == nil, out.seconds == nil, b[0].isDigit { out.clock = Clock(text: string(b[..<end])) }; if out.seconds == nil { out.seconds = sec }; set(b[end...]); again = b.count > 0 }
            else if b[0] == 42 || b[0] == 94, b.count > 1, b[1] != 42 || footnotes["**"] != nil {
                if footnotes[string([b[0]])] != nil { out.marks.append(string([b[0]])) }
                set(b[1...]); again = true
            }
        }

        // Back: peel one thing at a time until nothing more comes off
        var guardCount = 0
        peel: while !b.isEmpty, guardCount < 24 {
            guardCount += 1
            let n = b.count, last = b[n - 1]
            if last == 62 {
                var k = n - 1
                while k > 0, b[k - 1] == 62 || b[k - 1] == 45 || b[k - 1] == 61 { k -= 1 }
                // "<1>"
                if let open = b.lastIndex(of: 60), k - open <= 3, b[(open + 1)..<k].allSatisfy(\.isDigit), k > open + 1 { out.marks.append(string(b[(open + 1)..<k])); set(b[..<open]); continue }
                out.segue = true; set(b[..<k]); continue
            }
            if last == 45 || last == 44 || last == 59 || last == 95 || last == 124 || last == 61 { set(b[..<(n - 1)]); continue }
            if n >= 2, last == 47, b[n - 2] == 47 { notes.append("cut"); set(b[..<(n - 2)]); continue }
            if last == 58, n > 1 { set(b[..<(n - 1)]); continue }
            if let start = timeAtEnd(b) {
                if out.seconds == nil { out.seconds = time(b, start.0)?.0 }
                if out.clock != nil, out.clock!.seconds == nil { out.clock!.seconds = time(b, start.0)?.0 }
                if start.1 == 0 { break }
                set(b[..<start.1]); continue
            }
            if last == 41 || last == 93 || last == 125 {
                let open: UInt8 = last == 41 ? 40 : last == 93 ? 91 : 123
                guard let o = matching(b, open, last) else { break }
                let inner = string(trimmed(b[(o + 1)..<(n - 1)]))
                if o == 0 { if last == 93 { b = Bytes(inner.utf8); continue }; break }
                if inner.isEmpty { set(b[..<o]); continue }
                if let (sec, e) = time(Bytes(inner.utf8), 0), e == inner.utf8.count { if out.seconds == nil { out.seconds = sec }; set(b[..<o]); continue }
                // "(5.13)": a length whose colon a file name can't hold
                let i = Bytes(inner.utf8)
                if last == 41, i.count == 4 || i.count == 5, [46, 95, 45].contains(i[i.count - 3]), i.filter(\.isDigit).count == i.count - 1, i[i.count - 2] < 54 { if out.seconds == nil { out.seconds = Double(Int(string(i[..<(i.count - 3)]))! * 60 + Int(string(i[(i.count - 2)...]))!) }; set(b[..<o]); continue }
                if inner.utf8.count <= 2, inner.utf8.allSatisfy(\.isDigit), last == 93 || footnotes[inner] != nil { out.marks.append(inner); set(b[..<o]); continue }
                if inner.utf8.count <= 3, inner.utf8.allSatisfy({ !$0.isWord }) {
                    if inner.utf8.contains(62) { out.segue = true } else { out.marks.append(inner) }
                    set(b[..<o]); continue
                }
                // "Mindless Dribble (dyslexic)": a small remark behind a title in capitals
                let small = last == 41 && !inner.utf8.contains(where: \.isUpper) && !inner.utf8.contains(32) && inner.utf8.contains(where: \.isLower) && !isPartOfTitle(inner) && b[..<o].contains(where: \.isUpper) && !b[..<o].split(separator: 32).contains { $0.first?.isLower == true }
                if small || isNote(inner) || Songs.isBetweenSongs(inner) && isGeneric(string(trimmed(b[..<o]))) || (last == 93 && !isPartOfTitle(inner)) { notes.insert(inner, at: 0); set(b[..<o]); continue }
                break
            }
            // "Slow Boat (Live": the name was cut short, or lost its last mark.
            if let o = b.lastIndex(where: { $0 == 40 || $0 == 91 }), o > 1, b[o - 1] == 32, !b[o...].contains(b[o] == 40 ? 41 : 93), case let inner = string(trimmed(b[(o + 1)...])), inner.isEmpty || isNote(inner) {
                if !inner.isEmpty { notes.insert(inner, at: 0) }; set(b[..<o]); continue
            }
            // Superscript digits
            if n >= 2, let sup = superscript(b) { out.marks.append(sup.0); set(b[..<sup.1]); continue }
            // Footnote marks
            if let (mark, at) = trailingMark(b, footnotes) { out.marks.append(mark); set(b[..<at]); continue }
            // "Long Way Down <- best version ever", "Harvest Song -- nice jam"
            if let at = find(" <", in: b) ?? find(" -- ", in: b), at > 2, let c = b[at...].first(where: { $0 != 32 && $0 != 60 && $0 != 45 && $0 != 61 }), c.isLower, b[at] == 32 { notes.insert(string(trimmed(b[at...], " <-=")), at: 0); set(b[..<at]); continue }
            // "Copper Kettle - nice version", "Slow Boat - false start"
            if let at = lastDash(b), b[..<at].contains(where: \.isUpper), at > 2 {
                let tail = string(trimmed(b[(at + 3)...]))
                if !isPartOfTitle(tail), !tail.utf8.contains(where: \.isUpper) && tail.utf8.contains(where: \.isLower) || isNote(tail) { notes.insert(tail, at: 0); set(b[..<at]); continue }
            }
            // "Slow Boat." but "E.M.D."
            if last == 46, n > 4, b[(n - 4)..<(n - 1)].allSatisfy(\.isLetter), !b[..<(n - 1)].contains(46), !["etc", "inc", "bros"].contains(string(b[(n - 4)..<(n - 1)].map(\.lower))) { set(b[..<(n - 1)]); continue }
            if let at = inlineNote(b) {
                notes.insert(string(trimmed(b[at...], "-,;")), at: 0); set(b[..<at]); continue
            }
            break
        }
        // "Me and My Uncle"" → balanced quotes only
        if b.count > 2, b[0] == 34, b.last == 34 { set(b[1..<(b.count - 1)]) }
        out.title = withApostrophes(string(b))
        if let c = out.clock, isClock(c.text), !out.title.isEmpty, NameTables.title(key: foldKey(c.text + " " + out.title), band: nil) != .unknown { out.putBack() }
        // "Track 05 (banter)": the remark is all it says.
        if let n = notes.first(where: Songs.isBetweenSongs), !Songs.isUnnamed(out.title), isGeneric(out.title) { out.title = n.prefix(1).uppercased() + n.dropFirst(); notes.removeAll { $0 == n } }
        for m in out.marks { if let f = footnotes[m], !notes.contains(f) { notes.append(f) } }
        out.note = notes.isEmpty ? nil : notes.joined(separator: "; ")
        return out
    }

    private static let shortened = ["dont": "don't", "didnt": "didn't", "doesnt": "doesn't", "isnt": "isn't", "wasnt": "wasn't", "couldnt": "couldn't", "wouldnt": "wouldn't", "shouldnt": "shouldn't", "havent": "haven't", "hasnt": "hasn't", "arent": "aren't", "aint": "ain't",
        "youre": "you're", "youve": "you've", "youll": "you'll", "theyre": "they're", "theyve": "they've", "weve": "we've", "thats": "that's", "whats": "what's", "ive": "i've", "cant": "can't", "wont": "won't", "im": "i'm"]
    private static let english: Set<String> = ["the", "a", "you", "it", "me", "my", "to", "of", "and", "your", "no", "on", "be", "get", "stop", "love", "with", "i", "that", "this", "for", "not", "going", "gonna", "let", "go", "find", "never", "so", "back", "alone", "down", "home"]
    private static let halves: [String: Set<String>] = ["t": ["don", "can", "won", "isn", "ain", "didn", "doesn", "wasn", "couldn", "wouldn", "shouldn", "haven", "hasn", "aren"],
        "m": ["i"], "re": ["you", "we", "they"], "ll": ["i", "you", "we", "they", "he", "she", "it"], "ve": ["i", "you", "we", "they"]]
    /// "Dont Let Go", "Don t Let Go", "Nobody s Fault": a file name, or an old program, lost the apostrophe.
    static func withApostrophes(_ s: String) -> String {
        var w = s.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var i = 1
        while i < w.count {
            let end = w[i], before = w[i - 1], b = before.utf8
            if halves[end]?.contains(before.lowercased()) == true || end == "s" && b.count > 1 && b.allSatisfy(\.isLetter) && b.contains(where: \.isLower) && (i + 1 < w.count || b.count > 3) { w[i - 1] += "'" + end; w.remove(at: i) } else { i += 1 }
        }
        for i in w.indices {
            let k = w[i].lowercased(), b = Bytes(w[i].utf8)
            if let at = b.firstIndex(of: 45), at > 0, b.lastIndex(of: 45) == at, halves[string(b[(at + 1)...])]?.contains(string(b[..<at]).lowercased()) == true { w[i] = string(b[..<at]) + "'" + string(b[(at + 1)...]); continue }
            guard let full = shortened[k], b.allSatisfy(\.isLetter) else { continue }
            // "Im Wald", "Cant dels ocells"
            if ["im", "cant", "wont"].contains(k), !w.contains(where: { $0.lowercased() != k && english.contains($0.lowercased()) }) { continue }
            if b.allSatisfy(\.isUpper) { w[i] = full.uppercased() } else { w[i] = (b[0].isUpper ? full.prefix(1).uppercased() : String(full.prefix(1))) + full.dropFirst() }
        }
        return w.joined(separator: " ")
    }

    /// "5:32", "05:32.15", "1:02:03", "5'32\"", "5m32s"; returns seconds and where it ends.
    static func time(_ b: Bytes, _ i: Int) -> (Double, Int)? {
        var j = i, close: UInt8 = 0
        if j < b.count, b[j] == 91 || b[j] == 40 || b[j] == 123 { close = b[j] == 91 ? 93 : b[j] == 40 ? 41 : 125; j += 1; while j < b.count, b[j] == 32 { j += 1 } }
        func num() -> (Int, Int)? {
            var k = j, v = 0
            while k < b.count, b[k].isDigit, k - j < 4 { v = v * 10 + Int(b[k] - 48); k += 1 }
            return k > j ? (v, k - j) : nil
        }
        guard let (a, ad) = num(), ad <= 3 else { return nil }
        j += ad
        guard j < b.count, b[j] == 58 || b[j] == 39 || b[j] == 109 else { return nil }
        let quote = b[j] != 58
        j += 1
        guard let (s, sd) = num(), sd == 2, s < 60 else { return nil }
        j += sd
        var total = Double(a * 60 + s)
        if !quote, j < b.count, b[j] == 58 {
            let keep = j
            j += 1
            if let (t, td) = num(), td == 2 {
                j += 2
                // h:mm:ss or mm:ss:ff (CD frames)
                if a >= 5, ad == 2 { total += Double(t) / 75 } else if t < 60 { total = Double(a * 3600 + s * 60 + t) }
            } else { j = keep }
        }
        if j + 1 < b.count, b[j] == 46 || b[j] == 44, b[j + 1].isDigit {
            j += 1
            var scale = 0.1
            while j < b.count, b[j].isDigit { total += Double(b[j] - 48) * scale; scale /= 10; j += 1 }
        }
        if quote, j < b.count, b[j] == 34 || b[j] == 115 || b[j] == 39 { j += 1; if j < b.count, b[j] == 39 { j += 1 } }
        if close != 0 {
            while j < b.count, b[j] == 32 { j += 1 }
            guard j < b.count, b[j] == close else { return nil }
            j += 1
        }
        if j < b.count, b[j].isDigit || b[j] == 58 { return nil }
        return (total, j)
    }

    /// A length in words at the end, and any dots or dashes that lead to it.
    static func spelledTime(_ b: Bytes) -> (Int, Double)? {
        guard b.count > 4, b.contains(where: \.isDigit) else { return nil }
        let l = b.map(\.lower)
        // The last stretch of figures, units, blanks and dots
        var i = b.count, total = 0.0, seen = 0
        let units: [(String, Double)] = [("minutes", 60), ("minute", 60), ("mins", 60), ("min", 60), ("m", 60), ("seconds", 1), ("secs", 1), ("sec", 1), ("s", 1)]
        while i > 0, seen < 2 {
            var j = i
            while j > 0, l[j - 1] == 32 || l[j - 1] == 46 || l[j - 1] == 44 { j -= 1 }
            guard let (u, f) = units.first(where: { l[..<j].reversed().starts(with: Bytes($0.0.utf8).reversed()) }) else { break }
            var k = j - u.utf8.count
            while k > 0, l[k - 1] == 32 { k -= 1 }
            var d = k
            while d > 0, l[d - 1].isDigit { d -= 1 }
            guard d < k, k - d <= 3, d > 0, l[d - 1] == 32 || l[d - 1] == 46 || l[d - 1] == 45 || l[d - 1] == 95 || l[d - 1] == 40 || l[d - 1] == 9 else { break }
            total += Double(Int(string(b[d..<k]))!) * f; i = d; seen += 1
            if f == 60 { break }
        }
        guard seen > 0 else { return nil }
        var cut = i
        while cut > 0, [32, 46, 45, 95, 61, 40, 44].contains(l[cut - 1]) { cut -= 1 }
        // "46 Miles in 10 Minutes" keeps its words: something must set the length off.
        guard cut > 0, cut < i, b[cut..<i].contains(where: { $0 != 32 }) || seen == 2 else { return nil }
        return (cut, total)
    }

    private static func timeAtEnd(_ b: Bytes) -> (Int, Int)? {
        let last = b[b.count - 1]
        guard last.isDigit || last == 34 || last == 39 || last == 115 || last == 93 || last == 41 else { return nil }
        var i = max(0, b.count - 14)
        while i < b.count {
            if b[i].isDigit || b[i] == 91 || b[i] == 40, i == 0 || !b[i - 1].isWord && b[i - 1] != 58 && b[i - 1] != 46, let (_, e) = time(b, i), e == b.count {
                var cut = i
                while cut > 0, b[cut - 1] == 32 || b[cut - 1] == 45 || b[cut - 1] == 46 || b[cut - 1] == 61 || b[cut - 1] == 64 || b[cut - 1] == 126 || b[cut - 1] == 44 { cut -= 1 }
                // Keep the dots of "Mr." and "..." only when it isn't a dot leader.
                if cut < i, b[cut] == 46, cut + 3 >= i || (cut + 1 < i && b[cut + 1] != 46) { cut += 1; if cut + 1 < i, b[cut] == 46 { while cut < i, b[cut] == 46 { cut += 1 } } }
                return (i, cut)
            }
            i += 1
        }
        return nil
    }

    private static func matching(_ b: Bytes, _ open: UInt8, _ close: UInt8) -> Int? {
        var depth = 0, i = b.count - 1
        while i >= 0 {
            if b[i] == close { depth += 1 } else if b[i] == open { depth -= 1; if depth == 0 { return i } }
            i -= 1
        }
        return nil
    }

    private static func lastDash(_ b: Bytes) -> Int? {
        var at: Int?
        for i in b.indices.dropLast(3) where b[i] == 32 && b[i + 1] == 45 && b[i + 2] == 32 { at = i }
        return at
    }

    private static func superscript(_ b: Bytes) -> (String, Int)? {
        let n = b.count
        if n >= 3, b[n - 2] == 0xC2, b[n - 1] == 0xB9 || b[n - 1] == 0xB2 || b[n - 1] == 0xB3 { return (b[n - 1] == 0xB9 ? "1" : b[n - 1] == 0xB2 ? "2" : "3", n - 2) }
        if n >= 4, b[n - 3] == 0xE2, b[n - 2] == 0x81, b[n - 1] >= 0xB4, b[n - 1] <= 0xB9 { return (String(b[n - 1] - 0xB0), n - 3) }
        return nil
    }

    private static let markBytes: [UInt8] = [42, 94, 35, 64, 126, 37, 38, 43, 36, 33]

    private static func trailingMark(_ b: Bytes, _ keys: [String: String]) -> (String, Int)? {
        let n = b.count, c = b[n - 1]
        if n >= 3, b[n - 3] == 0xE2, b[n - 2] == 0x80, c == 0xA0 || c == 0xA1 { return (string(b[(n - 3)...]), n - 3) }
        if n >= 3, b[n - 2] == 0xC2, c == 0xA7 { return ("§", n - 2) }
        guard markBytes.contains(c), n > 1 else { return nil }
        var k = n - 1
        while k > 1, b[k - 1] == c { k -= 1 }
        let run = string(b[k...]), one = string([c])
        guard b[..<k].contains(where: \.isWord) else { return nil }
        if keys[run] != nil { return (run, k) }
        if keys[one] != nil { return (one, n - 1) }
        // "What's Up!" and "Q&" stay; only marks nobody ends a title with come off unasked.
        return c == 42 || c == 94 || c == 126 || c == 64 || (c == 35 && b[k - 1] != 32) || (c == 43 && b[k - 1] != 32) ? (run, k) : nil
    }

    private static let beforeSong: Set<String> = ["crowd", "crowd noise", "tuning", "intro", "introduction", "introductions", "band intros", "band introductions", "banter", "stage banter", "applause", "talk", "instrumental", "noodling", "tape flip", "announcements", "crowd tuning", "tuning crowd"]
    private static let noteStarts = ["+ ", "take ", "instrumental ", "with ", "w/", "w ", "feat", "ft.", "ft ", "featuring", "cut", "fade", "tape ", "first ", "last ", "false start", "abort", "incomplete", "partial",
        "missing", "unfinished", "tease", "debut", "cover", "aud ", "sbd ", "patched", "patch", "encore", "continued", "cont", "end ", "start", "beginning", "fades", "from ", "acapella", "a capella",
        "no ", "only ", "dedicated", "filler", "bust", "new song", "tour debut", "skip", "splice", "clip", "breakdown", "e:", "1st", "original", "for ", "not ", "orig. by", "orig by", "orig. ", "written by", "by ", "digi", "flip", "joined", "in "]
    private static let noteEnds = [" cover", " debut", " tease", " teases", " cut", " missing", " only", " on vocals", " on guitar", " on sax", " on drums", " on keys", " on harmonica", " on fiddle", " on bass",
        " new song", " played", " fade", " fades", " version", " sits in", " flip", " fades out", " cuts out", " rap", " patch", " quote", " solo"]
    private static let titleWords: Set<String> = ["reprise", "jam", "part", "pt", "intro", "outro", "instrumental", "acoustic", "electric", "slow", "fast", "medley", "interlude", "coda", "live", "remix", "reggae"]

    /// "(yes, really)", "(sorry about the cut)", "(!)"
    private static func isChatter(_ inner: String) -> Bool {
        guard !inner.utf8.contains(where: \.isUpper) else { return false }
        let w = words(inner)
        if w.isEmpty { return true }
        return w.contains { ["yes", "yeah", "really", "sorry", "lol", "wow", "haha", "whoa", "awesome", "amazing", "great", "crazy", "weird", "maybe", "think", "guess", "unsure", "unknown", "title", "sic", "ouch", "oops", "finally", "monster", "smokin", "killer"].contains($0) }
    }

    private static let onceMore: Set<String> = ["again", "nog een keer", "noch einmal", "nochmal", "nochmals", "otra vez", "encore une fois", "bis", "de nuevo", "di nuovo", "de novo", "igen", "second time", "2nd time", "second version", "2nd version", "repeat", "repeated", "another go"]
    private static let absent = ["not here", "not on tape", "not on the tape", "not on this", "not on recording", "not on disc", "not on cd", "not recorded", "not taped", "not included", "not present", "missing", "omitted", "unrecorded"]
    /// "(not on tape)", "(NOT HERE, drive died before I copied it)": played, but nobody has it here.
    static func saysAbsent(_ note: String) -> Bool {
        let k = foldKey(note)
        return absent.contains { k == $0 || k.hasPrefix($0) } && !words(k).contains { ["start", "beginning", "end", "ending", "intro", "first", "last"].contains($0) }
    }

    private static let fileWords: Set<String> = ["file", "files", "track", "tracks", "tracked", "disc", "discs", "cd", "cds", "flac", "wav", "mp3"]
    private static let howFiled: Set<String> = ["one", "single", "two", "three", "2", "3", "4", "1", "same", "both", "all", "as", "on", "in", "into", "across", "split", "joined", "merged", "combined", "together", "separate", "continuous", "a", "the", "this", "is", "next", "previous", "last", "missing", "long", "between", "over", "of", "continues", "ends", "starts", "only"]
    /// "(one file)", "(split across two tracks)", "(tracked together)"
    private static func isAboutFiles(_ w: [String]) -> Bool { w.count > 1 && w.contains(where: fileWords.contains) && w.allSatisfy { fileWords.contains($0) || howFiled.contains($0) } }

    static func isNote(_ inner: String) -> Bool {
        let k = string(inner.utf8.map(\.lower))
        if isAboutFiles(words(inner)) { return true }
        if onceMore.contains(k) && !inner.utf8.contains(where: \.isUpper) || saysAbsent(inner) { return true }
        // "(they made us sing it)", "(again bc the first one the mic cut)", "(Marsh cover - whole place lost it)"
        if inner.utf8.first?.isLower == true, case let w = words(inner), w.count >= 3 {
            if ["they", "again", "thats", "he", "she", "we"].contains(w[0]) { return true }
            if w.count >= 4, w.contains(where: { ["bc", "because", "anyway", "wrote", "mic", "taper", "tape", "somebody", "guy", "crowd", "audience", "singalong", "lol", "lost", "bridge", "band", "stage"].contains($0) }) { return true }
        }
        if case let p = splitOn(" - ", inner), p.count > 1, foldKey(p[0]).hasSuffix(" cover") { return true }
        // "(K. Stone sings)"
        let told = inner.split(separator: " ")
        if told.count > 2, told.last!.utf8.first!.isLower, told.contains(where: { let b = Bytes($0.utf8); return b.count == 2 && b[0].isUpper && b[1] == 46 }) { return true }
        // "(instrumental, take 2)"
        let parts = splitOn(", ", inner)
        if parts.count > 1, parts.allSatisfy({ let p = foldKey($0); return p == "instrumental" || p == "acoustic" || isNote($0) }) { return true }
        // How it was played, not what: the same song either way
        if ["acoustic", "live", "electric", "instrumental", "solo", "solo acoustic", "a cappella"].contains(foldKey(inner)) { return true }
        // "(2012 live)", "(live 6/2/12)"
        let live = words(inner)
        if live.count > 1, live.contains("live"), live.allSatisfy({ $0 == "live" || $0 == "at" || $0 == "version" || $0.utf8.allSatisfy(\.isDigit) }) { return true }
        if isPartOfTitle(inner) { return false }
        if isChatter(inner) { return true }
        // "(The Song)", "(Fade Out)", "(Power Went Out)": capitals like a title's
        let w = inner.split(separator: " ")
        if w.count > 1, w.allSatisfy({ $0.utf8.first?.isUpper == true || ["the", "a", "of", "and", "in", "to", "on", "for", "at"].contains($0) }), w[0].utf8.first?.isUpper == true, !inner.utf8.contains(where: \.isDigit),
           !["with", "w/", "feat", "featuring", "tape", "false", "first", "tour", "new", "guest", "cover"].contains(where: { k.hasPrefix($0) }), ![" cover", " debut", " tease", " jam"].contains(where: { k.hasSuffix($0) }) { return false }
        for s in noteStarts where k.hasPrefix(s) {
            // "(In the Midnight Hour)", "(For the Love…)" are more likely titles.
            if ["in ", "for ", "no ", "not ", "from ", "only ", "first ", "last ", "w "].contains(s) {
                if s == "first " || s == "last " { return ["second", "minute", "note", "chorus", "missing", "cut", "bit", "part of"].contains { k.contains($0) } || k.contains("time") || k.contains("played") || k.contains("since") || k.contains("verse") }
                if s == "in " || s == "for " || s == "not " || s == "only " || s == "no " { return false }
                if s == "from " { return DateScanner.scan(inner).contains { $0.isComplete } }
            }
            if s == "end " || s == "start" || s == "original" || s == "beginning" { return k.contains("cut") || k.contains("miss") || k == s }
            return true
        }
        return noteEnds.contains { k.hasSuffix($0) } || (["soundcheck", "tuning", "crowd", "aborted", "bustout", "bust out", "ftp", "ltp", "sbd", "aud", "encore", "e", "filler"].contains(k))
    }

    /// "7:30", "12:15": an hour of the day, written the way nobody writes a length among lengths like "05:32"
    static func isClock(_ s: String) -> Bool {
        let p = s.split(separator: ":")
        return p.count == 2 && p[0].utf8.first != 48 && (Int(p[0]).map { (1...12).contains($0) } ?? false) && p[1].utf8.count == 2 && p[1].utf8.allSatisfy(\.isDigit)
    }
    /// Lengths stand in front of every song or of none. Where one title alone begins with a time, the time is part of it. For each title what stood in front of it:
    /// the ones to put back.
    static func clocks(_ all: [Clock?]) -> [Int] {
        let on = all.indices.filter { all[$0] != nil }
        return all.count > 2 && on.count * 3 <= all.count && on.allSatisfy { isClock(all[$0]!.text) } ? on : []
    }

    private static func isPartOfTitle(_ inner: String) -> Bool {
        let w = words(inner)
        return !w.isEmpty && w.count <= 3 && titleWords.contains(w[0]) || (w.count <= 2 && w.last.map { titleWords.contains($0) } ?? false)
    }

    /// Where an unbracketed remark starts: "Fire on the Mountain w/ Branford", "Eyes feat. X".
    private static func inlineNote(_ b: Bytes) -> Int? {
        let l = b.map(\.lower)
        for m in [" w/ ", " w/", " feat. ", " feat ", " ft. ", " featuring ", " - with ", " [with ", " (with "] { if let i = find(m, in: l), i > 1 { return i } }
        return nil
    }

    private static let genericWords: Set<String> = ["track", "faixa", "titel", "title", "piste", "audiotrack", "audio", "untitled", "unknown", "traccia", "pista", "spur", "trk", "song", "tr", "t", "no", "nr", "number", "トラック", "трек", "дорожка", "sang", "spår", "lied", "utwor", "utwór"]
    static func isUnreadable(_ s: String) -> Bool {
        let w = words(s)
        return w.count == 1 && ["ilegible", "illegible", "illisible", "unleserlich", "unreadable", "nieczytelne", "illeggibile"].contains(w[0])
    }

    /// "[ink run]", "[label torn off]": what the writer says in place of a name
    static func isRemark(_ s: String) -> Bool {
        let b = Bytes(trim(s).utf8)
        guard b.count > 4, b[0] == 91, b.firstIndex(of: 93) == b.count - 1, b.contains(32), !b.contains(where: \.isUpper) else { return false }
        return !words(string(b)).contains { ["tuning", "crowd", "banter", "applause", "talk", "talking", "intro", "introduction", "introductions", "outro", "jam", "drums", "space", "encore", "break", "stage", "band", "audience", "noise", "solo", "announcement", "announcements"].contains($0) }
    }

    /// "não sei o nome": the writer didn't know either. Always with the word for a name, for "I Don't Know" is a song.
    static func isNameless(_ s: String) -> Bool {
        let k = foldKey(s)
        return admissions.contains { k.hasPrefix($0) || k.hasSuffix($0) } && !k.contains("name of ")
    }
    private static let admissions = ["name not known", "names not known", "title not known", "name unknown", "title unknown", "dont know the name", "dont know the title", "dont know its name", "dont know what its called", "never got the name", "never got the title", "didnt catch the name",
        "didnt catch the title", "didnt get the name", "forgot the name", "forgot the title", "no idea what its called", "nao sei o nome", "nao sei o titulo", "no se el nombre", "no se el titulo", "no se como se llama",
        "connais pas le nom", "connais pas le titre", "sais pas le nom", "sais pas le titre", "titel unbekannt", "name unbekannt", "non so il titolo", "non so il nome", "non ricordo il titolo", "titel onbekend",
        "weet de naam niet", "weet de titel niet", "vet inte namnet", "vet inte titeln", "nie znam tytulu", "ne znam ime", "ne znam naslov", "не знаю названия", "曲名不明", "タイトル不明"].map(foldKey)
    /// "Track 01", "Unknown", "gd77-05-08d1t01": names that say nothing.
    static func isGeneric(_ s: String) -> Bool {
        let s = TextFileDecoding.withoutMarkup(s)
        let w = foldKey(s).split(separator: " ")
        if isNameless(s) { return true }
        if w.isEmpty || w.count == 1 && w[0].utf8.count == 1 && w[0].utf8.first!.isLower { return trim(s) != "I" }
        if w.count == 1, w[0] == "id" || w[0].utf8.first == 48 && w[0].utf8.allSatisfy(\.isDigit) { return true }
        if isRecorderName(w) { return true }
        // "20220820 232210"
        if [6, 8].contains(w[0].utf8.count), w.count > 1, w.allSatisfy({ $0.utf8.allSatisfy(\.isDigit) }) { return true }
        if w.count <= 4, genericWords.contains(where: { w[0].hasPrefix($0) && w[0].dropFirst($0.count).allSatisfy(\.isNumber) }),
           w.dropFirst().allSatisfy({ genericWords.contains(String($0)) || $0.allSatisfy(\.isNumber) }) {
            // "Song 2" is a song; "Song 02" is not worth the risk either way.
            return !(w[0] == "song" && w.count == 2 && s.hasPrefix("Song ")) && !(w.count == 1 && ["t", "no", "song", "number"].contains(String(w[0])))
        }
        let b = Bytes(s.utf8)
        if !b.contains(32), let c = TrackCode.parse(b[...]), c.explicit, c.end >= b.count { return true }
        if !b.contains(32), DateScanner.scan(b, ranges: false).contains(where: \.isComplete) { return true }
        return false
    }

    /// "ZOOM0004", "R05 0031", "0007": what a recorder calls its files. "1999" and "46 Days" are songs.
    private static func isRecorderName(_ w: [Substring]) -> Bool {
        guard w.count <= 4 else { return false }
        var long = false
        for t in w {
            let b = Bytes(t.utf8), digits = b.drop { !$0.isDigit }
            guard !digits.isEmpty, digits.allSatisfy(\.isDigit), b.count - digits.count <= 8 else { return false }
            if digits.count >= 3 || digits.first == 48 { long = true }
        }
        let b = Bytes(w[0].utf8)
        if w.count == 1, b[0].isDigit { return b[0] == 48 && b.count > 2 }
        return long && !(w.count == 1 && b.filter(\.isDigit).count < 3) && !(b[0].isDigit && b[0] != 48)
    }

    /// Numbers a tagger left in the title: "03 - Bertha" with track 3.
    static func dropOwnNumber(_ s: String, track: Int?) -> String {
        let b = Bytes(tidy(s).utf8)
        guard let c = TrackCode.parse(b[...]), c.end < b.count, b[c.end...].contains(where: \.isWord) else { return s }
        if c.explicit && b[0].isLetter { return string(b[c.end...]) }
        guard let track, c.track == track || c.track % 100 == track, c.firm || b[0] == 48 else { return s }
        return string(b[c.end...])
    }
}
