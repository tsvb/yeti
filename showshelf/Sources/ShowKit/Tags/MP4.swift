enum MP4Reader {
    private struct Box { var kind: [UInt8]; var body: Int64; var end: Int64 }
    private struct Track {
        var isSound = false, codec: AudioCodec = .unknown
        var sampleRate: Int?, channels: Int?, bitDepth: Int?
        var timescale: Int64 = 0, duration: Int64 = 0
        var editStart: Int64?, editDuration: Int64?
    }

    private static func boxes<S>(_ r: ByteReader<S>, _ start: Int64, _ end: Int64, limit: Int = 2_000, _ visit: (Box) -> Void) {
        var at = start
        for _ in 0..<limit {
            guard at + 8 <= end else { return }
            let h = r.bytes(at, 16)
            guard h.count >= 8 else { return }
            var size = h.be(0, 4), header: Int64 = 8
            if size == 1, h.count == 16 { size = h.be(8, 8); header = 16 } else if size == 0 { size = end - at }
            guard size >= header else { return }
            // A last box running past the end means a cut-off file; read what's there.
            let stop = size > end - at ? end : at + size
            visit(Box(kind: h.slice(4, 4), body: at + header, end: stop))
            at = stop
        }
    }

    static func read<S>(_ r: ByteReader<S>) -> AudioInfo? {
        var tracks: [Track] = [], tags = RawTags(), movieScale: Int64 = 0, media: Box?
        boxes(r, 0, r.count) { top in
            if top.kind.starts("mdat"), top.end - top.body > (media.map { $0.end - $0.body } ?? 0) { media = top }
            guard top.kind.starts("moov") else { return }
            boxes(r, top.body, top.end) { box in
                if box.kind.starts("mvhd") { movieScale = r.be(box.body + (r.be(box.body, 1) == 1 ? 20 : 12), 4) ?? 0 }
                if box.kind.starts("trak") { tracks.append(track(r, box)) }
                if box.kind.starts("udta") {
                    boxes(r, box.body, box.end) { if $0.kind.starts("meta") { meta(r, $0, &tags) } }
                }
                if box.kind.starts("meta") { meta(r, box, &tags) }
            }
        }
        guard let t = tracks.first(where: \.isSound) else { return nil }
        var info = AudioInfo()
        info.codec = t.codec
        info.sampleRate = t.sampleRate
        info.channels = t.channels
        info.bitDepth = t.bitDepth
        let smpb = tags.other.removeValue(forKey: "ITUNSMPB")
        info.tags = tags
        if let media { info.audioHash = PayloadHash.sampled(r, start: media.body, end: media.end, prefix: t.codec.rawValue) }
        guard let rate = t.sampleRate, t.timescale > 0, t.timescale < 1 << 31, t.duration > 0, t.duration < 1 << 40 else { return info }
        func toFrames(_ v: Int64, _ scale: Int64) -> Int64 { nearest(Double(v) * Double(rate) / Double(scale)) }
        let total = toFrames(t.duration, t.timescale)
        info.frames = total
        if let smpb {
            let n = smpb.split(separator: " ").prefix(4).map { Int64($0, radix: 16) ?? -1 }
            if n.count == 4, n[1] >= 0, n[2] >= 0, n[3] > 0, n[1] < 100_000, n[2] < 100_000, n[3] < 1 << 40 {
                info.encoderDelay = Int(n[1]); info.encoderPadding = Int(n[2]); info.frames = n[3]
                return info
            }
        }
        if let start = t.editStart, start >= 0, start < t.duration, let length = t.editDuration, length > 0, length < 1 << 40, movieScale > 0 {
            let delay = toFrames(start, t.timescale)
            // The movie clock is often only 1/600 or 1/1000 s: when the edit runs to the end within one tick, it does.
            let tick = toFrames(1, movieScale) + 1
            var kept = min(toFrames(length, movieScale), total - delay)
            if total - delay - kept <= tick { kept = total - delay }
            if kept > 0 {
                info.frames = kept
                if delay > 0 || total - delay - kept > 0 {
                    info.encoderDelay = small(delay, 0...1_000_000_000)
                    info.encoderPadding = small(total - delay - kept, 0...1_000_000_000)
                }
            }
        }
        return info
    }

    private static func track<S>(_ r: ByteReader<S>, _ trak: Box) -> Track {
        var t = Track()
        boxes(r, trak.body, trak.end) { box in
            if box.kind.starts("edts") {
                boxes(r, box.body, box.end) { elst in
                    guard elst.kind.starts("elst"), let v = r.be(elst.body, 1), let n = r.be(elst.body + 4, 4) else { return }
                    let wide = v == 1 ? 8 : 4
                    var at = elst.body + 8
                    for _ in 0..<min(n, 16) {
                        let b = r.bytes(at, wide * 2)
                        guard b.count == wide * 2, at + Int64(b.count) <= elst.end else { return }
                        at += Int64(wide * 2 + 4)
                        // A media time of -1 is an empty edit.
                        if b[wide] == 0xFF { continue }
                        t.editDuration = b.be(0, wide); t.editStart = b.be(wide, wide)
                        return
                    }
                }
            }
            guard box.kind.starts("mdia") else { return }
            boxes(r, box.body, box.end) { m in
                if m.kind.starts("hdlr") { t.isSound = r.bytes(m.body + 8, 4).starts("soun") }
                if m.kind.starts("mdhd") {
                    let v1 = r.be(m.body, 1) == 1
                    t.timescale = r.be(m.body + (v1 ? 20 : 12), 4) ?? 0
                    t.duration = r.be(m.body + (v1 ? 24 : 16), v1 ? 8 : 4) ?? 0
                    if !v1, t.duration == 0xFFFF_FFFF { t.duration = 0 }
                }
                guard m.kind.starts("minf") else { return }
                boxes(r, m.body, m.end) { s in
                    guard s.kind.starts("stbl") else { return }
                    boxes(r, s.body, s.end) { d in
                        guard d.kind.starts("stsd") else { return }
                        boxes(r, d.body + 8, d.end, limit: 1) { entry(r, $0, &t) }
                    }
                }
            }
        }
        return t
    }

    private static func entry<S>(_ r: ByteReader<S>, _ box: Box, _ t: inout Track) {
        let b = r.bytes(box.body, 28)
        guard b.count == 28 else { return }
        let qt = b.be(8, 2)
        t.channels = small(b.be(16, 2), 1...64)
        t.sampleRate = small(b.be(24, 2))
        switch true {
        case box.kind.starts("mp4a"): t.codec = .aac
        case box.kind.starts("alac"): t.codec = .alac; t.bitDepth = small(b.be(18, 2), 8...32)
        case box.kind.starts("fLaC"): t.codec = .flac
        case box.kind.starts("Opus"): t.codec = .opus; t.sampleRate = 48000
        case box.kind.starts(".mp3"): t.codec = .mp3
        default: t.codec = .unknown
        }
        let extra: Int64 = qt == 1 ? 16 : qt == 2 ? 36 : 0
        func visit(_ c: Box) {
            if c.kind.starts("wave") { boxes(r, c.body, c.end) { if !$0.kind.starts("wave") { visit($0) } } }
            if c.kind.starts("alac"), box.kind.starts("alac") {
                let a = r.bytes(c.body + 4, 24)
                guard a.count == 24 else { return }
                t.bitDepth = small(a.be(5, 1), 8...32) ?? t.bitDepth
                t.channels = small(a.be(9, 1), 1...64) ?? t.channels
                t.sampleRate = small(a.be(20, 4)) ?? t.sampleRate
            }
            if c.kind.starts("esds"), box.kind.starts("mp4a") { esds(r.bytes(c.body + 4, Int(min(c.end - c.body, 256))), &t) }
        }
        boxes(r, box.body + 28 + extra, box.end, limit: 20, visit)
    }

    private static func esds(_ b: [UInt8], _ t: inout Track) {
        func open(_ i: Int, _ tag: UInt8) -> Int? {
            guard i < b.count, b[i] == tag else { return nil }
            var i = i + 1, n = 0
            while i < b.count, b[i] & 0x80 != 0, n < 3 { i += 1; n += 1 }
            return i + 1
        }
        guard let es = open(0, 3), es + 3 <= b.count else { return }
        let f = b[es + 2]
        guard f & 0x40 == 0, let dc = open(es + 3 + (f & 0x80 != 0 ? 2 : 0) + (f & 0x20 != 0 ? 2 : 0), 4), dc < b.count else { return }
        if b[dc] == 0x69 || b[dc] == 0x6B { t.codec = .mp3; return }
        guard let ds = open(dc + 13, 5), ds + 2 <= b.count else { return }
        let rates = [96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000, 7350]
        let bits = b.be(ds, min(8, b.count - ds)) << Int64(8 * max(0, 8 - (b.count - ds)))
        let kind = b[ds] >> 3, index = Int(b.be(ds, 2) >> 7 & 15), channels = Int(b.be(ds, 2) >> 3 & 15)
        if index < rates.count { t.sampleRate = rates[index] }
        if channels > 0, channels < 7 { t.channels = channels }
        // High-efficiency AAC names its real output rate next.
        if kind == 5 || kind == 29, index < rates.count {
            let out = Int(bits >> 47 & 15)
            if out < rates.count { t.sampleRate = rates[out] }
            if kind == 29 { t.channels = 2 }
        }
    }

    private static func meta<S>(_ r: ByteReader<S>, _ box: Box, _ tags: inout RawTags) {
        // ISO files put 4 version bytes first, QuickTime ones don't.
        let skip: Int64 = r.bytes(box.body + 4, 4).starts("hdlr") ? 0 : 4
        var pairs = TagPairs(), picture = false, track: (Int, Int)?, disc: (Int, Int)?
        boxes(r, box.body + skip, box.end) { list in
            guard list.kind.starts("ilst") else { return }
            boxes(r, list.body, list.end) { item in
                if item.kind.starts("covr") { picture = true; return }
                var name: String?
                boxes(r, item.body, item.end, limit: 64) { d in
                    if d.kind.starts("name") { name = TextDecoding.eightBit(r.bytes(d.body + 4, Int(min(max(0, d.end - d.body - 4), 256)))) }
                    guard d.kind.starts("data"), let kind = r.be(d.body, 4), d.end - d.body - 8 <= Int64(RawTags.longestValue) else { return }
                    let v = r.bytes(d.body + 8, Int(max(0, d.end - d.body - 8)))
                    if item.kind.starts("trkn"), v.count >= 6 { track = (Int(v.be(2, 2)), Int(v.be(4, 2))); return }
                    if item.kind.starts("disk"), v.count >= 6 { disc = (Int(v.be(2, 2)), Int(v.be(4, 2))); return }
                    guard let key = item.kind.starts("----") ? name : names[item.kind], kind & 0xFFFFFF <= 2 else { return }
                    pairs.add(key, kind & 0xFFFFFF == 2 ? TextDecoding.utf16(v, bigEndian: true) : TextDecoding.eightBit(v))
                }
            }
        }
        var found = RawTags()
        found.hasPicture = picture
        if let track { found.track = track.0 > 0 ? track.0 : nil; found.trackTotal = track.1 > 0 ? track.1 : nil }
        if let disc { found.disc = disc.0 > 0 ? disc.0 : nil; found.discTotal = disc.1 > 0 ? disc.1 : nil }
        pairs.apply(to: &found)
        tags.merge(found)
    }

    private static let names: [[UInt8]: String] = {
        var out: [[UInt8]: String] = [:]
        for (k, v) in [("nam", "TITLE"), ("ART", "ARTIST"), ("alb", "ALBUM"), ("day", "DATE"), ("cmt", "COMMENT"), ("grp", "GROUPING"),
                       ("wrt", "COMPOSER"), ("gen", "GENRE"), ("too", "ENCODER"), ("lyr", "LYRICS"), ("des", "DESCRIPTION")] {
            out[[0xA9] + Array(k.utf8)] = v
        }
        for (k, v) in [("aART", "ALBUMARTIST"), ("desc", "DESCRIPTION"), ("ldes", "LONGDESCRIPTION"), ("cprt", "COPYRIGHT")] { out[Array(k.utf8)] = v }
        return out
    }()
}
