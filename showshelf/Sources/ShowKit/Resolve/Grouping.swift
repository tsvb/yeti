/// The files of one copy of one show, before anything is decided about them.
final class Unit {
    /// Folder that names the show, without "CD1" or "flac" below it. "" is the chosen folder itself.
    var folder: String
    var files: [AudioFile] = []
    var texts: [TextFile] = []
    /// Lists of many shows found above this folder.
    var lists: [TextFile] = []
    /// Text files above this folder that may be about it and its neighbors.
    var shared: [TextFile] = []
    /// Labels and names of every file in the folder this was cut from.
    var labels: Set<String> = []
    /// Second copies of a file inside the folder.
    var repeats: [AudioFile] = []
    /// Which section of which text file this slice is.
    var section: (path: String, date: ShowDate?)?
    var images: [String] = []
    /// The band and songs of this part of a shared bill, when one folder holds several bands.
    var bill: (band: String, tracks: [TextTrack])?
    /// Early or late, from a folder or file name.
    var showOfDay: String?
    /// Set when one folder held several shows and this is a slice of it.
    var isSlice = false
    /// Date carried by this slice's own file names or tags.
    var sliceDate: DateHit?
    /// Extra songs from another night at the end of a folder.
    /// "1 Doc Watson", "2 Tim O'Brien": the number is only the folder's place in line.
    var isNumbered = false
    var isFiller = false, isElsewhere = false
    init(folder: String) { self.folder = folder }
    var dirs: [String] {
        var out: [String] = []
        for f in files where !out.contains(f.dir) { out.append(f.dir) }
        return out
    }
}

struct AudioFile {
    var index: Int
    var path: String
    var dir: String
    var stem: String
    var ext: String
    var size: Int64
    var info: AudioInfo
    var name = ParsedFileName()
    /// Disc or set from a folder such as "CD2".
    var part: PartName?
    var seconds: Double? { info.seconds }
}

final class TextFile {
    let path: String, dir: String, stem: String, ext: String
    let bytes: Bytes
    init(path: String, dir: String, stem: String, ext: String, bytes: Bytes) { self.path = path; self.dir = dir; self.stem = stem; self.ext = ext; self.bytes = bytes }
    lazy var string: String = TextFileDecoding.decode(bytes, ext: ext)
    lazy var nameDate: DateHit? = DateScanner.scan(stem).first(where: \.isComplete)
    lazy var isShelfList: Bool = !isSidecar && ShowTextParser.shelfList(string, [:]).count > 1
    lazy var catalog: [Int: String] = isSidecar || bytes.count > 1_000_000 ? [:] : Catalog.pages(string)
    lazy var hashList = ShowTextParser.parseHashList(string)
    lazy var cue = CueSheet.parse(string)
    lazy var playlist = PlayList.parse(string)
    /// A list of checksums, a play list, a cue sheet or a ripper's log rather than words about the show.
    var isSidecar: Bool { ["md5", "ffp", "st5", "sfv", "cue", "m3u", "m3u8", "log"].contains(ext) }
}

enum Grouping {
    private static let formatFolders: Set<String> = ["flac", "flac16", "flac24", "flac 16", "flac 24", "mp3", "mp3s", "shn", "wav", "wavs", "aiff", "alac", "m4a", "aac", "audio", "music", "ogg", "16bit", "24bit", "16 bit", "24 bit",
        "16 44", "24 48", "24 96", "tracks", "files", "lossless", "lossy", "320", "v0", "mp3 v0", "mp3 320", "flac files", "mp3 files", "apple lossless", "itunes"]
    private static let sideFolders: Set<String> = ["info", "text", "txt", "docs", "art", "artwork", "scans", "covers", "cover", "images", "photos", "pics", "checksums", "md5", "ffp", "fingerprints", "notes", "extras", "info files", "text files"]

    static func isFormatFolder(_ name: String) -> Bool {
        let k = foldKey(name)
        if formatFolders.contains(k) { return true }
        let w = k.split(separator: " ")
        return !w.isEmpty && w.allSatisfy { NameParser.isTechnical(String($0)) && NameParser.sourceKind(String($0)) == nil }
    }

    struct Home { var folder: String; var key: String; var format: String; var part: PartName? }

    /// Walks up past "CD1", "flac" and "artwork" to the folder that names the show.
    /// `numbered`: folders called just "1", "2", "3" that sit side by side.
    static func home(_ dir: String, numbered: Set<String> = []) -> Home {
        var comps = splitPath(dir)
        var part: PartName?, format = ""
        while let last = comps.last {
            let k = foldKey(last)
            if sideFolders.contains(k) { comps.removeLast(); continue }
            if isFormatFolder(last), format.isEmpty { format = k; comps.removeLast(); continue }
            guard let p = numbered.contains(comps.joined(separator: "/")) ? PartName(stem: "", disc: Int(last)) : NameParser.part(last) else { break }
            var merged = p
            if let q = part { merged.disc = q.disc ?? p.disc; merged.set = q.set ?? p.set }
            part = merged
            if p.stem.isEmpty { comps.removeLast(); continue }
            let parent = comps.dropLast().joined(separator: "/")
            return Home(folder: (parent.isEmpty ? "" : parent + "/") + last, key: parent + "/" + foldKey(p.stem) + "\u{1}", format: format, part: part)
        }
        let folder = comps.joined(separator: "/")
        return Home(folder: folder, key: folder, format: format, part: part)
    }

    static func dirName(_ path: String) -> (String, String) {
        let b = Bytes(path.utf8)
        guard let slash = b.lastIndex(of: 47) else { return ("", path) }
        return (string(b[..<slash]), string(b[(slash + 1)...]))
    }

    private static func isJunk(_ path: String, _ name: String) -> Bool {
        name.hasPrefix("._") || path.hasPrefix("__MACOSX/") || path.contains("/__MACOSX/") || path.contains("/.Trash")
    }

    /// "show/1", "show/2", "show/3" are discs; "1977/5/8" is a date.
    private static func numberedFolders(_ files: [InputFile]) -> Set<String> {
        var kids: [String: Set<Int>] = [:], seen = Set<String>()
        for f in files where f.audio != nil {
            let (dir, _) = dirName(f.path)
            guard seen.insert(dir).inserted else { continue }
            let (parent, name) = dirName(dir)
            if name.utf8.count <= 2, let n = Int(name), n > 0, n < 13 { kids[parent, default: []].insert(n) }
        }
        var out = Set<String>()
        for (p, k) in kids where k.count > 1 && k.count < 10 && k.max() == k.count {
            let last = dirName(p).1
            if Int(last) != nil || last.isEmpty { continue }
            for n in k { out.insert(p + "/\(n)"); out.insert(p + "/0\(n)") }
        }
        return out
    }

    static func units(_ files: [InputFile]) -> [Unit] {
        var homes: [String: Home] = [:]
        let numbered = numberedFolders(files)
        func home(_ d: String) -> Home { if let h = homes[d] { return h }; let h = Self.home(d, numbered: numbered); homes[d] = h; return h }
        // "reel 2" and "reel 3", each with its own page about its own night, are no discs of one show.
        var pages: [String: [String: Set<ShowDate>]] = [:]
        for f in files { if let t = f.text, !t.isEmpty, t.count < 100_000 {
            let (dir, name) = dirName(f.path), h = home(dir), (st, ext) = stem(name)
            guard h.part != nil, h.folder != dir || h.key != dir else { continue }
            let p = TextFile(path: f.path, dir: dir, stem: st, ext: ext, bytes: t)
            guard !p.isSidecar, let d = ShowTextParser.topDate(p.string) else { continue }
            pages[h.key, default: [:]][dir, default: []].formUnion(d)
        } }
        for (key, list) in pages where list.count > 1 {
            guard list.values.contains(where: { a in list.values.contains { $0.isDisjoint(with: a) } }) else { continue }
            for f in files where f.audio != nil || f.text != nil { let d = dirName(f.path).0; if home(d).key == key, home(d).part != nil { homes[d] = Home(folder: d, key: d, format: "", part: nil) } }
        }
        // "Tape 29", "Tape 30" under a list that gives each number a night of its own
        let folders = Set(files.lazy.filter { $0.audio != nil }.map { dirName($0.path).0 })
        var above: [String: [String]] = [:]
        for d in folders { let (p, name) = dirName(d); if Catalog.number(ofFolder: name) != nil { above[p, default: []].append(d) } }
        if !above.isEmpty { for f in files { if let t = f.text, !t.isEmpty, t.count < 1_000_000 {
            let (dir, name) = dirName(f.path), (st, ext) = stem(name)
            guard let below = above[dir], below.count > 1 else { continue }
            let list = TextFile(path: f.path, dir: dir, stem: st, ext: ext, bytes: t).catalog
            let hit = below.filter { list[Catalog.number(ofFolder: dirName($0).1)!] != nil }
            if hit.count > 1 { for d in hit { homes[d] = Home(folder: d, key: d, format: "", part: nil) } }
        } } }
        var groups: [String: [AudioFile]] = [:], order: [String] = []
        var texts: [String: [TextFile]] = [:], images: [String: [String]] = [:]

        for (n, f) in files.enumerated() {
            let (dir, name) = dirName(f.path)
            if isJunk(f.path, name) { continue }
            let (st, ext) = stem(name)
            if let a = f.audio {
                let h = home(dir), key = h.key + "\u{2}" + h.format
                if groups[key] == nil { order.append(key) }
                groups[key, default: []].append(AudioFile(index: n, path: f.path, dir: dir, stem: st, ext: ext, size: f.size, info: a, part: h.part))
            } else if let t = f.text, !t.isEmpty {
                texts[home(dir).key, default: []].append(TextFile(path: f.path, dir: dir, stem: st, ext: ext, bytes: t))
            } else if ["jpg", "jpeg", "png", "gif", "webp", "tif", "tiff"].contains(ext) { images[home(dir).key, default: []].append(f.path) }
        }

        var units: [Unit] = []
        for key in order {
            var members = groups[key]!
            // Names are read a folder at a time.
            var byDir: [String: [Int]] = [:]
            for i in members.indices { byDir[members[i].dir, default: []].append(i) }
            for (_, idx) in byDir {
                let parsed = FileNames.parse(idx.map { members[$0].stem })
                for (k, i) in idx.enumerated() { members[i].name = parsed[k] }
            }
            let u = Unit(folder: home(members[0].dir).folder)
            u.files = members
            let homeKey = String(key.split(separator: "\u{2}", omittingEmptySubsequences: false)[0])
            u.texts = texts[homeKey] ?? []
            u.images = (images[homeKey] ?? []).sorted()
            takeNamesFromChecksums(u)
            dropRepeats(u)
            u.labels = Set(members.flatMap { [$0.stem.lowercased(), $0.name.label] }.filter { !$0.isEmpty })
            units.append(contentsOf: split(u))
        }

        // Neighbors that all begin with a number of their own
        var row: [String: [(Unit, Int)]] = [:]
        for u in units { let (p, name) = dirName(u.folder); if name.utf8.first?.isDigit == true, let n = Int(name.prefix { $0.isNumber }), name.utf8.prefix(5).contains(32) || name.utf8.prefix(4).contains(46), name.utf8.contains(where: \.isLetter), n < 2000 { row[p, default: []].append((u, n)) } }
        for list in row.values where list.count > 1 && Set(list.map(\.1)).count == list.count { for (u, _) in list { u.isNumbered = true } }

        // Text files that sit above the shows go to the show they name.
        var byFolder: [String: [Unit]] = [:]
        for u in units {
            var comps = splitPath(u.folder)
            while !comps.isEmpty { comps.removeLast(); byFolder[comps.joined(separator: "/"), default: []].append(u) }
        }
        let own = Set(groups.keys.map { String($0.split(separator: "\u{2}", omittingEmptySubsequences: false)[0]) })
        for (key, list) in texts where !own.contains(key) {
            guard let below = byFolder[key.hasSuffix("\u{1}") ? "" : key], below.count < 5000 else { continue }
            for t in list {
                if below.count > 1, t.isShelfList { for u in below { u.lists.append(t) }; continue }
                if !t.catalog.isEmpty {
                    let mine = below.map { u in splitPath(u.folder).dropFirst(splitPath(key).count).first.flatMap(Catalog.number(ofFolder:)).flatMap { t.catalog[$0] } }
                    if mine.contains(where: { $0 != nil }) {
                        for (u, p) in zip(below, mine) { if let p { u.texts.append(TextFile(path: t.path, dir: t.dir, stem: t.stem, ext: "txt", bytes: Bytes(p.utf8))) } }
                        continue
                    }
                }
                if below.count == 1 { below[0].texts.append(t); continue }
                var taken = false
                let k = foldKey(t.stem), compact = k.split(separator: " ").joined()
                for u in below {
                    let name = splitPath(u.folder).last ?? ""
                    let uk = foldKey(name)
                    if uk == k || (compact.utf8.count > 5 && uk.split(separator: " ").joined().hasPrefix(compact)) { u.texts.append(t); taken = true; continue }
                    if let d = t.nameDate, let e = DateScanner.scan(name).first(where: \.isComplete) ?? u.files.first?.name.date, !Set(d.dates).isDisjoint(with: e.dates) { u.texts.append(t); taken = true }
                }
                if !taken, below.count <= 40, !t.isSidecar, t.bytes.count < 200_000 { for u in below { u.shared.append(t) } }
            }
        }
        return units
    }

    // MARK: One folder, several shows

    private static func split(_ u: Unit) -> [Unit] {
        var out: [Unit] = []
        for a in byFormat(u) { for b in byDate(a) { out.append(contentsOf: byTimeOfDay(b).flatMap(byFamily)) } }
        return out
    }

    private static func slice(_ u: Unit, _ files: [AudioFile]) -> Unit {
        let s = Unit(folder: u.folder)
        s.files = files; s.texts = u.texts; s.images = u.images; s.showOfDay = u.showOfDay; s.isSlice = true; s.sliceDate = u.sliceDate; s.isFiller = u.isFiller; s.isNumbered = u.isNumbered; s.isElsewhere = u.isElsewhere; s.labels = u.labels; s.repeats = u.repeats.filter { r in files.contains { $0.dir == r.dir } }
        return s
    }

    /// The same songs as FLAC and as MP3 side by side.
    private static func byFormat(_ u: Unit) -> [Unit] {
        var exts: [String: [AudioFile]] = [:]
        for f in u.files { exts[f.ext, default: []].append(f) }
        guard exts.count > 1 else { return [u] }
        func id(_ f: AudioFile) -> String {
            if let c = f.name.code { return "\(f.name.date?.dates.first?.text ?? "")|\(c.disc ?? f.part?.disc ?? 0)|\(c.track)|\(c.sub)" }
            return foldKey(f.stem)
        }
        let sorted = exts.sorted { $0.value.count > $1.value.count || ($0.value.count == $1.value.count && $0.key < $1.key) }
        let main = Set(sorted[0].value.map(id))
        var keep = sorted[0].value, others: [Unit] = []
        for (_, list) in sorted.dropFirst() {
            let shared = list.filter { main.contains(id($0)) }.count
            if shared * 2 > list.count { others.append(slice(u, list)) } else { keep += list }
        }
        if others.isEmpty { return [u] }
        keep.sort { $0.index < $1.index }
        return [slice(u, keep)] + others
    }

    /// Files whose own names or albums carry different dates.
    private static func byDate(_ u: Unit) -> [Unit] {
        guard u.files.count > 1 else { return [u] }
        var keys: [String] = [], first: [String: DateHit] = [:]
        for f in u.files {
            var hit = f.name.date
            if hit == nil, let a = f.info.tags.album { hit = DateScanner.scan(tidy(a)).first(where: \.isComplete) }
            let who = f.name.date != nil ? (f.name.initials ?? "").lowercased() : ""
            let k = hit.map { "\($0.dates[0].text)|\(who)" } ?? ""
            keys.append(k); if first[k] == nil { first[k] = hit }
        }
        let distinct = Set(keys)
        guard distinct.count > 1 else { return [u] }
        // "07 Paper Town (2016-02-23).flac" at the end of a folder about the 22nd: filler from another night.
        let home = splitPath(u.folder).last.flatMap { DateScanner.scan($0).first { $0.isComplete && !$0.isRange } }
        if distinct.count == 2, distinct.contains(""), let home, let other = first.first(where: { $0.key != "" })?.value, Set(other.dates).isDisjoint(with: home.dates),
           case let n = u.files.count(where: { $0.name.date != nil }), n > 1, n == keys.count(where: { $0 != "" }), n * 2 < u.files.count, let order = u.files.sorted(by: { ($0.name.code?.track ?? 0) < ($1.name.code?.track ?? 0) }).firstIndex(where: { $0.name.date != nil }), order == u.files.count - n {
            let main = slice(u, u.files.filter { $0.name.date == nil }), rest = slice(u, u.files.filter { $0.name.date != nil })
            main.sliceDate = home; rest.sliceDate = other; rest.isElsewhere = true
            return [main, rest]
        }
        if distinct.count == 2, distinct.contains(""), u.folder != "" {
            // Some files just don't say; they stay with the rest unless they are most of the folder.
            return [u]
        }
        var groups: [String: [AudioFile]] = [:], order: [String] = []
        for (f, k) in zip(u.files, keys) { if groups[k] == nil { order.append(k) }; groups[k, default: []].append(f) }
        return order.map { k in let s = slice(u, groups[k]!); s.sliceDate = first[k] ?? nil; return s }
    }

    private static func byTimeOfDay(_ u: Unit) -> [Unit] {
        let days = u.files.map { $0.name.showOfDay }
        guard days.contains("early"), days.contains("late") else { return [u] }
        var out: [Unit] = []
        for d in ["early", "late"] {
            let s = slice(u, zip(u.files, days).filter { $0.1 == d }.map(\.0)); s.showOfDay = d; out.append(s)
        }
        let rest = zip(u.files, days).filter { $0.1 == nil }.map(\.0)
        if !rest.isEmpty { out[0].files += rest }
        return out
    }

    /// "rre01…05, dvk01…04": each label counts from one.
    private static func byFamily(_ u: Unit) -> [Unit] {
        var groups: [String: [AudioFile]] = [:], order: [String] = []
        func label(_ f: AudioFile) -> String { f.dir + "|" + f.name.family }
        func album(_ f: AudioFile) -> String { foldKey((f.info.tags.albumArtist ?? f.info.tags.artist ?? "") + "|" + (f.info.tags.album ?? "")) }
        if Set(u.files.map(\.dir)).count == 1, !u.isSlice {
            for f in u.files { let k = label(f); if groups[k] == nil { order.append(k) }; groups[k, default: []].append(f) }
            if groups.count > 1, groups.values.allSatisfy({ g in
                let t = Set(g.compactMap { $0.name.code?.track })
                return g.count >= 3 && t.count == g.count && t.contains(1)
            }), Set(u.files.compactMap { f in f.name.code.map { "\($0.disc ?? 0).\($0.track)" } }).count < u.files.count { return order.map { slice(u, groups[$0]!) } }
        }
        // Several albums dumped in one place
        groups = [:]; order = []
        for f in u.files { let k = album(f); if groups[k] == nil { order.append(k) }; groups[k, default: []].append(f) }
        if groups.count > 1, groups.values.allSatisfy({ $0.count >= 3 && Set($0.compactMap { $0.info.tags.track }).count == $0.count }), !groups.keys.contains(""), repeatsTracks(u.files) { return order.map { slice(u, groups[$0]!) } }
        return [u]
    }

    /// "Track01.flac" says nothing, but the checksum list made before the renaming may: matched by audio, else by position.
    private static func takeNamesFromChecksums(_ u: Unit) {
        guard u.files.allSatisfy({ $0.name.title == nil && $0.name.date == nil }) else { return }
        for t in u.texts {
            let list = t.hashList
            guard list.order.count >= u.files.count, u.files.count > 1 else { continue }
            let mine = Set(u.files.map { $0.stem.lowercased() }), stems = list.order.map { stem($0).0 }
            if stems.contains(where: { mine.contains($0.lowercased()) }) { continue }
            var names = u.files.map { f in f.info.audioHash.flatMap { list.hashes[$0.lowercased()] }.map { stem($0).0 } }
            if names.contains(where: { $0 == nil }) {
                guard list.order.count == u.files.count, Set(u.files.map(\.dir)).count == 1 else { continue }
                let slots = u.files.map { $0.name.code?.track }
                guard !slots.contains(where: { $0 == nil }), Set(slots).count == slots.count else { continue }
                let at = u.files.indices.sorted { slots[$0]! < slots[$1]! }
                for (k, i) in at.enumerated() { names[i] = stems[k] }
            }
            let parsed = FileNames.parse(names.map { $0! })
            guard parsed.contains(where: { $0.title != nil || $0.date != nil }) else { continue }
            for i in u.files.indices { let own = u.files[i].name.code; u.files[i].name = parsed[i]; if u.files[i].name.code == nil { u.files[i].name.code = own } }
            return
        }
    }

    /// "03 Song (1).mp3" beside "03 Song.mp3", or the same audio twice.
    private static func dropRepeats(_ u: Unit) {
        guard u.files.count > 1 else { return }
        var byHash: [String: Int] = [:], byName: [String: [Int]] = [:], gone = Set<Int>()
        func plain(_ f: AudioFile) -> String {
            var s = f.stem
            for t in [" copy", " - Copy"] where s.hasSuffix(t) { s = String(s.dropLast(t.count)) }
            if s.hasSuffix(")"), let o = s.utf8.lastIndex(of: 40) { let n = s.utf8[s.utf8.index(after: o)...].dropLast(); if n.count == 1, n.allSatisfy(\.isDigit) { s = String(decoding: s.utf8[..<o], as: UTF8.self) } }
            return f.dir + "|" + f.ext + "|" + foldKey(s)
        }
        for i in u.files.indices { byName[plain(u.files[i]), default: []].append(i) }
        for (i, f) in u.files.enumerated() {
            if let h = f.info.audioHash { if let k = byHash[h + f.dir + f.ext] { gone.insert(f.stem.utf8.count >= u.files[k].stem.utf8.count ? i : k) } else { byHash[h + f.dir + f.ext] = i } }
        }
        for (_, g) in byName where g.count > 1 {
            let first = g.min { (u.files[$0].stem.utf8.count, $0) < (u.files[$1].stem.utf8.count, $1) }!
            for i in g where i != first { if let a = u.files[i].seconds, let b = u.files[first].seconds, abs(a - b) < 0.5 { gone.insert(i) } }
        }
        guard !gone.isEmpty, gone.count * 2 <= u.files.count else { return }
        u.repeats = gone.sorted().map { u.files[$0] }
        u.files = u.files.indices.filter { !gone.contains($0) }.map { u.files[$0] }
    }

    private static func repeatsTracks(_ files: [AudioFile]) -> Bool {
        var seen = Set<String>()
        for f in files { if let t = f.info.tags.track, !seen.insert("\(f.info.tags.disc ?? f.part?.disc ?? 0).\(t)").inserted { return true } }
        return false
    }
}
