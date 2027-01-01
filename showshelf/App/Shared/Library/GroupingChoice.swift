import Foundation
import ShowKit

/// What the listener decided about one joined or divided show. The parts are tied to the sound of their files, as corrections are,
/// so the choice survives renamed folders and new scans.
struct GroupingChoice: Codable, Hashable, Sendable {
    var folderID: UUID
    var parts: [[TrackKey]]
    /// One show of all the parts, or else one of each.
    var isOneShow: Bool
    /// Corrections and favorites as they were before, by show, and as they were handed on. Going back brings the first back if
    /// the second haven't changed.
    var before: [String: ListenerEntry]?
    var after: [String: ListenerEntry]?
    /// Set once a scan has followed this choice. The same recording in a second folder must not hand anything on again.
    var isFollowed = false

    /// The same choice in paths of this folder, or nil when it has nothing to say here.
    func paths(in folderID: UUID, _ files: FolderFiles) -> [[String]]? {
        var used = Set<String>()
        let found = parts.map { part in
            part.compactMap { key -> String? in
                let path = folderID == self.folderID && files.paths.contains(key.path) ? key.path
                    : key.hash.flatMap { files.byHash[$0]?.first { !used.contains($0) } }
                guard let path, used.insert(path).inserted else { return nil }
                return path
            }
        }.filter { !$0.isEmpty }
        return found.count > 1 ? found : nil
    }

    func overlaps(_ other: GroupingChoice) -> Bool {
        let mine = parts.joined()
        return other.parts.joined().contains { key in mine.contains { $0.soundsLike(key) || folderID == other.folderID && $0.sitsWith(key) } }
    }

    func moved(under prefix: String, folderID: UUID) -> GroupingChoice {
        var moved = self
        moved.folderID = folderID
        moved.parts = parts.map { $0.map { TrackKey(hash: $0.hash, path: prefix + "/" + $0.path, start: $0.start) } }
        moved.before = before?.mapValues { $0.moved(under: prefix, folderID: folderID) }
        moved.after = after?.mapValues { $0.moved(under: prefix, folderID: folderID) }
        return moved
    }
}

/// The audio files of one folder, by path and by sound
struct FolderFiles: Sendable {
    var paths: Set<String>
    var byHash: [String: [String]]

    init(_ hashes: [String: String], paths: some Sequence<String>) {
        self.paths = Set(paths)
        byHash = Dictionary(grouping: hashes.keys.sorted(), by: { hashes[$0]! })
    }
}

/// The choices that one scan followed, in the paths of its folder
struct FolderGrouping: Codable, Hashable, Sendable {
    var together: [[[String]]] = []
    var apart: [[[String]]] = []

    init() {}
    init(_ choices: [GroupingChoice], in folderID: UUID, _ files: FolderFiles) {
        for choice in choices {
            guard let parts = choice.paths(in: folderID, files) else { continue }
            if choice.isOneShow { together.append(parts) } else { apart.append(parts) }
        }
    }

    func holds(_ parts: [[String]], isOneShow: Bool) -> Bool { (isOneShow ? together : apart).contains(parts) }
}

extension FolderShelf {
    /// After a scan that followed a new choice: what the listener said about the old shows goes to the new ones with the same songs, and
    /// every new show answers to the old ones' ids.
    mutating func takeOver(from old: FolderShelf, folderID: UUID, choices: inout [GroupingChoice], listener: inout [String: ListenerEntry]) {
        let files = FolderFiles(hashes, paths: hashes.keys.sorted() + result.shows.flatMap { $0.tracks.map(\.file) })
        let now = Set(result.shows.map(\.id))
        for index in choices.indices {
            let choice = choices[index]
            guard let paths = choice.paths(in: folderID, files), old.grouping?.holds(paths, isOneShow: choice.isOneShow) != true else { continue }
            let keys = choice.parts.joined(), sounds = Set(keys.compactMap(\.hash)), places = Set(paths.joined())
            func isTouched(_ tracks: [TrackKey]) -> Bool { tracks.contains { places.contains($0.path) || $0.hash.map(sounds.contains) ?? false } }
            let olds = old.result.shows.filter { isTouched(old.tracks(of: $0)) }, news = result.shows.filter { isTouched(tracks(of: $0)) }
            let oldIDs = Set(olds.map(\.id)), newIDs = Set(news.map(\.id))
            guard oldIDs != newIDs, !olds.isEmpty, !news.isEmpty else { continue }

            let history = Set(olds.flatMap { [$0.id] + (old.formerIDs[$0.id] ?? []) }), added = olds.compactMap { old.addedAt[$0.id] }.min()
            for show in news {
                let former = history.union(formerIDs[show.id] ?? []).subtracting(now)
                formerIDs[show.id] = former.isEmpty ? nil : former.sorted()
                if let added { addedAt[show.id] = min(added, addedAt[show.id] ?? added) }
            }

            let said = listener.filter { oldIDs.contains($0.key) }
            if choice.isFollowed, said.isEmpty { continue }
            var handed: [String: ListenerEntry] = [:]
            if !choice.isFollowed, let before = choice.before, choice.after == said, before.keys.allSatisfy(newIDs.contains) {
                handed = before
            } else {
                for show in news {
                    let mine = tracks(of: show)
                    let sources = olds.filter { was in old.tracks(of: was).contains { track in mine.contains { $0.soundsLike(track) || $0.sitsWith(track) } } }
                    let shares = sources.compactMap { was in said[was.id]?.share(of: mine, in: show, from: was, folderID: folderID) }
                    handed[show.id] = ListenerEntry.merged(shares, areAll: shares.count == sources.count, isWhole: news.count == 1, tracks: mine)
                }
            }
            for id in oldIDs { listener[id] = nil }
            listener.merge(handed) { $1 }
            guard !choice.isFollowed else { continue }
            choices[index].before = said
            choices[index].after = handed
            choices[index].isFollowed = true
        }
    }
}

extension ListenerEntry {
    /// What of this was said about some of its tracks, which are a show of their own or part of a larger one now.
    func share(of tracks: [TrackKey], in show: SortedShow, from was: SortedShow, folderID: UUID) -> ListenerEntry? {
        func isHere(_ track: TrackKey) -> Bool { tracks.contains { $0.soundsLike(track) || $0.sitsWith(track) } }
        guard self.tracks.contains(where: isHere) else { return nil }
        // A correction was made to one reading. A part that plainly reads otherwise is another night or another band, and keeps its own.
        func fits<V>(_ now: Finding<V>, _ then: Finding<V>) -> Bool { now.value == nil || now.certainty == .unsure || now.value == then.value }
        var mine = self
        if !fits(show.band, was.band) { mine.band = nil; mine.unknown?.remove(.band) }
        if !fits(show.date, was.date) { mine.date = nil; mine.unknown?.remove(.date) }
        if !fits(show.place, was.place) { mine.place = nil; mine.unknown?.subtract([.place, .venue]) }
        if mine.unknown?.isEmpty == true { mine.unknown = nil }
        mine.titles = titles.filter { isHere($0.track) }
        mine.order = order.map { $0.filter(isHere) }.flatMap { $0.isEmpty ? nil : $0 }
        mine.tracks = tracks
        mine.folderID = folderID
        return mine
    }

    /// One entry from those of several parts. Where two corrections disagree neither counts: the whole is looked at anew.
    /// `areAll`: every part had one. `isWhole`: this is the show made of them all; a part cut off was never confirmed by itself.
    static func merged(_ shares: [ListenerEntry], areAll: Bool, isWhole: Bool, tracks: [TrackKey]) -> ListenerEntry? {
        guard let first = shares.first else { return nil }
        func agreed<V: Hashable>(_ value: (ListenerEntry) -> V?) -> V? { let all = Set(shares.compactMap(value)); return all.count == 1 ? all.first : nil }
        var one = ListenerEntry(folderID: first.folderID, tracks: tracks)
        one.isFavorite = shares.contains(where: \.isFavorite)
        one.band = agreed(\.band)
        one.date = agreed(\.date)
        one.place = agreed(\.place)
        one.titles = shares.flatMap(\.titles)
        if shares.contains(where: { $0.order != nil }) {
            // A part in an order of its own goes where its first track stands. The rest keep their places.
            var left = tracks
            one.order = tracks.flatMap { track -> [TrackKey] in
                guard left.contains(track) else { return [] }
                let own = shares.compactMap(\.order).first { $0.contains { $0.soundsLike(track) || $0.sitsWith(track) } }
                let next = own.map { TrackKey.positions(of: $0, in: left).compactMap { $0.map { left[$0] } } } ?? [track]
                left.removeAll(where: next.contains)
                return next
            }
        }
        one.isConfirmed = isWhole && areAll && shares.allSatisfy(\.isConfirmed)
        if areAll, var unknown = first.unknown {
            for share in shares.dropFirst() { unknown.formIntersection(share.unknown ?? []) }
            one.unknown = unknown.isEmpty ? nil : unknown
        }
        return one.hasEdit || one.isFavorite ? one : nil
    }
}
