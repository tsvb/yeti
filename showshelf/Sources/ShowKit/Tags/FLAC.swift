enum FLACReader {
    static func read<S>(_ r: ByteReader<S>, at start: Int64) -> AudioInfo {
        var info = AudioInfo()
        info.codec = .flac
        var at = start + 4, blockCue: String?, hasMD5 = false
        for _ in 0..<1_000 {
            let h = r.bytes(at, 4)
            guard h.count == 4 else { break }
            let kind = h[0] & 0x7F, size = h.be(1, 3), body = at + 4
            guard kind != 127 else { break }
            switch kind {
            case 0:
                let b = r.bytes(body, 34)
                if b.count == 34, size >= 34 { hasMD5 = streamInfo(b, into: &info) }
            case 4: VorbisComment.read(r, start: body, end: min(body + size, r.count), into: &info.tags)
            case 5: blockCue = cueText(r, at: body, end: body + size, sampleRate: info.sampleRate ?? 44100)
            case 6: info.tags.hasPicture = true
            default: break
            }
            at = body + size
            if h[0] & 0x80 != 0 { break }
        }
        if info.tags.cueSheet == nil { info.tags.cueSheet = blockCue }
        if !hasMD5 {
            var ignored = RawTags()
            info.audioHash = PayloadHash.sampled(r, start: at, end: TrailingTags.read(r, start: at, into: &ignored), prefix: "flac")
        }
        return info
    }

    /// Returns whether the encoder stored an MD5. All zeros means it didn't.
    static func streamInfo(_ b: [UInt8], into info: inout AudioInfo) -> Bool {
        let packed = UInt64(truncatingIfNeeded: b.be(10, 4)) << 32 | UInt64(truncatingIfNeeded: b.be(14, 4))
        info.sampleRate = small(Int64(packed >> 44))
        info.channels = Int(packed >> 41 & 7) + 1
        info.bitDepth = Int(packed >> 36 & 31) + 1
        let frames = Int64(packed & 0xF_FFFF_FFFF)
        info.frames = frames > 0 ? frames : nil
        let md5 = b.slice(18, 16)
        guard md5.contains(where: { $0 != 0 }) else { return false }
        info.audioHash = hex(md5)
        return true
    }

    /// A cue sheet block written out as ordinary cue text, so there's one kind for the resolver to read.
    private static func cueText<S>(_ r: ByteReader<S>, at start: Int64, end: Int64, sampleRate: Int) -> String? {
        guard sampleRate > 0, let tracks = small(r.be(start + 395, 1), 1...255) else { return nil }
        var at = start + 396, out = "", count = 0
        for _ in 0..<tracks {
            let t = r.bytes(at, 36)
            guard t.count == 36, at + 36 <= end else { break }
            let offset = t.be(0, 8), number = Int(t[8]), points = Int(t[35])
            at += 36
            var lines = ""
            for _ in 0..<points {
                let p = r.bytes(at, 12)
                guard p.count == 12, at + 12 <= end else { break }
                let (sum, over) = offset.addingReportingOverflow(p.be(0, 8))
                if !over, sum <= Int64(sampleRate) * 360_000 {
                    lines += "    INDEX \(two(Int64(p[8]))) \(clock(sum, sampleRate))\n"
                }
                at += 12
            }
            if number >= 1, number <= 99, !lines.isEmpty { out += "  TRACK \(two(Int64(number))) AUDIO\n" + lines; count += 1 }
        }
        return count > 0 ? "FILE \"\" WAVE\n" + out : nil
    }
    private static func two(_ n: Int64) -> String { n < 10 ? "0\(n)" : "\(n)" }
    private static func clock(_ sample: Int64, _ rate: Int) -> String {
        let rate = Int64(rate), s = sample / rate
        return "\(two(s / 60)):\(two(s % 60)):\(two(sample % rate * 75 / rate))"
    }
}
