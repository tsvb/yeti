/// Finds second copies of one recording, and other tapers' recordings of one night.
enum Duplicates {
    static func settle(_ drafts: [Draft], loose: [String]) -> SortResult {
        var gone = Set<Int>()
        // Files with identical audio, whatever they are called
        var owners: [String: [Int]] = [:]
        for (n, d) in drafts.enumerated() { for h in Set(d.hashes.compactMap { $0 }) { owners[h, default: []].append(n) } }
        func quality(_ n: Int) -> (Int, Int, Int, Int) {
            let s = drafts[n].show!, known = (s.band.certainty.rawValue + s.date.certainty.rawValue + s.place.certainty.rawValue) * 2 + (s.textFile == nil ? 0 : 1) - s.questions.count
            return (drafts[n].unit.files.count, drafts[n].unit.files.first?.info.codec.isLossless == true ? 1 : 0, known, -drafts[n].unit.files[0].index)
        }
        let ranked = drafts.indices.sorted { quality($0) > quality($1) }
        var place = [Int](repeating: 0, count: drafts.count)
        for (k, n) in ranked.enumerated() { place[n] = k }
        for n in ranked.reversed() {
            let mine = drafts[n].hashes
            guard !mine.contains(where: { $0 == nil }), let first = mine.first??.description else { continue }
            guard let keep = owners[first]?.filter({ $0 != n && !gone.contains($0) && place[$0] < place[n] }).min(by: { place[$0] < place[$1] }) else { continue }
            let theirs = Set(drafts[keep].hashes.compactMap { $0 })
            guard mine.allSatisfy({ theirs.contains($0!) }) else { continue }
            record(drafts[n], in: drafts[keep], mine.count == drafts[keep].hashes.count ? .identicalAudio : .partialCopy)
            gone.insert(n)
        }
        // The same tape in another format: same night, same lengths
        var nights: [String: [Int]] = [:]
        for n in ranked where !gone.contains(n) { if let d = drafts[n].show.date.value, d.isComplete { nights[d.text, default: []].append(n) } }
        // A copy that only knows its year or its band meets every show it could be.
        for n in ranked where !gone.contains(n) {
            let s = drafts[n].show!
            guard s.date.value?.isComplete != true, let b = s.band.value else { continue }
            var tried = 0
            for keep in ranked where keep != n && !gone.contains(keep) && tried < 200 {
                let k = drafts[keep].show!
                guard let d = k.date.value, d.isComplete, s.date.value.map({ $0.year == d.year && ($0.month == nil || $0.month == d.month) }) ?? true, k.band.value.map({ Facts.related($0, b) }) ?? false else { continue }
                tried += 1
                if let m = sameTape(drafts[n], drafts[keep]) { record(drafts[n], in: drafts[keep], m); gone.insert(n); break }
            }
        }
        for (_, list) in nights where list.count > 1 {
            for (i, n) in list.enumerated().reversed() {
                for keep in list[..<min(i, 40)] where !gone.contains(keep) {
                    if let m = sameTape(drafts[n], drafts[keep]) { record(drafts[n], in: drafts[keep], m); gone.insert(n); break }
                }
            }
            let left = list.filter { !gone.contains($0) }
            for a in left { for b in left.prefix(60) where a != b {
                let x = drafts[a].show!, y = drafts[b].show!
                if let p = x.band.value, let q = y.band.value, Facts.related(p, q), x.showOfDay == nil || y.showOfDay == nil || x.showOfDay == y.showOfDay { drafts[a].show.otherSources.append(y.id) }
            } }
        }
        var result = SortResult(loose: loose), ids = Set<String>()
        for (n, d) in drafts.enumerated() where !gone.contains(n) {
            var s = d.show!
            while !ids.insert(s.id).inserted { s.id += "b" }
            result.shows.append(s)
        }
        return result
    }

    private static func record(_ d: Draft, in keep: Draft, _ match: DuplicateCopy.Match) {
        let where_ = d.unit.dirs.first ?? d.unit.folder
        let reason = switch match {
        case .identicalAudio: "Every file holds exactly the same audio."
        case .sameRecordingOtherFormat: "The same recording in another format: every song is the same length."
        case .partialCopy: "\(d.unit.files.count) of the \(keep.unit.files.count) files in the fuller copy."
        }
        keep.show.duplicates.append(DuplicateCopy(folder: where_, files: d.unit.files.map(\.path), match: match, reason: reason))
        keep.show.duplicates += d.show.duplicates
        lend(d, to: keep)
    }

    /// The copy left out may be the one with the better notes.
    private static func lend(_ d: Draft, to keep: Draft) {
        let from = d.show!
        func settle(_ t: Question.Topic) { keep.show.questions.removeAll { $0.topic == t } }
        if keep.show.band.certainty == .unsure, from.band.certainty > .unsure { keep.show.band = from.band; settle(.band) }
        if keep.show.date.certainty == .unsure, from.date.certainty > .unsure { keep.show.date = from.date; settle(.date) }
        if keep.show.place.certainty == .unsure, from.place.certainty > .unsure { keep.show.place = from.place; settle(.venue) }
        if keep.show.tracks.count == from.tracks.count, keep.show.tracks.contains(where: { $0.title.certainty == .unsure }), !from.tracks.contains(where: { $0.title.certainty == .unsure }) {
            for i in keep.show.tracks.indices { keep.show.tracks[i].title = from.tracks[i].title }
            settle(.songs)
        }
    }

    private static func sameTape(_ a: Draft, _ b: Draft) -> DuplicateCopy.Match? {
        if let p = a.show.band.value, let q = b.show.band.value, !Facts.related(p, q) { return nil }
        let x = a.show.tracks.map(\.seconds), y = b.show.tracks.map(\.seconds)
        guard !x.isEmpty, x.count <= y.count, !x.contains(where: { $0 == nil }), !y.contains(where: { $0 == nil }) else { return nil }
        let lossy = !(a.unit.files[0].info.codec.isLossless && b.unit.files[0].info.codec.isLossless)
        let slack = lossy ? 1.6 : 0.5
        var j = 0, hits = 0
        for s in x {
            while j < y.count, abs(y[j]! - s!) > slack { j += 1 }
            if j < y.count { hits += 1; j += 1 } else { break }
        }
        if hits < x.count, x.count >= 2 {
            // Favorites pulled out of the show: any order, same titles, same lengths
            var used = Set<Int>()
            for t in a.show.tracks {
                guard let name = t.title.value, let k = b.show.tracks.indices.first(where: { !used.contains($0) && abs(y[$0]! - t.seconds!) <= slack && Songs.similar(foldKey(b.show.tracks[$0].title.value ?? ""), foldKey(name)) >= 0.7 }) else { return nil }
                used.insert(k)
            }
            return x.count == y.count ? .sameRecordingOtherFormat : .partialCopy
        }
        guard hits == x.count, x.count >= 3 || x.count == y.count else { return nil }
        if x.count == y.count { return .sameRecordingOtherFormat }
        return .partialCopy
    }
}
