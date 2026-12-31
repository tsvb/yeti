/// WAV (RIFF, RF64, BW64) and AIFF/AIFC: chunk files of either byte order.
enum ChunkReader {
    static func wav<S>(_ r: ByteReader<S>) -> AudioInfo {
        var info = AudioInfo(), bigData: Int64?, data: (Int64, Int64)?, align: Int64 = 0
        info.codec = .wav
        var at: Int64 = 12
        for _ in 0..<1_000 {
            let h = r.bytes(at, 8)
            guard h.count == 8 else { break }
            var size = h.le(4, 4)
            let body = at + 8
            if h.starts("ds64") { bigData = r.le(body + 8, 8) }
            if h.starts("data") {
                if size == 0xFFFF_FFFF, let bigData { size = bigData }
                // Programs that stream to a pipe leave 0 or a huge size; then the audio runs to the end.
                if size == 0 || size > r.count - body { size = r.count - body }
                if data == nil { data = (body, body + size) }
            }
            if h.starts("fmt ") {
                let b = r.bytes(body, Int(min(size, 40)))
                if b.count >= 16 {
                    var kind = b.le(0, 2)
                    if kind == 0xFFFE, b.count >= 26 { kind = b.le(24, 2) }
                    info.channels = small(b.le(2, 2), 1...64)
                    info.sampleRate = small(b.le(4, 4))
                    align = b.le(12, 2)
                    info.bitDepth = small(b.le(14, 2), 1...64)
                    if b.le(0, 2) == 0xFFFE, b.count >= 20, let valid = small(b.le(18, 2), 1...64) { info.bitDepth = valid }
                    if kind == 0x55 { info.codec = .mp3; align = 0 } else if kind != 1, kind != 3 { info.codec = .unknown; align = 0 }
                }
            }
            if h.starts("LIST"), r.bytes(body, 4).starts("INFO") { list(r, body + 4, min(body + size, r.count), &info.tags) }
            if h.starts("id3 ") || h.starts("ID3 ") { ID3.readV2(r, at: body, into: &info.tags) }
            if h.starts("bext") {
                info.tags.set("BEXT DESCRIPTION", TextDecoding.eightBit(Array(r.bytes(body, 256).prefix { $0 != 0 })))
                info.tags.set("BEXT DATE", TextDecoding.eightBit(Array(r.bytes(body + 320, 10).prefix { $0 != 0 })))
            }
            guard size <= r.count - body else { break }
            at = body + size + (size & 1)
        }
        if let (start, end) = data {
            if align > 0 { info.frames = (end - start) / align }
            info.audioHash = PayloadHash.sampled(r, start: start, end: end, prefix: "wav")
        }
        return info
    }

    private static func list<S>(_ r: ByteReader<S>, _ start: Int64, _ end: Int64, _ tags: inout RawTags) {
        let names = ["INAM": "TITLE", "IART": "ARTIST", "IPRD": "ALBUM", "ICRD": "DATE", "ICMT": "COMMENT", "IPRT": "TRACKNUMBER", "ITRK": "TRACKNUMBER",
                     "IGNR": "GENRE", "ISFT": "ENCODER", "ISBJ": "SUBJECT", "ISRC": "SOURCE", "ILOC": "LOCATION", "IENG": "ENGINEER"]
        var at = start, pairs = TagPairs()
        for _ in 0..<500 {
            let h = r.bytes(at, 8)
            guard h.count == 8, at + 8 <= end else { break }
            let size = h.le(4, 4), id = String(decoding: h.prefix(4), as: UTF8.self)
            guard size <= end - at - 8 else { break }
            if size <= Int64(RawTags.longestValue) {
                pairs.add(names[id] ?? id, TextDecoding.eightBit(Array(r.bytes(at + 8, Int(size)).prefix { $0 != 0 })))
            }
            at += 8 + size + (size & 1)
        }
        pairs.apply(to: &tags)
    }

    static func aiff<S>(_ r: ByteReader<S>) -> AudioInfo {
        var info = AudioInfo(), at: Int64 = 12
        info.codec = .aiff
        for _ in 0..<1_000 {
            let h = r.bytes(at, 8)
            guard h.count == 8 else { break }
            let size = h.be(4, 4), body = at + 8
            if h.starts("COMM") {
                let b = r.bytes(body, Int(min(size, 22)))
                if b.count >= 18 {
                    info.channels = small(b.be(0, 2), 1...64)
                    let frames = b.be(2, 4)
                    info.frames = frames > 0 ? frames : nil
                    info.bitDepth = small(b.be(6, 2), 1...64)
                    info.sampleRate = small(extended(b, 8))
                    if b.count == 22, !["NONE", "sowt", "twos", "raw ", "fl32", "FL32", "fl64", "FL64", "in24", "in32"].contains(String(decoding: b[18...], as: UTF8.self)) {
                        info.codec = .unknown
                    }
                }
            }
            if h.starts("SSND") {
                let start = body + 8 + (r.be(body, 4) ?? 0)
                info.audioHash = PayloadHash.sampled(r, start: start, end: min(body + size, r.count), prefix: "aiff")
            }
            let key: String? = h.starts("NAME") ? "TITLE" : h.starts("AUTH") ? "ARTIST" : h.starts("ANNO") ? "COMMENT" : h.starts("(c) ") ? "COPYRIGHT" : nil
            if let key, size <= Int64(RawTags.longestValue) { info.tags.set(key, TextDecoding.eightBit(r.bytes(body, Int(size)))) }
            if h.starts("ID3 ") || h.starts("id3 ") {
                var better = RawTags()
                ID3.readV2(r, at: body, into: &better)
                better.merge(info.tags)
                info.tags = better
            }
            guard size <= r.count - body else { break }
            at = body + size + (size & 1)
        }
        // A cut-off file holds less than its header says.
        if let frames = info.frames, let ch = info.channels, let bits = info.bitDepth, info.codec == .aiff {
            let most = r.count / Int64(ch * ((bits + 7) / 8))
            if frames > most { info.frames = most }
        }
        return info
    }

    /// 80-bit extended float, whole part only: sample rates are whole numbers.
    static func extended(_ b: [UInt8], _ at: Int) -> Int64 {
        let exponent = Int(b.be(at, 2) & 0x7FFF) - 16383
        guard (0...40).contains(exponent) else { return 0 }
        let mantissa = UInt64(truncatingIfNeeded: b.be(at + 2, 4)) << 32 | UInt64(truncatingIfNeeded: b.be(at + 6, 4))
        return Int64(mantissa >> UInt64(63 - exponent))
    }
}
