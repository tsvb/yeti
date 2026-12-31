import Foundation
import ShowKit

/// The phone's end of a conversation. The Mac may send a new list in the middle of anything; it is kept for later.
actor SyncLine {
    nonisolated let link: any SyncLink
    private var newest: SyncList?
    init(_ link: any SyncLink) { self.link = link }

    func takeList() -> SyncList? { defer { newest = nil }; return newest }

    /// Waits as long as it takes: there may be nothing to do for hours.
    func nextList() async throws -> SyncList {
        while true {
            if let list = takeList() { return list }
            switch try await link.receive() {
            case .list(let list): newest = list
            case .working: continue
            default: throw SyncProblem.nonsense
            }
        }
    }

    /// The answer to something we asked for.
    func answer() async throws -> SyncMessage {
        while true {
            switch try await link.receive(within: 60) {
            case .list(let list): newest = list
            case .working: continue
            case let message: return message
            }
        }
    }
}

/// Copies one show, picking up wherever an earlier attempt stopped.
struct SyncReceiver: Sendable {
    let folder: SyncFolder
    let line: SyncLine
    /// Checked between files: the listener may have changed their mind.
    let isWanted: @Sendable () async -> Bool
    /// Tests: pretend the disk refuses this show.
    var failsWriting: @Sendable (String) -> Bool = { _ in false }

    func copy(_ entry: SyncEntry, progress: @Sendable (Int64) -> Void) async throws -> CopiedShow {
        let detail = try await detail(entry)
        let (show, edit, names) = try answers(detail)
        try folder.reuse(detail)
        var done: Int64 = 0
        for (index, file) in detail.files.enumerated() {
            guard await isWanted() else { throw CancellationError() }
            let before = done
            try await fetch(file, index: UInt32(index), of: entry.id) { progress(before + $0) }
            done += file.size
            progress(done)
        }
        guard await isWanted() else { throw CancellationError() }
        return try folder.finish(detail, show: show, edit: edit, names: names)
    }

    /// Same files, new answer.
    func refresh(_ entry: SyncEntry, _ old: CopiedShow) async throws -> CopiedShow {
        let detail = try await detail(entry), (_, edit, _) = try answers(detail)
        // The files were named when they were copied; keep those names even if this version would choose others.
        var byHash = Dictionary(grouping: old.files, by: \.hashText).mapValues { $0.map(\.path) }
        var map: [String: String] = [:]
        for file in detail.files {
            guard var paths = byHash[file.hashText], !paths.isEmpty else { throw SyncProblem.nonsense }
            map[file.path] = paths.removeFirst()
            byHash[file.hashText] = paths
        }
        guard let show = try decode(detail).relocated(map) else { throw SyncProblem.nonsense }
        var record = old
        record.show = show; record.edit = edit; record.answerStamp = detail.entry.answerStamp
        try folder.refresh(record)
        return record
    }

    private func detail(_ entry: SyncEntry) async throws -> SyncDetail {
        try await line.link.send(.getShow(id: entry.id))
        switch try await line.answer() {
        case .show(let detail):
            guard detail.entry.id == entry.id else { throw SyncProblem.nonsense }
            try detail.check()
            return detail
        case .showUnavailable(entry.id, let reason): throw SyncProblem.show(reason)
        default: throw SyncProblem.nonsense
        }
    }

    private func decode(_ detail: SyncDetail) throws -> SortedShow {
        guard let show = try? JSONDecoder().decode(SortedShow.self, from: Data(detail.answer)), show.id == detail.entry.id else {
            throw SyncProblem.show("The Mac described this show in a way this version doesn't understand. Update the app on both.")
        }
        return show
    }

    private func answers(_ detail: SyncDetail) throws -> (SortedShow, ShowEdit?, [String]) {
        let names = SyncNames.localPaths(for: detail.files.map(\.path)), key = SyncNames.key(for: detail.entry.id)
        let map = Dictionary(uniqueKeysWithValues: zip(detail.files, names).map { ($0.path, "\(key)/\($1)") })
        guard let show = try decode(detail).relocated(map) else { throw SyncProblem.show("Some of its songs could not be found on the Mac.") }
        return (show, detail.edit.isEmpty ? nil : try? JSONDecoder().decode(ShowEdit.self, from: Data(detail.edit)), names)
    }

    private func fetch(_ file: SyncFile, index: UInt32, of id: String, progress: @Sendable (Int64) -> Void) async throws {
        // Twice: a resumed file may have been damaged by an earlier crash, and then starts over.
        for _ in 0..<2 {
            let held = folder.staging(id)
            guard case .fetch(let offset) = SyncPlanner.step(for: file, verified: held.verified, partial: held.partial) else { return }
            let part = try folder.part(file, of: id, from: offset)
            if part.size < file.size { try await line.link.send(.getFile(id: id, index: index, offset: part.size)) }
            while part.size < file.size {
                switch try await line.answer() {
                case .chunk(let at, let bytes):
                    guard at == part.size, !bytes.isEmpty, at + Int64(bytes.count) <= file.size else { throw SyncProblem.nonsense }
                    do {
                        if failsWriting(id) { throw CocoaError(.fileWriteOutOfSpace) }
                        try part.append(bytes)
                    } catch {
                        // The rest of this file is already on its way and would be taken for the answer to the next
                        // question. Hang up; the next visit starts clean and leaves this show alone.
                        line.link.close()
                        throw error
                    }
                    progress(part.size)
                case .fileUnavailable(id, index, let reason): throw SyncProblem.show(reason)
                default: throw SyncProblem.nonsense
                }
            }
            if try folder.accept(part, as: file, of: id) { return }
        }
        throw SyncProblem.show("A file arrived damaged twice. Check the drive it lives on.")
    }
}
