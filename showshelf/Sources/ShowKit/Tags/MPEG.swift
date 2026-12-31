/// MPEG audio (layer III) and raw AAC frames.
enum MPEGReader {
    struct Header {
        var version: Int, bitrate: Int, sampleRate: Int, channels: Int, size: Int
        /// Bytes from the frame's start to where a Xing header would sit.
        var sideEnd: Int
        var samples: Int { version == 1 ? 1152 : 576 }
        func matches(_ o: Header) -> Bool { version == o.version && sampleRate == o.sampleRate && channels == o.channels }
    }

    static func header(_ b: [UInt8], _ i: Int) -> Header? {
        guard i >= 0, i + 4 <= b.count, b[i] == 0xFF, b[i + 1] & 0xE0 == 0xE0 else { return nil }
        let v = b[i + 1] >> 3 & 3, layer = b[i + 1] >> 1 & 3
        let rate = Int(b[i + 2] >> 4), freq = Int(b[i + 2] >> 2 & 3)
        guard v != 1, layer == 1, rate > 0, rate < 15, freq < 3 else { return nil }
        let version = v == 3 ? 1 : v == 2 ? 2 : 3
        let kbps = version == 1 ? [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320][rate]
            : [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160][rate]
        let hz = [44100, 48000, 32000][freq] >> (version - 1)
        let mono = b[i + 3] >> 6 == 3
        let size = (version == 1 ? 144_000 : 72_000) * kbps / hz + Int(b[i + 2] >> 1 & 1)
        let side = version == 1 ? (mono ? 17 : 32) : (mono ? 9 : 17)
        return Header(version: version, bitrate: kbps, sampleRate: hz, channels: mono ? 1 : 2, size: size, sideEnd: 4 + side)
    }

    /// First frame in `b` followed by enough agreeing frames to rule out chance.
    private static func sync(_ b: [UInt8], from: Int = 0, chain: Int) -> (at: Int, header: Header)? {
        var i = from
        while i + 4 <= b.count {
            if b[i] == 0xFF, let h = header(b, i) {
                var next = i + h.size, good = 1
                while good < chain, let n = header(b, next), n.matches(h) { good += 1; next += n.size }
                if good >= chain || (good > 1 && next + 4 > b.count) || (from == 0 && i == 0 && next + 4 > b.count) { return (i, h) }
            }
            i += 1
        }
        return nil
    }

    static func read<S>(_ r: ByteReader<S>, from start: Int64, to end: Int64) -> AudioInfo? {
        // Padding after the tag can be long; step over zeros cheaply first.
        var from = start
        for _ in 0..<512 {
            let b = r.bytes(from, 16 << 10)
            guard !b.isEmpty else { return nil }
            if let i = b.firstIndex(where: { $0 != 0 }) { from += Int64(i); break }
            from += Int64(b.count)
        }
        let head = r.bytes(from, 64 << 10)
        guard let (offset, h) = sync(head, chain: 4) else { return adts(r, head, from: from, to: end) }
        let first = from + Int64(offset)
        guard first < end else { return nil }
        var info = AudioInfo()
        info.codec = .mp3
        info.sampleRate = h.sampleRate
        info.channels = h.channels
        let payload = end - first

        let xing = offset + h.sideEnd
        let hasXing = head.starts("Xing", at: xing) || head.starts("Info", at: xing), hasVBRI = head.starts("VBRI", at: offset + 36)
        // Tools add or rewrite the information frame without touching the music, so it stays out of the hash.
        info.audioHash = PayloadHash.sampled(r, start: first + (hasXing || hasVBRI ? Int64(h.size) : 0), end: end, prefix: "mp3")
        if hasXing {
            let flags = head.be(xing + 4, 4)
            var at = xing + 8, frames: Int64?, bytes: Int64?
            if flags & 1 != 0 { frames = head.be(at, 4); at += 4 }
            if flags & 2 != 0 { bytes = head.be(at, 4); at += 4 }
            if flags & 4 != 0 { at += 100 }
            if flags & 8 != 0 { at += 4 }
            if var frames, frames > 0, frames < 1 << 31 {
                if let bytes, bytes > 0, payload < bytes - bytes / 50 {
                    // Cut short: the header still describes the whole file.
                    info.frames = Int64(Double(frames) * Double(payload) / Double(bytes)) * Int64(h.samples)
                    return info
                }
                frames *= Int64(h.samples)
                let encoder = head.slice(at, 4)
                if encoder.count == 4, encoder.allSatisfy({ (0x20...0x7E).contains($0) }), at + 24 <= head.count {
                    let delay = Int64(head[at + 21]) << 4 | Int64(head[at + 22]) >> 4
                    let padding = Int64(head[at + 22] & 15) << 8 | Int64(head[at + 23])
                    if delay + padding > 0, delay + padding < frames {
                        info.encoderDelay = Int(delay)
                        info.encoderPadding = Int(padding)
                        frames -= delay + padding
                    }
                }
                info.frames = frames
                return info
            }
        }
        if hasVBRI {
            let frames = head.be(offset + 36 + 14, 4)
            if frames > 0, frames < 1 << 31 { info.frames = frames * Int64(h.samples); return info }
        }
        // No count stored. Exact for one constant bitrate; otherwise an estimate from the average of a few places.
        var size = 0.0, seen = 0.0, constant = true
        for part in 0..<4 {
            let b = part == 0 ? head.slice(offset, head.count) : r.bytes(first + payload / 4 * Int64(part), 32 << 10)
            guard let (s, _) = part == 0 ? (0, h) : sync(b, chain: 4) else { continue }
            var i = s
            while let n = header(b, i), n.matches(h) {
                if n.bitrate != h.bitrate { constant = false }
                size += Double((n.version == 1 ? 144_000 : 72_000) * n.bitrate) / Double(n.sampleRate)
                seen += 1
                i += n.size
            }
        }
        if seen > 0 {
            let average = constant ? Double((h.version == 1 ? 144_000 : 72_000) * h.bitrate) / Double(h.sampleRate) : size / seen
            info.frames = nearest(Double(payload) / average) * Int64(h.samples)
        }
        return info
    }

    private static func adts<S>(_ r: ByteReader<S>, _ b: [UInt8], from: Int64, to end: Int64) -> AudioInfo? {
        let rates = [96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000, 7350]
        func frame(_ i: Int) -> (rate: Int, channels: Int, size: Int)? {
            guard i + 7 <= b.count, b[i] == 0xFF, b[i + 1] & 0xF6 == 0xF0 else { return nil }
            let f = Int(b[i + 2] >> 2 & 15), size = Int(b[i + 3] & 3) << 11 | Int(b[i + 4]) << 3 | Int(b[i + 5] >> 5)
            guard f < rates.count, size > 7 else { return nil }
            return (rates[f], Int(b[i + 2] & 1) << 2 | Int(b[i + 3] >> 6), size)
        }
        for i in 0..<min(b.count, 4096) {
            guard let first = frame(i) else { continue }
            var at = i, frames = 0
            while let f = frame(at), f.rate == first.rate, f.channels == first.channels { frames += 1; at += f.size }
            guard frames >= 4 || (frames >= 2 && at >= b.count) else { continue }
            var info = AudioInfo()
            info.codec = .aac
            info.sampleRate = first.rate
            info.channels = first.channels == 7 ? 8 : first.channels == 0 ? nil : first.channels
            let start = from + Int64(i)
            info.frames = nearest(Double(end - start) / (Double(at - i) / Double(frames))) * 1024
            info.audioHash = PayloadHash.sampled(r, start: start, end: end, prefix: "aac")
            return info
        }
        return nil
    }
}
