public enum SyncRefusal: UInt8, Sendable { case notPaired = 1, wrongVersion = 2 }

/// The whole conversation. The phone asks, the Mac answers, except that the Mac may send a fresh `list` at any time.
///
///     Mac:   challenge                 Phone: hello
///     Mac:   welcome (or refused)      Phone: inventory
///     Mac:   list                      Phone: getShow
///     Mac:   working… show             Phone: getFile (from an offset)
///     Mac:   chunk… until the file ends, and so on.
public enum SyncMessage: Sendable, Equatable {
    public static let version: UInt16 = 1

    case challenge(version: UInt16, macID: String, name: String, nonce: [UInt8])
    /// `proof` is an HMAC over the nonce, so the Mac knows WHICH paired phone this is.
    case hello(version: UInt16, deviceID: String, name: String, isPairing: Bool, proof: [UInt8])
    /// After pairing, a fresh key: the code that was on screen is then worthless. Empty otherwise.
    case welcome(key: [UInt8])
    case refused(SyncRefusal)
    /// What is on the phone, and what the listener removed there since the Mac last heard.
    case inventory(have: [String], removed: [String])
    case list(SyncList)
    case getShow(id: String)
    case show(SyncDetail)
    case showUnavailable(id: String, reason: String)
    case getFile(id: String, index: UInt32, offset: Int64)
    case chunk(offset: Int64, bytes: [UInt8])
    case fileUnavailable(id: String, index: UInt32, reason: String)
    /// Still reading files; don't give up.
    case working
}

/// Length (4 bytes, of the payload), kind (1 byte), payload.
public enum SyncFrame {
    public static let headerSize = 5

    /// Checks the claimed length BEFORE the caller reads or reserves anything.
    public static func header(_ bytes: [UInt8]) throws -> (kind: UInt8, length: Int) {
        var reader = WireReader(bytes)
        let length = Int(try reader.integer(UInt32.self))
        let kind: UInt8 = try reader.integer()
        try reader.finish()
        guard let limit = limit(kind) else { throw SyncError.unknownMessage(kind) }
        guard length <= limit else { throw SyncError.tooLarge }
        return (kind, length)
    }

    static func limit(_ kind: UInt8) -> Int? {
        switch kind {
        case 1...4: 2_048
        case 5, 6, 8: SyncLimit.frame
        case 7, 9, 10, 12: 2_048
        case 11: SyncLimit.chunk + 12
        case 13: 0
        default: nil
        }
    }

    public static func encode(_ message: SyncMessage) throws -> [UInt8] {
        var w = WireWriter()
        w.bytes = [0, 0, 0, 0, 0]
        let kind: UInt8
        switch message {
        case let .challenge(version, macID, name, nonce):
            kind = 1
            w.put(version); try w.put(macID, limit: SyncLimit.id); try w.put(name, limit: SyncLimit.name); try w.put(nonce, limit: 32)
        case let .hello(version, deviceID, name, isPairing, proof):
            kind = 2
            w.put(version); try w.put(deviceID, limit: SyncLimit.id); try w.put(name, limit: SyncLimit.name)
            w.put(isPairing); try w.put(proof, limit: 32)
        case let .welcome(key): kind = 3; try w.put(key, limit: 32)
        case let .refused(why): kind = 4; w.put(why.rawValue)
        case let .inventory(have, removed):
            kind = 5
            try w.put(have, each: SyncLimit.id, limit: SyncLimit.shows)
            try w.put(removed, each: SyncLimit.id, limit: SyncLimit.shows)
        case let .list(list):
            kind = 6
            guard list.entries.count <= SyncLimit.shows else { throw SyncError.tooLarge }
            w.put(UInt32(list.entries.count))
            for entry in list.entries { try w.put(entry) }
            try w.put(list.removals, each: SyncLimit.id, limit: SyncLimit.shows)
            try w.put(list.acknowledged, each: SyncLimit.id, limit: SyncLimit.shows)
        case let .getShow(id): kind = 7; try w.put(id, limit: SyncLimit.id)
        case let .show(detail):
            kind = 8
            try w.put(detail.entry)
            try w.put(detail.answer, limit: SyncLimit.answer)
            try w.put(detail.edit, limit: SyncLimit.edit)
            guard detail.files.count <= SyncLimit.filesPerShow else { throw SyncError.tooLarge }
            w.put(UInt32(detail.files.count))
            for file in detail.files {
                try w.put(file.path, limit: SyncLimit.path); try w.put(size: file.size); try w.put(file.hash, limit: 32)
            }
        case let .showUnavailable(id, reason): kind = 9; try w.put(id, limit: SyncLimit.id); try w.put(reason, limit: SyncLimit.reason)
        case let .getFile(id, index, offset): kind = 10; try w.put(id, limit: SyncLimit.id); w.put(index); try w.put(size: offset)
        case let .chunk(offset, bytes):
            kind = 11
            w.bytes.reserveCapacity(headerSize + 12 + bytes.count)
            try w.put(size: offset); try w.put(bytes, limit: SyncLimit.chunk)
        case let .fileUnavailable(id, index, reason):
            kind = 12
            try w.put(id, limit: SyncLimit.id); w.put(index); try w.put(reason, limit: SyncLimit.reason)
        case .working: kind = 13
        }
        let length = w.bytes.count - headerSize
        guard let limit = limit(kind), length <= limit else { throw SyncError.tooLarge }
        for i in 0..<4 { w.bytes[i] = UInt8(truncatingIfNeeded: length >> (24 - 8 * i)) }
        w.bytes[4] = kind
        return w.bytes
    }

    public static func decode(kind: UInt8, payload: [UInt8]) throws -> SyncMessage {
        guard let limit = limit(kind) else { throw SyncError.unknownMessage(kind) }
        guard payload.count <= limit else { throw SyncError.tooLarge }
        var r = WireReader(payload)
        let message: SyncMessage
        switch kind {
        case 1:
            message = .challenge(version: try r.integer(), macID: try r.text(limit: SyncLimit.id),
                                 name: try r.text(limit: SyncLimit.name), nonce: try r.blob(limit: 32))
        case 2:
            message = .hello(version: try r.integer(), deviceID: try r.text(limit: SyncLimit.id),
                             name: try r.text(limit: SyncLimit.name), isPairing: try r.bool(), proof: try r.blob(limit: 32))
        case 3: message = .welcome(key: try r.blob(limit: 32))
        case 4:
            guard let why = SyncRefusal(rawValue: try r.integer()) else { throw SyncError.badValue }
            message = .refused(why)
        case 5:
            message = .inventory(have: try r.texts(each: SyncLimit.id, limit: SyncLimit.shows),
                                 removed: try r.texts(each: SyncLimit.id, limit: SyncLimit.shows))
        case 6:
            message = .list(SyncList(entries: try r.list(limit: SyncLimit.shows, minimum: 24) { try $0.entry() },
                                     removals: try r.texts(each: SyncLimit.id, limit: SyncLimit.shows),
                                     acknowledged: try r.texts(each: SyncLimit.id, limit: SyncLimit.shows)))
        case 7: message = .getShow(id: try r.text(limit: SyncLimit.id))
        case 8:
            message = .show(SyncDetail(
                entry: try r.entry(), answer: try r.blob(limit: SyncLimit.answer), edit: try r.blob(limit: SyncLimit.edit),
                files: try r.list(limit: SyncLimit.filesPerShow, minimum: 16) {
                    SyncFile(path: try $0.text(limit: SyncLimit.path), size: try $0.size(), hash: try $0.blob(limit: 32))
                }))
        case 9: message = .showUnavailable(id: try r.text(limit: SyncLimit.id), reason: try r.text(limit: SyncLimit.reason))
        case 10: message = .getFile(id: try r.text(limit: SyncLimit.id), index: try r.integer(), offset: try r.size())
        case 11: message = .chunk(offset: try r.size(), bytes: try r.blob(limit: SyncLimit.chunk))
        case 12:
            message = .fileUnavailable(id: try r.text(limit: SyncLimit.id), index: try r.integer(), reason: try r.text(limit: SyncLimit.reason))
        case 13: message = .working
        default: throw SyncError.unknownMessage(kind)
        }
        try r.finish()
        return message
    }
}

extension String {
    /// Cut to fit a message field, on a character boundary.
    public func clipped(utf8 limit: Int) -> String {
        guard utf8.count > limit else { return self }
        var out = String.UnicodeScalarView(), used = 0
        for scalar in unicodeScalars {
            used += UTF8.width(scalar)
            if used > limit { break }
            out.append(scalar)
        }
        return String(out)
    }
}
