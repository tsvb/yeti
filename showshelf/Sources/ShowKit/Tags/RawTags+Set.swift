extension RawTags {
    static let longestValue = 1 << 20

    /// Files one tag under its field, whatever the container called it. The first value of a field wins except in
    /// one tag block's repeated keys, which the caller joins.
    mutating func set(_ key: String, _ value: String) {
        let key = TextDecoding.clean(key).uppercased(), value = TextDecoding.clean(value)
        guard !key.isEmpty, !value.isEmpty else { return }
        switch key {
        case "TITLE": if title == nil { title = value }
        case "ARTIST": if artist == nil { artist = value }
        case "ALBUMARTIST", "ALBUM ARTIST", "ALBUM_ARTIST": if albumArtist == nil { albumArtist = value }
        case "ALBUM": if album == nil { album = value }
        case "DATE", "YEAR":
            // "1977" in one field and "1977-05-08" in another: keep the fuller one.
            if let old = date, value.hasPrefix(old), value.count > old.count { date = value }
            else if date == nil { date = value } else if date != value, other[key] == nil { other[key] = value }
        case "VENUE", "CONCERTVENUE", "CONCERT VENUE": if venue == nil { venue = value }
        case "LOCATION": if location == nil { location = value }
        case "COMMENT", "COMMENTS": if comment == nil { comment = value }
        case "TRACKNUMBER", "TRACK", "TRACKNUM": number(key, value, \.track, \.trackTotal)
        case "DISCNUMBER", "DISC", "DISK", "DISKNUMBER": number(key, value, \.disc, \.discTotal)
        case "TRACKTOTAL", "TOTALTRACKS", "TRACK TOTAL": if trackTotal == nil { trackTotal = Self.digits(value) }
        case "DISCTOTAL", "TOTALDISCS": if discTotal == nil { discTotal = Self.digits(value) }
        case "CUESHEET": if cueSheet == nil { cueSheet = value }
        case "METADATA_BLOCK_PICTURE", "COVERART": hasPicture = true
        case let k where k.hasPrefix("COVER ART"): hasPicture = true
        default: if other[key] == nil { other[key] = value }
        }
    }

    /// "5" or "5/21". Anything else stays readable under its own key.
    private mutating func number(_ key: String, _ value: String, _ n: WritableKeyPath<RawTags, Int?>, _ total: WritableKeyPath<RawTags, Int?>) {
        let parts = value.split(separator: "/", omittingEmptySubsequences: false)
        guard let first = parts.first, let v = Self.digits(first) else {
            if other[key] == nil { other[key] = value }
            return
        }
        if self[keyPath: n] == nil, v > 0 { self[keyPath: n] = v }
        if self[keyPath: total] == nil, parts.count > 1, let t = Self.digits(parts[1]), t > 0 { self[keyPath: total] = t }
    }

    /// The whole text as a small number, or nil. "d1t05" is not a track number; the resolver sees it in `other`.
    static func digits(_ text: some StringProtocol) -> Int? {
        let t = TextDecoding.clean(String(text))
        guard !t.isEmpty, t.count <= 6, t.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(t)
    }

    /// Adds what `extra` knows and this one doesn't.
    mutating func merge(_ extra: RawTags) {
        title = title ?? extra.title; artist = artist ?? extra.artist; albumArtist = albumArtist ?? extra.albumArtist
        album = album ?? extra.album; venue = venue ?? extra.venue; location = location ?? extra.location
        comment = comment ?? extra.comment; track = track ?? extra.track; trackTotal = trackTotal ?? extra.trackTotal
        disc = disc ?? extra.disc; discTotal = discTotal ?? extra.discTotal; cueSheet = cueSheet ?? extra.cueSheet
        if let d = extra.date { set("DATE", d) }
        hasPicture = hasPicture || extra.hasPicture
        for (k, v) in extra.other where other[k] == nil { other[k] = v }
    }
}

/// Key/value pairs from one tag block, joining repeated keys in the order met.
struct TagPairs {
    private var order: [String] = []
    private var values: [String: [String]] = [:]
    mutating func add(_ key: String, _ value: String) {
        let k = TextDecoding.clean(key).uppercased(), v = TextDecoding.clean(value)
        guard !k.isEmpty, !v.isEmpty else { return }
        if values[k] == nil { order.append(k) }
        if values[k]?.contains(v) != true { values[k, default: []].append(v) }
    }
    func apply(to tags: inout RawTags) {
        for k in order {
            guard let v = values[k] else { continue }
            let isLong = k == "COMMENT" || k == "DESCRIPTION"
            let isSingle = ["TRACKNUMBER", "DISCNUMBER", "DATE", "YEAR", "CUESHEET", "TITLE", "ALBUM"].contains(k)
            tags.set(k, isSingle ? v[0] : v.joined(separator: isLong ? "\n" : "; "))
        }
    }
}

enum VorbisComment {
    /// Parses the block [start, end). Big values (pictures) are skipped without being read.
    static func read<S>(_ r: ByteReader<S>, start: Int64, end: Int64, into tags: inout RawTags) {
        guard let vendor = r.le(start, 4), let n = r.le(start + 4 + vendor, 4) else { return }
        var at = start + 8 + vendor
        var pairs = TagPairs()
        for _ in 0..<min(n, 10_000) {
            guard at + 4 <= end, let length = r.le(at, 4) else { break }
            at += 4
            guard length <= end - at else { break }
            let head = r.bytes(at, Int(min(length, 64)))
            if let eq = head.firstIndex(of: UInt8(ascii: "=")) {
                let key = String(decoding: head[..<eq], as: UTF8.self).uppercased()
                if key == "METADATA_BLOCK_PICTURE" || key == "COVERART" {
                    tags.hasPicture = true
                } else if length <= Int64(RawTags.longestValue) {
                    pairs.add(key, TextDecoding.eightBit(r.bytes(at + Int64(eq) + 1, Int(length) - eq - 1)))
                }
            }
            at += length
        }
        pairs.apply(to: &tags)
    }
}
