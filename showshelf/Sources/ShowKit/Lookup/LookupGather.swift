/// What the answers show when they are laid side by side: two sides of one show in two folders, or a second copy of a show.
extension Lookup {
    public struct Gathered: Sendable, Hashable {
        public var show: SortedShow
        /// Ids of the shows it was made from: one, its parts in order, or the show and its copies.
        public var from: [String]
        /// Ids of the sides or discs it was joined from, in order. Empty when nothing was joined.
        public var parts: [String] = []
    }

    /// `answered`: the shows that a reply was merged into. `divided`: those that must stay apart, because a reply cut them from one folder or the listener separated them.
    /// The order stays, and a joined show stands where its first part stood.
    public static func gather(_ shows: [SortedShow], answered: Set<String>, divided: Set<String> = []) -> [Gathered] {
        var all: [Gathered?] = shows.map { Gathered(show: $0, from: [$0.id]) }
        let isKnown = shows.map { s in s.band.certainty > .unsure && s.date.certainty > .unsure && s.date.value?.isComplete == true && !s.tracks.isEmpty }
        var nights: [String: [Int]] = [:]
        for (i, s) in shows.enumerated() where isKnown[i] { nights["\(s.date.value!.text) \(Gazetteer.bandKey(s.band.value ?? ""))", default: []].append(i) }
        var isCopy = Set<Int>()
        for (_, night) in nights.sorted(by: { $0.value[0] < $1.value[0] }) where night.count > 1 && night.contains(where: { answered.contains(shows[$0].id) }) {
            hideCopies(night, shows, answered, &all, &isCopy)
            let left = night.filter { !isCopy.contains($0) }
            for group in groups(left, { a, b in mayBeOne(shows[a], shows[b], answered, divided) }) where group.count > 1 {
                let order = group.count < 13 ? ShowParts.places(group.map { shows[$0].tracks.map(\.file) }) : nil
                let isOnePlace = group.allSatisfy { a in group.allSatisfy { b in !isElsewhere(shows[a].place, shows[b].place) } }
                if let order, isOnePlace, !group.contains(where: { all[$0]!.show.questions.contains { $0.topic == .duplicate } }) {
                    let parts = zip(order, group).sorted { $0.0 < $1.0 }.map(\.1)
                    all[group[0]] = Gathered(show: joined(parts.map { all[$0]!.show }), from: parts.flatMap { all[$0]!.from }, parts: parts.map { shows[$0].id })
                    for i in group.dropFirst() { all[i] = nil }
                } else if order != nil || isOnePlace {
                    // Parts of one show in two places: one of the two is misread, and nothing says which.
                    if order != nil, !isOnePlace {
                        let places = group.compactMap { all[$0]!.show.place.value }.map(written).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                        for i in group where all[i]!.show.place.certainty > .unsure {
                            all[i]!.show.place.certainty = .unsure
                            ask(Question(.venue, "Where was this show? Its parts seem to name different places.", choices: places), &all[i]!.show)
                        }
                    }
                    for i in group where !all[i]!.show.questions.contains(where: { $0.topic == .grouping || $0.topic == .duplicate }) {
                        ask(Question(.grouping, "Another recording beside this one has the same band and date. Are they parts of one show?"), &all[i]!.show)
                    }
                }
            }
        }
        // Who was another source of a show that is now part of a larger one
        let now = Dictionary(all.compactMap(\.self).flatMap { g in g.from.map { ($0, g.show.id) } }, uniquingKeysWith: { a, _ in a })
        return all.compactMap(\.self).map { g in
            var g = g, seen = Set([g.show.id])
            g.show.otherSources = g.show.otherSources.map { now[$0] ?? $0 }.filter { seen.insert($0).inserted }
            return g
        }
    }

    private static func groups(_ n: [Int], _ isOne: (Int, Int) -> Bool) -> [[Int]] {
        var out: [[Int]] = []
        for i in n { if let k = out.firstIndex(where: { $0.allSatisfy { isOne($0, i) } }) { out[k].append(i) } else { out.append([i]) } }
        return out
    }

    /// Side by side, not said to be two, and not the same songs twice.
    private static func mayBeOne(_ a: SortedShow, _ b: SortedShow, _ answered: Set<String>, _ divided: Set<String>) -> Bool {
        guard a.showOfDay == b.showOfDay, !divided.contains(a.id), !divided.contains(b.id), answered.contains(a.id) || answered.contains(b.id),
              // A part that still waits for its own answer must stay one that can be asked about.
              [a, b].allSatisfy({ $0.isSorted || answered.contains($0.id) }) else { return false }
        let x = a.tracks.map(\.file), y = b.tracks.map(\.file)
        guard ShowParts.areNeighbors(x, y) || ShowParts.places([x, y]) != nil else { return false }
        func titles(_ s: SortedShow) -> [String] { s.tracks.compactMap { $0.title.value.map(foldKey) }.filter { !$0.isEmpty } }
        let p = titles(a), q = titles(b), both = Set(p).intersection(q).count
        guard both * 3 < max(1, min(Set(p).count, Set(q).count)) else { return false }
        // Without names to compare, side B and another tape of side A look the same, unless they say which they are.
        return p.count * 2 > a.tracks.count && q.count * 2 > b.tracks.count || ShowParts.sayPart(x) && ShowParts.sayPart(y)
    }

    private static func isElsewhere(_ a: Finding<Place>, _ b: Finding<Place>) -> Bool {
        guard let x = a.value, let y = b.value else { return false }
        return differ(x, y)
    }

    private static func joined(_ parts: [SortedShow]) -> SortedShow {
        var s = parts[0], h = Hasher64()
        for id in parts.map(\.id).sorted() { h.add(id) }
        s.id = h.hex
        for p in parts.dropFirst() {
            if p.band.certainty > s.band.certainty { s.band = p.band }
            if p.date.certainty > s.date.certainty { s.date = p.date }
            if p.place.value != nil, s.place.value == nil || p.place.certainty > s.place.certainty { s.place = p.place }
            s.tracks += p.tracks
            s.order = min(s.order, p.order)
            if s.source.kind == .unknown { s.source = p.source }
            s.folders += p.folders.filter { !s.folders.contains($0) }
            s.textFile = s.textFile ?? p.textFile
            s.artwork = s.artwork ?? p.artwork
            s.duplicates += p.duplicates
            s.otherSources += p.otherSources.filter { !s.otherSources.contains($0) }
            s.questions += p.questions.filter { !s.questions.contains($0) }
        }
        for i in s.tracks.indices { s.tracks[i].number = i + 1 }
        for i in s.duplicates.indices where s.duplicates[i].match != .partialCopy {
            s.duplicates[i] = Duplicates.copy(s.duplicates[i].folder, s.duplicates[i].files, .partialCopy, of: Set(s.tracks.map(\.file)).count)
        }
        let isPlaced = s.place.certainty > .unsure
        s.questions.removeAll { $0.topic == .grouping || isPlaced && $0.topic == .venue }
        return s
    }

    /// The same lengths under the same band and date, by the rule the sorter uses. It couldn't see them while the date or the songs were open.
    private static func hideCopies(_ night: [Int], _ shows: [SortedShow], _ answered: Set<String>, _ all: inout [Gathered?], _ isCopy: inout Set<Int>) {
        func isLossless(_ s: SortedShow) -> Bool { s.tracks.allSatisfy { ["flac", "wav", "aif", "aiff", "shn", "ape", "wv"].contains(stem($0.file).1) } }
        func rank(_ i: Int) -> (Int, Int, Int) { (shows[i].tracks.count, isLossless(shows[i]) ? 1 : 0, -i) }
        let best = night.sorted { rank($0) > rank($1) }
        for (k, n) in best.enumerated().reversed() {
            guard let keep = best[..<k].first(where: { i in
                !isCopy.contains(i) && (answered.contains(shows[i].id) || answered.contains(shows[n].id)) && Duplicates.sameTape(shows[n], shows[i]) != nil
            }), let match = Duplicates.sameTape(shows[n], shows[keep]) else { continue }
            let mine = all[n]!, files = mine.show.tracks.map(\.file).reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } }
            var g = all[keep]!
            g.show.duplicates.append(Duplicates.copy(mine.show.folders.first ?? "", files, match, of: Set(g.show.tracks.map(\.file)).count))
            g.show.duplicates += mine.show.duplicates
            g.show.questions.removeAll { $0.topic == .duplicate }
            g.from += mine.from
            all[keep] = g; all[n] = nil
            isCopy.insert(n)
        }
    }
}
