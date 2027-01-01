import Foundation
import ShowKit

/// One reply and the question it answers, kept so that nothing has to be asked twice.
struct LookupAnswer: Codable, Hashable, Sendable {
    var id = UUID()
    var folderID: UUID
    var request: LookupRequest
    var reply: LookupReply
    /// The files have changed since. The answer still stands, but a show that is still open may be asked about again.
    var isOld = false
    /// The listener put a divided folder back together: whatever the reply says, it is one show. nil in answers kept before this existed.
    var isOneShow: Bool?
    /// The listener separated a show that was joined from this one and others: it is never joined again. nil likewise.
    var staysApart: Bool?

    var place: Place { Place(folderID: folderID, paths: Set(request.files.map(\.path))) }
    /// The recording it belongs to.
    struct Place: Hashable, Sendable { var folderID: UUID; var paths: Set<String> }

    /// When its folder becomes part of a larger one.
    func moved(under prefix: String, folderID: UUID) -> LookupAnswer {
        func move(_ path: String) -> String { path.isEmpty ? prefix : prefix + "/" + path }
        var moved = self
        moved.folderID = folderID
        moved.request.folders = request.folders.map(move)
        moved.request.nearby = request.nearby.map(move)
        for index in request.files.indices { moved.request.files[index].path = move(request.files[index].path) }
        for index in request.notes.indices { moved.request.notes[index].path = move(request.notes[index].path) }
        return moved
    }
}

/// The replies on disk, one small file each. Exists only in an app that offers the lookup.
final class LookupArchive: @unchecked Sendable {
    private let files: LibraryFiles
    private let lock = NSLock()
    private var held: [LookupAnswer.Place: LookupAnswer]?
    private var filled: [UUID: (show: SortedShow, answer: LookupAnswer, result: SortedShow)] = [:]

    init(directory: URL = LibraryFiles.standardDirectory.appendingPathComponent("Lookups", isDirectory: true)) { files = LibraryFiles(directory: directory) }

    private func name(_ answer: LookupAnswer) -> String { "answer-\(answer.id.uuidString)" }

    private func load() -> [LookupAnswer.Place: LookupAnswer] {
        if let held { return held }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: files.directory.path)) ?? []
        var answers: [LookupAnswer.Place: LookupAnswer] = [:]
        for name in names.sorted() where name.hasPrefix("answer-") && name.hasSuffix(".json") && !name.contains(".unreadable") {
            if let answer = files.load(LookupAnswer.self, String(name.dropLast(5))) { answers[answer.place] = answer }
        }
        held = answers
        return answers
    }

    var answers: [LookupAnswer.Place: LookupAnswer] { lock.withLock { load() } }

    /// The show with the reply worked in. Checking the quotes takes a few milliseconds a show, so each result is remembered.
    func fill(_ show: SortedShow, from answer: LookupAnswer) -> SortedShow {
        if let known = lock.withLock({ filled[answer.id] }), known.show == show, known.answer == answer { return known.result }
        var reply = answer.reply
        if answer.isOneShow == true, reply.contains == .severalShows { reply.contains = .oneShow; reply.shows = nil }
        var result = Lookup.merge(reply, into: show, request: answer.request)
        // Whether it belongs to its neighbor has been answered.
        if answer.staysApart == true { result.questions.removeAll { $0.topic == .grouping } }
        lock.withLock { filled[answer.id] = (show, answer, result) }
        return result
    }

    /// Usable at once even when the disk refuses it; the error says it would not survive a relaunch.
    func keep(_ answer: LookupAnswer) throws {
        try lock.withLock {
            var answer = answer, answers = load()
            if let known = answers[answer.place] { answer.id = known.id; answer.isOneShow = answer.isOneShow ?? known.isOneShow; answer.staysApart = answer.staysApart ?? known.staysApart }
            answers[answer.place] = answer
            held = answers
            try files.save(answer, name(answer))
        }
    }

    func forget(folderID: UUID) {
        lock.withLock {
            var answers = load()
            for (place, answer) in answers where place.folderID == folderID { files.remove(name(answer)); answers[place] = nil; filled[answer.id] = nil }
            held = answers
        }
    }

    func move(from old: UUID, under prefix: String, to new: UUID) {
        let moving = answers.values.filter { $0.folderID == old }
        forget(folderID: old)
        for answer in moving { try? keep(answer.moved(under: prefix, folderID: new)) }
    }
}
