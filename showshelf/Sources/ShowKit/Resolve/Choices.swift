/// What the listener decided about joining and dividing. Each choice lists the parts, as audio paths: one show made of all of them, or one show from each.
/// A choice that the rules already agree with changes nothing but the questions.
struct Choices {
    struct Choice { var isOneShow: Bool; var parts: [[String]] }
    var all: [Choice] = []

    init() {}
    init(keepTogether: [[[String]]], keepApart: [[[String]]], files: [InputFile]) {
        guard !keepTogether.isEmpty || !keepApart.isEmpty else { return }
        let here = Set(files.lazy.filter { $0.audio != nil }.map(\.path))
        func known(_ parts: [[String]], _ isOneShow: Bool) -> Choice? {
            var seen = Set<String>()
            let left = parts.map { $0.filter { here.contains($0) && seen.insert($0).inserted } }.filter { !$0.isEmpty }
            return left.count > 1 ? Choice(isOneShow: isOneShow, parts: left) : nil
        }
        all = keepTogether.compactMap { known($0, true) } + keepApart.compactMap { known($0, false) }
    }

    /// The units with the listener's own in place of those that go against a choice.
    func applied(to units: [Unit], _ files: [InputFile]) -> [Unit] {
        guard !all.isEmpty else { return units }
        let named = Set(all.lazy.flatMap { $0.parts.joined() })
        // Only now is it settled which files go together: a page may still divide a folder.
        var units = units.flatMap { u -> [Unit] in
            guard u.files.contains(where: { named.contains($0.path) }), let parts = Draft(Unit(copyOf: u)).partition() else { return [u] }
            for p in parts { p.isFixed = true }
            return parts
        }
        var groups: [(paths: [String], isNew: Bool, choice: Int)?] = units.map { u in
            ((u.files + u.repeats).sorted { $0.index < $1.index }.map(\.path), false, 0)
        }
        func holders(_ paths: [String]) -> [Int] {
            let want = Set(paths)
            return groups.indices.filter { groups[$0]?.paths.contains(where: want.contains) ?? false }
        }
        for (k, c) in all.enumerated() {
            if c.isOneShow {
                let parts = c.parts.flatMap(holders).reduce(into: [Int]()) { if !$0.contains($1) { $0.append($1) } }
                guard parts.count > 1 else { continue }
                let paths = parts.flatMap { groups[$0]!.paths }
                for p in parts { groups[p] = nil }
                groups[parts[0]] = (paths, true, k)
            } else {
                var part: [String: Int] = [:]
                for (n, p) in c.parts.enumerated() { for path in p { part[path] = n } }
                for g in holders(c.parts.flatMap { $0 }) {
                    let paths = groups[g]!.paths
                    guard Set(paths.compactMap { part[$0] }).count > 1 else { continue }
                    // A file that came later goes with its folder, or else with the file before it.
                    var ofFolder: [String: Set<Int>] = [:]
                    for p in paths { if let n = part[p] { ofFolder[Grouping.dirName(p).0, default: []].insert(n) } }
                    var last = paths.lazy.compactMap { part[$0] }.first!, cut: [Int: [String]] = [:]
                    for p in paths {
                        let own = ofFolder[Grouping.dirName(p).0] ?? []
                        last = part[p] ?? (own.count == 1 ? own.first! : last)
                        cut[last, default: []].append(p)
                    }
                    groups[g] = nil
                    for (_, paths) in cut.sorted(by: { $0.key < $1.key }) { groups.append((paths, true, k)) }
                }
            }
        }
        let new = groups.compactMap { $0 }.filter(\.isNew)
        guard !new.isEmpty else { return units }
        units = zip(units, groups).filter { $1?.isNew == false }.map(\.0)
        for (u, n) in zip(Grouping.units(files, fixed: new.map(\.paths)), new) { u.choice = n.choice; units.append(u) }
        return units
    }

    /// Which choice speaks of this show's files, the latest first
    private func index() -> [String: Int] {
        var out: [String: Int] = [:]
        for (k, c) in all.enumerated() { for p in c.parts.joined() { out[p] = k } }
        return out
    }

    /// The listener has answered: nothing more is asked about what belongs together.
    func settleQuestions(_ drafts: [Draft]) {
        guard !all.isEmpty else { return }
        let index = index()
        for d in drafts where d.unit.files.contains(where: { index[$0.path] != nil }) { d.show.questions.removeAll { $0.topic == .grouping } }
    }

    /// The shows that the listener made by taking one apart
    func apart(_ drafts: [Draft]) -> Set<Int> {
        guard all.contains(where: { !$0.isOneShow }) else { return [] }
        let index = index()
        return Set(drafts.indices.filter { n in drafts[n].unit.files.lazy.compactMap { index[$0.path] }.max().map { !all[$0].isOneShow } ?? false })
    }

    /// Tells every show what it was made of or made from. Called last, when the second copies are out.
    func note(_ drafts: [Draft]) {
        Self.noteJoined(drafts); Self.noteDivided(drafts)
        guard !all.isEmpty else { return }
        let index = index()
        for d in drafts { if let k = d.unit.files.lazy.compactMap({ index[$0.path] }).max() { d.show.origin = ShowOrigin(all[k].isOneShow ? .joined : .divided, parts: all[k].parts) } }
    }

    private static func noteJoined(_ drafts: [Draft]) {
        for d in drafts {
            let paths = d.unit.files.sorted { $0.index < $1.index }.map(\.path)
            if let parts = d.couldBeSeveral { d.show.origin = ShowOrigin(.joined, parts: parts); continue }
            let dirs = paths.map { splitPath(Grouping.dirName($0).0) }
            guard let first = dirs.first, dirs.contains(where: { $0 != first }) else { continue }
            let above = dirs.reduce(first) { a, b in Array(zip(a, b).prefix { $0 == $1 }.map(\.0)) }.count
            d.show.origin = ShowOrigin(.joined, parts: inOrder(zip(paths, dirs).map { ($0, $1.count > above ? $1[above] : "") }))
        }
    }

    /// The paths by name, in the order the names first come up
    static func inOrder(_ named: [(path: String, name: String)]) -> [[String]] {
        var at: [String: Int] = [:], out: [[String]] = []
        for (path, name) in named { if let i = at[name] { out[i].append(path) } else { at[name] = out.count; out.append([path]) } }
        return out
    }

    /// A folder that held more shows than this is a shelf: nobody ever took it for one show, and every show would carry the whole list.
    private static let heap = 50

    private static func noteDivided(_ drafts: [Draft]) {
        var folders: [String: [Int]] = [:]
        for (n, d) in drafts.enumerated() {
            var own = Set(d.unit.files.map { Grouping.dirName($0.path).0 })
            if d.unit.isSlice { own.insert(d.unit.folder + "/") }
            for f in own { folders[f, default: []].append(n) }
        }
        // Neighbors by their names, with nothing to say whether they are one show
        for (n, d) in drafts.enumerated() where d.unit.mayBePart && d.show.questions.contains(where: { $0.topic == .grouping }) {
            guard let first = d.unit.mayBelongTo.first else { continue }
            folders["\u{1}" + first, default: []].append(n)
        }
        // Folders that share a show are one.
        var root = Array(drafts.indices)
        func top(_ n: Int) -> Int { var n = n; while root[n] != n { n = root[n] }; return n }
        for list in folders.values { for n in list { let a = top(n), b = top(list[0]); root[max(a, b)] = min(a, b) } }
        for list in Dictionary(grouping: drafts.indices, by: top).values where list.count > 1 && list.count <= heap {
            let parts = list.map { n in drafts[n].unit.files.sorted { $0.index < $1.index } }.sorted { $0[0].index < $1[0].index }.map { $0.map(\.path) }
            for n in list { drafts[n].show.origin = ShowOrigin(.divided, parts: parts) }
        }
    }
}

extension Draft {
    /// The parts of one folder that asks whether it is several shows, where its files tell the parts
    var couldBeSeveral: [[String]]? {
        guard show.questions.contains(where: { $0.topic == .grouping }) else { return nil }
        return filesByStyle ?? filesByBand?.parts ?? filesByAct
    }
}

extension Grouping {
    /// One show out of exactly these files. What the rules know about a folder still counts, but not which files belong to it.
    static func chosen(_ order: [String], among all: [AudioFile], homes home: (String) -> Home, plain: (String) -> Home, texts: [String: [TextFile]], images: [String: [String]]) -> Unit {
        let paths = Set(order)
        var files = all.filter { paths.contains($0.path) }
        let u = Unit(folder: ""), dirs = files.map(\.dir).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        u.isFixed = true
        guard let first = dirs.first else { return u }
        for dir in dirs {
            let at = files.indices.filter { files[$0].dir == dir }, read = FileNames.parse(at.map { files[$0].stem })
            let parsed = FileNames.withoutCounters(at.map { files[$0].stem }, read, seconds: at.map { files[$0].seconds }) ?? read
            for (i, name) in zip(at, parsed) { files[i].name = name }
        }
        let shared = Set(dirs.map { home($0).folder })
        // Cut out of a joined show, a folder is read under its own name again.
        let isWhole = shared.count == 1 && all.allSatisfy { paths.contains($0.path) || home($0.dir).folder != shared.first! }
        u.folder = isWhole ? shared.first! : plain(first).folder
        // Each folder's own count of discs, when it has one. Otherwise they follow each other as they stand.
        let parts = dirs.map { (isWhole ? home($0) : plain($0)).part }, counts = parts.compactMap { $0?.disc }
        let isCounted = counts.count == dirs.count && Set(counts).count == counts.count || parts.contains { $0?.set != nil }
        for i in files.indices {
            let n = dirs.firstIndex(of: files[i].dir)!
            files[i].part = dirs.count < 2 || isCounted ? parts[n] : PartName(stem: "", disc: n + 1)
        }
        u.files = files
        // Which of the texts beside the files are about these, and not about what was cut off
        var holds: [String: (mine: Bool, others: Bool)] = [:]
        for f in all {
            let isMine = paths.contains(f.path)
            var d = f.dir
            while true {
                let h = holds[d] ?? (false, false)
                holds[d] = (h.mine || isMine, h.others || !isMine)
                if d.isEmpty { break }
                d = dirName(d).0
            }
        }
        u.isSlice = dirs.contains { d in all.contains { $0.dir == d && !paths.contains($0.path) } }
        func isOthers(_ dir: String) -> Bool { var d = dir; while holds[d] == nil, !d.isEmpty { d = dirName(d).0 }; return holds[d]?.mine == false }
        func isAbout(_ t: TextFile, _ f: AudioFile) -> Bool { f.stem == t.stem || t.stem.utf8.count > 5 && f.stem.hasPrefix(t.stem) }
        let keys = dirs.map { home($0).key }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        u.texts = keys.flatMap { texts[$0] ?? [] }.filter { t in
            !isOthers(t.dir) && (files.contains { isAbout(t, $0) } || !all.contains { $0.dir == t.dir && isAbout(t, $0) })
        }
        u.images = keys.flatMap { images[$0] ?? [] }.filter { !isOthers(dirName($0).0) }.sorted()
        takeNamesFromChecksums(u)
        dropRepeats(u)
        u.labels = Set(u.files.flatMap { [$0.stem.lowercased(), $0.name.label] }.filter { !$0.isEmpty })
        if u.isSlice {
            let said = u.files.compactMap(\.name.date)
            if let d = said.first, said.allSatisfy({ $0.dates == d.dates }) { u.sliceDate = d }
            let days = Set(u.files.map(\.name.showOfDay)), families = Set(u.files.map(\.name.family))
            if days.count == 1, let d = days.first! { u.showOfDay = d }
            if families.count == 1 { u.family = families.first! }
        }
        // "a01 … a05" and "b01 … b04" in one folder count twice from one: they follow each other as the listener's parts do.
        if dirs.count == 1, u.files.allSatisfy({ $0.part == nil && $0.name.code != nil && $0.name.code!.disc == nil }), Set(u.files.map { $0.name.code!.track }).count < u.files.count {
            var seen = Set<String>(), disc = 1, discs: [String: Int] = [:], at: [String: Int] = [:]
            for (i, f) in u.files.enumerated() { at[f.path] = i }
            for p in order { if let i = at[p] { if !seen.insert("\(u.files[i].name.code!.track).\(u.files[i].name.code!.sub)").inserted { seen = []; disc += 1; seen.insert("\(u.files[i].name.code!.track).\(u.files[i].name.code!.sub)") }; discs[p] = disc } }
            for i in u.files.indices { u.files[i].part = PartName(stem: "", disc: discs[u.files[i].path] ?? 1) }
        }
        return u
    }
}
