struct CueTrack: Sendable { var number: Int; var title: String?; var performer: String?; var file: Int; var start: Double }
struct CueSheet: Sendable {
    var title: String?, performer: String?, date: String?
    var files: [String] = []
    var tracks: [CueTrack] = []

    static func parse(_ text: String) -> CueSheet {
        var c = CueSheet(), inTrack = false
        for raw in splitLines(text).prefix(5000) {
            let l = tidy(raw)
            let sp = l.split(separator: " ", maxSplits: 1).map(String.init)
            guard let head = sp.first?.uppercased() else { continue }
            let rest = sp.count > 1 ? sp[1] : ""
            func quoted() -> String {
                let b = Bytes(rest.utf8)
                if b.first == 34, let e = b.dropFirst().lastIndex(of: 34) { return string(b[1..<e]) }
                return trim(rest, "\"")
            }
            switch head {
            case "FILE":
                var name = quoted()
                if !rest.hasPrefix("\"") { name = name.split(separator: " ").dropLast().joined(separator: " ") }
                c.files.append(splitPath(splitOn("\\", name).joined(separator: "/")).last ?? name)
            case "TRACK":
                inTrack = true
                c.tracks.append(CueTrack(number: Int(rest.split(separator: " ").first ?? "") ?? c.tracks.count + 1, file: max(0, c.files.count - 1), start: 0))
            case "TITLE": if inTrack, !c.tracks.isEmpty { c.tracks[c.tracks.count - 1].title = quoted() } else { c.title = quoted() }
            case "PERFORMER": if inTrack, !c.tracks.isEmpty { c.tracks[c.tracks.count - 1].performer = quoted() } else { c.performer = quoted() }
            case "REM": if rest.uppercased().hasPrefix("DATE ") { c.date = trim(String(rest.dropFirst(5)), "\"") }
            case "INDEX":
                let p = rest.split(separator: " ")
                guard inTrack, !c.tracks.isEmpty, p.count >= 2, Int(p[0]) == 1 else { continue }
                let t = p[1].split(separator: ":").compactMap { Int($0) }
                guard t.count >= 2, t.allSatisfy({ $0 >= 0 && $0 < 100_000 }) else { continue }
                c.tracks[c.tracks.count - 1].start = Double(t[0] * 60 + t[1]) + (t.count > 2 ? Double(t[2]) / 75 : 0)
                c.tracks[c.tracks.count - 1].file = max(0, c.files.count - 1)
            default: break
            }
        }
        return c
    }
}

struct PlayList: Sendable {
    var entries: [(name: String, title: String?)] = []
    static func parse(_ text: String) -> PlayList {
        var p = PlayList(), title: String?
        for raw in splitLines(text).prefix(5000) {
            let l = trim(raw)
            if l.isEmpty { continue }
            if l.hasPrefix("#") {
                if l.uppercased().hasPrefix("#EXTINF"), let c = l.utf8.firstIndex(of: 44) { title = trim(String(decoding: l.utf8[l.utf8.index(after: c)...], as: UTF8.self)) }
                continue
            }
            p.entries.append((splitPath(splitOn("\\", l).joined(separator: "/")).last ?? l, title)); title = nil
        }
        return p
    }
}
