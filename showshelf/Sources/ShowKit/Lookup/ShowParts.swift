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
