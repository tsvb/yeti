/// Works out which file plays when.
enum RunningOrder {
    struct Slot: Comparable, Hashable {
        var a: Int, b: Int, c: Int, d: Int
        static func < (x: Slot, y: Slot) -> Bool { (x.a, x.b, x.c, x.d) < (y.a, y.b, y.c, y.d) }
    }

    private static func setRank(_ s: SetName) -> Int {
        switch s { case .soundcheck: -1; case .set(let n): n; case .encore(let n): 50 + n }
    }

    /// Slots from file names, or from tags; nil unless they place every file and no two alike.
    private static func slots(_ files: [AudioFile], names: Bool) -> [Slot]? {
        var out: [Slot] = [], seen = Set<Slot>()
        for f in files {
            let code = f.name.code, t = f.info.tags
            guard let track = names ? code?.track : t.track else { return nil }
            let disc = names ? (code?.disc ?? f.part?.disc ?? (f.part?.set == nil && code?.set == nil ? (t.disc ?? 0) : 0)) : (t.disc ?? f.part?.disc ?? code?.disc ?? 0)
            let set = (names ? code?.set : nil) ?? f.part?.set
            // A disc folder beats a set folder: "CD2 (Set 1 cont.)".
            let s = Slot(a: disc, b: set.map { disc > 0 && f.part?.disc != nil ? 0 : setRank($0) } ?? 0, c: track, d: names ? code?.sub ?? 0 : 0)
            guard seen.insert(s).inserted else { return nil }
            out.append(s)
        }
        // Discs named on some files only can't be compared with the rest.
        let discs = Set(out.map(\.a))
        if discs.contains(0), !discs.isSubset(of: [0, PartName.bonus]) { return nil }
        return out
    }

    static func natural(_ a: String, _ b: String) -> Bool {
        let x = Bytes(a.utf8), y = Bytes(b.utf8)
        var i = 0, j = 0
        while i < x.count, j < y.count {
            if x[i].isDigit, y[j].isDigit {
                var u = 0, v = 0
                while i < x.count, x[i].isDigit { u = min(u * 10 + Int(x[i] - 48), 1 << 40); i += 1 }
                while j < y.count, y[j].isDigit { v = min(v * 10 + Int(y[j] - 48), 1 << 40); j += 1 }
                if u != v { return u < v }
            } else {
                let p = x[i].lower, q = y[j].lower
                if p != q { return p < q }
                i += 1; j += 1
            }
        }
        return x.count - i < y.count - j
    }

    static func find(_ files: [AudioFile], sidecars: [[String]], lists: [TrackList], titles: [CleanTitle?]) -> (order: [Int], certainty: Certainty, question: Question?) {
        let all = Array(files.indices)
        guard files.count > 1 else { return (all, .sure, nil) }
        func sorted(_ s: [Slot]) -> [Int] { all.sorted { s[$0] < s[$1] } }
        func unbroken(_ s: [Slot]) -> Bool {
            let o = s.sorted()
            for (p, q) in zip(o, o.dropFirst()) {
                if p.a == q.a, p.b == q.b { if q.c > p.c + 1 { return false } } else if q.c > 2, q.c != p.c + 1 { return false }
            }
            return true
        }
        // Lists of files, from .m3u, .md5, .ffp and .cue
        var listed: [Int]?
        var byName: [String: Int] = [:]
        for i in all { byName[files[i].stem.lowercased()] = i }
        for names in sidecars where names.count >= files.count {
            var got: [Int] = [], seen = Set<Int>()
            for n in names { if let i = byName[stem(n).0.lowercased()], seen.insert(i).inserted { got.append(i) } }
            if got.count == files.count { listed = got; break }
        }
        /// Share of neighbors that also go forward in the text's list of songs.
        func follows(_ o: [Int]) -> Double? {
            for l in lists where l.tracks.count >= 3 {
                let keys = l.tracks.map { foldKey($0.title) }
                var at: [Int] = [], last = -1
                for i in o {
                    guard let t = titles[i].map({ foldKey($0.title) }) else { continue }
                    let hits = keys.indices.filter { Songs.similar(keys[$0], t) >= 0.8 }
                    guard let h = hits.first(where: { $0 > last }) ?? hits.first else { continue }
                    at.append(h); last = h
                }
                guard at.count * 2 >= o.count, at.count >= 3 else { continue }
                return Double(zip(at, at.dropFirst()).filter { $0 < $1 }.count) / Double(at.count - 1)
            }
            return nil
        }

        /// Some program numbered them by the alphabet. A page has them as they were played.
        func isABC(_ o: [Int]) -> Bool {
            let keys = o.compactMap { i in titles[i].map { foldKey($0.title) } }
            return keys.count == files.count && keys.count > 4 && Set(keys).count == keys.count && zip(keys, keys.dropFirst()).allSatisfy { $0 < $1 }
        }

        let n = slots(files, names: true), t = slots(files, names: false)
        if let n, let t {
            let a = sorted(n), b = sorted(t)
            if a == b { if isABC(a), let c = fromText(files, lists, titles), c != a { return (c, .likely, nil) }; return (a, .sure, nil) }
            if let x = follows(a), let y = follows(b), abs(x - y) > 0.15 { return (x > y ? a : b, .likely, nil) }
            if let listed { if listed == a { return (a, .likely, nil) }; if listed == b { return (b, .likely, nil) } }
            let good = unbroken(n), fine = unbroken(t)
            if good != fine { return (good ? a : b, .likely, nil) }
            return (a, .unsure, Question(.order, "The file names and the tags number these songs differently. Which order is right?", choices: ["File names", "Tags"]))
        }
        if let n {
            let a = sorted(n)
            if isABC(a), let b = fromText(files, lists, titles) { return (b, .likely, nil) }
            if let x = follows(a), x < 0.6, let b = fromText(files, lists, titles) { return (b, .likely, nil) }
            return (a, unbroken(n) || listed == a ? .sure : .likely, nil)
        }
        if let t { let b = sorted(t); return (b, unbroken(t) || listed == b ? .sure : .likely, nil) }
        if let b = fromText(files, lists, titles) { return (b, .likely, nil) }
        if let listed { return (listed, .likely, nil) }

        // Two folders both start at 1, or a file or two has no number.
        let coded = all.filter { files[$0].name.code != nil }
        let byPath = all.sorted { natural(files[$0].path, files[$1].path) }
        if coded.count == files.count {
            var seen = Set<String>()
            let clash = files.contains { f in let c = f.name.code!; return !seen.insert("\(f.dir)|\(c.disc ?? 0)|\(c.track)|\(c.sub)|\(c.set.map(setRank) ?? 0)").inserted }
            if !clash { return (byPath, .likely, nil) }
        }
        if coded.count * 10 >= files.count * 8, files.count - coded.count <= 2, coded.count < files.count {
            let o = coded.sorted { natural(files[$0].path, files[$1].path) } + all.filter { files[$0].name.code == nil }
            return (o, .unsure, Question(.order, "Where does “\(files[o.last!].stem)” belong in this show?"))
        }
        // "hl tape side 1", "hl tape side 2": one number tells the names apart, and none is left out.
        let parts = all.map { i in Bytes(files[i].stem.utf8).split(whereSeparator: \.isDigit).map { string($0).lowercased() } }
        let numbers = all.map { i in Bytes(files[i].stem.utf8).split { !$0.isDigit }.map { string($0) } }
        if Set(parts).count == 1, Set(numbers.map(\.count)).count == 1, let width = numbers.first?.count, Set(files.map(\.dir)).count == 1 {
            let apart = (0..<width).filter { k in Set(numbers.map { $0[k] }).count > 1 }
            if apart.count == 1, case let told = numbers.compactMap({ Int($0[apart[0]]) }).sorted(), told.count == files.count, let one = told.first, one < 2, told == Array(one..<(one + files.count)) { return (byPath, .likely, nil) }
        }
        // "IMG_4410 audio", "IMG_4412 audio": a camera or phone counts up, with gaps.
        let shapes = all.map { i in Bytes(files[i].stem.utf8).split(whereSeparator: \.isDigit).map { Array($0) } }, runs = all.compactMap { i in Bytes(files[i].stem.utf8).split { !$0.isDigit }.map { string($0) }.max { $0.utf8.count < $1.utf8.count } }
        if files.count > 2, Set(shapes).count == 1, runs.count == files.count, Set(runs).count == runs.count, runs.allSatisfy({ (3...10).contains($0.utf8.count) && $0.utf8.count == runs[0].utf8.count }) { return (byPath, .likely, nil) }
        return (byPath, .unsure, Question(.order, "These files aren't numbered. What order were the songs played in?"))
    }

    private static func fromText(_ files: [AudioFile], _ lists: [TrackList], _ titles: [CleanTitle?]) -> [Int]? {
        for l in lists where l.tracks.count >= files.count - 1 && l.tracks.count <= 400 {
            let keys = l.tracks.map { foldKey($0.title) }
            var used = Set<Int>(), place = [Int](repeating: -1, count: files.count), missing = 0
            for i in files.indices {
                guard let t = titles[i].map({ foldKey($0.title) }) else { missing += 1; continue }
                var best = -1, score = 0.0
                for k in keys.indices where !used.contains(k) { let s = Songs.similar(keys[k], t); if s > score { score = s; best = k } }
                if score >= 0.7 { place[i] = best; used.insert(best) } else { missing += 1 }
            }
            if missing == 0 { return files.indices.sorted { place[$0] < place[$1] } }
        }
        return nil
    }
}
