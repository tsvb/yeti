enum ID3 {
    /// Where the tag's bytes end, or nil when there's no ID3v2 tag at `at`.
    static func end<S>(_ r: ByteReader<S>, at: Int64) -> Int64? {
        let h = r.bytes(at, 10)
        guard h.count == 10, h.starts("ID3"), (2...4).contains(h[3]), h[4] != 0xFF, h[6...9].allSatisfy({ $0 < 0x80 }) else { return nil }
        return at + 10 + syncsafe(h, 6) + (h[3] == 4 && h[5] & 0x10 != 0 ? 10 : 0)
    }

    private static func syncsafe(_ b: [UInt8], _ i: Int) -> Int64 {
        guard i + 4 <= b.count else { return 0 }
        return Int64(b[i] & 0x7F) << 21 | Int64(b[i + 1] & 0x7F) << 14 | Int64(b[i + 2] & 0x7F) << 7 | Int64(b[i + 3] & 0x7F)
    }

    static func readV2<S>(_ r: ByteReader<S>, at: Int64, into tags: inout RawTags) {
        guard let end = end(r, at: at) else { return }
        let h = r.bytes(at, 10)
        let version = h[3], flags = h[5]
        if version == 2, flags & 0x40 != 0 { return }  // whole-tag compression, never used
        if version < 4, flags & 0x80 != 0 {
            // Sizes count bytes after unsynchronization is undone, so the tag has to be undone as a whole.
            let body = undoUnsync(r.bytes(at + 10, Int(min(end - at - 10, 4 << 20))))
            let m = ByteReader(MemorySource(body))
            frames(m, start: 0, end: m.count, version: version, flags: flags, into: &tags)
        } else {
            frames(r, start: at + 10, end: min(end, r.count), version: version, flags: flags, into: &tags)
        }
    }

    private static func undoUnsync(_ b: [UInt8]) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(b.count)
        var i = 0
        while i < b.count {
            out.append(b[i])
            i += b[i] == 0xFF && i + 1 < b.count && b[i + 1] == 0 ? 2 : 1
        }
        return out
    }

    private static func isFrameID(_ b: ArraySlice<UInt8>) -> Bool {
        !b.isEmpty && b.allSatisfy { (65...90).contains($0) || (48...57).contains($0) }
    }

    private static func frames<S>(_ r: ByteReader<S>, start: Int64, end: Int64, version: UInt8, flags: UInt8, into tags: inout RawTags) {
        var at = start
        if version > 2, flags & 0x40 != 0 {
            let b = r.bytes(at, 4)
            guard b.count == 4 else { return }
            at += version == 4 ? max(4, syncsafe(b, 0)) : 4 + b.be(0, 4)
        }
        var pairs = TagPairs(), year: String?, dayMonth: String?, id3v1Comment: String?
        let headerSize: Int64 = version == 2 ? 6 : 10
        var seen = 0
        while at + headerSize <= end, seen < 5_000 {
            seen += 1
            let h = r.bytes(at, Int(headerSize))
            guard h.count == Int(headerSize), isFrameID(h[0..<(version == 2 ? 3 : 4)]) else { break }
            let id = String(decoding: h[0..<(version == 2 ? 3 : 4)], as: UTF8.self)
            var size = version == 2 ? h.be(3, 3) : h.be(4, 4)
            if version == 4 {
                // Old iTunes wrote plain sizes in 2.4 tags. Believe whichever one lands on a frame or the end.
                let safe = syncsafe(h, 4)
                if h[4...7].allSatisfy({ $0 < 0x80 }), safe == size || lands(r, at + 10 + safe, end) || !lands(r, at + 10 + size, end) { size = safe }
            }
            let body = at + headerSize
            guard size >= 0, size <= end - body else { break }
            at = body + size
            guard size > 0 else { continue }
            if id == "APIC" || id == "PIC" { tags.hasPicture = true; continue }
            guard size <= Int64(RawTags.longestValue) else { continue }
            var data = r.bytes(body, Int(size))
            if version == 4 {
                if h[9] & 0x0C != 0 { continue }
                data.removeFirst(min(data.count, (h[9] & 0x40 != 0 ? 1 : 0) + (h[9] & 0x01 != 0 ? 4 : 0)))
                if h[9] & 0x02 != 0 || flags & 0x80 != 0 { data = undoUnsync(data) }
            } else if version == 3 {
                if h[9] & 0xC0 != 0 { continue }
                if h[9] & 0x20 != 0 { data.removeFirst(min(1, data.count)) }
            }
            guard let encoding = data.first else { continue }
            switch id {
            case "COMM", "COM", "USLT", "ULT":
                let parts = strings(data.slice(4, data.count), encoding, limit: 2)
                let label = parts.count > 1 ? parts[0] : "", text = parts.last ?? ""
                if id.hasPrefix("U") { pairs.add("LYRICS", text) }
                else if label.isEmpty { pairs.add("COMMENT", text) }
                else if label.uppercased() == "ID3V1 COMMENT" { id3v1Comment = text }
                else { pairs.add(label, text) }
            case "TXXX", "TXX":
                let parts = strings(data.slice(1, data.count), encoding, limit: 2)
                if parts.count == 2 { pairs.add(parts[0], parts[1]) }
            case "TYER", "TYE": year = strings(data.slice(1, data.count), encoding).first
            case "TDAT", "TDA": dayMonth = strings(data.slice(1, data.count), encoding).first
            case _ where id.hasPrefix("T"):
                for text in strings(data.slice(1, data.count), encoding) { pairs.add(names[id] ?? id, text) }
            default: break
            }
        }
        if let year {
            // TDAT is DDMM by the standard.
            if let d = dayMonth, d.count == 4, year.count == 4, let n = RawTags.digits(d), (1...31).contains(n / 100), (1...12).contains(n % 100) {
                pairs.add("DATE", "\(year)-\(d.suffix(2))-\(d.prefix(2))")
            } else {
                pairs.add("DATE", year)
                if let dayMonth { pairs.add("TDAT", dayMonth) }
            }
        }
        pairs.apply(to: &tags)
        if let id3v1Comment { tags.set("COMMENT", id3v1Comment) }
    }

    private static func lands<S>(_ r: ByteReader<S>, _ at: Int64, _ end: Int64) -> Bool {
        if at == end { return true }
        guard at < end else { return false }
        let b = r.bytes(at, 4)
        return b.count == 4 && (isFrameID(b[...]) || b == [0, 0, 0, 0])
    }

    /// NUL-separated strings. With a limit, the last one keeps the rest.
    private static func strings(_ bytes: [UInt8], _ encoding: UInt8, limit: Int = 100) -> [String] {
        let wide = encoding == 1 || encoding == 2
        var parts: [[UInt8]] = [], start = 0, i = 0
        while i < bytes.count, parts.count < limit - 1 {
            if wide {
                if i + 1 < bytes.count, bytes[i] == 0, bytes[i + 1] == 0 { parts.append(bytes.slice(start, i - start)); start = i + 2 }
                i += 2
            } else {
                if bytes[i] == 0 { parts.append(bytes.slice(start, i - start)); start = i + 1 }
                i += 1
            }
        }
        parts.append(bytes.slice(start, bytes.count))
        var bigEndian: Bool? = encoding == 2 ? true : nil
        let out = parts.map { p -> String in
            guard wide else { return TextDecoding.eightBit(p) }
            // Only the first string of a frame may carry the BOM.
            if p.starts(with: [0xFE, 0xFF]) { bigEndian = true } else if p.starts(with: [0xFF, 0xFE]) { bigEndian = false }
            return TextDecoding.utf16(p, bigEndian: bigEndian)
        }
        return limit == 2 ? out : out.filter { !$0.isEmpty }
    }

    private static let names: [String: String] = [
        "TIT2": "TITLE", "TT2": "TITLE", "TPE1": "ARTIST", "TP1": "ARTIST", "TPE2": "ALBUMARTIST", "TP2": "ALBUMARTIST",
        "TALB": "ALBUM", "TAL": "ALBUM", "TRCK": "TRACKNUMBER", "TRK": "TRACKNUMBER", "TPOS": "DISCNUMBER", "TPA": "DISCNUMBER",
        "TDRC": "DATE", "TDRL": "RELEASEDATE", "TDOR": "ORIGINALDATE", "TORY": "ORIGINALDATE", "TOR": "ORIGINALDATE",
        "TIT1": "GROUPING", "TT1": "GROUPING", "GRP1": "GROUPING", "TIT3": "SUBTITLE", "TT3": "SUBTITLE", "TPE3": "CONDUCTOR", "TP3": "CONDUCTOR",
        "TCON": "GENRE", "TCO": "GENRE", "TCOM": "COMPOSER", "TCM": "COMPOSER", "TENC": "ENCODEDBY", "TEN": "ENCODEDBY",
        "TSSE": "ENCODER", "TSS": "ENCODER", "TPUB": "PUBLISHER", "TPB": "PUBLISHER", "TSST": "DISCSUBTITLE", "TOPE": "ORIGINALARTIST",
        "TOAL": "ORIGINALALBUM", "TSRC": "ISRC", "TCMP": "COMPILATION", "TCP": "COMPILATION"]

    static func readV1(_ b: [UInt8], into tags: inout RawTags) {
        guard b.count == 128, b.starts("TAG") else { return }
        func text(_ at: Int, _ n: Int) -> String { TextDecoding.eightBit(Array(b.slice(at, n).prefix { $0 != 0 })) }
        var old = RawTags()
        old.set("TITLE", text(3, 30)); old.set("ARTIST", text(33, 30)); old.set("ALBUM", text(63, 30))
        old.set("DATE", text(93, 4)); old.set("COMMENT", text(97, b[125] == 0 ? 28 : 30))
        if b[125] == 0, b[126] != 0 { old.track = Int(b[126]) }
        tags.merge(old)
    }
}

/// Tags that sit after the audio: ID3v1, APE (versions 1 and 2), Lyrics3.
enum TrailingTags {
    /// Returns where the audio ends.
    static func read<S>(_ r: ByteReader<S>, start: Int64, into tags: inout RawTags) -> Int64 {
        var end = r.count
        var v1: [UInt8]?
        for _ in 0..<4 {
            if end - start >= 128, r.bytes(end - 128, 3).starts("TAG") {
                if v1 == nil { v1 = r.bytes(end - 128, 128) }
                end -= 128
            } else if let cut = ape(r, end: end, start: start, into: &tags) {
                end = cut
            } else if end - start >= 15, r.bytes(end - 9, 9).starts("LYRICS200"), let n = RawTags.digits(r.ascii(end - 15, 6)), Int64(n) + 15 <= end - start {
                end -= Int64(n) + 15
            } else { break }
        }
        if let v1 { ID3.readV1(v1, into: &tags) }
        return end
    }

    private static func ape<S>(_ r: ByteReader<S>, end: Int64, start: Int64, into tags: inout RawTags) -> Int64? {
        guard end - start >= 32 else { return nil }
        let f = r.bytes(end - 32, 32)
        guard f.count == 32, f.starts("APETAGEX") else { return nil }
        let size = f.le(12, 4), items = f.le(16, 4), flags = f.le(20, 4)
        guard size >= 32, size <= end - start else { return end - 32 }
        var at = end - size, pairs = TagPairs()
        let stop = end - 32
        for _ in 0..<min(items, 2_000) {
            let h = r.bytes(at, 8 + 256)
            guard h.count > 9, let nul = h[8...].firstIndex(of: 0) else { break }
            let length = h.le(0, 4), kind = h.le(4, 4) >> 1 & 3
            let body = at + Int64(nul) + 1
            guard length <= stop - body else { break }
            let key = String(decoding: h[8..<nul], as: UTF8.self)
            if key.lowercased().hasPrefix("cover art") { tags.hasPicture = true }
            else if kind == 0, length <= Int64(RawTags.longestValue) {
                for part in r.bytes(body, Int(length)).split(separator: 0) { pairs.add(key, TextDecoding.eightBit(Array(part))) }
            }
            at = body + length
        }
        pairs.apply(to: &tags)
        let hasHeader = flags & 0x8000_0000 != 0
        let cut = end - size - (hasHeader ? 32 : 0)
        return max(start, cut)
    }
}
