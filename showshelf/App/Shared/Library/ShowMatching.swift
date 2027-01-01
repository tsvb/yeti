import Foundation
import ShowKit

/// Recognizes a track across rescans: by its sound first, by its place in the folder second.
struct TrackKey: Codable, Hashable, Sendable {
    var hash: String?
    var path: String
    /// For a song inside a longer file.
    var start: Double?

    private func startsLike(_ other: TrackKey) -> Bool { abs((start ?? 0) - (other.start ?? 0)) < 1 }
    func soundsLike(_ other: TrackKey) -> Bool { hash != nil && hash == other.hash && startsLike(other) }
    func sitsWith(_ other: TrackKey) -> Bool { path == other.path && startsLike(other) }

    /// For each old track, the position of the same track now. Each new track is used once.
    static func positions(of old: [TrackKey], in new: [TrackKey]) -> [Int?] {
        var found = [Int?](repeating: nil, count: old.count)
        var free = Set(new.indices)
        func pass(_ matches: (TrackKey, TrackKey) -> Bool) {
            for i in old.indices where found[i] == nil {
                if let j = new.indices.first(where: { free.contains($0) && matches(old[i], new[$0]) }) { found[i] = j; free.remove(j) }
            }
        }
        // Both first, so repeated identical files (blank filler tracks) keep their places.
        pass { $0.soundsLike($1) && $0.sitsWith($1) }
        pass { $0.soundsLike($1) }
        pass { $0.sitsWith($1) }
        return found
    }
}

/// Finds the show that shares the most tracks with a given one, among many, without comparing every pair.
struct ShowMatcher<ID: Sendable>: Sendable {
    private var shows: [(id: ID, count: Int)] = []
    private var byHash: [String: Set<Int>] = [:]
    private var byPath: [String: Set<Int>] = [:]

    init(_ shows: [(id: ID, folderID: UUID, tracks: [TrackKey])]) {
        for (index, show) in shows.enumerated() {
            self.shows.append((show.id, show.tracks.count))
            for track in show.tracks {
                if let hash = track.hash { byHash[hash, default: []].insert(index) }
                byPath[Self.place(show.folderID, track.path), default: []].insert(index)
            }
        }
    }

    // The same relative path in two different folders ("CD1/01.flac") means nothing.
    private static func place(_ folder: UUID, _ path: String) -> String { folder.uuidString + "/" + path }

    /// nil unless at least half of the smaller show matches.
    func best(for tracks: [TrackKey], folderID: UUID) -> ID? {
        var score: [Int: Int] = [:]
        for track in tracks {
            var hits = byPath[Self.place(folderID, track.path)] ?? []
            if let hash = track.hash, let same = byHash[hash] { hits.formUnion(same) }
            for hit in hits { score[hit, default: 0] += 1 }
        }
        let best = score.filter { $0.value * 2 >= min(shows[$0.key].count, tracks.count) }
            .max { ($0.value, $1.key) < ($1.value, $0.key) }
        return best.map { shows[$0.key].id }
    }
}

/// Everything the listener has told us about one show. Titles and order are tied to the tracks themselves,
/// not to track numbers, so they survive files being added, removed or renumbered.
struct ListenerEntry: Codable, Hashable, Sendable {
    struct Title: Codable, Hashable, Sendable { var track: TrackKey; var text: String }
    var folderID: UUID
    /// The show's tracks when this was last saved, for finding it again.
    var tracks: [TrackKey]
    var isFavorite = false
    var band: String?, date: ShowDate?, place: Place?
    var titles: [Title] = []
    var order: [TrackKey]?
    var isConfirmed = false
    var unknown: Set<ShowEdit.Field>?

    var hasEdit: Bool { unknown != nil || band != nil || date != nil || place != nil || !titles.isEmpty || order != nil || isConfirmed }

    /// The same corrections in terms of the show's current track numbers.
    func edit(for show: SortedShow, tracks now: [TrackKey]) -> ShowEdit {
        var edit = ShowEdit(band: band, date: date, place: place, isConfirmed: isConfirmed, unknown: unknown)
        for (title, position) in zip(titles, TrackKey.positions(of: titles.map(\.track), in: now)) {
            if let position { edit.titles[show.tracks[position].number] = title.text }
        }
        if let order {
            let numbers = TrackKey.positions(of: order, in: now).compactMap { $0.map { show.tracks[$0].number } }
            // Songs added since go last, so the order always names every track.
            if !numbers.isEmpty { edit.order = numbers + show.tracks.map(\.number).filter { !numbers.contains($0) } }
        }
        return edit
    }

    /// Replaces the corrections. Titles for tracks that are missing right now are kept, in case they come back.
    mutating func set(_ edit: ShowEdit, for show: SortedShow, tracks now: [TrackKey], folderID: UUID) {
        let missing = zip(titles, TrackKey.positions(of: titles.map(\.track), in: now)).filter { $0.1 == nil }.map(\.0)
        var position: [Int: Int] = [:]
        for (index, track) in show.tracks.enumerated() where position[track.number] == nil { position[track.number] = index }
        band = edit.band; date = edit.date; place = edit.place; isConfirmed = edit.isConfirmed; unknown = edit.unknown
        titles = edit.titles.sorted { $0.key < $1.key }.compactMap { number, text in
            position[number].map { Title(track: now[$0], text: text) }
        } + missing
        order = edit.order.map { $0.compactMap { position[$0].map { now[$0] } } }
        tracks = now
        self.folderID = folderID
    }

    /// What it says about one part of a show that is being separated. nil when that is nothing.
    func share(of part: [TrackKey], folderID: UUID) -> ListenerEntry? {
        func isHere(_ track: TrackKey) -> Bool { part.contains { $0.soundsLike(track) || $0.sitsWith(track) } }
        // Kept from before the parts were joined: it is about the one it was made for.
        guard tracks.contains(where: isHere) else { return nil }
        var mine = self
        mine.titles = titles.filter { isHere($0.track) }
        mine.order = order.map { $0.filter(isHere) }.flatMap { $0.isEmpty ? nil : $0 }
        mine.tracks = part
        mine.folderID = folderID
        return mine.hasEdit || mine.isFavorite ? mine : nil
    }

    /// When the folder these tracks were in becomes part of a larger one.
    func moved(under prefix: String, folderID: UUID) -> ListenerEntry {
        func move(_ key: TrackKey) -> TrackKey { TrackKey(hash: key.hash, path: prefix + "/" + key.path, start: key.start) }
        var moved = self
        moved.folderID = folderID
        moved.tracks = tracks.map(move)
        moved.titles = titles.map { Title(track: move($0.track), text: $0.text) }
        moved.order = order?.map(move)
        return moved
    }

    mutating func clearEdit() {
        band = nil; date = nil; place = nil; titles = []; order = nil; isConfirmed = false; unknown = nil
    }
}

extension ShowEdit {
    static let evidence = "your correction"

    /// A corrected field is a fact, and any question about it is answered.
    func applied(to original: SortedShow) -> SortedShow {
        var show = original
        func drop(_ topic: Question.Topic) { show.questions.removeAll { $0.topic == topic } }
        if let band { show.band = Finding(band, .sure, evidence: [Self.evidence]); drop(.band) }
        if let date { show.date = Finding(date, .sure, evidence: [Self.evidence]); drop(.date) }
        if let place { show.place = Finding(place, .sure, evidence: [Self.evidence]); drop(.venue) }
        if let unknown {
            if unknown.contains(.band) { show.band = Self.nobodyKnows(); drop(.band) }
            if unknown.contains(.date) { show.date = Self.nobodyKnows(); drop(.date) }
            if !unknown.isDisjoint(with: [.place, .venue]) {
                var rest = unknown.contains(.place) ? Place() : show.place.value ?? Place()
                rest.venue = nil
                show.place = rest == Place() ? Self.nobodyKnows() : Finding(rest, .sure, evidence: [Self.evidence])
                drop(.venue)
            }
        }
        if !titles.isEmpty {
            for index in show.tracks.indices {
                if let title = titles[show.tracks[index].number] {
                    show.tracks[index].title = Finding(title, .sure, evidence: [Self.evidence])
                }
            }
            if show.tracks.allSatisfy({ $0.title.certainty > .unsure }) { drop(.songs) }
        }
        if let order {
            var left = show.tracks
            var sorted: [SortedTrack] = []
            for number in order {
                if let index = left.firstIndex(where: { $0.number == number }) { sorted.append(left.remove(at: index)) }
            }
            show.tracks = sorted + left
            for index in show.tracks.indices { show.tracks[index].number = index + 1 }
            show.order = .sure
            drop(.order)
        }
        if isConfirmed {
            func sure<V>(_ finding: Finding<V>) -> Finding<V> { finding.certainty == .sure ? finding : Finding(finding.value, .sure, evidence: finding.evidence) }
            show.band = sure(show.band); show.date = sure(show.date); show.place = sure(show.place)
            for index in show.tracks.indices { show.tracks[index].title = sure(show.tracks[index].title) }
            show.order = .sure
            show.questions = []
        }
        return show
    }

    /// An empty finding counts as an open question. This one is a person's answer, so it is as sure as any other.
    private static func nobodyKnows<V>() -> Finding<V> {
        var finding = Finding<V>(nil, .unsure, evidence: [evidence])
        finding.certainty = .sure
        return finding
    }
}
