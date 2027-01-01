/// One source's word on who played.
struct BandVote { var name: String; var weight: Double; var label: String; var isGuess = false; var initials: String?; var isBill = false }

/// Everything a folder says about who played, gathered before any of it is believed.
struct BandEvidence {
    var folder: NameFacts?, parents: [NameFacts] = [], fileNames: NameFacts?, cue: NameFacts?, album: NameFacts?
    var texts: [ShowText] = [], textLines: [String] = []
    var tags: TagSummary
    /// A performer of the cue sheet's own, not one read out of its title.
    var cueNamesPerformer = false
    /// "gd" in "gd77-05-08d1t01"
    var fileInitials: String?
    /// The files are numbered the way traders do it ("d1t01", .shn), where "ph" is a set code.
    var isTraderNaming = false
    /// Names above blocks of songs: a whole bill, or the one block that is these files.
    var bill: String?, heading: String?
    /// A folder above that could be a band's name and nothing else.
    var shelf: String?
    /// "Miles Davis", when a folder above is called "Davis, Miles"
    var drawer: String?
    /// A word every file's name starts with, folded: "swans" of "swans_1"
    var fileStem: String?
    /// The artist tag names the owner or their phone.
    var isSigned = false
    /// The first lines of the texts, as written.
    var topLines: [String] = []
    var folderName = ""
    /// "ARU" of "ARU GaTheatre 02-05-93 t01"
    var firstWord: String?
    /// Every year named with a full date
    var years: Set<Int> = []
    /// The folders above, folded
    var shelves: [String] = []
    /// "ask jen who this was"
    var doubts = false
    /// Every file's name starts with the same words.
    var isLeadShared = false
    /// Names taken for the band only because of where they stand.
    var guesses: Set<String> = []
    /// The songs are from another night than the folder's name.
    var isElsewhere = false
    /// Full names that folders beside this one, called the same, carry in their tags.
    var siblings: Set<String> = []
    /// Bands the rest of the collection spells out.
    var neighbors: Set<String> = []
}

/// Who played: weighs names from the folder, the files, their tags and the text against each other.
enum BandResolver {
    struct Answer {
        var band: Finding<String>, questions: [Question]
        /// By text path: the name that turned out to be the room.
        var rivals: [String: String]
    }

    static func resolve(_ e: BandEvidence) -> Answer {
        var votes: [BandVote] = [], shared: [String] = [], rivals: [String: String] = [:]
        func initialsVote(_ i: String, _ known: [String], _ weight: Double, _ label: String) {
            if known.count == 1 { votes.append(BandVote(name: known[0], weight: min(weight, Gazetteer.isTelling(initials: i, traded: e.isTraderNaming) ? 1.8 : 1.2), label: label, initials: i)) }
            else if known.count > 1 { shared = known }
        }
        func vote(_ f: NameFacts?, _ w: Double, _ label: String) {
            guard let f else { return }
            if f.fromInitials, let i = f.initials { initialsVote(i, f.bands, w, label) }
            else if f.bands.count == 1 {
                let b = f.bands[0], guess = e.guesses.contains(Gazetteer.bandKey(b)) && Gazetteer.band(b) == nil
                votes.append(BandVote(name: b, weight: guess ? w * 0.6 : w, label: label, isGuess: guess))
            } else if f.bands.count > 1 { shared = f.bands }
            else if let g = f.bandGuess, f.isBill { votes.append(BandVote(name: g, weight: 1.2, label: label, isGuess: true, isBill: true)) }
            else if let g = f.bandGuess { votes.append(BandVote(name: g, weight: w * 0.6, label: label, isGuess: true)) }
        }

        if let b = e.bill { votes.append(BandVote(name: b, weight: 9, label: "text file")) }
        if let h = e.heading { votes.append(BandVote(name: h, weight: 7, label: "text file")) }
        let own = e.isElsewhere ? nil : e.folder
        // "Marlow Pines 2004-05-06 The Fillmore, San Francisco, CA": everything in its place, so the first words are who.
        let guessed = own.map { f in f.bandGuess != nil || f.bands.count == 1 && e.guesses.contains(Gazetteer.bandKey(f.bands[0])) } ?? false
        let clean = guessed && own?.date?.isComplete == true && own?.isBill == false && (own?.place.map { $0.place.venue != nil && $0.place.city != nil && $0.strength >= 4 } ?? false)
        vote(own, clean ? 4 : 3, "folder name")
        if e.folder?.bands.isEmpty != false, e.folder?.bandGuess == nil { vote(e.fileNames, 2.5, "file names") }
        else if let g = e.folder?.bandGuess, let l = e.fileNames?.bandGuess, Gazetteer.bandKey(l).hasPrefix(Gazetteer.bandKey(g) + " ") { vote(e.fileNames, 1.5, "file names") }
        vote(e.cue, e.cue?.bandGuess != nil && e.cueNamesPerformer ? 3 : 2, "cue sheet")
        if let i = e.fileInitials, e.folder?.initials == nil {
            // "moe" is a name before it is initials.
            if let b = Gazetteer.band(i), !Gazetteer.isLetters(i, for: b.name) { votes.append(BandVote(name: b.name, weight: b.isCommonWord ? 1.5 : 2.5, label: "file names")) }
            else { initialsVote(i, Gazetteer.bands(initials: i), 1.8, "file names") }
        }
        for t in e.texts.prefix(2) where !t.isGeneral {
            if t.bands.count == 1 { votes.append(BandVote(name: t.bands[0], weight: 3, label: t.label)) }
            else if let g = t.bandGuess {
                // Only names in the folder can settle which of two is the band.
                let mark = [e.folder?.initials, e.fileInitials].compactMap { $0 }.first
                if let r = t.rival, mark.map({ !NameParser.initialsMatch($0, Gazetteer.bandKey(g)) }) ?? true {
                    let swap = mark.map { NameParser.initialsMatch($0, Gazetteer.bandKey(r)) } ?? false
                    votes.append(BandVote(name: swap ? r : g, weight: swap ? 2.5 : 1.3, label: t.label, isGuess: true))
                    if swap { rivals[t.path] = g } else { votes.append(BandVote(name: r, weight: 1.2, label: t.label, isGuess: true)) }
                } else { votes.append(BandVote(name: g, weight: t.isShowInfo ? 2.5 : 1.2, label: t.label, isGuess: true)) }
            }
        }
        // "2014-07-04 swans" holding "swans_1", "swans_2": a word written twice
        if let s = e.fileStem, votes.isEmpty || votes.allSatisfy(\.isGuess), let u = e.folder.flatMap({ f in ([f.place?.place.venue, f.bandGuess].compactMap { $0 } + f.unplaced).first { foldKey($0) == s } }), PlaceParser.parse(u).strength < 2, !filing.contains(s) {
            votes.removeAll { foldKey($0.name) == s }; votes.append(BandVote(name: u, weight: 3, label: "folder name"))
        }
        // "The folder is wrong, this isn't one of Jimmy's own bands, it's the Aquarium Rescue Unit"
        if e.texts.first?.overrulesNames == true, e.texts[0].bands.isEmpty, let i = votes.firstIndex(where: { $0.label == "folder name" }) {
            let said = e.topLines.prefix(3).lazy.map(mentions).first { !$0.isEmpty } ?? []
            if said.count == 1, !Facts.related(said[0], votes[i].name) { votes[i].weight *= 0.3; votes.append(BandVote(name: said[0], weight: 3, label: "text file")) }
        }
        // "Jimmy Herring w-Aquarium Rescue Unit", and the files are called ARU
        if let l = e.fileNames?.bands.first ?? (e.fileInitials ?? e.firstWord).flatMap({ i in let k = Gazetteer.bands(initials: i.lowercased()); return k.count == 1 ? k[0] : nil }), let i = votes.firstIndex(where: { $0.label == "folder name" }), votes[i].name != l, mentions(e.folderName).contains(l) {
            let k = " " + foldKey(e.folderName) + " "
            if [" w ", " with ", " and "].contains(where: { find($0 + Gazetteer.bandKey(l) + " ", in: Bytes(k.utf8)) != nil }) { votes[i] = BandVote(name: l, weight: 3, label: "folder name") }
        }
        if let v = tagVote(e) { votes.append(v) } else { vote(e.album, 1.5, "tags") }
        // "not gwar. folder says gwar but its BURN THE PRIEST"
        if let t = e.texts.first, t.isCorrection, t.bands.count == 1 {
            for i in votes.indices where votes[i].label != t.label && !Facts.related(votes[i].name, t.bands[0]) { votes[i].weight *= 0.2 }
        }
        // "king gizz hordern", "philandfriends2001-04-13", "1959 03 28 blue note chicago ellington"
        if votes.allSatisfy(\.isGuess) {
            for (f, label) in [(e.folder, "folder name"), (e.fileNames, "file names")] {
                guard let f, let s = f.bandGuess ?? (f.bands.count == 1 && e.guesses.contains(Gazetteer.bandKey(f.bands[0])) && Gazetteer.band(f.bands[0]) == nil ? f.bands[0] : nil) ?? f.unplaced.first ?? f.place?.place.venue, case let w = words(s), !w.isEmpty else { continue }
                let short = w.count > 1 ? Gazetteer.clipped(s) : Gazetteer.joined(s)
                let last = f.date?.isComplete == true && e.parents.allSatisfy(\.bands.isEmpty) && e.shelf == nil && f.bandGuess == nil && f.bands.isEmpty && f.place?.place.city == nil && w.count > 2 && w.count < 7 ? Gazetteer.surname(w[w.count - 1]) : nil
                guard let n = short ?? last else { continue }
                votes.removeAll { foldKey($0.name) == foldKey(s) }
                votes.append(BandVote(name: n, weight: short == nil ? 2 : 2.5, label: label)); break
            }
        }
        // "Jacques Loussier Trio (Arte)" on the folder, and in the top lines of the page
        if let f = e.folder, f.bands.isEmpty, f.date == nil, e.drawer == nil, e.parents.allSatisfy(\.bands.isEmpty), e.shelf.map({ !looksLikeName($0) }) ?? true, let n = f.bandGuess ?? f.unplaced.first, !["c90", "c60", "c100", "c46", "tape", "reel"].contains(words(n).first ?? ""), case let k = foldKey(n), k.utf8.count > 3, words(n).count > 1, PlaceParser.parse(n).strength < 2, e.topLines.contains(where: { (" " + foldKey($0) + " ").contains(" " + k + " ") }) {
            votes.append(BandVote(name: n, weight: 3, label: "folder name"))
        }
        // "the other one. xo D": the end of a sentence
        for i in votes.indices where votes[i].isGuess && votes[i].label == "text file" && votes[i].name.utf8.first?.isLower == true && find(". ", in: Bytes(votes[i].name.utf8)) != nil { votes[i].weight *= 0.4 }
        if votes.isEmpty, let g = e.texts.first(where: { $0.isGeneral && $0.bands.count == 1 && Gazetteer.band($0.bands[0]) != nil }) { votes.append(BandVote(name: g.bands[0], weight: 1.8, label: g.label)) }
        votes = votes.map(spelled)
        // "SBD" or "Maxell XLII 90" in the artist tag says nothing against a name that could be one.
        if votes.contains(where: { !NameParser.isNoName($0.name) }) { votes.removeAll { NameParser.isNoName($0.name) } }
        // "n1 = 11/20/98"
        votes.removeAll { v in v.isGuess && v.label == "text file" && v.name.utf8.count < 3 && v.name.utf8.contains(where: \.isDigit) && Gazetteer.band(v.name) == nil }
        // "Culture + Mighty Diamonds Reggae Sunsplash 87 (Culture only)"
        if let b = Self.only([e.folderName] + e.topLines) { votes.removeAll { Gazetteer.bandKey($0.name) != Gazetteer.bandKey(b) }; shared = []; votes.append(BandVote(name: b, weight: 4, label: "folder name")) }
        // "Wilco/Solid Sound 2011", every file tagged Wilco: a name nobody knows beside them is the event's.
        if let a = e.tags.artist.flatMap(Gazetteer.band), !a.isCommonWord, !e.isSigned, e.parents.contains(where: { $0.bands == [a.name] }) {
            for i in votes.indices where Gazetteer.band(votes[i].name) == nil && !Facts.related(votes[i].name, a.name) { votes[i].weight *= 0.1 }
        }
        // "itunes thinks this is …", "What he sang, in order": no name in the place for one, but one we know close by.
        if votes.allSatisfy({ $0.isGuess && Gazetteer.band($0.name) == nil && (isRemark($0.name) || Trust.oddName($0.name)) }) {
            let near = ((e.texts.first?.overrulesNames == true ? [] : [e.folderName]) + e.topLines).map(mentions).first { !$0.isEmpty } ?? []
            if near.count == 1, !([e.folderName] + e.topLines).contains(where: { l in ["and", "with", "for"].contains { (" " + foldKey(l) + " ").contains(" \($0) " + foldKey(near[0]) + " ") } }) { votes = votes.map { var v = $0; v.weight *= 0.3; return v } + [BandVote(name: near[0], weight: 1.8, label: mentions(e.folderName) == near ? "folder name" : "text file")] }
        }
        if !votes.contains(where: { v in !v.isGuess && v.initials.map { Gazetteer.isTelling(initials: $0) } ?? true && Gazetteer.band(v.name) != nil }) { for p in e.parents where p.bands.count == 1 { vote(p, 2, "folder name"); break } }
        // "Quill, Mara/Paper Lanterns": what stands under a person's drawer is a record's title, unless it is a name we know.
        if let d = e.drawer, e.folder?.date == nil { for i in votes.indices where votes[i].label != "tags" && Gazetteer.band(votes[i].name) == nil && !Facts.related(votes[i].name, d) { votes[i].weight *= 0.4 } }
        // "THE GRANITE HYMNALS   SLIMS   6-11-94" with artist "ROB": one plain word may be whoever burned the disc, so the folder wins.
        if votes.contains(where: { $0.label == "folder name" && $0.weight > 1.5 && words($0.name).count > 1 && looksLikeName($0.name) }), e.folder?.date != nil {
            for i in votes.indices where votes[i].label == "tags" && words(votes[i].name).count == 1 && Gazetteer.band(votes[i].name) == nil && !votes.contains(where: { $0.label != "tags" && Facts.related($0.name, votes[i].name) }) { votes[i].weight = min(votes[i].weight, 1.5) }
        }
        if let d = e.drawer { votes.append(BandVote(name: Gazetteer.band(d)?.name ?? d, weight: 3, label: "folder name")) }
        // "Los Lobos/1994-02-08" and a text that says "the battery died": talk, not another name.
        if let k = votes.first(where: { !$0.isGuess && $0.initials == nil && $0.label == "folder name" && Gazetteer.band($0.name).map { !$0.isCommonWord } ?? (e.drawer != nil) || Gazetteer.band($0.name) != nil }) {
            for i in votes.indices where votes[i].isGuess && votes[i].label == "text file" && !Facts.related(votes[i].name, k.name) && isRemark(votes[i].name) { votes[i].weight *= 0.3 }
        }
        else if votes.contains(where: { $0.label == "folder name" && $0.weight >= 1.5 && !isRemark($0.name) }) {
            for i in votes.indices where votes[i].isGuess && votes[i].label == "text file" && isRemark(votes[i].name) && !votes.contains(where: { $0.label != "text file" && Facts.related($0.name, votes[i].name) }) { votes[i].weight *= 0.3 }
        }
        // "Marlow Pines 2016-02-19 The Earl, Atlanta, GA/SBD"
        if votes.isEmpty, shared.isEmpty, e.folder?.date == nil, e.folder?.unplaced.isEmpty != false, let p = e.parents.first(where: { $0.date?.isComplete == true }), let g = p.bandGuess, !p.isBill { votes.append(BandVote(name: g, weight: 1.8, label: "folder name", isGuess: true)) }
        // "Kettle Creek Fest 1997/3 Old Salt Union" sounds like a room, among bands
        if votes.isEmpty, shared.isEmpty, e.folder?.date == nil, let p = e.folder?.place, p.place.city == nil, !p.knownVenue, let v = p.place.venue, words(v).count > 1, !["stage", "tent", "room", "hall", "barn", "field"].contains(words(v).last ?? ""), e.parents.contains(where: { $0.date != nil }) { votes.append(BandVote(name: v, weight: 1.6, label: "folder name", isGuess: true)) }
        // "Fri 7-17/Some Band": a folder with nothing but a name, inside a day of a festival
        if votes.isEmpty, shared.isEmpty, e.folder?.date == nil, let u = e.folder?.unplaced, u.count == 1, e.parents.contains(where: { $0.date != nil }) { votes.append(BandVote(name: u[0], weight: 2.5, label: "folder name", isGuess: true)) }
        // "Harbor Lights - River Bend - 01" for every file, in a folder called "downloads"
        if votes.isEmpty, shared.isEmpty, e.isLeadShared, let u = e.fileNames?.unplaced, u.count == 1, !isRemark(u[0]), !NameParser.isKindOfNight(u[0]), !NameParser.isEventTalk(u[0]), !words(u[0]).allSatisfy(filing.contains) { votes.append(BandVote(name: u[0], weight: 1.5, label: "file names", isGuess: true)) }
        if e.shelf != nil, e.folder?.date != nil, votes.allSatisfy({ $0.isGuess && $0.label == "text file" && isRemark($0.name) }) { votes = [] }
        // "Iron Lark/2010/05-14 Turner Hall": a dated folder inside one with a name
        if votes.isEmpty, shared.isEmpty, e.folder?.date?.isComplete == true || e.folder?.date?.monthDay.isEmpty == false || e.texts.contains(where: { $0.date?.isComplete == true }), let s = e.shelf { votes.append(BandVote(name: s, weight: looksLikeName(s) ? 1.6 : 1.3, label: "folder name", isGuess: true)) }
        // A festival or a hall standing where a band's name might
        let rooms = ([e.folder, e.album, e.cue, e.fileNames].compactMap { $0?.place } + e.texts.compactMap(\.place)).flatMap { [$0.place.venue, $0.place.city].compactMap { $0 } }
        let marks = [e.folder?.initials, e.fileInitials].compactMap { $0 } + votes.map(\.name).filter(isShort)
        // "Buena Vista Social Club en el Carnegie Hall": the room is named already.
        let stands = e.folder?.place?.place.venue != nil
        // "Jolly Green Band" sounds like a lawn, but the files are called jgb.
        let plain = votes.filter { v in !(v.isGuess && !marks.contains { NameParser.initialsMatch($0, Gazetteer.bandKey(v.name)) } && Gazetteer.band(v.name) == nil && (rooms.contains { Facts.related($0, v.name) && !(v.label != "text file" && Gazetteer.isCity(v.name) && votes.count == 1) } || PlaceParser.parse(v.name).venueWord && !(v.label == "folder name" && stands))) }
        if plain.contains(where: { $0.weight >= 1.5 }) { votes = plain }
        votes = sided(votes)
        // "Hal 1997-04-02" next to "Hal 1997-04-03", tagged "Hal Brandt & The Lamps"
        if e.siblings.count == 1, let full = e.siblings.first, votes.allSatisfy({ $0.label == "folder name" || $0.label == "file names" }) {
            let key = Gazetteer.bandKey(full)
            let fits = votes.allSatisfy { v in let k = Gazetteer.bandKey(v.name); return Facts.related(v.name, full) || (" " + key + " ").contains(" " + k + " ") || NameParser.initialsMatch(v.initials ?? v.name, key) }
            if fits { return Answer(band: Finding(Gazetteer.band(full)?.name ?? full, .likely, evidence: ["tags in the folders beside it"]), questions: [], rivals: rivals) }
        }

        // Initials alone, but the same collection spells one of their bands out.
        if votes.allSatisfy({ $0.initials != nil }) {
            let could = (shared + votes.map(\.name)).filter { e.neighbors.contains(Gazetteer.bandKey($0)) }
            if let one = could.first, could.allSatisfy({ $0 == one }) { return Answer(band: Finding(one, .likely, evidence: ["folder name", "your other folders"]), questions: [], rivals: rivals) }
        }
        var (band, questions) = weigh(votes, initials: shared, rooms: rooms, said: Set(e.texts.filter(\.saysBand).compactMap { $0.bandGuess ?? $0.bands.first }.map(Gazetteer.bandKey)))
        if let b = band.value, let known = Gazetteer.band(b) { band.value = known.name }
        // "FZ  77/10/29  NYC": letters that one band alone goes by
        if let b = band.value, b.utf8.count < 5, Gazetteer.band(b) == nil, case let k = Gazetteer.bands(initials: b.lowercased()), k.count == 1, Gazetteer.isTelling(initials: b.lowercased(), traded: e.isTraderNaming) || e.shelves.contains(foldKey(b)) { band.value = k[0]; questions = band.certainty > .unsure ? [] : questions }
        // "dead/5-8-77 Barton Hall": the band that called itself The Dead began in 2003.
        if band.value == "The Dead", !e.years.isEmpty, e.years.allSatisfy({ $0 < 1996 }) { band = Finding("Grateful Dead", .likely, evidence: band.evidence); questions = [] }
        // Filed under "Bob Dylan", and the text adds whoever backed him that year.
        else if let b = band.value, let s = e.parents.first(where: { $0.bands.count == 1 && !$0.fromInitials })?.bands[0], let known = Gazetteer.band(s), Gazetteer.bandKey(b).hasPrefix(Gazetteer.bandKey(known.name) + " and ") { band.value = known.name }
        if e.doubts, band.certainty > .unsure, !e.texts.contains(where: { !$0.bands.isEmpty }), e.tags.artist == nil || e.isSigned, let b = band.value {
            band = Finding(b, .unsure, evidence: band.evidence); questions = [Question(.band, "The notes don't say who this is. Is it \(b)?", choices: [b])]
        }
        return Answer(band: band, questions: questions, rivals: rivals)
    }

    /// "(Culture only)", "Culture only, the Diamonds are on the other tape"
    private static func only(_ lines: [String]) -> String? {
        for l in lines { for bit in splitOn("(", l).flatMap({ splitOn(",", $0) }).flatMap({ splitOn(")", $0) }) {
            let w = words(bit)
            if w.count > 1, w.count < 6, w.last == "only", let b = Gazetteer.band(w.dropLast().joined(separator: " ")) { return b.name }
        } }
        return nil
    }

    /// What a folder calls the band, with the folder above: "Hal" of "tapes/Hal 1997-04-02 Ghent"; nil without a date behind it.
    static func shelfMark(_ folder: String) -> String? {
        let c = splitPath(folder)
        guard let last = c.last, let d = DateScanner.scan(last).first(where: \.isComplete), d.range.lowerBound > 0 else { return nil }
        let k = foldKey(string(last.utf8.prefix(d.range.lowerBound)))
        return k.isEmpty ? nil : c.dropLast().joined(separator: "/") + "/" + k
    }

    /// Bands one folder names in full, in its own name or the one above, for reading initials next door.
    static func spelledOut(_ u: Unit) -> [String] {
        var names = u.files.first?.info.tags.artist.map { [$0] } ?? []
        for c in splitPath(u.folder).suffix(2) {
            let w = foldKey(splitOn("_", c).joined(separator: " ")).split(separator: " ").map(String.init)
            if let (b, _) = Gazetteer.bandPrefix(w), !b.isCommonWord { names.append(b.name) }
        }
        return names.compactMap { n in Gazetteer.band(n).flatMap { foldKey(n).utf8.count > 4 ? Gazetteer.bandKey($0.name) : nil } }
    }

    /// "Gravel Choir" over a pile of dated folders is a band's shelf. "Vines", "Box 12" and "West Coast" are anybody's guess.
    private static func looksLikeName(_ s: String) -> Bool {
        let w = words(s)
        return w.count > 1 && !s.utf8.contains(where: \.isDigit) && !w.contains { filing.contains($0) || $0.utf8.count == 1 } && s.utf8.contains(where: \.isUpper) && Gazetteer.region(s) == nil && Gazetteer.country(s) == nil
    }
    private static let filing: Set<String> = ["box", "boxes", "bin", "bins", "crate", "crates", "binder", "shelf", "pile", "batch", "cdrs", "sbds", "auds", "vines", "vine", "bps", "coast", "west", "east", "north", "south", "wishlist", "holding", "unlabeled", "unlabelled", "unnamed", "unidentified", "trader", "traders", "torrented", "friend", "friends", "uncle", "aunt", "cousin", "brother", "local", "regional", "session", "sessions", "bootlegged"]

    /// "the battery died", "N.O., LA night 1": words about the tape or the night
    private static func isRemark(_ s: String) -> Bool {
        let w = words(s)
        return w.count > 6 || w.contains { ["night", "show", "set", "sets", "disc", "disk", "only", "died", "lost", "missing", "battery", "tape", "tapes", "notes", "forgot", "from", "was", "is", "are", "were", "have", "had", "not", "no", "sorry", "unknown", "first", "second", "half", "cut", "cuts", "who", "opened", "sleeve", "says", "says", "grabacion", "grabado", "grabada", "publico", "cinta", "sin", "lista", "gravacao", "gravado", "enregistrement", "enregistre", "aufnahme", "zuschaueraufnahme", "registrazione", "registrato", "opname", "bande", "cassette"].contains($0) } || s.utf8.contains(44) || w.first == "a" && w.contains(where: DateScanner.isFullDayName) || Gazetteer.isCity(s) || w.contains { Gazetteer.isRegionCode($0.uppercased()) && $0.utf8.count == 2 }
            || w.contains(where: Gazetteer.isCity)
    }

    /// The artist tag, unless it holds the taper, a web site or a list of the players.
    private static func tagVote(_ e: BandEvidence) -> BandVote? {
        guard var a = e.tags.artist, !e.isSigned else { return nil }
        for m in ["artist: ", "band: "] where string(a.utf8.prefix(m.utf8.count).map(\.lower)) == m { a = string(a.utf8.dropFirst(m.utf8.count)) }
        if !a.utf8.contains(32) { a = splitOn("_", a).joined(separator: " ") }
        let k = foldKey(a)
        if notArtists.contains(k) || k.hasPrefix("unknown artist") || k.hasPrefix("various ") || isWebsite(a) || Gazetteer.band(a) == nil && TitleCleaner.isGeneric(a) { return nil }
        // "Some Band, The Fillmore"
        if Gazetteer.band(a) == nil, let c = splitOn(", ", a).first, c != a, case let r = string(a.utf8.dropFirst(c.utf8.count + 2)), Gazetteer.isRoom(r) || PlaceParser.parse(r).knownVenue { a = c }
        if Gazetteer.band(a) == nil, e.texts.contains(where: { t in t.source.taper.map { w in let w = foldKey(w); return w == k || w.hasPrefix(k + " ") } ?? false }) { return nil }
        // "Some Band 2004-05-06", "Some Band live at The Fillmore"
        if Gazetteer.band(a) == nil, !DateScanner.scan(a).filter(\.isComplete).isEmpty || k.utf8.count > 12 && words(a).dropFirst().contains("live") {
            let f = NameParser.parse(a)
            if f.date != nil || f.place != nil, let n = f.bands.count == 1 ? f.bands[0] : f.bandGuess { a = n }
        }
        if Gazetteer.band(a) == nil, isCrew(k, e.textLines) { return nil }
        var w = 3 * max(0.6, e.tags.artistShare)
        if Gazetteer.band(a) == nil, splitOn(", ", a).count > 2 || a.utf8.contains(59), find("&", in: Bytes(a.utf8)) == nil, !words(a).contains("and") { w = 1 }
        return BandVote(name: Gazetteer.band(a)?.name ?? a, weight: w, label: "tags")
    }
    /// The text knows the name only as somebody who taped, transferred or shared.
    private static func isCrew(_ name: String, _ lines: [String]) -> Bool {
        var found = false
        for l in lines {
            let k = " " + foldKey(l) + " "
            guard k.contains(" " + name + " ") else { continue }
            guard k.split(separator: " ").contains(where: { crewWords.contains(String($0)) }) else { return false }
            found = true
        }
        return found
    }
    private static let crewWords: Set<String> = ["taped", "taper", "tapers", "recorded", "transferred", "transfer", "seeded", "seeder", "uploaded", "uploader", "upload", "mastered", "remastered", "tracked", "edited", "source", "shared", "torrented", "encoded", "mics", "recording", "taping"]
    private static let notArtists: Set<String> = ["gospel", "bluegrass", "blues", "country", "jazz", "rock", "classical", "folk", "soul", "reggae", "world", "jam", "jam band", "jam bands", "hip hop", "livephish", "live phish", "livephish com", "wolfgangs vault", "concert vault", "archive org", "internet archive", "live music archive", "etree", "bt etree", "dimeadozen", "dime", "bootleg", "bootlegs", "live bootleg", "soundboard", "audience recording", "radio broadcast", "fm broadcast",
        "various artist", "verschiedene interpreten", "artistes divers", "varios artistas", "artista desconocido", "unknown band", "band", "tba", "n a", "festival"]
    private static func isWebsite(_ s: String) -> Bool {
        let w = foldKey(s).split(separator: " ")
        return !s.utf8.contains(32) && w.count > 1 && s.utf8.contains(46) && ["com", "org", "net"].contains(w[w.count - 1]) || w.first == "www" || w.first == "http" || w.first == "https"
    }

    /// The usual name behind "Dylan, Bob" and "Umphries McGee".
    private static let players: Set<String> = ["pianist", "piano", "violinist", "violin", "cellist", "cello", "soprano", "mezzo", "alto", "tenor", "tenors", "baritone", "bass", "guitar", "guitarist", "organ", "organist", "sitar", "sarod", "tabla", "vocal", "vocals", "voc", "vocalist", "conductor", "conducting", "sax", "saxophone", "trumpet", "drums", "banjo", "fiddle", "mandolin", "flute", "harp", "singer", "solo", "sarangi", "santoor", "shehnai", "flugelhorn", "clarinet", "trombone", "vibes"]

    /// "ARTHUR RUBINSTEIN, Pianist", "Marilyn Horne, mezzo-soprano; Martin Katz, piano", "@@ SLUM VILLAGE", "Nikhil Banerjee sitar + …": the name without what they play
    static func peeled(_ raw: String) -> String {
        guard Gazetteer.band(raw) == nil else { return raw }
        var s = trim(raw, "@#*~=!|<>_-:; ")
        if s.utf8.count < 2 || foldKey(s) == foldKey(raw) && s.utf8.count + 1 >= raw.utf8.count && raw.hasSuffix("!") { s = raw }
        let semi = splitOn(";", s)
        if semi.count > 1, words(semi[0]).count > 1 { s = trim(semi[0]) }
        // Two or three names, then what is played
        let c = splitOn(",", s)
        if c.count > 1, words(c[0]).count > 1, let w = words(c[1]).first, players.contains(w) { s = trim(c[0]) }
        let w = s.split(separator: " ")
        if let i = w.firstIndex(where: { players.contains(foldKey(String($0))) }), i > 1, i + 1 == w.count || ["+", "&", "and", "with", "w/", "/", "-"].contains(String(w[i + 1])), Gazetteer.band(w[...i].joined(separator: " ")) == nil { s = w[..<i].joined(separator: " ") }
        // "John Coltrane Quintet with Eric Dolphy"
        for m in [" with ", " feat. ", " featuring ", " w/ ", " (with "] {
            let p = splitOn(m, s)
            if p.count == 2, words(p[0]).count > 1, Gazetteer.bandPrefix(foldKey(p[0]).split(separator: " ").map(String.init)) != nil { s = trim(p[0]) }
        }
        for lead in ["this is ", "i have ", "it's ", "c'est bien ", "c'est ", "das ist "] where s.lowercased().hasPrefix(lead) && s.utf8.count > lead.utf8.count + 2 { s = String(s.dropFirst(lead.count)) }
        return s
    }

    /// A name we know standing anywhere in a line, long enough to be no accident
    private static func mentions(_ line: String) -> [String] {
        let w = foldKey(line).split(separator: " ").prefix(40).map(String.init)
        var out: [String] = [], i = 0
        while i < w.count {
            if let (b, n) = Gazetteer.bandPrefix(Array(w[i...])), !b.isCommonWord, n > 1 || w[i].utf8.count > 5, !Gazetteer.isCity(w[i..<(i + n)].joined(separator: " ")) { if !out.contains(b.name) { out.append(b.name) }; i += n } else { i += 1 }
        }
        return out
    }

    private static func spelled(_ v: BandVote) -> BandVote {
        guard v.initials == nil, Gazetteer.band(v.name) == nil else { return v }
        var v = v
        v.name = peeled(v.name)
        if let b = Gazetteer.band(v.name) { v.name = b.name; v.isGuess = false; return v }
        v.name = NameParser.unturned(NameParser.firstPlayer(v.name) ?? v.name)
        // "Stan Getz 4tet"
        for (a, b) in [(" 3io", " Trio"), (" 4tet", " Quartet"), (" 5tet", " Quintet"), (" 6tet", " Sextet"), (" qt", " Quartet"), (" qrt", " Quartet")] where string(v.name.utf8.map(\.lower)).hasSuffix(a) { v.name = string(v.name.utf8.dropLast(a.utf8.count)) + b }
        // "JD Crowe + New South"
        for m in [" + ", " & ", " and "] where Gazetteer.band(v.name) == nil {
            guard case let two = splitOn(m, v.name), two.count == 2, !two[0].isEmpty, !two[1].isEmpty else { continue }
            for lead in [two[0], Bytes(two[0].utf8.prefix(3)).count == 3 && two[0].utf8.prefix(2).allSatisfy(\.isUpper) && Array(two[0].utf8)[2] == 32 ? "\(string(two[0].utf8.prefix(1))).\(string(two[0].utf8.dropFirst().prefix(1))).\(string(two[0].utf8.dropFirst(2)))" : two[0]] {
                for join in [" & ", " and the "] { if let b = Gazetteer.band(lead + join + two[1]) { v.name = b.name } }
            }
        }
        if let b = Gazetteer.misspelled(v.name) { v.name = b.name }
        return v
    }

    /// Rippers file a side project under the main band: "Trey Anastasio Band" on the folder, "Phish" in the tags.
    private static func sided(_ votes: [BandVote]) -> [BandVote] {
        votes.map { v in
            guard v.label == "tags", votes.contains(where: { $0.label != "tags" && !$0.isGuess && $0.initials == nil && Gazetteer.isSideProject($0.name, of: v.name) }) else { return v }
            var w = v; w.weight *= 0.4; return w
        }
    }

    private static func weigh(_ votes: [BandVote], initials: [String], rooms: [String], said: Set<String>) -> (Finding<String>, [Question]) {
        // "D'Gary + Orchestra Baobab" on the folder and one of them on the files: a bill, and whose set this is.
        let votes = votes.filter { !($0.isGuess && Gazetteer.band($0.name) == nil && NameParser.isKindOfNight($0.name)) }.map { v -> BandVote in
            guard let first = firstOfPair(v.name), let o = votes.first(where: { firstOfPair($0.name) == nil && $0.initials == nil && $0.weight >= 1.5 && (Facts.related($0.name, v.name) || Facts.related($0.name, first)) }) else { return v }
            var w = v; w.name = o.name; return w
        }
        var piles: [(name: String, weight: Double, labels: [String], solid: Bool)] = []
        // "MM" next to "Midnight Mercury" is the same band written short, not a rival. A name spelled out beats what initials might mean.
        let full = votes.filter { $0.initials == nil && !isShort($0.name) }
        for v in votes.map({ v -> BandVote in
            let short = v.initials ?? (isShort(v.name) ? v.name : nil)
            // "gd…" on the folder and "Phish" in the tags, and nobody else to ask
            if let i = v.initials, Gazetteer.isTelling(initials: i), full.count == 1, full[0].label == "tags", !NameParser.initialsMatch(i, Gazetteer.bandKey(full[0].name)), !Facts.related(full[0].name, v.name), !Gazetteer.isSideProject(full[0].name, of: v.name) { var w = v; w.weight = 2.3; return w }
            guard let short else { return v }
            var w = v
            // "mp 850612" and nothing else: initials, and nobody to say whose.
            if full.isEmpty, v.initials == nil, short.utf8.count <= 4, !short.utf8.contains(where: \.isUpper) { w.weight = min(w.weight, 1.2) }
            if let f = full.first(where: { NameParser.initialsMatch(short, Gazetteer.bandKey($0.name)) }) { w.name = f.name; w.weight = min(v.weight, 1.8); w.isGuess = false }
            else if !full.isEmpty, v.initials != nil { w.weight = 0.8 }
            return w
        }).map({ v -> BandVote in
            // "Monk 4tet" and "Dexter 74": one word out of the name the text writes in full
            if v.isGuess, v.initials == nil, case let w = words(v.name), w.count == 1, w[0].utf8.count > 3, let o = votes.first(where: { ($0.label != v.label) && words($0.name).count > 1 && words($0.name).contains(w[0]) }) { var x = v; x.name = plainName(o.name, votes); return x }
            // Words nobody knows as a band give way to a name everybody does.
            var v = v; v.name = NameParser.whoOnly(plainName(v.name, votes))
            // Another script is the same name written at home.
            if !v.name.utf8.contains(where: { $0.isUpper || $0.isLower }), votes.contains(where: { $0.weight >= 1.5 && $0.name.utf8.contains(where: { $0.isUpper || $0.isLower }) }) { v.weight *= 0.3; return v }
            guard v.isGuess, Gazetteer.band(v.name) == nil, votes.contains(where: { !$0.isGuess && $0.initials == nil && $0.weight >= 2.5 && Gazetteer.band($0.name) != nil }) else { return v }
            v.weight *= 0.6; return v
        }).sorted(by: { $0.weight > $1.weight }) {
            if let i = piles.firstIndex(where: { Facts.related($0.name, v.name) || shortened($0.name, v.name) || shortened(v.name, $0.name) }) {
                piles[i].weight += v.weight
                // "Keith Jarrett Trio" on the folder is that night's band; a text that adds "Septet" to the name everybody uses is not needed.
                let two = v.label == "folder name" ? (v.name, piles[i].name) : piles[i].labels == ["folder name"] ? (piles[i].name, v.name) : ("", "")
                if let known = Gazetteer.band(two.1), Gazetteer.band(two.0) == nil, Gazetteer.bandKey(two.0).hasPrefix(Gazetteer.bandKey(known.name) + " "), let l = words(two.0).last, ["trio", "quartet", "quintet", "sextet", "septet", "octet", "orchestra", "ensemble", "duo"].contains(l) { piles[i].name = two.0 }
                else { piles[i].name = written(piles[i], v, rooms, said) ?? fuller(piles[i].name, v.name) }
                if !piles[i].labels.contains(v.label) { piles[i].labels.append(v.label) }
                piles[i].solid = piles[i].solid || !v.isGuess
            } else { piles.append((v.name, v.weight, [v.label], !v.isGuess)) }
        }
        // Shared initials ("bs") join whichever full name something else supports.
        if !initials.isEmpty {
            if let i = piles.firstIndex(where: { p in initials.contains { Facts.related($0, p.name) } }) { piles[i].weight += 2; piles[i].labels.append("file names") }
            else if piles.isEmpty { return (.unknown, [Question(.band, "Which band is this? The file names only give initials.", choices: initials)]) }
        }
        piles.sort { $0.weight > $1.weight }
        guard let top = piles.first else { return (.unknown, [Question(.band, "Which band is this?")]) }
        let rival = piles.count > 1 ? piles[1] : nil
        if let r = rival, r.weight >= top.weight * 0.75, r.weight >= 2 {
            return (Finding(top.name, .unsure, evidence: top.labels), [Question(.band, "Is this \(top.name) or \(r.name)? The \(top.labels[0]) and the \(r.labels[0]) disagree.", choices: [top.name, r.name])])
        }
        if top.weight < 1.5, let r = rival, r.weight >= 1 { return (Finding(top.name, .unsure, evidence: top.labels), [Question(.band, "Is this \(top.name) or \(r.name)?", choices: [top.name, r.name])]) }
        if top.weight < 1.5 { return (Finding(top.name, .unsure, evidence: top.labels), [Question(.band, "Is this band “\(top.name)”?", choices: [top.name])]) }
        return (Finding(top.name, rival == nil && (top.weight >= 5 || (top.solid && top.weight >= 3)) ? .sure : .likely, evidence: top.labels), [])
    }

    /// "Iron Lark" in "Iron Lark & Paper Wolf" or "Iron Lark + Paper Wolf"; nil for "X & the Ys" and names we know.
    private static func firstOfPair(_ s: String) -> String? {
        guard Gazetteer.band(s) == nil else { return nil }
        let w = s.split(separator: " ")
        guard let i = w.firstIndex(where: { ["&", "+", "and", "And", "AND"].contains($0) }), i > 0, i + 1 < w.count, i == 1 ? w[0].utf8.count > 3 : true,
              !["the", "his", "her", "their", "friends", "los"].contains(foldKey(String(w[i + 1]))) else { return nil }
        return w[..<i].joined(separator: " ")
    }

    /// "Weir & Wasserman" for "Bob Weir & Rob Wasserman"
    private static func shortened(_ a: String, _ b: String) -> Bool {
        let x = words(a), y = words(b)
        guard x.contains("and"), x.count >= 3, y.count > x.count else { return false }
        var i = 0
        for w in y where i < x.count && w == x[i] { i += 1 }
        return i == x.count
    }

    /// "Dr. Dana Wexford" where the others say "Dana Wexford"; "Dr. Nightshade" alone keeps the title.
    private static func plainName(_ s: String, _ votes: [BandVote]) -> String {
        let short = NameParser.dropDoctor(s)
        return short != s && (Gazetteer.band(short) != nil || votes.contains { Facts.related($0.name, short) && !Facts.related($0.name, s) }) ? short : s
    }

    /// A folder runs the name and the place together ("Mano Negra Caracas") or cuts the name short ("doc and merle"); a text or a tag keeps it apart.
    private static func written(_ p: (name: String, weight: Double, labels: [String], solid: Bool), _ v: BandVote, _ rooms: [String], _ said: Set<String>) -> String? {
        func isFolder(_ l: String) -> Bool { l == "folder name" || l == "file names" }
        guard p.labels.count == 1, isFolder(p.labels[0]) != isFolder(v.label) else { return nil }
        let (blob, field) = isFolder(v.label) ? (v.name, p.name) : (p.name, v.name)
        guard Gazetteer.band(blob) == nil, Gazetteer.band(field) == nil || Gazetteer.bandKey(blob).hasPrefix(Gazetteer.bandKey(field) + " ") else { return nil }
        let k = Gazetteer.bandKey(blob), l = Gazetteer.bandKey(field)
        // "minor threat 930club wash dc"
        let run = rooms.map { words($0).joined() }
        func isPlace(_ s: String) -> Bool { Gazetteer.isCity(s) || rooms.contains { let k = foldKey($0); return k.utf8.count > 4 && s.hasPrefix(k + " ") } || s.split(separator: " ").allSatisfy { t in run.contains { t.utf8.count > 2 && $0.contains(t) } || t.utf8.count == 2 && Gazetteer.isRegionCode(t.uppercased()) } }
        if k.hasPrefix(l + " "), said.contains(l), !k.hasPrefix(l + " and ") { return field }
        if k.hasPrefix(l + " ") { return isPlace(String(k.dropFirst(l.count + 1))) ? field : nil }
        if l.hasPrefix(k + " ") { return isPlace(String(l.dropFirst(k.count + 1))) ? blob : field }
        return nil
    }

    /// Of two ways to write one band, the complete one: "Nick Cave" and "Nick Cave & the Bad Seeds".
    private static func fuller(_ a: String, _ b: String) -> String {
        let x = Gazetteer.band(a), y = Gazetteer.band(b)
        if x != nil, y == nil { let k = Gazetteer.bandKey(b), l = Gazetteer.bandKey(a); return k.hasPrefix(l + " and ") && !k.hasSuffix(" friends") ? b : a }
        if y != nil, x == nil { let k = Gazetteer.bandKey(a), l = Gazetteer.bandKey(b); return k.hasPrefix(l + " and ") && !k.hasSuffix(" friends") ? a : b }
        if x != nil, y != nil { return Gazetteer.bandKey(b).utf8.count > Gazetteer.bandKey(a).utf8.count ? b : a }
        // "Sierra" was "Sierra Hull" before a town was seen in it.
        let k = Gazetteer.bandKey(a), l = Gazetteer.bandKey(b)
        for (short, long, name) in [(k, l, b), (l, k, a)] where long.hasPrefix(short + " ") {
            let more = long.split(separator: " ").count - short.split(separator: " ").count
            if more == 1, Gazetteer.isCity(String(long.split(separator: " ").last!)) { return name }
        }
        return Gazetteer.bandKey(b).hasSuffix(Gazetteer.bandKey(a)) || Gazetteer.bandKey(b).split(separator: " ").count > Gazetteer.bandKey(a).split(separator: " ").count + 1 && Facts.editDistance(Gazetteer.bandKey(a), Gazetteer.bandKey(b), limit: 2) > 2 && b.utf8.count < 40 ? b : a
    }

    private static func isShort(_ s: String) -> Bool { s.utf8.count <= 6 && !s.utf8.contains(32) && Gazetteer.band(s) == nil }
}

extension Facts {
    static func related(_ a: String, _ b: String) -> Bool {
        let x = Gazetteer.bandKey(a), y = Gazetteer.bandKey(b)
        if x == y || x.isEmpty || y.isEmpty { return x == y }
        let (s, l) = x.utf8.count < y.utf8.count ? (x, y) : (y, x)
        // "Bob Dylan" / "Bob Dylan and His Band"; "Phish" / "Phish (USA)"; "Stańko Quartet" / "Tomasz Stańko Quartet"
        if l.hasPrefix(s + " ") { return true }
        if s.utf8.contains(32) || s.utf8.count >= 9 || (s.utf8.count >= 4 && Gazetteer.band(s) == nil), l.hasSuffix(" " + s) { return true }
        // "deathcab" / "Death Cab for Cutie"
        if s.utf8.count >= 6, l.split(separator: " ").joined().hasPrefix(s.split(separator: " ").joined()) { return true }
        if s.utf8.count >= 6, editDistance(s, l, limit: 2) <= (s.utf8.count >= 10 ? 2 : 1) { return true }
        return s.split(separator: " ").joined() == l.split(separator: " ").joined()
    }

    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let x = Bytes(a.utf8.prefix(80)), y = Bytes(b.utf8.prefix(80))
        if abs(x.count - y.count) > limit { return limit + 1 }
        var row = Array(0...y.count)
        for i in 0..<x.count {
            var diag = row[0]; row[0] = i + 1
            var best = row[0]
            for j in 0..<y.count {
                let v = min(row[j + 1] + 1, row[j] + 1, diag + (x[i] == y[j] ? 0 : 1))
                diag = row[j + 1]; row[j + 1] = v; best = min(best, v)
            }
            if best > limit { return limit + 1 }
        }
        return row[y.count]
    }
}
