/// One folder whose files or notes name two acts or more. Whoever the show is then given to, half of it is somebody else's: somebody has to look.
extension Draft {
    func askAboutSeveralActs() {
        guard !unit.isSlice, unit.bill == nil, show.tracks.count > 1, !show.questions.contains(where: { $0.topic == .grouping }), let acts = actsInTags ?? actsInNames ?? actsInNotes else { return }
        if let b = show.band.value, acts.allSatisfy({ Facts.related($0, b) }) { return }
        show.band.certainty = min(show.band.certainty, .unsure)
        show.questions.removeAll { $0.topic == .band }
        let list = acts.prefix(4).map { "“\($0)”" }
        show.questions.append(Question(.grouping, "These files seem to be by more than one act: \(list.dropLast().joined(separator: ", ")) and \(list[list.count - 1]). Are they separate shows?"))
    }

    /// First all of one artist's files, then all of another's
    private var actsInTags: [String]? {
        var runs: [(name: String, count: Int)] = []
        for t in show.tracks {
            guard let a = unit.files.first(where: { $0.path == t.file })?.info.tags.artist else { return nil }
            if let l = runs.last, foldKey(l.name) == foldKey(a) { runs[runs.count - 1].count += 1 } else { runs.append((a, 1)) }
        }
        return distinct(runs.filter { $0.count > 1 }.map(\.name), of: runs.count)
    }

    /// "SLEEPERS 1 Long Road" … "TIN ROOF 1 Weather", "Town Hall", "Town Hall 2", "Chapel", "Chapel 2": each name with numbers of its own
    private var actsInNames: [String]? {
        guard unit.files.count > 3, Set(unit.files.map(\.dir)).count == 1 else { return nil }
        // "01 Sleepers - Long Road" … "07 Tin Roof - Weather"
        let fronts = unit.files.compactMap { Self.frontAct($0.stem) }
        if fronts.count == unit.files.count {
            var runs: [(name: String, count: Int)] = []
            for n in fronts { if let l = runs.last, foldKey(l.name) == foldKey(n) { runs[runs.count - 1].count += 1 } else { runs.append((n, 1)) } }
            return runs.allSatisfy { $0.count > 1 } ? distinct(runs.map(\.name), of: runs.count) : nil
        }
        var groups: [(name: String, numbers: [Int])] = []
        for f in unit.files {
            guard let (name, n) = Self.countedAct(f.stem) else { return nil }
            if let i = groups.firstIndex(where: { foldKey($0.name) == foldKey(name) }) { groups[i].numbers.append(n) } else { groups.append((name, [n])) }
        }
        let real = groups.filter { $0.numbers.count > 1 && $0.numbers.min()! < 3 && Set($0.numbers).count == $0.numbers.count }
        guard real.count > 1, groups.count - real.count < real.count, real.map(\.numbers.count).reduce(0, +) * 5 >= unit.files.count * 4 else { return nil }
        return distinct(real.map(\.name), of: groups.count, mayBeTitles: true)
    }

    private static func frontAct(_ stem: String) -> String? {
        let p = splitOn(" - ", stem), n = trim(String(p[0].drop { $0.isNumber || " .-_)".contains($0) }))
        return p.count == 2 && !n.isEmpty ? n : nil
    }

    private static func countedAct(_ stem: String) -> (name: String, n: Int)? {
        var w = stem.split { " _".contains($0) }.map(String.init)
        if let first = w.first, w.count > 2, first.utf8.count < 4, Int(trim(first, ".-)")) != nil { w.removeFirst() }
        let at = w.firstIndex { Int(trim($0, ".-)(")) != nil } ?? w.count
        let name = trim(w[..<min(at, w.count)].joined(separator: " "), " -.")
        guard at > 0, at < 5, at < w.count || at < 4, name.utf8.count > 1, name.utf8.contains(where: { $0.isLetter || $0 >= 0x80 }) else { return nil }
        return (name, at < w.count ? Int(trim(w[at], ".-)("))! : 1)
    }

    /// Whose file is whose, when every file says so and no act is left with a single one. Notes name the acts, but not their files.
    var filesByAct: [[String]]? {
        let files = unit.files.sorted { $0.index < $1.index }
        func parts(_ acts: [String]?, _ name: (AudioFile) -> String?) -> [[String]]? {
            guard let acts else { return nil }
            let named = files.compactMap { f in name(f).map { (path: f.path, name: foldKey($0)) } }, out = Choices.inOrder(named)
            return named.count == files.count && out.count == acts.count && out.allSatisfy { $0.count > 1 } ? out : nil
        }
        if let tags = actsInTags { return parts(tags) { $0.info.tags.artist } }
        let hasFronts = files.allSatisfy { Self.frontAct($0.stem) != nil }
        return parts(actsInNames) { hasFronts ? Self.frontAct($0.stem) : Self.countedAct($0.stem)?.name }
    }

    /// "Side A: THE SLEEPERS" over "Side B: TIN ROOF", or each name alone above its own songs
    private var actsInNotes: [String]? {
        for t in unit.texts where !t.isSidecar && texts.contains(where: { $0.path == t.path && !$0.isGeneral }) {
            let lines = splitLines(String(decoding: Bytes(t.string.utf8.prefix(8000)), as: UTF8.self)).map { trim($0) }
            var said: [(label: String, name: String)] = []
            for l in lines where l.utf8.count < 90 { if let s = Self.labelledAct(l) { said.append(s) } }
            if (2...4).contains(said.count), Set(said.map(\.label)).count == said.count, let a = distinct(said.map(\.name), of: said.count) { return a }
        }
        // "THE SLEEPERS", "Town Hall, Hobart, 23/5/80", songs; then "TIN ROOF", "Mill Hotel, Leeds", songs
        for t in unit.texts where !t.isSidecar && texts.contains(where: { $0.path == t.path && !$0.isGeneral }) {
            let at = Self.headedActs(t.string)
            if (2...5).contains(at.count), let a = distinct(at.map(\.name), of: at.count) { return a }
        }
        for t in texts where !t.isGeneral {
            let blocks = ShowTextParser.blocks(t), names = blocks.compactMap { $0.first?.heading.flatMap(Self.bandHeading) }
            if (2...5).contains(names.count), names.count == blocks.count, blocks.allSatisfy({ $0.count > 1 }), let a = distinct(names, of: names.count) { return a }
        }
        return nil
    }

    /// Names that stand over a line with a day in it, with the songs below
    static func headedActs(_ page: String) -> [(name: String, dates: [ShowDate])] {
        let lines = splitLines(String(decoding: Bytes(page.utf8.prefix(8000)), as: UTF8.self)).map { trim($0) }
        return lines.indices.dropLast(2).compactMap { i in
            guard !lines[i].isEmpty, i == 0 || words(lines[i - 1]).count < 3, bandHeading(lines[i]) != nil, lines[i + 2].utf8.first?.isDigit == true, lines[i + 1].utf8.first?.isDigit == false,
                  let h = DateScanner.scan(Bytes(lines[i + 1].utf8)).first(where: { !$0.readings.isEmpty }) else { return nil }
            return (lines[i], h.dates)
        }
    }

    /// "Side B - TIN ROOF (on before them)", "Seite A: …", "a = Tin Roof, opened". Not "Side A: Long Road, Weather".
    static func labelledAct(_ l: String) -> (label: String, name: String)? {
        let w = l.split(separator: " ", maxSplits: 2).map(String.init)
        guard w.count > 1 else { return nil }
        let first = foldKey(w[0])
        var label = "", rest = ""
        if sideWords.contains(first), w.count > 2, case let k = foldKey(w[1]), (1...2).contains(k.utf8.count) { label = k; rest = w[2] }
        else if w[0].utf8.count == 1, first.utf8.count == 1, first.utf8.first!.isLetter, w[1] == "=", w.count > 2 { label = first; rest = w[2] }
        else { return nil }
        rest = trim(rest, " :=-–.")
        if let cut = rest.firstIndex(where: { "(,;".contains($0) }) {
            // A list of songs
            if rest[cut] != "(", rest.count(where: { $0 == "," }) > 1 || words(String(rest[cut...])).count > 2 { return nil }
            rest = trim(String(rest[..<cut]))
        }
        let k = words(rest)
        guard (1...5).contains(k.count), rest.utf8.count > 1, !rest.contains("/"), !rest.contains(">"), !rest.utf8.contains(where: \.isDigit), ShowTextParser.heading(rest).set == nil, Set(k).isDisjoint(with: noAct) else { return nil }
        return (label, rest)
    }
    static let sideWords: Set<String> = ["side", "seite", "strana", "str", "strona", "lato", "lado", "face", "cara", "kant", "sida", "side a", "puoli", "oldal", "yuz", "сторона", "πλευρα", "tape", "disc", "disk", "cd", "set", "part", "files", "archivos", "dateien", "fichiers"]
    private static let noAct: Set<String> = ["first", "second", "third", "early", "late", "blank", "empty", "leer", "min", "minutes", "same", "continued", "cont", "rest", "missing", "show", "set", "encore", "songs", "interview", "filler", "soundcheck", "band", "both", "acoustic", "electric", "master", "only", "tape", "disc", "recorded", "audience", "soundboard"]

    /// The names, when they are names of two acts at least: no song of the night, no place, no set, and not one of them twice.
    private func distinct(_ names: [String], of count: Int, mayBeTitles: Bool = false) -> [String]? {
        guard names.count > 1, names.count == count || names.count > 2 else { return nil }
        let keys = names.map(foldKey), songs = Set(show.tracks.compactMap { $0.title.value.map(foldKey) })
        guard Set(keys).count == keys.count, mayBeTitles || !keys.allSatisfy(songs.contains), keys.allSatisfy({ $0.utf8.count > 1 }), names.allSatisfy({ ShowTextParser.heading($0).set == nil && !isCounter($0) }) else { return nil }
        for (i, a) in names.enumerated() { for b in names[(i + 1)...] where Facts.related(a, b) || Facts.related(b, a) { return nil } }
        return names
    }
    private func isCounter(_ s: String) -> Bool {
        let w = words(s).map { string(Bytes($0.utf8.filter { !$0.isDigit })) }.filter { !$0.isEmpty }
        return w.joined().utf8.count < 2 || ["set", "list", "setlist", "recording", "recorded", "played", "tracks", "notes"].contains(where: w.contains) || w.allSatisfy { Self.sideWords.contains($0) || Self.noAct.contains($0) || ["track", "trk", "t", "zoom", "dsc", "rec", "recording", "take", "img", "audio", "voice", "file", "song", "titel", "jam", "drums", "space", "tuning", "intro", "outro", "medley", "untitled", "unknown", "reel", "wav", "stereo", "str", "d", "s", "n"].contains($0) || $0.utf8.allSatisfy(\.isDigit) }
    }
}
