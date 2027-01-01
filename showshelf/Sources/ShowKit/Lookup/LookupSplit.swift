/// The reader says that one folder holds several shows, and which files are whose.
extension Lookup {
    /// One of them: the show as the sorter would hand it over, and what the reader said of it, to be merged like any other answer.
    public struct Share: Sendable, Hashable {
        public var show: SortedShow, request: LookupRequest, reply: LookupReply
    }

    /// The parts, in the order of their first songs. nil: one show, or the reply doesn't give every file to exactly one of 2 to 12 shows.
    /// Only the files of this one show are dealt out, so nothing moves between folders' shows. `files` is everything found under the chosen folder.
    public static func split(_ reply: LookupReply, _ show: SortedShow, request: LookupRequest, in files: [InputFile]) -> [Share]? {
        guard reply.version == 1, reply.contains == .severalShows, show.duplicates.isEmpty, Set(request.files.map(\.path)) == Set(show.tracks.map(\.file)),
              let shows = reply.shows, (2...12).contains(shows.count), shows.allSatisfy({ !$0.files.isEmpty }), isEveryFile(shows.flatMap(\.files), request) else { return nil }
        let sent = SentText(request), place = Dictionary(show.tracks.map { ($0.file, $0.number) }, uniquingKeysWith: min)
        func path(_ n: Int) -> String { request.files[n - 1].path }
        var parts: [Share] = []
        for s in shows.sorted(by: { a, b in a.files.map { place[path($0)]! }.min()! < b.files.map { place[path($0)]! }.min()! }) {
            guard let base = part(show, Set(s.files.map(path)), s.showOfDay, files), let own = anyRequest(for: base, in: files) else { return nil }
            /// The file's number in the part's own request
            let number = Dictionary(own.files.map { ($0.path, $0.n) }, uniquingKeysWith: { a, _ in a })
            func fact(_ f: LookupReply.Fact?) -> LookupReply.Fact? { f.map { sent.holds($0.quote) ? $0 : .init($0.value, .guess, quote: nil) } }
            func location(_ p: LookupReply.Location?) -> LookupReply.Location? { p.map { var p = $0; if !sent.holds(p.quote) { p.basis = .guess }; return p } }
            let mine = Set(s.files)
            parts.append(Share(show: base, request: own, reply: LookupReply(
                band: fact(s.band ?? reply.band), date: fact(s.date ?? reply.date), place: location(s.place ?? reply.place),
                songs: reply.songs?.filter { mine.contains($0.file) }.map { var song = $0; song.file = number[path(song.file)]!; if !sent.holds(song.quote) { song.basis = .guess }; return song },
                order: reply.order?.filter(mine.contains).map { number[path($0)]! })))
        }
        return Set(parts.map(\.show.id)).count == parts.count ? parts : nil
    }

    /// These files as a show of their own. What we made of the whole is no more than a suggestion now.
    private static func part(_ whole: SortedShow, _ mine: Set<String>, _ showOfDay: String?, _ files: [InputFile]) -> SortedShow? {
        let audio = files.filter { $0.audio != nil && mine.contains($0.path) }
        guard audio.count == mine.count else { return nil }
        var s = whole
        s.id = Draft.identity(audio.map { f in
            let name = Grouping.dirName(f.path).1
            return (name.utf8.lastIndex(of: 46).map { String(name[..<$0]) } ?? name, f.size, f.audio!)
        })
        s.tracks = whole.tracks.sorted { $0.number < $1.number }.filter { mine.contains($0.file) }
        // "SLEEP 1 …" beside "YOB 1 …": which came first is open, and each alone is numbered.
        if s.order == .unsure, case let alone = Sorter.sort(audio).shows, alone.count == 1, alone[0].order > .unsure, Set(alone[0].tracks.map(\.file)) == mine {
            let place = Dictionary(alone[0].tracks.map { ($0.file, $0.number) }, uniquingKeysWith: min)
            s.tracks = s.tracks.enumerated().sorted { (place[$0.element.file]!, $0.offset) < (place[$1.element.file]!, $1.offset) }.map(\.element)
            s.order = .likely
        }
        for i in s.tracks.indices { s.tracks[i].number = i + 1; s.tracks[i].title.certainty = .unsure }
        s.folders = whole.folders.filter { d in mine.contains { $0.hasPrefix(d + "/") } || d.isEmpty }
        s.showOfDay = showOfDay.flatMap { ["early", "late"].contains($0) ? $0 : nil }
        s.band = .unknown; s.date = .unknown; s.place = .unknown
        s.questions = [Question(.band, "Which band is this?", choices: [whole.band.value].compactMap(\.self)), Question(.date, "When was this show?", choices: [whole.date.value?.text].compactMap(\.self)),
                       Question(.venue, "Where was this show?", choices: [whole.place.value.map(written)].compactMap(\.self)), Question(.songs, "What songs are these?")]
        if s.order == .unsure { s.questions.append(Question(.order, "What order were the songs played in?")) }
        return s
    }
}
