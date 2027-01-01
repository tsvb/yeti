/// Finds second copies of one recording, and other tapers' recordings of one night.
enum Duplicates {
    static func settle(_ drafts: [Draft], loose: [String], _ choices: Choices) -> SortResult {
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
        // What the listener took apart stays apart, also beside a whole copy.
        let stays = choices.apart(drafts)
        for n in ranked.reversed() where !stays.contains(n) {
            // Broken downloads all hold the same nothing.
            guard drafts[n].unit.files.contains(where: { ($0.seconds ?? 2) >= 1 }) else { continue }
            let mine = drafts[n].hashes
            guard !mine.contains(where: { $0 == nil }), let first = mine.first??.description else { continue }
            guard let keep = owners[first]?.filter({ $0 != n && !gone.contains($0) && place[$0] < place[n] }).min(by: { place[$0] < place[$1] }) else { continue }
            let theirs = Set(drafts[keep].hashes.compactMap { $0 })
            guard mine.allSatisfy({ theirs.contains($0!) }) else { continue }
            record(drafts[n], in: drafts[keep], mine.count == drafts[keep].hashes.count ? .identicalAudio : .partialCopy)
            // The same sound filed under two days: one name is wrong, and the audio can't say which.
            if let p = drafts[n].show.date.value, let q = drafts[keep].show.date.value, p.isComplete, q.isComplete, p != q, mine.count == theirs.count {
                drafts[keep].show.date.certainty = .unsure
                drafts[keep].show.questions.removeAll { $0.topic == .date }
                drafts[keep].show.questions.append(Question(.date, "Is this \(Facts.spoken(q)) or \(Facts.spoken(p))? The same recording is filed under both.", choices: [q.text, p.text]))
            }
            gone.insert(n)
        }
        bySoundOfLengths(drafts, ranked, place, stays, &gone)
        // The same tape in another format: same night, same lengths
        var nights: [String: [Int]] = [:]
        for n in ranked where !gone.contains(n) { if let d = drafts[n].show.date.value, d.isComplete { nights[d.text, default: []].append(n) } }
        // A copy that only knows its year or its band meets every show it could be.
        for n in ranked where !gone.contains(n) && !stays.contains(n) {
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
            for (i, n) in list.enumerated().reversed() where !stays.contains(n) {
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
        for (_, list) in nights where list.count > 1 {
            let left = list.filter { !gone.contains($0) }
            for (i, n) in left.enumerated().dropFirst() { for keep in left[..<min(i, 40)] where isNear(drafts[n], drafts[keep]) {
                drafts[n].show.questions.append(Question(.duplicate, "Is this a second copy of “\(splitPath(drafts[keep].unit.folder).last ?? "the show beside it")”? The songs run almost the same lengths.", choices: ["Yes", "No"]))
                break
            } }
        }
        choices.note(drafts.indices.filter { !gone.contains($0) }.map { drafts[$0] })
        var result = SortResult(loose: loose), ids = Set<String>()
        for (n, d) in drafts.enumerated() where !gone.contains(n) {
            var s = d.show!
            while !ids.insert(s.id).inserted { s.id += "b" }
            result.shows.append(s)
        }
        return result
    }

    /// Five songs or more that run the same lengths to a tenth of a second are the same sound, whatever the copy is called,
    /// whatever day it claims and in whatever order its files stand.
    private static func bySoundOfLengths(_ drafts: [Draft], _ ranked: [Int], _ place: [Int], _ stays: Set<Int>, _ gone: inout Set<Int>) {
        var runs: [Int: [Double]] = [:], at: [Int: [Int]] = [:]
        for n in ranked where !gone.contains(n) {
            let l = drafts[n].show.tracks.compactMap(\.seconds).sorted()
            // Files all cut to one length say nothing.
            // A broken header can claim any length.
            guard l.count > 4, l.count == drafts[n].show.tracks.count, isPlausible(l), Set(l.map { Int($0) }).count * 5 >= l.count * 4, l[0] > 5 else { continue }
            runs[n] = l
            at[Int(l.reduce(0, +)), default: []].append(n)
        }
        for n in ranked.reversed() {
            guard !stays.contains(n), let x = runs[n] else { continue }
            let total = x.reduce(0, +), off = Int(slack * Double(x.count)) + 1
            let near = (Int(total) - off...Int(total) + off).flatMap { at[$0] ?? [] }
            guard let keep = near.filter({ k in place[k] < place[n] && !gone.contains(k) && runs[k]!.count == x.count && zip(runs[k]!, x).allSatisfy { abs($0 - $1) <= slack } }).min(by: { place[$0] < place[$1] }) else { continue }
            let p = drafts[n].show!, q = drafts[keep].show!
            // Early and late of one day under one set of lengths: somebody has to look.
            if let a = p.showOfDay, let b = q.showOfDay, a != b { continue }
            record(drafts[n], in: drafts[keep], .sameRecordingOtherFormat)
            if let a = p.date.value, let b = q.date.value, a.isComplete, b.isComplete, a != b {
                drafts[keep].show.date.certainty = .unsure
                drafts[keep].show.questions.removeAll { $0.topic == .date }
                drafts[keep].show.questions.append(Question(.date, "Is this \(Facts.spoken(b)) or \(Facts.spoken(a))? The same recording is filed under both.", choices: [b.text, a.text]))
            }
            if let a = p.band.value, let b = q.band.value, !Facts.related(a, b), !Facts.related(b, a), p.band.certainty > .unsure, q.band.certainty > .unsure {
                drafts[keep].show.band.certainty = .unsure
                drafts[keep].show.questions.removeAll { $0.topic == .band }
                drafts[keep].show.questions.append(Question(.band, "Is this \(b) or \(a)? The same recording is filed under both.", choices: [b, a]))
            }
            gone.insert(n)
        }
    }

    /// One folder says "Dweezil Zappa" and the other "Zappa Plays Zappa": with the same night and the same lengths, one recording.
    private static func isKin(_ a: String, _ b: String) -> Bool {
        Facts.related(a, b) || Facts.related(b, a) || Gazetteer.isSideProject(a, of: b) || Gazetteer.isSideProject(b, of: a)
    }

    private static func isPlausible(_ l: [Double]) -> Bool { l.allSatisfy { $0 >= 0 && $0 < 1e6 } }

    /// Not proven, but close enough to ask: every song within a second and a half, or the same but for songs joined in one file.
    /// Two tapers' files differ by more on some song, for each cut the tape by hand.
    private static func isNear(_ a: Draft, _ b: Draft) -> Bool {
        guard let s = a.show, let t = b.show, let p = s.band.value, let q = t.band.value, isKin(p, q) else { return false }
        if let p = s.showOfDay, let q = t.showOfDay, p != q { return false }
        // Their own notes say one is from the board and one from the crowd.
        if s.source.kind != .unknown, t.source.kind != .unknown, s.source.kind != t.source.kind { return false }
        let x = s.tracks.compactMap(\.seconds), y = t.tracks.compactMap(\.seconds)
        guard x.count == s.tracks.count, y.count == t.tracks.count, min(x.count, y.count) > 2, isPlausible(x), isPlausible(y), Set(x.map { Int($0) }).count > 2 else { return false }
        if x.count == y.count { return zip(x, y).allSatisfy { abs($0 - $1) <= 1.5 } }
        let few = x.count < y.count ? x : y, many = x.count < y.count ? y : x
        var j = 0, joined = 0
        for l in few {
            var sum = 0.0, k = j
            while k < many.count, sum < l - 1.5 { sum += many[k]; k += 1 }
            guard abs(sum - l) <= 1.5 else { return false }
            if k - j > 1 { joined += 1 }
            j = k
        }
        return j == many.count && joined * 2 <= few.count
    }

    private static func record(_ d: Draft, in keep: Draft, _ match: DuplicateCopy.Match) {
        let where_ = d.unit.dirs.first ?? d.unit.folder
        keep.show.duplicates.append(copy(where_, d.unit.files.map(\.path), match, of: keep.unit.files.count))
        keep.show.duplicates += d.show.duplicates
        lend(d, to: keep)
    }

    static func copy(_ folder: String, _ files: [String], _ match: DuplicateCopy.Match, of total: Int) -> DuplicateCopy {
        let reason = switch match {
        case .identicalAudio: "Every file holds exactly the same audio."
        case .sameRecordingOtherFormat: "The same recording in another format: every song is the same length."
        case .partialCopy: "\(files.count) of the \(total) files in the fuller copy."
        }
        return DuplicateCopy(folder: folder, files: files, match: match, reason: reason)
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

    /// Converting a file keeps its length to within a few hundredths of a second; MP3 and AAC pad the ends by less than a tenth.
    /// Two tapes of one night, or two nights, miss that on nearly every song. A copy put away wrongly is a show lost from
    /// view, so anything looser stays on the shelf, linked as another tape of the night.
    private static let slack = 0.15

    private static func sameTape(_ a: Draft, _ b: Draft) -> DuplicateCopy.Match? {
        sameTape(a.show, b.show) { isTranscode(a, b, $0, $1) }
    }

    static func sameTape(_ a: SortedShow, _ b: SortedShow, isTranscode: ([Double], [Double]) -> Bool = { _, _ in false }) -> DuplicateCopy.Match? {
        if let p = a.band.value, let q = b.band.value, !isKin(p, q) { return nil }
        // Early and late are two shows, whatever the lengths say.
        if let p = a.showOfDay, let q = b.showOfDay, p != q { return nil }
        let x = a.tracks.compactMap(\.seconds), y = b.tracks.compactMap(\.seconds)
        guard !x.isEmpty, x.count <= y.count, x.count == a.tracks.count, y.count == b.tracks.count else { return nil }
        // One or two lengths prove little unless both copies name the band and the full date.
        let named = a.band.value != nil && b.band.value != nil && a.date.value?.isComplete == true && a.date.value == b.date.value
        guard x.count > 2 || named else { return nil }
        // Every file cut to one length, as when a tape is split each five minutes
        guard isPlausible(x), isPlausible(y), x.count < 3 || Set(x.map { Int($0) }).count > 2 else { return nil }
        let match: DuplicateCopy.Match = x.count == y.count ? .sameRecordingOtherFormat : .partialCopy
        var j = 0, hits = 0
        for s in x {
            while j < y.count, abs(y[j] - s) > slack { j += 1 }
            guard j < y.count else { break }
            hits += 1; j += 1
        }
        if hits == x.count, x.count > 2 || x.count == y.count { return match }
        if isTranscode(x, y) { return match }
        // Favorites pulled out of the show: any order, same titles, same lengths
        guard x.count > 1 else { return nil }
        var used = Set<Int>()
        for (i, t) in a.tracks.enumerated() {
            guard let name = t.title.value, let k = y.indices.first(where: { !used.contains($0) && abs(y[$0] - x[i]) <= slack && Songs.similar(foldKey(b.tracks[$0].title.value ?? ""), foldKey(name)) >= 0.7 }) else { return nil }
            used.insert(k)
        }
        return match
    }

    /// Some MP3s only allow a guess at their length, so a conversion can be up to a second off. Then more must agree: one copy lossy
    /// and one not, five songs or more, every file named alike, every length within that second. Two tapes started a moment
    /// apart are off by the same amount on every song; guesses scatter.
    private static func isTranscode(_ a: Draft, _ b: Draft, _ x: [Double], _ y: [Double]) -> Bool {
        guard x.count == y.count, x.count > 4 else { return false }
        func files(_ d: Draft) -> [AudioFile]? {
            let at = Dictionary(d.unit.files.map { ($0.path, $0) }, uniquingKeysWith: { f, _ in f }), all = d.show.tracks.compactMap { at[$0.file] }
            return all.count == d.show.tracks.count ? all : nil
        }
        guard let p = files(a), let q = files(b), Set(p.map(\.info.codec.isLossless)).count == 1, Set(q.map(\.info.codec.isLossless)).count == 1, p[0].info.codec.isLossless != q[0].info.codec.isLossless,
              zip(p, q).allSatisfy({ foldKey($0.stem) == foldKey($1.stem) }) else { return false }
        let off = zip(x, y).map { $1 - $0 }, low = off.min()!, high = off.max()!
        return low >= -1 && high <= 1 && !(high - low < 0.2 && abs(low + high) > 0.4)
    }
}
