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
    /// A play list's name, when the play list and not the folder says what these files are
    var title: String?
    /// The label its files carry: "JD" in "JD1.wav"
    var family = ""
    var isFiller = false, isElsewhere = false
    /// A folder whose name differs from its neighbor's only in a count, and nothing says whether both are one show.
    var mayBePart = false
    /// The folders it may be one show with, itself among them
    var mayBelongTo: [String] = []
    /// Cut or joined by the listener, or already divided: nothing is left to decide about which files are its own.
    var isFixed = false
    /// Which of the listener's choices made it
    var choice: Int?
    /// Its neighbors in the folder are other bands' files, by their names.
    var isOneOfMany = false
    /// `shared` holds a list of many shows: good for this one's block of songs, not for what stands on top.
    var hasList = false
    init(folder: String) { self.folder = folder }
    /// A draft writes what it finds out into its unit, so a trial needs one of its own.
    init(copyOf u: Unit) {
        folder = u.folder; files = u.files; texts = u.texts; lists = u.lists; shared = u.shared; labels = u.labels; repeats = u.repeats; section = u.section; images = u.images
        bill = u.bill; showOfDay = u.showOfDay; isSlice = u.isSlice; sliceDate = u.sliceDate; isNumbered = u.isNumbered; title = u.title; family = u.family
        isFiller = u.isFiller; isElsewhere = u.isElsewhere; mayBePart = u.mayBePart; mayBelongTo = u.mayBelongTo; isFixed = u.isFixed; choice = u.choice; isOneOfMany = u.isOneOfMany; hasList = u.hasList
    }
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
    lazy var string: String = isSidecar ? TextFileDecoding.decode(bytes, ext: ext) : Repair.page(TextFileDecoding.decode(bytes, ext: ext))
    lazy var nameDate: DateHit? = DateScanner.scan(stem).first(where: \.isComplete)
    lazy var isShelfList: Bool = !isSidecar && ShowTextParser.shelfList(string, [:]).count > 1
    func with(_ page: String) -> TextFile { TextFile(path: path, dir: dir, stem: stem, ext: "txt", bytes: Bytes(page.utf8)) }
    private var catalogs: [Set<String>: [String: String]] = [:]
    /// By a tape's number or a folder's name
    func catalog(_ names: Set<String>) -> [String: String] {
        if let c = catalogs[names] { return c }
        let c = isSidecar || bytes.count > 1_000_000 ? [:] : Catalog.pages(string, names)
        catalogs[names] = c
        return c
    }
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

    private static func ofMany(_ files: [InputFile], _ dirs: Set<String>) -> [String: Home] {
        var said: [String: (n: Int, of: Int, words: Set<String>)] = [:]
        for f in files { if let t = f.text, !t.isEmpty, t.count < 20_000, case let (dir, name) = dirName(f.path), dirs.contains(dir), case let (st, ext) = stem(name) {
            let page = TextFile(path: f.path, dir: dir, stem: st, ext: ext, bytes: t)
            if page.isSidecar { continue }
            let head = splitLines(page.string).filter { $0.utf8.contains(where: \.isWord) }.prefix(5).map(words)
            for w in head { for i in w.indices where i + 3 < w.count && ["disc", "disk", "cd", "tape", "reel", "part"].contains(w[i]) && w[i + 2] == "of" {
                if let n = Int(w[i + 1]), let m = Int(w[i + 3]), n > 0, n <= m, (2...4).contains(m) { said[dir] = (n, m, Set(head.prefix(3).flatMap { $0 }.filter { $0.utf8.count > 3 && !["disc", "disk", "tape", "reel", "part"].contains($0) && Int($0) == nil })) }
            } }
        } }
        var out: [String: Home] = [:]
        let beside = Dictionary(grouping: dirs, by: { dirName($0).0 }).mapValues { $0.sorted() }
        for (d, a) in said where a.n == 1 {
            guard let row = beside[dirName(d).0], let i = row.firstIndex(of: d), i + a.of <= row.count, case let all = Array(row[i..<(i + a.of)]), all.enumerated().allSatisfy({ k, e in said[e].map { $0.n == k + 1 && $0.of == a.of && !$0.words.isDisjoint(with: a.words) } ?? false }) else { continue }
            for (k, e) in all.enumerated() { out[e] = Home(folder: d, key: d, format: "", part: PartName(stem: "", disc: k + 1)) }
        }
        return out
    }

    /// `fixed`: files that are one show whatever the rules say, see Choices.swift. Only these come back then.
    static func units(_ files: [InputFile], fixed: [[String]] = []) -> [Unit] {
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
        // "E" and "Set" beside "Set 1" and "Encore"
        let dirs = Set(files.lazy.filter { $0.audio != nil }.map { dirName($0.path).0 })
        var sets: Set<String> = [], bare: [String] = []
        for d in dirs { let (up, n) = dirName(d), k = foldKey(n); if ["e", "enc", "set", "s"].contains(k) { bare.append(d) } else if let p = NameParser.part(n), p.stem.isEmpty, p.set != nil { sets.insert(up) } }
        for d in bare where sets.contains(dirName(d).0) || bare.contains(where: { $0 != d && dirName($0).0 == dirName(d).0 }) {
            let up = dirName(d).0, k = foldKey(dirName(d).1), h = home(up)
            homes[d] = Home(folder: h.folder, key: h.key, format: h.format, part: PartName(stem: "", set: k.hasPrefix("e") ? .encore(1) : .set(1)))
        }
        // "rips/cd 07", "cd 08 (stones)", "cd 15": numbers on a spindle, not the discs of one show
        var spindles: [String: [(dir: String, n: Int)]] = [:]
        for d in dirs { if case let (up, n) = dirName(d), let p = NameParser.part(n), p.stem.isEmpty || foldKey(p.stem) == "audio", p.set == nil, let k = p.disc { spindles[up, default: []].append((d, k)) } }
        for (up, list) in spindles where list.count > 1 {
            let n = Set(list.map(\.n)), top = dirName(up).1
            guard n.max()! >= list.count + 4 || n.min()! > 2, n.count == list.count, !top.utf8.contains(where: \.isDigit) else { continue }
            for (d, _) in list { homes[d] = Home(folder: d, key: d, format: "", part: nil) }
        }
        // "Reel 07/side A", "Reel 07/side B" among reels that are shows of their own: still the two sides of one.
        func alone(_ d: String) -> Home {
            let (up, n) = dirName(d)
            guard let p = NameParser.part(n), p.stem.isEmpty, NameParser.part(dirName(up).1)?.stem.isEmpty == true, dirs.contains(where: { $0 != d && dirName($0).0 == up && NameParser.part(dirName($0).1)?.stem.isEmpty == true }) else { return Home(folder: d, key: d, format: "", part: nil) }
            return Home(folder: up, key: up, format: "", part: p)
        }
        // "… A" and "… B": the shared name is the show's, whichever folder it is read from.
        var open: [String: [String]] = [:]
        for (d, p) in DiscFolders.find(files, open: &open) where homes[d] == nil || homes[d]!.part == nil {
            let up = dirName(d).0, isWhole = p.key.contains("/\u{1}")
            homes[d] = isWhole ? Home(folder: up, key: up, format: "", part: PartName(stem: "", disc: p.n)) : Home(folder: d, key: p.key, format: "", part: PartName(stem: "", disc: p.n))
        }
        for (d, main) in DiscFolders.guests(files) { let h = home(main); homes[main] = h; homes[d] = h }
        for (key, list) in pages where list.count > 1 {
            guard list.values.contains(where: { a in list.values.contains { $0.isDisjoint(with: a) } }) else { continue }
            for f in files where f.audio != nil || f.text != nil { let d = dirName(f.path).0; if home(d).key == key, home(d).part != nil { homes[d] = alone(d) } }
        }
        // "DISC 1 OF 2" in one folder's page and "DISC 2 OF 2" in the next one's, and both name the same band or room
        for (d, h) in ofMany(files, dirs) where homes[d]?.part == nil { homes[d] = h }
        // "Tape 29", "Tape 30" under a list that gives each number a night of its own
        let folders = Set(files.lazy.filter { $0.audio != nil }.map { dirName($0.path).0 })
        var above: [String: [String]] = [:]
        for d in folders { above[dirName(d).0, default: []].append(d) }
        if !above.isEmpty { for f in files { if let t = f.text, !t.isEmpty, t.count < 1_000_000 {
            let (dir, name) = dirName(f.path), (st, ext) = stem(name)
            guard let below = above[dir], below.count > 1 else { continue }
            let list = TextFile(path: f.path, dir: dir, stem: st, ext: ext, bytes: t).catalog(Set(below.map { foldKey(dirName($0).1) }))
            let hit = below.sorted().compactMap { d in Catalog.page(list, dirName(d).1).map { (d, $0) } }
            guard hit.count > 1 else { continue }
            // "SSJ_78_1" and "SSJ_78_2" with the same night on both lines are its two discs.
            var first: [String: (dir: String, disc: Int)] = [:]
            for (d, page) in hit {
                let root = String(d.reversed().drop { $0.isNumber }.reversed()), k = root + "\n" + page
                let n = root != d ? (first[k]?.disc ?? 0) + 1 : 1, to = first[k]?.dir ?? d
                first[k] = (to, n)
                homes[d] = Home(folder: to, key: to, format: "", part: root != d ? PartName(stem: "", disc: n) : nil)
            }
        } } }
        var groups: [String: [AudioFile]] = [:], order: [String] = []
        var texts: [String: [TextFile]] = [:], images: [String: [String]] = [:]

        // "!infos" beside the files it is about: a folder of texts alone belongs to the one above.
        var holding: Set<String> = []
        for var d in folders { while holding.insert(d).inserted, !d.isEmpty { d = dirName(d).0 } }

        for (n, f) in files.enumerated() {
            var (dir, name) = dirName(f.path)
            if isJunk(f.path, name) { continue }
            let (st, ext) = stem(name)
            if f.audio == nil, f.text != nil, !holding.contains(dir), holding.contains(dirName(dir).0), !dir.isEmpty { dir = dirName(dir).0 }
            if let a = f.audio {
                let h = home(dir), key = h.key + "\u{2}" + h.format
                if groups[key] == nil { order.append(key) }
                groups[key, default: []].append(AudioFile(index: n, path: f.path, dir: dir, stem: st, ext: ext, size: f.size, info: a, part: h.part))
            } else if let t = f.text, !t.isEmpty {
                texts[home(dir).key, default: []].append(TextFile(path: f.path, dir: dir, stem: st, ext: ext, bytes: t))
            } else if ["jpg", "jpeg", "png", "gif", "webp", "tif", "tiff"].contains(ext) { images[home(dir).key, default: []].append(f.path) }
        }

        if !fixed.isEmpty {
            let all = groups.values.flatMap { $0 }.sorted { $0.index < $1.index }
            let units = fixed.map { chosen($0, among: all, homes: home, plain: { Self.home($0, numbered: numbered) }, texts: texts, images: images) }
            shareTexts(from: texts, held: Set(all.map { home($0.dir).key }), units)
            return units
        }
        var units: [Unit] = playListed(files, homes: home, &groups)
        order.removeAll { groups[$0]!.isEmpty }
        for key in order {
            var members = groups[key]!
            // Names are read a folder at a time.
            var byDir: [String: [Int]] = [:]
            for i in members.indices { byDir[members[i].dir, default: []].append(i) }
            for (_, idx) in byDir {
                let names = idx.map { members[$0].stem }, read = FileNames.parse(names)
                let parsed = FileNames.withoutCounters(names, read, seconds: idx.map { members[$0].seconds }) ?? read
                for (k, i) in idx.enumerated() { members[i].name = parsed[k] }
            }
            let folder = home(members[0].dir).folder
            let homeKey = String(key.split(separator: "\u{2}", omittingEmptySubsequences: false)[0])
            let mine = texts[homeKey] ?? []
            if let pairs = Piles.byText(members, mine) {
                for p in pairs { let u = Unit(folder: folder); u.files = [p.file]; u.isSlice = true; u.title = p.file.stem; if let t = p.text { u.texts = [t] }; units.append(u) }
                continue
            }
            if let tapes = Piles.byTape(members, mine) {
                for p in tapes {
                    let u = Unit(folder: folder), parsed = FileNames.parse(p.files.map(\.stem))
                    u.files = p.files; for i in p.files.indices { u.files[i].name = parsed[i]; u.files[i].name.title = nil }
                    u.isSlice = true; u.isOneOfMany = true
                    if let t = p.text, let page = p.page { u.texts = [t.with(page)] }
                    units.append(u)
                }
                continue
            }
            if let piles = Piles.byLabel(members), let pages = Piles.byRow(piles, mine) {
                for ((label, files), page) in zip(piles, pages) {
                    let u = Unit(folder: folder), parsed = FileNames.parse(files.map(\.stem))
                    u.files = files; for i in files.indices { u.files[i].name = parsed[i] }
                    u.isSlice = true; u.family = label; u.isOneOfMany = true
                    u.texts = mine.filter { !$0.isSidecar }.prefix(1).map { $0.with(page) }
                    units.append(u)
                }
                continue
            }
            // Only where the texts are parted the same way; one page about all of them is dealt out further down.
            if let piles = Piles.byLabel(members), case let own = piles.map({ p in Set(mine.filter { !$0.isSidecar && Piles.isAbout($0, p.label) }.map(\.path)) }), own.count(where: { !$0.isEmpty }) * 2 > own.count, own.reduce(0, { $0 + $1.count }) == own.reduce(into: Set<String>(), { $0.formUnion($1) }).count {
                for (label, files) in piles {
                    let u = Unit(folder: folder), parsed = FileNames.parse(files.map(\.stem))
                    u.files = files; for i in files.indices { u.files[i].name = parsed[i] }
                    u.isSlice = true; u.family = label
                    u.texts = mine.filter { Piles.isAbout($0, label) }
                    u.images = []
                    if u.texts.isEmpty { u.shared = mine.filter { t in !t.isSidecar && !piles.contains { Piles.isAbout(t, $0.label) } } }
                    units.append(contentsOf: byDate(u))
                }
                continue
            }
            let u = Unit(folder: folder)
            u.mayBelongTo = open[members[0].dir] ?? []; u.mayBePart = !u.mayBelongTo.isEmpty
            u.files = members
            u.texts = mine
            u.images = (images[homeKey] ?? []).sorted()
            takeNamesFromChecksums(u)
            dropRepeats(u)
            u.labels = Set(members.flatMap { [$0.stem.lowercased(), $0.name.label] }.filter { !$0.isEmpty })
            let parts = split(u)
            if parts.count > 1, !parts.contains(where: { $0.family.isEmpty }) { for t in u.texts where !t.isSidecar {
                let cut = Pages.cut(t.string, labels: parts.map(\.family))
                for (p, page) in zip(parts, cut) { if let page { p.texts = p.texts.filter { $0 !== t } + [t.with(page)] } }
            } }
            else if parts.count > 1, case let days = parts.map({ $0.sliceDate?.dates ?? [] }), !days.contains([]) { for t in u.texts where !t.isSidecar {
                var pages = Pages.cut(t.string, days: days)
                // "102712 Lake Street Dive" over a log that says 10/26: the name finds what the date misses.
                if parts.allSatisfy({ $0.files.count == 1 }) { for (n, p) in Pages.cut(t.string, names: parts.map { words($0.files[0].stem).filter { !$0.utf8.contains(where: \.isDigit) }.joined(separator: " ") }).enumerated() { if let p { pages[n] = p } } }
                for (p, page) in zip(parts, pages) { if let page { p.texts = p.texts.filter { $0 !== t } + [t.with(page)] } }
            } }
            // "Daft Punk 14-06-2007.txt" is about "Daft Punk 14-06-2007.mp3" and no other, or about "… - 1.mp3" to "… - 6.mp3".
            if parts.count > 1 { for t in u.texts { if let own = parts.first(where: { p in p.files.contains { $0.stem == t.stem } || t.stem.utf8.count > 5 && p.files.allSatisfy { $0.stem.hasPrefix(t.stem) } }) { for p in parts where p !== own { p.texts.removeAll { $0.path == t.path } } } } }
            if parts.count > 1, parts.allSatisfy({ $0.files.count == 1 }), case let names = parts.map({ p in words(p.files[0].stem).filter { !$0.utf8.contains(where: \.isDigit) }.joined(separator: " ") }), !names.contains(""), Set(names).count == names.count { for p in parts { p.isOneOfMany = true } }
            // "BS 80-12-28 Nassau Coliseum, Uniondale.md5" in folder "0005"
            if parts.count == 1, !(splitPath(folder).last?.utf8.contains(where: \.isLetter) ?? true) {
                let named = u.texts.filter { $0.isSidecar && $0.nameDate != nil && $0.stem.utf8.contains(32) }
                if named.count == 1, !u.texts.contains(where: { !$0.isSidecar }) { u.texts.append(named[0].with(named[0].stem)) }
            }
            // ";Boulder Theater, Boulder, CO  12/31/97" on top of the checksums
            for t in mine where ["md5", "ffp", "st5", "sfv"].contains(t.ext) && t.bytes.count < 200_000 {
                let said = splitLines(t.string).filter { $0.hasPrefix(";") || $0.hasPrefix("#") }.map { trim($0, ";# ") }.filter { l in l.utf8.count(where: \.isLetter) > 3 && !["generated", "created", "md5", "sfv", "ffp", "shntool", "http"].contains { l.lowercased().contains($0) } }
                if !said.isEmpty, !u.texts.contains(where: { !$0.isSidecar }) { for p in parts { p.texts.append(t.with(said.joined(separator: "\n"))) } }
            }
            units.append(contentsOf: parts)
        }

        // Neighbors that all begin with a number of their own
        var row: [String: [(Unit, Int)]] = [:]
        for u in units { let (p, name) = dirName(u.folder); if name.utf8.first?.isDigit == true, let n = Int(name.prefix { $0.isNumber }), name.utf8.prefix(5).contains(32) || name.utf8.prefix(4).contains(46), name.utf8.contains(where: \.isLetter), n < 2000 { row[p, default: []].append((u, n)) } }
        for list in row.values where list.count > 1 && Set(list.map(\.1)).count == list.count { for (u, _) in list { u.isNumbered = true } }

        shareTexts(from: texts, held: Set(groups.keys.map { String($0.split(separator: "\u{2}", omittingEmptySubsequences: false)[0]) }), units)
        return units
    }

    /// Text files that sit above the shows go to the show they name. `held`: folders whose texts are dealt out already
    private static func shareTexts(from texts: [String: [TextFile]], held: Set<String>, _ units: [Unit]) {
        var byFolder: [String: [Unit]] = [:]
        for u in units {
            var comps = splitPath(u.folder)
            while !comps.isEmpty { comps.removeLast(); byFolder[comps.joined(separator: "/"), default: []].append(u) }
        }
        for (key, list) in texts where !held.contains(key) {
            guard let below = byFolder[key.hasSuffix("\u{1}") ? "" : key], below.count < 5000 else { continue }
            for t in list {
                let t = t.isSidecar ? t : ListLines.withoutWanted(t.string, stem: t.stem).map(t.with) ?? t
                let kids = below.map { u in splitPath(u.folder).dropFirst(splitPath(key).count).first ?? "" }
                if case let list = t.catalog(Set(kids.map { foldKey($0) })), !list.isEmpty {
                    let mine = kids.map { Catalog.page(list, $0) }
                    if mine.contains(where: { $0 != nil }) {
                        for (u, p) in zip(below, mine) { if let p { u.texts.append(t.with(p)) } }
                        continue
                    }
                }
                if below.count > 1, t.isShelfList { for u in below { u.lists.append(t) }; continue }
                let cut = t.isSidecar ? [] : Pages.cut(t.string, kids)
                if cut.contains(where: { $0 != nil }) { for (u, p) in zip(below, cut) { if let p { u.texts.append(t.with(p)) } }; continue }
                // "fri" and "sat" under a page with a list for each night
                let nights = t.isSidecar || below.count > 12 ? [] : Pages.nights(t.string)
                if nights.count == below.count, nights.count > 1 {
                    let days = kids.map { k in words(k).lazy.compactMap(DateScanner.dayNumber).first }
                    let row = days.contains(nil) ? below.indices.sorted { kids[$0] < kids[$1] } : below.indices.sorted { days[$0]! < days[$1]! }
                    if zip(row, nights).allSatisfy({ below[$0].files.count == $1.songs }) { for (i, n) in zip(row, nights) { below[i].texts.append(t.with(n.page)) }; continue }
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
                // The night at the top of the page is one neighbor's alone, or that neighbor's name begins with the page's.
                // A list of everybody's tapes is no page about its first one: ListLines.swift.
                let isList = !taken && !t.isSidecar && t.bytes.count < 200_000 && ListLines.isList(t.string, folders: below.map(\.folder))
                if !taken, !isList, !t.isSidecar, t.bytes.count < 200_000 {
                    let top = Set(ShowTextParser.topDate(t.string) ?? [])
                    let dated = top.isEmpty ? [] : below.filter { u in (DateScanner.scan(splitPath(u.folder).last ?? "").first(where: \.isComplete) ?? u.files.first?.name.date).map { !top.isDisjoint(with: $0.dates) } ?? false }
                    let named = k.utf8.count < 3 ? [] : below.filter { foldKey(splitPath($0.folder).last ?? "").hasPrefix(k + " ") }
                    if dated.count == 1 || dated.isEmpty && named.count == 1 { (dated.first ?? named[0]).texts.append(t); taken = true }
                }
                if !taken, below.count <= 40, !t.isSidecar, t.bytes.count < 200_000 { for u in below { u.shared.append(t); u.hasList = u.hasList || isList } }
            }
        }
    }

    // MARK: One folder, several shows

    /// "Playlists/Little Feat - Ebbets Field Denver 7-19-73.m3u" over files that iTunes keeps somewhere else under any name.
    private static func playListed(_ files: [InputFile], homes: (String) -> Home, _ groups: inout [String: [AudioFile]]) -> [Unit] {
        let lists = files.filter { let p = $0.path.lowercased(); return $0.text != nil && (p.hasSuffix(".m3u") || p.hasSuffix(".m3u8")) }
        guard !lists.isEmpty, lists.count < 5000 else { return [] }
        func tail(_ p: String) -> String { splitPath(p.lowercased()).suffix(3).joined(separator: "/") }
        var at: [String: AudioFile] = [:]
        for g in groups.values { for f in g { at[tail(f.path)] = f } }
        var out: [Unit] = [], taken = Set<Int>()
        for f in lists {
            let (dir, name) = dirName(f.path), (st, ext) = stem(name)
            guard st.utf8.contains(where: \.isLetter), DateScanner.scan(tidy(st)).contains(where: \.isComplete) else { continue }
            let t = TextFile(path: f.path, dir: dir, stem: st, ext: ext, bytes: f.text!)
            var mine: [AudioFile] = [], titles: [String] = [], title = "", entries = 0
            for raw in splitLines(t.string).prefix(5000) {
                let l = trim(raw)
                if l.hasPrefix("#") { if let c = l.utf8.firstIndex(of: 44), l.uppercased().hasPrefix("#EXTINF") { title = trim(String(l[l.utf8.index(after: c)...])) }; continue }
                if l.isEmpty { continue }
                entries += 1
                let p = splitOn("\\", l).joined(separator: "/")
                if p.utf8.contains(47), let a = at[tail(p)], a.dir != dir, !taken.contains(a.index) { mine.append(a); titles.append(title) }
                title = ""
            }
            guard mine.count > 1, mine.count == entries, Set(mine.map(\.index)).count == entries else { continue }
            taken.formUnion(mine.map(\.index))
            let wrong = words(st).contains("wrong") || words(st).first == "not"
            let u = Unit(folder: homes(mine[0].dir).folder)
            // "NOT Pine Valley, iTunes got it wrong - New Riders - …"
            u.title = splitOn(" - ", st).filter { let w = words($0); return !w.contains("wrong") && w.first != "not" }.joined(separator: " - ")
            u.files = mine
            let named = FileNames.parse(mine.map(\.stem))
            if wrong { for i in u.files.indices { u.files[i].info.tags = RawTags() } }
            for i in u.files.indices {
                u.files[i].part = nil; u.files[i].dir = homes(mine[0].dir).folder
                u.files[i].name.code = TrackCode(track: i + 1, explicit: true, firm: true)
                if !titles[i].isEmpty { u.files[i].name.title = TitleCleaner.clean(titles[i]) }
                else if let c = named[i].title { u.files[i].name.title = c }
                if wrong || u.files[i].info.tags.track != nil { u.files[i].info.tags.track = i + 1; u.files[i].info.tags.disc = nil }
            }
            u.isSlice = true
            out.append(u)
        }
        if !taken.isEmpty { for k in groups.keys { groups[k]!.removeAll { taken.contains($0.index) } } }
        return out
    }

    private static func split(_ u: Unit) -> [Unit] {
        var out: [Unit] = []
        if let each = byBand(u) { return each }
        for a in byFormat(u) { for b in byDate(a) { out.append(contentsOf: byTimeOfDay(b).flatMap(byFamily)) } }
        return out
    }

    private static func slice(_ u: Unit, _ files: [AudioFile]) -> Unit {
        let s = Unit(folder: u.folder)
        s.files = files; s.texts = u.texts; s.images = u.images; s.showOfDay = u.showOfDay; s.isSlice = true; s.sliceDate = u.sliceDate; s.isFiller = u.isFiller; s.isNumbered = u.isNumbered; s.title = u.title; s.isElsewhere = u.isElsewhere; s.labels = u.labels; s.mayBePart = u.mayBePart; s.repeats = u.repeats.filter { r in files.contains { $0.dir == r.dir } }
        return s
    }

    /// "Khruangbin 9-14-19 Greek Theatre.m4a" beside "wilco!! red rocks.m4a": every file names a band of its own.
    private static func byBand(_ u: Unit) -> [Unit]? {
        guard u.files.count > 1, u.files.count < 500 else { return nil }
        var seen = Set<String>()
        for f in u.files {
            guard f.seconds.map({ $0 > 900 }) ?? false, let (b, n) = Gazetteer.bandPrefix(words(f.stem).filter { !$0.utf8.allSatisfy(\.isDigit) }), !b.isCommonWord, n > 1 || b.name.utf8.count > 4, words(f.stem).count > n, seen.insert(b.name).inserted else { return nil }
        }
        return u.files.map { f in
            let s = slice(u, [f]); s.sliceDate = f.name.date; s.isOneOfMany = true; s.files[0].name.lead = ""
            s.texts = u.texts.filter { t in t.stem == f.stem || !u.files.contains { $0.stem == t.stem } }
            return s
        }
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
        // "Southpaw, Brooklyn NY, 7/22/05" in the comment of six files and "Black Cat, …, 12/7/07" in the other seven
        let notes = u.files.map { f in f.name.date != nil || f.info.tags.album.map { DateScanner.scan(tidy($0)).contains(where: \.isComplete) } ?? false ? nil : (f.info.tags.comment ?? f.info.tags.other["COMMENT"]).flatMap { $0.utf8.count < 200 && AirDates.isPlain($0) ? DateScanner.scan(tidy($0)).first(where: \.isComplete) : nil } }
        var often: [String: Int] = [:]
        for n in notes { if let n { often[n.dates[0].text, default: 0] += 1 } }
        let noted = !notes.contains { $0 == nil } && often.count < 5 && often.values.allSatisfy { $0 > 1 }
        for (n, f) in u.files.enumerated() {
            var hit = noted ? notes[n] : f.name.date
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

    /// "wilco_01 … wilco_05, hot_tuna_01 … hot_tuna_04" and a note that names both bands
    private static func byBill(_ u: Unit) -> [Unit]? {
        guard u.files.count > 3, Set(u.files.map(\.dir)).count == 1, u.files.count < 300 else { return nil }
        let by = Dictionary(grouping: u.files) { foldKey(string(Bytes($0.stem.utf8).prefix { !$0.isDigit })) }
        guard (2...6).contains(by.count), by.values.allSatisfy({ g in
            let n = g.compactMap { Int(string(Bytes(Bytes($0.stem.utf8).drop { !$0.isDigit }.prefix(while: \.isDigit).prefix(4)))) }
            return g.count > 1 && n.count == g.count && Set(n).count == n.count && n.contains(1)
        }), case let marks = by.keys.sorted(), SharedBill.names(marks, lines: SharedBill.lines(u.folder, u.texts.filter { !$0.isSidecar }.map(\.string))) != nil else { return nil }
        return marks.map { m in
            let s = slice(u, by[m]!), parsed = FileNames.parse(s.files.map(\.stem)); s.family = m
            for i in s.files.indices { s.files[i].name = parsed[i] }
            return s
        }
    }

    /// "rre01…05, dvk01…04": each label counts from one.
    private static func byFamily(_ u: Unit) -> [Unit] {
        if let parts = byBill(u) { return parts }
        if !u.isSlice, u.texts.allSatisfy(\.isSidecar), let parts = LooseSongs.byBand(u.files, folder: u.folder) {
            return parts.map { files in
                let s = slice(u, files), parsed = FileNames.parse(files.map(\.stem))
                for i in s.files.indices { s.files[i].name = parsed[i] }
                return s
            }
        }
        var groups: [String: [AudioFile]] = [:], order: [String] = []
        func label(_ f: AudioFile) -> String { f.dir + "|" + f.name.family }
        func album(_ f: AudioFile) -> String { foldKey((f.info.tags.albumArtist ?? f.info.tags.artist ?? "") + "|" + (f.info.tags.album ?? "")) }
        if Set(u.files.map(\.dir)).count == 1, !u.isSlice || u.sliceDate == nil {
            for f in u.files { let k = label(f); if groups[k] == nil { order.append(k) }; groups[k, default: []].append(f) }
            if groups.count > 1, groups.values.allSatisfy({ g in
                let t = Set(g.compactMap { $0.name.code?.track })
                return g.count >= 3 && t.count == g.count && t.contains(1)
            }), Set(u.files.compactMap { f in f.name.code.map { "\($0.disc ?? 0).\($0.track)" } }).count < u.files.count { 
                let parts = order.map { k in let s = slice(u, groups[k]!); s.family = trim(String(k.split(separator: "|").last ?? "")); return s }
                // "E1 … E3" and "L1 … L4", and the note speaks of an early and a late show or of two hours
                if parts.count == 2, Set(parts.map { $0.family.uppercased() }) == ["E", "L"], u.texts.contains(where: { !$0.isSidecar && Pages.explainsLetters($0.string) }) { for p in parts { p.showOfDay = p.family.uppercased() == "E" ? "early" : "late" } }
                // "jawbox.txt" is about "jawbox01.mp3"
                if u.isSlice { for t in u.texts { let about = parts.filter { !$0.family.isEmpty && Piles.isAbout(t, $0.family) }; if about.count == 1 { for p in parts where p !== about[0] { p.texts.removeAll { $0 === t } } } } }
                return parts
            }
        }
        // "AOL_1_Web_in_Front" tagged Archers of Loaf beside "jawbox01" with no tags
        if Set(u.files.map(\.dir)).count == 1, !u.isSlice || u.sliceDate == nil, u.files.count > 5 {
            func front(_ f: AudioFile) -> String { string(Bytes(f.stem.utf8).prefix { $0.isLetter }.map(\.lower)) }
            let by = Dictionary(grouping: u.files) { front($0) }
            if by.count > 1, by.count < 9, by.allSatisfy({ k, g in k.utf8.count > 2 && g.count > 2 && Set(g.map { foldKey($0.info.tags.artist ?? "") }).count == 1 }), Set(by.values.map { foldKey($0[0].info.tags.artist ?? "") }).count == by.count {
                let parts = by.keys.sorted().map { k -> Unit in
                    let s = slice(u, by[k]!), parsed = FileNames.parse(s.files.map(\.stem)); s.family = k
                    for i in s.files.indices { s.files[i].name = parsed[i] }
                    return s
                }
                for t in u.texts { let about = parts.filter { Piles.isAbout(t, $0.family) }; if about.count == 1 { for p in parts where p !== about[0] { p.texts.removeAll { $0 === t } } } }
                return parts
            }
        }
        // Several albums dumped in one place
        groups = [:]; order = []
        for f in u.files { let k = album(f); if groups[k] == nil { order.append(k) }; groups[k, default: []].append(f) }
        if groups.count > 1, splitPath(u.folder).last.map({ DateScanner.scan($0).contains(where: \.isComplete) }) != true || u.files.contains(where: { $0.name.date != nil }), groups.values.allSatisfy({ $0.count >= 3 && Set($0.compactMap { $0.info.tags.track }).count == $0.count }), !groups.keys.contains(""), repeatsTracks(u.files) { return order.map { slice(u, groups[$0]!) } }
        // "f01204415.flac" and on, half with one album's tags and half with none, beside a page that lists as many songs as the bare ones: two shows.
        if let bare = groups[foldKey("|")], groups.count == 2, let full = groups.first(where: { $0.key != foldKey("|") })?.value, bare.count > 2, full.count > 2, u.files.allSatisfy({ $0.name.title == nil && $0.name.date == nil }),
           bare.allSatisfy({ $0.info.tags.title == nil }), case let named = Set(full.compactMap { $0.info.tags.title.map(foldKey) }), named.count == full.count {
            let own = u.texts.filter { t in !t.isSidecar && ShowTextParser.parseAll(t.string, path: t.path, files: bare.count).flatMap(\.lists).contains { $0.tracks.count == bare.count && !$0.tracks.contains { named.contains(foldKey($0.title)) } } }
            if own.count == 1 { let a = slice(u, full), b = slice(u, bare); a.texts = u.texts.filter { $0 !== own[0] }; return order.map { $0 == foldKey("|") ? b : a } }
            // Names a rescue program made up say nothing, and no page claims them all.
            let made = u.files.allSatisfy { let s = Bytes($0.stem.utf8); return s.count > 6 && s[0].isLetter && s.dropFirst().allSatisfy(\.isDigit) }
            if own.isEmpty, made, !u.texts.contains(where: { t in !t.isSidecar && ShowTextParser.parseAll(t.string, path: t.path, files: u.files.count).flatMap(\.lists).contains { $0.tracks.count == u.files.count } }) { let b = slice(u, bare); b.texts = []; return order.map { $0 == foldKey("|") ? b : slice(u, full) } }
        }
        return [u]
    }

    /// "Track01.flac" says nothing, but the checksum list made before the renaming may: matched by audio, else by position.
    static func takeNamesFromChecksums(_ u: Unit) {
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
    static func dropRepeats(_ u: Unit) {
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
            for i in g where i != first { if let a = u.files[i].seconds, let b = u.files[first].seconds, abs(a - b) < 0.15 { gone.insert(i) } }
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
