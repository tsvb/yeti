/// "Shows~Phish~1998-04-03 Nassau Coliseum~01 Mike's Song.mp3": a player or a drive that knew no folders kept them in the names. Read as folders again.
enum Flattened {
    private static let signs: [UInt8] = [126, 92, 124]

    /// The files under the paths they once had, and the way back; nil when no folder is of this kind.
    static func undo(_ files: [InputFile]) -> (files: [InputFile], back: [String: String])? {
        guard files.contains(where: { $0.audio != nil && $0.path.utf8.contains(where: signs.contains) }) else { return nil }
        var dirs: [String: [Int]] = [:]
        for (i, f) in files.enumerated() where f.audio != nil { dirs[Grouping.dirName(f.path).0, default: []].append(i) }
        var signOf: [String: UInt8] = [:]
        for (d, list) in dirs where list.count > 2 {
            // Every song's name holds the sign twice or more: folder, folder, song.
            signOf[d] = signs.first { s in list.allSatisfy { Grouping.dirName(files[$0].path).1.utf8.count(where: { $0 == s }) > 1 } }
        }
        guard !signOf.isEmpty else { return nil }
        var out = files, back: [String: String] = [:]
        for i in files.indices {
            let (d, name) = Grouping.dirName(files[i].path)
            guard let s = signOf[d], name.utf8.contains(s) else { continue }
            let p = (d.isEmpty ? "" : d + "/") + name.utf8.split(separator: s).map { trim(String(Substring($0))) }.filter { !$0.isEmpty }.joined(separator: "/")
            guard back[p] == nil else { return nil }
            out[i].path = p; back[p] = files[i].path
        }
        return (out, back)
    }

    /// `hasFolders`: only files had other names.
    static func restore(_ r: inout SortResult, _ back: [String: String], hasFolders: Bool = false) {
        func real(_ p: String) -> String { back[p] ?? p }
        func folders(_ f: [String], _ files: [String]) -> [String] {
            !hasFolders && files.contains { back[$0] != nil } ? files.map { Grouping.dirName(real($0)).0 }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } } : f
        }
        for i in r.shows.indices {
            r.shows[i].folders = folders(r.shows[i].folders, r.shows[i].tracks.map(\.file))
            for t in r.shows[i].tracks.indices { r.shows[i].tracks[t].file = real(r.shows[i].tracks[t].file) }
            for d in r.shows[i].duplicates.indices {
                r.shows[i].duplicates[d].folder = folders([r.shows[i].duplicates[d].folder], r.shows[i].duplicates[d].files).first ?? r.shows[i].duplicates[d].folder
                r.shows[i].duplicates[d].files = r.shows[i].duplicates[d].files.map(real)
            }
            if let o = r.shows[i].origin { r.shows[i].origin = ShowOrigin(o.kind, parts: o.parts.map { $0.map(real) }) }
            r.shows[i].textFile = r.shows[i].textFile.map(real); r.shows[i].artwork = r.shows[i].artwork.map(real)
        }
        r.loose = r.loose.map(real)
    }
}

/// "03 Juliette/Dixie Chicken.flac" beside "02 Two Trains.flac" and "04 Tin Roof.flac": the slash is the song title's, and the disk made a folder of it.
enum CutTitles {
    /// The files with their titles whole again, and the way back; nil when no title was cut.
    static func undo(_ files: [InputFile]) -> (files: [InputFile], back: [String: String])? {
        // Every folder's own songs, and the folders under it that hold one file and nothing else.
        var songs: [String: [Int]] = [:], held: [String: Int] = [:], one: [String: Int] = [:]
        for (i, f) in files.enumerated() {
            var d = Grouping.dirName(f.path).0
            if f.audio != nil { songs[d, default: []].append(i) }
            while !d.isEmpty { held[d, default: 0] += 1; one[d] = i; d = Grouping.dirName(d).0 }
        }
        var cut: [String: [(dir: String, file: Int)]] = [:]
        for (d, n) in held where n == 1 {
            let (up, name) = Grouping.dirName(d)
            guard let i = one[d], files[i].audio != nil, (songs[up]?.count ?? 0) > 1, name.utf8.contains(where: \.isDigit), NameParser.part(name) == nil, !Grouping.isFormatFolder(name) else { continue }
            cut[up, default: []].append((d, i))
        }
        var out = files, back: [String: String] = [:]
        for (up, list) in cut.sorted(by: { $0.key < $1.key }) {
            let own = songs[up]!, parsed = FileNames.parse(own.map { stem(Grouping.dirName(files[$0].path).1).0 } + list.map { Grouping.dirName($0.dir).1 })
            func place(_ n: Int) -> String? { parsed[n].code.map { "\($0.disc ?? 0).\($0.set.map { "\($0)" } ?? "")" } }
            var taken: [String: Set<Int>] = [:]
            for n in parsed.indices { if let p = place(n) { taken[p, default: []].insert(parsed[n].code!.track) } }
            for (k, (dir, i)) in list.enumerated() {
                let n = own.count + k
                // "03 1994-07-19 Ebbets Field" is a show of its own, unless every song has that night.
                if let d = parsed[n].date, d.isComplete, !own.indices.allSatisfy({ parsed[$0].date?.dates == d.dates }) { continue }
                guard let p = place(n), let t = parsed[n].code?.track, parsed.indices.allSatisfy({ $0 == n || place($0) != p || parsed[$0].code!.track != t }) else { continue }
                // It closes a gap: with it the count runs on from one, or past the last song on both sides.
                let all = taken[p]!
                guard all.count > 1 || taken.count > 1, t == 1 ? all.contains(2) || all.count == 1 : all.contains(t - 1) else { continue }
                let rest = String(files[i].path.dropFirst(dir.count + 1)), whole = (up.isEmpty ? "" : up + "/") + Grouping.dirName(dir).1 + "\u{2215}" + splitOn("/", rest).joined(separator: "\u{2215}")
                out[i].path = whole; back[whole] = files[i].path
            }
        }
        return back.isEmpty ? nil : (out, back)
    }
}
