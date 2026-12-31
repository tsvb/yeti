enum OggReader {
    private struct Page { var granule: Int64; var serial: Int64; var body: Int64; var length: Int64; var segments: [UInt8]; var next: Int64 { body + length } }

    private static func page<S>(_ r: ByteReader<S>, _ at: Int64) -> Page? {
        let h = r.bytes(at, 27)
        guard h.count == 27, h.starts("OggS"), h[4] == 0 else { return nil }
        let table = r.bytes(at + 27, Int(h[26]))
        guard table.count == Int(h[26]) else { return nil }
        return Page(granule: h.le(6, 8), serial: h.le(14, 4), body: at + 27 + Int64(h[26]), length: table.reduce(0) { $0 + Int64($1) }, segments: table)
    }

    static func read<S>(_ r: ByteReader<S>, at start: Int64) -> AudioInfo? {
        // The first packets: identification, then comments.
        var packets: [[UInt8]] = [], current: [UInt8] = [], at = start, serial: Int64?, skipping = false
        var audioStart = start
        for _ in 0..<2_000 {
            guard packets.count < 2, let p = page(r, at) else { break }
            if serial == nil { serial = p.serial }
            at = p.next
            guard p.serial == serial else { continue }
            var offset = p.body
            for s in p.segments {
                // Comments with a large picture: the text usually comes first, so the head is enough.
                if current.count < RawTags.longestValue { current += r.bytes(offset, Int(s)) } else { skipping = true }
                offset += Int64(s)
                if s < 255 { packets.append(current); current = []; if packets.count == 2 { break } }
            }
            audioStart = p.next
        }
        if !current.isEmpty || skipping { packets.append(current) }
        guard let id = packets.first else { return nil }
        var info = AudioInfo(), skip: Int64 = 0, prefix = 0
        if id.starts("vorbis", at: 1), id.first == 1, id.count >= 16 {
            info.codec = .vorbis
            info.channels = small(id.le(11, 1), 1...64); info.sampleRate = small(id.le(12, 4))
            prefix = 7
        } else if id.starts("OpusHead"), id.count >= 12 {
            info.codec = .opus
            info.channels = small(id.le(9, 1), 1...64); info.sampleRate = 48000
            skip = id.le(10, 2)
            info.encoderDelay = Int(skip)
            prefix = 8
        } else if id.first == 0x7F, id.starts("FLAC", at: 1), id.count >= 51 {
            info.codec = .flac
            _ = FLACReader.streamInfo(id.slice(17, 34), into: &info)
            prefix = 4
        } else { return nil }
        if packets.count > 1 {
            let m = ByteReader(MemorySource(packets[1]))
            VorbisComment.read(m, start: Int64(prefix), end: m.count, into: &info.tags)
        }
        guard info.codec != .flac || info.audioHash == nil else { return info }
        lastGranule: do {
            let tail = r.bytes(max(audioStart, r.count - (64 << 10)), 64 << 10)
            guard tail.count > 27 else { break lastGranule }
            for i in stride(from: tail.count - 27, through: 0, by: -1) where tail[i] == 0x4F && tail.starts("OggS", at: i) {
                let granule = tail.le(i + 6, 8)
                guard tail.le(i + 14, 4) == serial, granule < 1 << 40 else { continue }
                if granule > skip { info.frames = granule - skip }
                break
            }
        }
        info.audioHash = hash(r, audioStart, prefix: info.codec.rawValue)
        return info
    }

    /// Page headers carry sequence numbers and checksums that change when comments grow, so only page bodies are
    /// hashed: those in the first 48 KiB of audio pages and the last 32 KiB, plus the total length of audio pages.
    private static func hash<S>(_ r: ByteReader<S>, _ start: Int64, prefix: String) -> String? {
        guard start < r.count else { return nil }
        var md5 = MD5(), at = start, any = false
        md5.update((0..<8).map { UInt8(truncatingIfNeeded: (r.count - start) >> Int64(8 * $0)) })
        while at < start + (48 << 10), let p = page(r, at) {
            md5.update(r.bytes(p.body, Int(p.length))); any = true
            at = p.next
        }
        let tailStart = r.count - (32 << 10)
        if tailStart > at {
            let tail = r.bytes(tailStart, 32 << 10)
            if let i = tail.indices.first(where: { tail[$0] == 0x4F && tail.starts("OggS", at: $0) }) {
                at = tailStart + Int64(i)
                while let p = page(r, at) { md5.update(r.bytes(p.body, Int(p.length))); at = p.next }
            }
        }
        return any ? prefix + ":" + md5.finish() : nil
    }
}
