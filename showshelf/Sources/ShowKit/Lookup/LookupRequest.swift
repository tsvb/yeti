/// One unsure show as the online reader gets it: names, lengths, tags and notes, and nothing else. docs/LOOKUP.md is the contract.
public struct LookupRequest: Sendable, Hashable, Codable {
    public struct File: Sendable, Hashable, Codable {
        /// From 1, in the sorter's order.
        public var n: Int
        public var path: String
        public var seconds: Int?
        /// Only the tags that aren't in `sharedTags`.
        public var tags: [String: String]?
    }
    public struct Note: Sendable, Hashable, Codable {
        public var path: String, text: String
        /// The end was left out for size.
        public var cut: Bool
    }

    public var version = 1
    public var folders: [String]
    /// At most 12 folders beside this one.
    public var nearby: [String]
    /// Tags that every file carries with the same value.
    public var sharedTags: [String: String]?
    public var files: [File]
    public var notes: [Note]
    /// The open topics.
    public var asking: [Question.Topic]
}

/// The optional online reader's two steps on this side: what is sent, and what is made of the answer.
public enum Lookup {
    /// Bytes of JSON; the service takes 200 KB.
    static let sizeLimit = 200_000
    static let noteLimit = 24 << 10, notesLimit = 60 << 10, noteCount = 50, fileCount = 400
    private static let tagLimit = 1000, nameLimit = 1024

    /// What to send for one show; `files` is everything found under the chosen folder. Built from the files alone, never from the
    /// show's values, so a correction can't get out. nil when the show is sorted, has over 400 files, or has a path that isn't
    /// relative to the chosen folder. Whether two folders hold one tape is for the ear, not for a reader.
    public static func request(for show: SortedShow, in files: [InputFile]) -> LookupRequest? { show.isSorted || isForTheEar(show) ? nil : anyRequest(for: show, in: files) }

    package static func isForTheEar(_ show: SortedShow) -> Bool { asking(show) == [.duplicate] }

    /// Sorted shows too, for measuring on made-up ones. The app may only send unsure shows.
    package static func anyRequest(for show: SortedShow, in files: [InputFile]) -> LookupRequest? {
        var paths: [String] = [], seen = Set<String>()
        for t in show.tracks where seen.insert(t.file).inserted { paths.append(t.file) }
        guard !paths.isEmpty, paths.count <= fileCount, paths.allSatisfy(isSendable) else { return nil }
        var found: [String: AudioInfo] = [:]
        for f in files where seen.contains(f.path) { found[f.path] = f.audio ?? AudioInfo() }
        guard found.count == paths.count else { return nil }

        var own: [String] = []
        for p in paths { let d = Grouping.dirName(p).0; if !own.contains(d) { own.append(d) } }
        let homes = homes(own)
        var tags = paths.map { sendable(found[$0]!.tags) }
        var shared: [String: String] = [:]
        if tags.count > 1 {
            shared = tags[0].filter { k, v in tags.allSatisfy { $0[k] == v } }
            for i in tags.indices { for k in shared.keys { tags[i][k] = nil } }
        }
        let pages = pages(for: show, homes: homes, in: files)
        var out = LookupRequest(folders: own.filter { !$0.isEmpty }, nearby: nearby(own, homes, files), sharedTags: shared.isEmpty ? nil : shared,
                                files: paths.enumerated().map { i, p in
                                    .init(n: i + 1, path: p, seconds: found[p]!.seconds.flatMap { $0 >= 0 && $0 <= 1e6 ? Int($0 + 0.5) : nil }, tags: tags[i].isEmpty ? nil : tags[i])
                                },
                                notes: notes(pages, each: noteLimit, all: notesLimit), asking: asking(show))
        // Hundreds of files or odd characters: what matters least goes first.
        for limit in [200, 80] where size(out) > sizeLimit { for i in out.files.indices { out.files[i].tags = out.files[i].tags?.mapValues { clipped($0, limit).0 } } }
        for part in [2, 4, 16] where size(out) > sizeLimit { out.notes = notes(pages, each: noteLimit / part, all: notesLimit / part) }
        if size(out) > sizeLimit { for i in out.files.indices { out.files[i].tags = out.files[i].tags?["title"].map { ["title": $0] } } }
        if size(out) > sizeLimit { for i in out.files.indices { out.files[i].tags = nil } }
        return size(out) > sizeLimit ? nil : out
    }

    static func asking(_ s: SortedShow) -> [Question.Topic] {
        var open = Set(s.questions.map(\.topic))
        if s.band.certainty == .unsure { open.insert(.band) }
        if s.date.certainty == .unsure { open.insert(.date) }
        if s.place.certainty == .unsure { open.insert(.venue) }
        if s.tracks.contains(where: { $0.title.certainty == .unsure }) { open.insert(.songs) }
        if s.order == .unsure { open.insert(.order) }
        return [.band, .date, .venue, .songs, .order, .duplicate, .grouping].filter(open.contains)
    }

    // MARK: Folders

    /// Below the chosen folder, and no longer than the service takes
    private static func isSendable(_ p: String) -> Bool {
        !p.isEmpty && p.utf8.count <= nameLimit && !p.hasPrefix("/") && !p.hasPrefix("~") && !splitPath(p).contains("..")
    }

    /// The folders that name the show: up from "CD1", "flac" and the like.
    private static func homes(_ dirs: [String]) -> Set<String> {
        var out = Set(dirs + dirs.map { Grouping.home($0).folder })
        let above = Set(dirs.map { Grouping.dirName($0).0 })
        if dirs.count > 1, above.count == 1, let a = above.first, !a.isEmpty { out.insert(a) }
        return out
    }

    private static func top(_ homes: Set<String>) -> String? { homes.contains("") ? nil : homes.min { ($0.utf8.count, $0) < ($1.utf8.count, $1) } }

    private static func nearby(_ own: [String], _ homes: Set<String>, _ files: [InputFile]) -> [String] {
        guard var me = top(homes) else { return [] }
        // "Box/Tape 27" can be a part of the show "Box", or one tape of forty: with other shows beside it, it is the folder itself that has neighbors.
        if own.count == 1, me != own[0], files.contains(where: { f in f.audio != nil && f.path.hasPrefix(me + "/") && !own.contains(Grouping.dirName(f.path).0) && Grouping.dirName(f.path).0 != me }) { me = own[0] }
        let above = Grouping.dirName(me).0, start = above.isEmpty ? "" : above + "/"
        var names = Set<String>()
        for f in files where f.path.utf8.starts(with: start.utf8) && isSendable(f.path) {
            let rest = f.path.utf8.dropFirst(start.utf8.count)
            if let end = rest.firstIndex(of: 47), rest.first != 46 { names.insert(start + string(rest[..<end])) }
        }
        names.subtract(own); names.subtract(homes)
        let sorted = names.sorted(), at = sorted.firstIndex { $0 > me } ?? sorted.count
        let after = min(max(6, 12 - at), sorted.count - at)
        var out = Array(sorted[max(0, at - (12 - after))..<(at + after)])
        // "Tape 17" among forty tapes, and only "Wilco tapes, 1-40" says whose they are.
        guard isBare(Grouping.dirName(me).1), sorted.count > out.count else { return out }
        func band(_ path: String) -> String? {
            let name = Grouping.dirName(path).1, b = NameParser.parse(name).bands
            if b.count == 1, Gazetteer.band(b[0]) != nil { return b[0] }
            return Gazetteer.bandPrefix(words(name)).flatMap { $0.0.isCommonWord ? nil : $0.0.name }
        }
        let naming = sorted.filter { band($0) != nil }
        if Set(naming.compactMap(band)).count == 1, !out.contains(where: { band($0) != nil }) { out.removeLast(); out.append(naming[0]); out.sort() }
        return out
    }

    /// "0017", "Tape 17", "box 3 side b": a number or a label, and nobody's name
    private static func isBare(_ name: String) -> Bool {
        let w = words(name)
        return w.contains { $0.utf8.contains(where: \.isDigit) } && w.allSatisfy { $0.utf8.allSatisfy(\.isDigit) || $0.utf8.count == 1 || Draft.shelfWords.contains($0) || ["no", "nr", "box", "reel", "dat", "cdr", "cd", "c90", "c60", "cassette", "vol"].contains($0) }
    }

    // MARK: Notes

    static let sidecars: Set<String> = ["md5", "ffp", "st5", "sfv", "cue", "m3u", "m3u8", "log"]
    private struct Page { var path: String, text: String, cut: Bool }

    /// "Exact Audio Copy V0.99", "XLD extraction logfile", "LAME 3.97": about somebody's computer, and not about the night.
    private static func isMachineLog(_ text: [UInt8]) -> Bool {
        let b = text.prefix(4000).map(\.lower)
        return ["exact audio copy", "extraction logfile", "x lossless decoder", "accuraterip", "cueripper", "cdparanoia", "dbpoweramp", "whipper", "read offset", "used drive", "lame 3.", "flac 1.", "shntool", "ffmpeg version", "test crc", "copy crc"].contains { find($0, in: b) != nil }
    }

    /// The texts beside the show, the one the sorter used first and checksums last, and those beside a second copy, another side or disc.
    private static func pages(for show: SortedShow, homes: Set<String>, in files: [InputFile]) -> [Page] {
        typealias Found = (file: InputFile, stem: String, ext: String)
        func stem(_ p: String) -> (String, String) {
            let name = Grouping.dirName(p).1
            guard let dot = name.utf8.lastIndex(of: 46) else { return (foldKey(name), "") }
            return (foldKey(String(name[..<dot])), string(name.utf8[name.utf8.index(after: dot)...].map(\.lower)))
        }
        func isBeside(_ p: String) -> Bool { let d = Grouping.dirName(p).0; return homes.contains(d) || homes.contains(Grouping.home(d).folder) }
        let mine = Set(show.tracks.map(\.file)), copies = Set(show.duplicates.flatMap(\.files))
        // A flyer or list one folder up may be about this show too. The chosen folder's own loose notes may be about anything.
        let up = top(homes).map { Grouping.dirName($0).0 } ?? ""
        var texts: [Found] = [], above: [Found] = [], isShared = false, hasAudioAbove = up.isEmpty
        for f in files where isSendable(f.path) {
            let isAbove = !hasAudioAbove && Grouping.dirName(f.path).0 == up
            if f.audio != nil {
                if isAbove { hasAudioAbove = true }
                if !isShared, !mine.contains(f.path), !copies.contains(f.path), isBeside(f.path) { isShared = true }
                continue
            }
            let isBeside = f.path == show.textFile || isBeside(f.path)
            guard f.text?.isEmpty == false, !Grouping.dirName(f.path).1.hasPrefix("."), isBeside || isAbove else { continue }
            let (s, e) = stem(f.path)
            if isBeside { if e != "log" || !isMachineLog(f.text!) { texts.append((f, s, e)) } } else if !sidecars.contains(e) { above.append((f, s, e)) }
        }
        // Several shows in one folder: not the pages in another one's own folder or named after its files. Any other may be about all of them.
        if isShared {
            func names(_ paths: some Sequence<String>) -> Set<String> { Set(paths.map { stem($0).0 }).filter { !$0.isEmpty } }
            func fits(_ t: Found, _ s: Set<String>) -> Bool { !t.stem.isEmpty && s.contains { $0.hasPrefix(t.stem) || t.stem.hasPrefix($0) } }
            let others = files.filter { $0.audio != nil && !mine.contains($0.path) && isBeside($0.path) }.map(\.path), ours = names(mine), theirs = names(others)
            let rooms = Set(others.map { Grouping.dirName($0).0 }).subtracting(mine.map { Grouping.dirName($0).0 })
            let left = texts.filter { t in t.file.path == show.textFile || fits(t, ours) || !rooms.contains(Grouping.dirName(t.file.path).0) && !fits(t, theirs) && !sidecars.contains(t.ext) }
            if !left.isEmpty { texts = left }
        }
        // The fuller note may lie beside the copy that was put away, or beside side A of this side B.
        let dirs = Set(files.lazy.filter { $0.audio != nil }.map { Grouping.dirName($0.path).0 }), own = Set(mine.map { Grouping.dirName($0).0 })
        var sides = ShowParts.others(of: own.sorted(), among: dirs)
        if own.count == 1 {
            sides.formUnion(ShowParts.chain(own.first!, among: dirs) { d in
                ShowParts.label(files.filter { $0.audio == nil && ($0.text?.count ?? 0) < 20_000 && Grouping.dirName($0.path).0 == d }.compactMap { f in
                    let e = stem(f.path).1
                    return sidecars.contains(e) ? nil : f.text.map { TextFileDecoding.decode($0, ext: e) }
                })
            }.filter { !own.contains($0) })
        }
        var kin = Self.homes(Set(copies.map { Grouping.dirName($0).0 }).union(sides).sorted()).subtracting(homes)
        kin.remove("")
        var borrowed = Set<String>()
        if !kin.isEmpty {
            func home(_ p: String) -> String? { let d = Grouping.dirName(p).0; return kin.contains(d) ? d : kin.contains(Grouping.home(d).folder) ? Grouping.home(d).folder : nil }
            for f in files where f.audio != nil && !copies.contains(f.path) && !mine.contains(f.path) && !sides.contains(Grouping.dirName(f.path).0) { if let h = home(f.path) { kin.remove(h) } }
            for f in files where f.audio == nil && f.text?.isEmpty == false && isSendable(f.path) && home(f.path) != nil && !isBeside(f.path) && !Grouping.dirName(f.path).1.hasPrefix(".") {
                let (s, e) = stem(f.path)
                if !sidecars.contains(e) || e == "log" && !isMachineLog(f.text!), !texts.contains(where: { $0.file.path == f.path || $0.file.text == f.text }) { texts.append((f, s, e)); borrowed.insert(f.path) }
            }
        }
        let isSpare = Set(hasAudioAbove || above.count > 3 ? [] : above.map(\.file.path))
        if !isSpare.isEmpty { texts += above }
        func rank(_ t: Found) -> Int { t.file.path == show.textFile ? 0 : ["md5", "ffp", "st5", "sfv"].contains(t.ext) ? 4 : isSpare.contains(t.file.path) || borrowed.contains(t.file.path) ? 3 : sidecars.contains(t.ext) ? 2 : 1 }
        // Of a list of the whole collection, the part about this show. Without a line we know for its own, the one that lies nearest goes whole.
        let shelf = Set(files.lazy.filter { $0.audio != nil }.map { Grouping.dirName($0.path).0 }).subtracting(homes).sorted()
        let listed = ListLines(files).parts(about: Array(homes), show.date.value, others: shelf), isListed = Set(listed.map(\.path))
        func isList(_ t: Found) -> Bool {
            guard isSpare.contains(t.file.path), t.file.path != show.textFile else { return false }
            let page = TextFileDecoding.decode(t.file.text!, ext: t.ext)
            return ListLines.isList(page, folders: shelf) && (isListed.contains(t.file.path) || ListLines.withoutWanted(page, stem: t.stem) == "")
        }
        let about = texts.filter { t in !isList(t) }, sent = Set(about.map(\.file.path))
        return about.sorted { (rank($0), $0.file.path) < (rank($1), $1.file.path) }.prefix(noteCount - min(listed.count, 5)).map { t in
            // No need to read a megabyte to send its beginning.
            let (text, cut) = clipped(TextFileDecoding.decode(t.file.text!, ext: t.ext), noteLimit * 4)
            return Page(path: t.file.path, text: printable(withoutPlaces(text)), cut: cut)
        }.filter { !trim($0.text).isEmpty } + listed.filter { !sent.contains($0.path) && isSendable($0.path) }.prefix(5).map { Page(path: $0.path, text: printable(withoutPlaces($0.text)), cut: true) }
    }

    private static func notes(_ pages: [Page], each: Int, all: Int) -> [LookupRequest.Note] {
        var left = all, out: [LookupRequest.Note] = []
        for p in pages {
            let (text, cut) = clipped(p.text, min(each, left))
            if text.isEmpty { break }
            left -= text.utf8.count
            out.append(.init(path: p.path, text: text, cut: cut || p.cut))
        }
        return out
    }

    /// Cut after the last whole line that fits; a single endless line, after the last whole letter.
    private static func clipped(_ s: String, _ limit: Int) -> (String, Bool) {
        let b = Bytes(s.utf8)
        guard b.count > limit else { return (s, false) }
        if let end = b[..<limit].lastIndex(of: 10) { return (string(b[..<end]), true) }
        var end = limit
        while end > 0, b[end] & 0xC0 == 0x80 { end -= 1 }
        return (string(b[..<end]), true)
    }

    /// Line ends and tabs stay, other control characters go.
    private static func printable(_ s: String) -> String {
        var out = Bytes(), wasReturn = false
        out.reserveCapacity(s.utf8.count)
        for c in s.utf8 {
            if c == 13 { out.append(10) } else if c == 10 { if !wasReturn { out.append(10) } } else if c >= 32 && c != 127 || c == 9 { out.append(c) }
            wasReturn = c == 13
        }
        return string(out)
    }

    private static let roots = ["/users/", "/home/", "/volumes/", "/media/", "/mnt/", "/private/", "/root/", "/storage/", "/var/", "~/", "file://", "\\\\"].map { Bytes($0.utf8) }

    /// "C:\Users\Ann\Music\gd77\01.flac" and "/Users/ann/Music/01.flac" tell whose computer it was: only the last name stays.
    static func withoutPlaces(_ s: String) -> String {
        let b = Bytes(s.utf8)
        guard b.contains(where: { $0 == 47 || $0 == 92 }) else { return s }
        var out = Bytes(), i = 0
        out.reserveCapacity(b.count)
        while i < b.count {
            let isFresh = i == 0 || !b[i - 1].isWord
            let isDrive = isFresh && b[i] < 128 && b[i].isLetter && i + 2 < b.count && b[i + 1] == 58
                && (b[i + 2] == 92 || b[i + 2] == 47 && !(i + 3 < b.count && b[i + 3] == 47))
            let isRoot = isFresh && [47, 92, 126, 70, 102].contains(b[i]) && roots.contains { r in i + r.count <= b.count && zip(r, b[i...]).allSatisfy { $0 == $1.lower } }
            guard isDrive || isRoot else { out.append(b[i]); i += 1; continue }
            var end = i, last = i
            while end < b.count, ![10, 13, 9, 34, 60, 62, 124].contains(b[end]) { if b[end] == 47 || b[end] == 92 { last = end }; end += 1 }
            i = last + 1
        }
        return string(out)
    }

    // MARK: Tags

    /// Fields that describe the music. Others can hold a store account, an encoder's settings or a computer's name.
    private static let openFields: Set<String> = ["GROUPING", "SUBTITLE", "DESCRIPTION", "SOURCE", "LINEAGE", "CITY", "STATE", "COUNTRY", "PERFORMER", "NOTES", "SHOW"]

    private static func sendable(_ t: RawTags) -> [String: String] {
        var out: [String: String] = [:]
        func put(_ k: String, _ v: String?) {
            guard let v else { return }
            let s = trim(printable(withoutPlaces(clipped(v, tagLimit * 4).0)))
            if !s.isEmpty, !namesDevice(s) { out[k] = clipped(s, tagLimit).0 }
        }
        put("title", t.title); put("artist", t.artist); put("albumArtist", t.albumArtist); put("album", t.album); put("date", t.date)
        put("venue", t.venue); put("location", t.location); put("comment", t.comment)
        put("track", t.track.map(String.init)); put("disc", t.disc.map(String.init))
        for (k, v) in t.other where openFields.contains(k) { put(string(k.utf8.map(\.lower)), v) }
        return out
    }

    /// "Janine's iPhone"
    private static func namesDevice(_ s: String) -> Bool {
        let w = words(s)
        return w.count < 6 && w.contains { ["iphone", "ipad", "ipod", "macbook", "imac", "laptop", "pixel", "galaxy"].contains($0) }
    }

    // MARK: Size

    /// At least the bytes of the JSON, for an encoder that writes a slash as two.
    static func size(_ r: LookupRequest) -> Int {
        func text(_ s: String) -> Int { s.utf8.reduce(3) { $0 + ($1 < 32 ? 6 : $1 == 34 || $1 == 92 || $1 == 47 ? 2 : 1) } }
        func pairs(_ t: [String: String]?) -> Int { (t ?? [:]).reduce(20) { $0 + text($1.key) + text($1.value) + 1 } }
        return 200 + (r.folders + r.nearby + r.asking.map(\.rawValue)).reduce(0) { $0 + text($1) } + pairs(r.sharedTags)
            + r.files.reduce(0) { $0 + 50 + text($1.path) + pairs($1.tags) } + r.notes.reduce(0) { $0 + 40 + text($1.path) + text($1.text) }
    }
}
