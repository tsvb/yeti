/// Sides, discs and halves of one show, told by their names alone: "… - lato A (good)" and "… - lato B (good, incomplete)".
enum ShowParts {
    struct Mark: Hashable { var kind: String, stem: String }

    /// What is written in brackets is a remark.
    private static func withoutRemarks(_ name: String) -> String {
        var out = Bytes(), depth = 0
        for c in name.utf8 {
            if c == 40 || c == 91 { depth += 1 } else if c == 41 || c == 93 { depth = max(0, depth - 1); out.append(32) } else if depth == 0 { out.append(c) }
        }
        let s = trim(string(out))
        return s.isEmpty ? name : s
    }

    /// Every way to read a name as the nth part of something, as `DiscFolders` does.
    static func marks(_ name: String) -> [Mark: Int] {
        Dictionary(DiscFolders.readings(withoutRemarks(name)).filter { r in
            // "Kites 1991 11 2" ends in a day.
            r.kind != "number behind" || r.stem.split(separator: " ").last.map { !$0.utf8.allSatisfy(\.isDigit) } ?? true
        }.map { (Mark(kind: $0.kind, stem: $0.stem), $0.n) }, uniquingKeysWith: { a, _ in a })
    }

    private static let words: Set<String> = ["cd", "disc", "disk", "d", "disco", "disque", "pt", "part", "parte", "partie", "teil", "side", "set", "seite", "sida", "lado", "lato", "face", "cara", "strona", "kant", "puoli"]
    /// "disco 1", "B": nothing but which part it is, so the folder above names the show. "Tape 4" can be any tape on a shelf.
    static func isBare(_ name: String) -> Bool { ShowKit.words(withoutRemarks(name)).allSatisfy { words.contains(string(Bytes($0.utf8).filter { !$0.isDigit })) || $0.utf8.count < 3 } }

    /// "1 Copper Wire", "R03A_04", "lato A - 2": the letters and the numbers of a name, in order
    private static func pieces(_ name: String) -> [String] {
        let b = Bytes(tidy(name).utf8)
        var out: [String] = [], i = 0
        while i < b.count {
            guard b[i].isWord else { i += 1; continue }
            var j = i; let digit = b[i].isDigit
            while j < b.count, b[j].isWord, b[j].isDigit == digit { j += 1 }
            out.append(foldKey(string(b[i..<j]))); i = j
        }
        return out
    }
    private static func count(_ k: String) -> Int? {
        if let n = Int(k) { return n > 0 && n < 40 ? n : nil }
        return k.utf8.count == 1 ? k.utf8.first.flatMap { (97...104).contains($0) ? Int($0) - 96 : nil } : nil
    }

    /// Which part each of these is, when something marks them as parts that follow each other: the folders' names ("… - lato A"),
    /// the files' names ("R03A_01", "R03B_01"), or file numbers that run on from one to the next.
    static func places(_ paths: [[String]]) -> [Int]? {
        func follow(_ n: [Int]) -> [Int]? { Set(n).count == n.count && n.max()! - n.min()! == n.count - 1 ? n : nil }
        let dirs = paths.map { Set($0.map { Grouping.dirName($0).0 }) }, stems = paths.map { $0.map { pieces(stem(Grouping.dirName($0).1).0) } }
        guard paths.allSatisfy({ !$0.isEmpty }), dirs.allSatisfy({ $0.count == 1 }) else { return nil }
        let folders = dirs.map { Grouping.dirName($0.first!) }, isNear = Set(folders.map(\.0)).count == 1, isOne = Set(dirs).count == 1
        if !isOne {
            let read = folders.map { marks($0.1) }
            for m in read[0].keys where isNear || m.stem.split(separator: " ").count > 1 {
                let n = read.compactMap { $0[m] }
                if n.count == read.count, let n = follow(n) { return n }
            }
        }
        guard isNear else { return nil }
        // What all files of a part have in common, up to the song's own number
        let heads = stems.map { s in s.dropFirst().reduce(s[0]) { a, b in zip(a, b).prefix { $0 == $1 }.map(\.0) } }
        if let length = heads.map(\.count).min(), length > 0, let at = (0..<length).first(where: { i in Set(heads.map { $0[i] }).count > 1 }) {
            let n = heads.compactMap { count($0[at]) }, rest = Set(heads.map { $0[(at + 1)..<length] })
            if n.count == heads.count, rest.count == 1, heads.allSatisfy({ $0.count == length }) || at == length - 1, let n = follow(n) { return n }
        }
        let numbers = stems.map { s in s.compactMap { $0.first.flatMap { Int($0) } } }
        guard zip(numbers, stems).allSatisfy({ $0.count == $1.count && Set($0).count == $0.count && $0.max()! - $0.min()! == $0.count - 1 }) else { return nil }
        let order = numbers.indices.sorted { numbers[$0].min()! < numbers[$1].min()! }
        guard zip(order, order.dropFirst()).allSatisfy({ numbers[$0].max()! + 1 == numbers[$1].min()! }) else { return nil }
        return numbers.indices.map { order.firstIndex(of: $0)! + 1 }
    }

    /// Every file or its folder says "side", "disc" or the like, so these are no two copies of one thing.
    static func sayPart(_ paths: [String]) -> Bool {
        paths.allSatisfy { p in
            let (dir, name) = Grouping.dirName(p)
            return [Grouping.dirName(dir).1, stem(name).0].contains { n in
                let k = pieces(withoutRemarks(n))
                return zip(k, k.dropFirst()).contains { words.contains($0) && $0 != "set" && count($1) != nil }
            }
        }
    }

    /// "DISC 1 OF 2" on the label inside. `total` is nil when it only says "DISC 1".
    struct Label: Hashable { var n: Int, total: Int? }

    private static let discs: Set<String> = ["cd", "cdr", "disc", "disk", "disco", "disque", "disch"]
    /// The one disc these pages speak of. A page that lists them all says nothing about which this is.
    static func label(_ pages: [String]) -> Label? {
        var found = Set<Label>()
        for line in pages.flatMap({ $0.split { $0 == "\n" || $0 == "\r\n" || $0 == "\r" } }) where line.utf8.count < 400 {
            let k = pieces(line.split(separator: "/", omittingEmptySubsequences: false).joined(separator: " of "))
            for i in k.indices.dropLast() where discs.contains(k[i]) || k[i] == "tape" {
                guard let n = smallNumber(k[i + 1]), (1...12).contains(n) else { continue }
                let total = i + 3 < k.count && ["of", "di", "de", "von", "van", "sur", "av", "z"].contains(k[i + 2]) ? smallNumber(k[i + 3]).flatMap { (max(n, 2)...12).contains($0) ? $0 : nil } : nil
                if total != nil || discs.contains(k[i]) { found.insert(Label(n: n, total: total)) }
            }
        }
        guard let n = found.first?.n, found.allSatisfy({ $0.n == n }) else { return nil }
        let totals = Set(found.compactMap(\.total))
        return totals.count > 1 ? nil : Label(n: n, total: totals.first)
    }

    /// Whether the second disc follows the first by their labels. One of them has to say how many there are.
    private static func follows(_ a: Label, _ b: Label) -> Bool {
        guard b.n == a.n + 1, let total = a.total ?? b.total else { return false }
        return b.n <= total && (a.total == nil || b.total == nil || a.total == b.total)
    }

    /// The folder and those before and after it whose labels go on counting: "CD_0231" says disc 1 of 2, and "CD_0232" disc 2 of 2.
    static func chain(_ dir: String, among all: Set<String>, label: (String) -> Label?) -> [String] {
        let up = Grouping.dirName(dir).0
        guard !dir.isEmpty, let own = label(dir) else { return [dir] }
        let row = all.union([dir]).filter { Grouping.dirName($0).0 == up }.sorted { Names.naturallyBefore($0, $1) }
        guard let at = row.firstIndex(of: dir) else { return [dir] }
        var first = at, last = at, l = own
        while first > 0, l.n > 1, let b = label(row[first - 1]), follows(b, l) { first -= 1; l = b }
        l = own
        while last + 1 < row.count, let b = label(row[last + 1]), follows(l, b) { last += 1; l = b }
        return Array(row[first...last])
    }

    /// In one folder, or in folders that stand side by side.
    static func areNeighbors(_ a: [String], _ b: [String]) -> Bool {
        let x = Set(a.map { Grouping.dirName($0).0 }), y = Set(b.map { Grouping.dirName($0).0 })
        if !x.isDisjoint(with: y) { return true }
        let up = Set((x.union(y)).map { Grouping.dirName($0).0 })
        return up.count == 1 && x.count == 1 && y.count == 1 && !x.contains("") && !y.contains("")
    }

    static func night(_ name: String) -> ShowDate? { DateScanner.scan(tidy(name)).first { $0.isComplete && !$0.isRange }?.dates.first }

    /// The folders that hold the other sides or discs of the show in these folders. `all`: every folder with sound.
    static func others(of mine: [String], among all: Set<String>) -> Set<String> {
        var out = Set<String>()
        for d in mine {
            let (up, name) = Grouping.dirName(d), own = marks(name)
            guard !own.isEmpty else { continue }
            let beside = all.filter { Grouping.dirName($0).0 == up }, isLabel = isBare(name)
            let isAlone = !up.isEmpty && beside.count < 5 && beside.allSatisfy { marks(Grouping.dirName($0).1).keys.contains { own[$0] != nil } }
            for o in all where o != d && !mine.contains(o) {
                let (above, other) = Grouping.dirName(o), theirs = marks(other)
                // "Kites 2 Nov 91 A" and "Kites 3 Nov 91 B" are two nights.
                if let a = night(name), let b = night(other), a != b { continue }
                guard own.contains(where: { m, n in
                    guard let k = theirs[m], k != n else { return false }
                    return isLabel ? above == up && isAlone : m.stem.split(separator: " ").count > 1
                }) else { continue }
                out.insert(o)
            }
        }
        return out
    }
}
