enum WavPackReader {
    static func read<S>(_ r: ByteReader<S>, at start: Int64) -> AudioInfo? {
        let h = r.bytes(start, 32)
        guard h.count == 32 else { return nil }
        var info = AudioInfo()
        info.codec = .wavpack
        let flags = h.le(24, 4)
        let rates = [6000, 8000, 9600, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000, 64000, 88200, 96000, 192000]
        let index = Int(flags >> 23 & 15)
        if index < rates.count { info.sampleRate = rates[index] }
        // More than two channels spread over several blocks; only the common case is certain.
        if flags & 0x1000 != 0 { info.channels = flags & 4 != 0 ? 1 : 2 }
        info.bitDepth = small((flags & 3 + 1) * 8 - (flags >> 13 & 31), 1...32)
        let low = h.le(12, 4)
        if low != 0xFFFF_FFFF { let n = low + Int64(h[11]) << 32; info.frames = n > 0 ? n : nil }
        if flags & 0x8000_0000 != 0 { info.codec = .dsd; info.bitDepth = 1; info.frames = info.frames.map { $0 * 8 }; info.sampleRate = nil }
        let end = TrailingTags.read(r, start: start, into: &info.tags)
        info.audioHash = PayloadHash.sampled(r, start: start, end: end, prefix: "wavpack")
        return info
    }
}

enum MonkeyReader {
    static func read<S>(_ r: ByteReader<S>, at start: Int64) -> AudioInfo? {
        let b = r.bytes(start, 128)
        guard b.count >= 32 else { return nil }
        var info = AudioInfo()
        info.codec = .ape
        let version = b.le(4, 2)
        var perFrame: Int64 = 0, last: Int64 = 0, total: Int64 = 0
        if version >= 3980 {
            let h = Int(min(b.le(8, 4), 4096))
            if h + 24 <= b.count {
                perFrame = b.le(h + 4, 4); last = b.le(h + 8, 4); total = b.le(h + 12, 4)
                info.bitDepth = small(b.le(h + 16, 2), 8...32); info.channels = small(b.le(h + 18, 2), 1...64); info.sampleRate = small(b.le(h + 20, 4))
            }
        } else {
            let level = b.le(6, 2), flags = b.le(8, 2)
            info.channels = small(b.le(10, 2), 1...64); info.sampleRate = small(b.le(12, 4))
            info.bitDepth = flags & 1 != 0 ? 8 : flags & 8 != 0 ? 24 : 16
            total = b.le(24, 4); last = b.le(28, 4)
            perFrame = version >= 3950 ? 73728 * 4 : version >= 3900 || (version >= 3800 && level == 4000) ? 73728 : 9216
        }
        if total > 0, perFrame < 1 << 24, last <= perFrame { info.frames = (total - 1) * perFrame + last }
        let end = TrailingTags.read(r, start: start, into: &info.tags)
        info.audioHash = PayloadHash.sampled(r, start: start, end: end, prefix: "ape")
        return info
    }
}

enum DSDReader {
    static func dsf<S>(_ r: ByteReader<S>) -> AudioInfo? {
        let h = r.bytes(0, 92)
        guard h.count == 92, h.starts("fmt ", at: 28) else { return nil }
        var info = AudioInfo()
        info.codec = .dsd
        info.bitDepth = 1
        info.channels = small(h.le(52, 4), 1...64); info.sampleRate = small(h.le(56, 4))
        let frames = h.le(64, 8)
        info.frames = frames > 0 && frames < 1 << 48 ? frames : nil
        let tag = h.le(20, 8), size = h.le(84, 8)
        if tag > 0 { ID3.readV2(r, at: tag, into: &info.tags) }
        if h.starts("data", at: 80), size > 12 { info.audioHash = PayloadHash.sampled(r, start: 92, end: 92 + min(size - 12, r.count), prefix: "dsd") }
        return info
    }

    static func dff<S>(_ r: ByteReader<S>) -> AudioInfo {
        var info = AudioInfo(), length: Int64 = 0
        info.codec = .dsd
        info.bitDepth = 1
        func chunks(_ start: Int64, _ end: Int64, _ visit: ([UInt8], Int64, Int64) -> Void) {
            var at = start
            for _ in 0..<200 {
                let h = r.bytes(at, 12)
                guard h.count == 12, at + 12 <= end else { return }
                let size = h.be(4, 8), body = at + 12
                visit(h, body, size)
                guard size <= end - body else { return }
                at = body + size + (size & 1)
            }
        }
        chunks(16, r.count) { h, body, size in
            if h.starts("PROP") {
                chunks(body + 4, min(r.count, body + min(size, r.count))) { p, b, _ in
                    if p.starts("FS  ") { info.sampleRate = small(r.be(b, 4)) }
                    if p.starts("CHNL") { info.channels = small(r.be(b, 2), 1...64) }
                }
            }
            if h.starts("DSD ") {
                length = min(size, r.count - body)
                info.audioHash = PayloadHash.sampled(r, start: body, end: body + length, prefix: "dsd")
            }
            if h.starts("ID3 ") { ID3.readV2(r, at: body, into: &info.tags) }
        }
        if let ch = info.channels, length > 0 { info.frames = length / Int64(ch) * 8 }
        return info
    }
}
