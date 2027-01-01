import Foundation
import ShowKit

/// Turns every folder's sorted answer and the listener's corrections into one shelf. Pure, so it can run anywhere.
struct ShelfBuilder: Sendable {
    struct Source: Sendable { var folder: LibraryFolder; var shelf: FolderShelf; var isAvailable: Bool }
    /// One show before corrections, with what is needed to correct it.
    struct Base: Sendable {
        var folderID: UUID
        var show: SortedShow
        var tracks: [TrackKey]
        var addedAt: Date
        var formerIDs: Set<String>
        var isAvailable: Bool
        var isLookedUp = false
        var replaced: ReplacedFacts?
        /// The shows it was joined from, in order, because the answers showed them to be one. Empty for any other show.
        var parts: [String] = []

        func shelfShow(_ entry: ListenerEntry?) -> ShelfShow {
            let edit = entry.map { $0.edit(for: show, tracks: tracks) } ?? ShowEdit()
            return ShelfShow(folderID: folderID, show: edit.isEmpty ? show : edit.applied(to: show), isEdited: !edit.isEmpty,
                             addedAt: addedAt, isFavorite: entry?.isFavorite ?? false, isAvailable: isAvailable,
                             isConfirmed: edit.isConfirmed, isLookedUp: isLookedUp, replaced: replaced?.left(by: edit))
        }
    }

    var sources: [Source]
    var listener: [String: ListenerEntry]
    /// Replies of the online lookup. They fill in what the engine left open; the listener's corrections go on top.
    var lookups: LookupArchive?

    struct Shelf: Sendable {
        var bases: [String: Base] = [:]
        var shows: [ShelfShow] = []
        var loose: [LooseFile] = []
        /// With ids brought up to date. Entries that match nothing today are kept.
        var listener: [String: ListenerEntry] = [:]
        var search = ShowSearch()
    }

    func build(reusing oldSearch: ShowSearch = ShowSearch()) -> Shelf {
        var shelf = Shelf()
        let bases = mergedBases()
        for base in bases { shelf.bases[base.show.id] = base }
        shelf.listener = reattached(to: bases)
        shelf.shows = bases.map { $0.shelfShow(shelf.listener[$0.show.id]) }.sorted(by: Self.isBefore)
        shelf.loose = sources.flatMap { source in source.shelf.result.loose.map { LooseFile(folderID: source.folder.id, path: $0) } }
        shelf.search = oldSearch.updated(for: shelf.shows)
        return shelf
    }

    /// One folder's shows with their answers worked in. Two sides or discs that the answers show to be one become one,
    /// but what the listener has corrected stays as it is.
    private func filled(_ source: Source, _ answers: [LookupAnswer.Place: LookupAnswer]) -> [Base] {
        let shelf = source.shelf
        var bases: [Base] = [], requests: [LookupRequest] = [], own: [String: SortedShow] = [:], answered: Set<String> = [], settled: Set<String> = []
        var apart = Set(shelf.divided?.flatMap(\.parts) ?? [])
        for show in shelf.result.shows {
            let answer = show.isSorted || answers.isEmpty ? nil : answers[.init(folderID: source.folder.id, paths: Set(show.tracks.map(\.file)))]
            let filled = answer.flatMap { lookups?.fill(show, from: $0) } ?? show
            let former = Set(shelf.formerIDs[show.id] ?? [])
            bases.append(Base(folderID: source.folder.id, show: filled, tracks: shelf.tracks(of: filled), addedAt: shelf.addedAt[show.id] ?? .distantPast,
                              formerIDs: former, isAvailable: source.isAvailable, isLookedUp: answer?.isOld == false,
                              replaced: answer == nil ? nil : ReplacedFacts(before: show, after: filled)))
            own[show.id] = show
            if let answer { answered.insert(show.id); requests.append(answer.request) }
            if answer?.staysApart == true { apart.insert(show.id) }
            if former.union([show.id]).contains(where: { listener[$0]?.hasEdit == true }) { settled.insert(show.id) }
        }
        guard !answered.isEmpty else { return bases }
        let byID = Dictionary(bases.map { ($0.show.id, $0) }, uniquingKeysWith: { first, _ in first })
        let together = Lookup.gather(bases.map(\.show).filter { !settled.contains($0.id) }, answered: answered, divided: apart, requests: requests)
        return bases.filter { settled.contains($0.show.id) } + together.compactMap { found in
            let parts = found.from.compactMap { byID[$0] }
            guard var base = byID[found.show.id] ?? parts.first else { return nil }
            if byID[found.show.id] == nil {
                // A joined show has no question of its own to send: each part had its answer.
                base.isLookedUp = true
                base.parts = found.parts
                if var before = found.parts.first.flatMap({ own[$0] }) {
                    before.tracks = found.parts.flatMap { own[$0]?.tracks ?? [] }
                    for index in before.tracks.indices { before.tracks[index].number = index + 1 }
                    base.replaced = ReplacedFacts(before: before, after: found.show)
                }
            }
            base.show = found.show
            base.tracks = shelf.tracks(of: found.show)
            base.addedAt = parts.map(\.addedAt).min() ?? base.addedAt
            base.formerIDs = Set(parts.flatMap(\.formerIDs)).union(found.from).subtracting([found.show.id])
            return base
        }
    }

    /// The same recording in two folders is one show with a second copy, whichever drive is plugged in.
    private func mergedBases() -> [Base] {
        let answers = lookups?.answers ?? [:]
        var bases: [Base] = []
        var names: [UUID: String] = [:]
        var byID: [String: Int] = [:], bySound: [Set<String>: Int] = [:]
        for source in sources {
            names[source.folder.id] = source.folder.name
            for base in filled(source, answers) {
                let show = base.show, tracks = base.tracks
                let hashes = tracks.compactMap(\.hash)
                let sound: Set<String>? = !hashes.isEmpty && hashes.count == tracks.count ? Set(hashes) : nil
                guard let index = byID[show.id] ?? sound.flatMap({ bySound[$0] }) else {
                    byID[show.id] = bases.count
                    if let sound { bySound[sound] = bases.count }
                    bases.append(base)
                    continue
                }
                let first = bases[index]
                var (kept, other) = !first.isAvailable && base.isAvailable ? (base, first) : (first, base)
                let name = names[other.folderID] ?? ""
                func inside(_ path: String) -> String { path.isEmpty ? name : name + "/" + path }
                kept.show.duplicates += other.show.duplicates.filter { !kept.show.duplicates.contains($0) }
                kept.show.duplicates.append(DuplicateCopy(folder: inside(other.show.folders.first ?? ""), files: other.show.tracks.map { inside($0.file) },
                                                          match: .identicalAudio, reason: "The same audio is also in “\(name)”."))
                kept.addedAt = min(first.addedAt, base.addedAt)
                kept.formerIDs.formUnion(other.formerIDs)
                kept.formerIDs.insert(other.show.id)
                kept.formerIDs.remove(kept.show.id)
                byID[other.show.id] = index
                byID[kept.show.id] = index
                bases[index] = kept
            }
        }
        return bases
    }

    private func reattached(to bases: [Base]) -> [String: ListenerEntry] {
        var current: [String: Int] = [:], former: [String: Int] = [:]
        for (index, base) in bases.enumerated() {
            current[base.show.id] = index
            for id in base.formerIDs { former[id] = index }
        }
        var result = listener.filter { current[$0.key] != nil }
        let orphans = listener.filter { current[$0.key] == nil }.sorted { $0.key < $1.key }
        guard !orphans.isEmpty else { return result }
        let matcher = ShowMatcher(bases.filter { result[$0.show.id] == nil }.map { ($0.show.id, $0.folderID, $0.tracks) })
        for (id, entry) in orphans {
            let target = former[id].map { bases[$0].show.id } ?? matcher.best(for: entry.tracks, folderID: entry.folderID)
            if let target, result[target] == nil { result[target] = entry } else { result[id] = entry }
        }
        return result
    }

    static func isBefore(_ a: ShelfShow, _ b: ShelfShow) -> Bool {
        switch (a.show.band.value, b.show.band.value) {
        case (nil, _?): return false
        case (_?, nil): return true
        case (let x?, let y?) where x != y:
            let order = x.localizedStandardCompare(y)
            if order != .orderedSame { return order == .orderedAscending }
        default: break
        }
        switch (a.show.date.value, b.show.date.value) {
        case (nil, _?): return false
        case (_?, nil): return true
        case (let x?, let y?) where x != y: return x < y
        default: return a.id < b.id
        }
    }
}
