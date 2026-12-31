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

    static func restore(_ r: inout SortResult, _ back: [String: String]) {
        func real(_ p: String) -> String { back[p] ?? p }
        func folders(_ f: [String], _ files: [String]) -> [String] {
            files.contains { back[$0] != nil } ? files.map { Grouping.dirName(real($0)).0 }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } } : f
        }
        for i in r.shows.indices {
            r.shows[i].folders = folders(r.shows[i].folders, r.shows[i].tracks.map(\.file))
            for t in r.shows[i].tracks.indices { r.shows[i].tracks[t].file = real(r.shows[i].tracks[t].file) }
            for d in r.shows[i].duplicates.indices {
                r.shows[i].duplicates[d].folder = folders([r.shows[i].duplicates[d].folder], r.shows[i].duplicates[d].files).first ?? r.shows[i].duplicates[d].folder
                r.shows[i].duplicates[d].files = r.shows[i].duplicates[d].files.map(real)
            }
            r.shows[i].textFile = r.shows[i].textFile.map(real); r.shows[i].artwork = r.shows[i].artwork.map(real)
        }
        r.loose = r.loose.map(real)
    }
}
