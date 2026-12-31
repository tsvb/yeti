/// A finished copy on the phone.
public struct SyncCopy: Sendable, Hashable {
    public var filesStamp: String
    public var answerStamp: String
    public var bytes: Int64
    public init(filesStamp: String, answerStamp: String, bytes: Int64) {
        self.filesStamp = filesStamp; self.answerStamp = answerStamp; self.bytes = bytes
    }
}

/// What to do about the Mac's list, decided on the phone.
public struct SyncPlan: Sendable, Equatable {
    public var remove: [String] = []
    /// Same files, new answer: nothing to copy but the details.
    public var refresh: [SyncEntry] = []
    public var copy: [SyncEntry] = []
    public var upToDate: [String] = []
    public var noRoom: [SyncEntry] = []
    /// Beyond the free allowance.
    public var locked: [SyncEntry] = []
    /// Still to come over the network for `copy`.
    public var bytes: Int64 = 0
    public init() {}
}

public enum SyncPlanner {
    /// Space always left alone, so the phone itself keeps working.
    public static let margin: Int64 = 1 << 30

    /// - Parameters:
    ///   - staged: bytes already held for shows whose copy was interrupted.
    ///   - removedHere: taken off on this phone, whether or not the Mac knows yet. Never copied back by an old list.
    ///   - allowed: asked once per show that would be copied, in order.
    public static func plan(_ list: SyncList, copies: [String: SyncCopy], staged: [String: Int64], removedHere: Set<String>,
                            free: Int64, margin: Int64 = margin, allowed: (String) -> Bool) -> SyncPlan {
        var plan = SyncPlan()
        var room = sum(free, -margin)
        let unwanted = Set(list.removals)
        for id in unwanted.sorted() {
            guard let copy = copies[id] else { continue }
            plan.remove.append(id)
            room = sum(room, max(0, copy.bytes))
        }
        var seen = Set<String>()
        for entry in list.entries where !entry.id.isEmpty && !unwanted.contains(entry.id) && !removedHere.contains(entry.id) {
            guard seen.insert(entry.id).inserted else { continue }
            if let copy = copies[entry.id], copy.filesStamp == entry.filesStamp {
                if copy.answerStamp == entry.answerStamp { plan.upToDate.append(entry.id) } else { plan.refresh.append(entry) }
                continue
            }
            guard allowed(entry.id) else { plan.locked.append(entry); continue }
            // The old copy of a changed show stays until the new one is complete, so it frees nothing here.
            let needed = max(0, sum(entry.bytes, -max(0, staged[entry.id] ?? 0)))
            // A show too big for what's left doesn't stop a smaller one after it.
            guard needed <= room else { plan.noRoom.append(entry); continue }
            room -= needed
            plan.copy.append(entry)
            plan.bytes = sum(plan.bytes, needed)
        }
        return plan
    }

    public enum FileStep: Sendable, Equatable {
        /// Already here and checked.
        case ready
        /// Ask the Mac for the rest, from this byte.
        case fetch(from: Int64)
    }

    /// - Parameters:
    ///   - verified: sizes of checked files held for this show, by hash.
    ///   - partial: sizes of half-copied files, by hash.
    public static func step(for file: SyncFile, verified: [String: Int64], partial: [String: Int64]) -> FileStep {
        if verified[file.hashText] == file.size { return .ready }
        let held = partial[file.hashText] ?? 0
        // A full-length partial was never checked; one byte too many means it is not this file. Start over on both.
        return .fetch(from: held > 0 && held < file.size ? held : 0)
    }

    private static func sum(_ a: Int64, _ b: Int64) -> Int64 {
        let (value, over) = a.addingReportingOverflow(b)
        return over ? (b > 0 ? .max : .min) : value
    }
}
