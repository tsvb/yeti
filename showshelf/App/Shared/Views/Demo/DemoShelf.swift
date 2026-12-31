#if DEBUG
import Foundation
import Observation
import ShowKit
#if os(macOS)
import AppKit
#endif

/// `-demo YES` fills the shelf with invented shows, so every screen can be seen and tested without a library.
/// `-screen <name>` opens one of them and `-appearance light|dark` sets the look.
/// Bands, venues, towns and songs are all made up.
@MainActor @Observable
final class DemoShelf {
    var shows: [ShelfShow]
    var folders: [LibraryFolder]
    var loose: [LooseFile]
    var scan: LibraryStore.ScanState = .idle
    var edits: [String: ShowEdit] = [:]
    var isUnlocked = false
    var price: String? = "$29.99"
    var freeShowIDs: Set<String> = []
    var syncState: SyncModel.State = .off
    var paired: [String] = []
    var pairingPayload: String?
    var wanted: Set<String> = []
    var onPhone: Set<String> = []
    /// Replies of the pretend lookup that are not on the shelf yet.
    @ObservationIgnored private var replies: [String: LookupAnswer] = [:]
    @ObservationIgnored private var asked: [LookupRequest: String] = [:]
    @ObservationIgnored private var found: [String: ShelfShow]

    static func fromLaunchArguments() -> DemoShelf? {
        ProcessInfo.processInfo.arguments.contains("-demo") ? DemoShelf() : nil
    }
    static var screen: String? { UserDefaults.standard.string(forKey: "screen") }
    static var appearance: String? { UserDefaults.standard.string(forKey: "appearance") }

    init() {
        let drive = LibraryFolder(name: "Live Tapes", bookmark: Data()), old = LibraryFolder(name: "Old Drive", bookmark: Data())
        folders = [drive, old]
        loose = ["Unsorted/tape hiss test.wav", "Unsorted/untitled 04.mp3", "Unsorted/voice memo.m4a"].map { LooseFile(folderID: drive.id, path: $0) }
        var invented = Self.invent(drive: drive.id, old: old.id)
        if DemoLookup.kind == .changed { invented[0].replaced = ReplacedFacts(band: "Velvet Tollgate") }
        found = Dictionary(invented.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        shows = invented
        freeShowIDs = Set(invented.prefix(1).map(\.id))
        isUnlocked = UserDefaults.standard.bool(forKey: "unlocked")
        if Self.screen == "firstrun" { shows = []; folders = [] }
    }

    func open(in app: ShelfModel) {
        #if os(macOS)
        // One of the sizes the App Store takes for Mac screenshots.
        DispatchQueue.main.async {
            guard let window = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }), let room = window.screen?.visibleFrame else { return }
            let size = NSSize(width: min(1440, room.width), height: min(900, room.height))
            window.setFrame(NSRect(origin: NSPoint(x: room.minX, y: room.maxY - size.height), size: size), display: true)
        }
        #endif
        guard let featured = shows.first else { return }
        switch Self.screen {
        case "show": app.open(show: featured.id)
        case "nowplaying":
            app.play(featured, track: 3)
            #if os(macOS)
            app.open(show: featured.id)
            app.isQueueShown = true
            #else
            app.sheet = .nowPlaying
            #endif
        case "needslook":
            #if os(macOS)
            app.section = .needsALook
            #else
            app.tabPaths[.shows] = [.needsALook]
            #endif
        case "edit":
            app.open(show: featured.id)
            app.sheet = .edit(featured.id)
        case "unlock":
            freeShowIDs = Set(shows.prefix(UnlockStore.freeShows).map(\.id))
            app.sheet = .unlock
        case "pairing":
            beginPairing()
            #if os(macOS)
            app.section = .phone
            #else
            app.tab = .settings
            app.tabPaths[.settings] = [.copyFromMac]
            #endif
        case "folders":
            #if os(macOS)
            app.section = .folders
            #else
            app.tab = .settings
            app.tabPaths[.settings] = [.folders]
            #endif
        case "bands": app.tab = .bands
        case "settings": app.tab = .settings
        case "scanning": scan = .reading(done: 412, total: 1630)
        default: break
        }
    }

    /// Only with `-lookup <kind>`, so the usual demo shows the app as it is without an address. Each launch asks for permission anew.
    func lookup() -> LookupModel? {
        guard let kind = DemoLookup.kind else { return nil }
        let folder = FileManager.default.temporaryDirectory.appending(path: "demo-lookup-\(UUID().uuidString)")
        return LookupModel(service: kind.service, shelf: .init(
            waiting: { [weak self] in self?.shows.filter { !$0.isSettled && !$0.isLookedUp }.map(\.id) ?? [] },
            request: { [weak self] id in
                guard let self, let item = self.found[id], let request = Lookup.request(for: item.show, in: DemoLookup.files(of: item.show)) else { return nil }
                self.asked[request] = id
                return (item.folderID, request)
            },
            keep: { [weak self] answer in
                guard let self, let id = self.asked[answer.request] else { return }
                self.replies[id] = answer
            },
            show: { [weak self] in self?.showReplies() },
            isUnlocked: { [weak self] in self?.isUnlocked ?? false },
            proof: { "demo" }), directory: folder, secondTryAfter: 0.2)
    }

    private func showReplies() {
        for (id, answer) in replies {
            guard var item = found[id], let index = shows.firstIndex(where: { $0.id == id }) else { continue }
            let before = item.show
            item.show = Lookup.merge(answer.reply, into: before, request: answer.request)
            item.replaced = ReplacedFacts(before: before, after: item.show)
            item.isLookedUp = true
            found[id] = item
            shows[index].isLookedUp = true
            if let edit = edits[id] { apply(edit, to: id) } else { clearEdit(for: id) }
        }
        replies = [:]
    }

    func beginPairing() {
        syncState = .waitingForPhone
        pairingPayload = "DEMO-4K7Q-92MX-TR5B"
    }

    func search(_ text: String) -> [ShelfShow] {
        shows.filter { item in
            ([ShelfText.spoken(item.show), ShelfText.spine(item.show.date.value)] + item.show.tracks.map(ShelfText.title))
                .contains { $0.localizedCaseInsensitiveContains(text) }
        }
    }

    func setFavorite(_ on: Bool, _ id: String) {
        for index in shows.indices where shows[index].id == id { shows[index].isFavorite = on }
    }

    func clearEdit(for id: String) {
        edits[id] = nil
        guard let index = shows.firstIndex(where: { $0.id == id }), let original = found[id] else { return }
        shows[index].show = original.show
        shows[index].replaced = original.replaced
        shows[index].isEdited = false
        shows[index].isConfirmed = false
    }

    func apply(_ edit: ShowEdit, to id: String) {
        clearEdit(for: id)
        guard let index = shows.firstIndex(where: { $0.id == id }) else { return }
        edits[id] = edit
        shows[index].isEdited = true
        shows[index].isConfirmed = edit.isConfirmed
        shows[index].show = edit.applied(to: shows[index].show)
        shows[index].replaced = shows[index].replaced?.left(by: edit)
    }

    static func queueItems(for item: ShelfShow) -> [QueueItem] {
        item.show.tracks.map { track in
            QueueItem(showID: item.id, trackNumber: track.number, title: ShelfText.title(track), band: ShelfText.band(item.show),
                      showLine: ShelfText.longDate(item.show.date.value) + " · " + (LookQuestions.placeText(item.show.place.value) ?? ShelfText.unknownVenue),
                      file: track.file, seconds: track.seconds, runsIntoNext: track.segue)
        }
    }

    /// A silent file of the right length, so the real player really plays in the demo.
    static func silence(seconds: Double) throws -> URL {
        let rate = 8000, frames = Int(seconds) * rate
        let url = FileManager.default.temporaryDirectory.appending(path: "silence-\(Int(seconds)).wav")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        func bytes<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
        var data = Data("RIFF".utf8) + bytes(UInt32(36 + frames * 2)) + Data("WAVEfmt ".utf8)
        data += bytes(UInt32(16)) + bytes(UInt16(1)) + bytes(UInt16(1)) + bytes(UInt32(rate)) + bytes(UInt32(rate * 2))
        data += bytes(UInt16(2)) + bytes(UInt16(16)) + Data("data".utf8) + bytes(UInt32(frames * 2))
        data += Data(count: frames * 2)
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: The invented shelf

    private static let songs = ["Tollbooth Stomp", "Slow Canal", "Eleven Bridges", "Paper Weather", "Copper Moon Rag", "Gristmill Road",
                                "Lantern on the Levee", "Half a Mile of Rain", "Sleeping Porch", "Marigold Engine", "Old Number Nine Pine",
                                "Drums", "Ferry to Nowhere", "Salt and Kerosene", "Little Brass Key", "Barley in the Snow", "The Long Way Down Alder",
                                "Quarter Past Blue", "Pocketful of Gravel", "Harbor Light Waltz"]
    private static let places = [Place(venue: "Alder Street Ballroom", city: "Fenwick", region: "OR"),
                                 Place(venue: "Tamarack Grange Hall", city: "Lower Quill", region: "VT"),
                                 Place(venue: "The Copperwick Room", city: "Port Ansel", region: "CA"),
                                 Place(venue: "Millrace Amphitheater", city: "Dunmarrow", region: "CO"),
                                 Place(venue: "Tilden Hollow Field House", city: "East Tilden", region: "NY"),
                                 Place(venue: "Quillback Hall", city: "Brackwater", region: "MA"),
                                 Place(venue: "Carrow Depot Theatre", city: "Carrow", region: "OH")]

    private static func invent(drive: UUID, old: UUID) -> [ShelfShow] {
        let tours: [(band: String, dates: [ShowDate])] = [
            ("Velvet Tollbooth", [ShowDate(1981, 5, 8), ShowDate(1981, 5, 9), ShowDate(1981, 10, 31), ShowDate(1983, 7, 4), ShowDate(1983, 7, 5),
                                  ShowDate(1985, 2, 14), ShowDate(1985, 12, 30), ShowDate(1985, 12, 31)]),
            ("Gristmill Telegraph", [ShowDate(1994, 8, 12), ShowDate(1994, 8, 13), ShowDate(1995, 11, 22), ShowDate(1997, 6, 21), ShowDate(1997, 6, 22), ShowDate(1998, 4, 3)]),
            ("Low Pines Committee", [ShowDate(2009, 9, 18), ShowDate(2011, 3, 5), ShowDate(2011, 3, 6), ShowDate(2016, 10, 28), ShowDate(2022, 6, 11)]),
            ("Orchard Static", [ShowDate(1978, 1, 22), ShowDate(1978, 6), ShowDate(1979)]),
        ]
        var shelf: [ShelfShow] = []
        for (tour, entry) in tours.enumerated() {
            for (night, date) in entry.dates.enumerated() {
                let seed = tour * 5 + night
                shelf.append(item("\(tour)-\(night)", folder: tour == 3 ? old : drive, band: entry.band, date: date,
                                  place: places[(seed * 3) % places.count], seed: seed, isAvailable: tour != 3))
            }
        }
        let evidence = ["text file", "folder name", "tags on 18 of 18 files"]
        shelf[0].isFavorite = true
        shelf[7].isFavorite = true
        shelf[10].isFavorite = true
        shelf[0].show.date.evidence = evidence
        shelf[0].show.band.evidence = evidence
        shelf[0].show.place = Finding(places[0], .likely, evidence: ["text file"])
        shelf[0].show.otherSources = ["0-aud"]
        shelf[0].show.duplicates = [DuplicateCopy(folder: "Downloads/tollbooth 81-05-08 mp3", files: Array(repeating: "", count: 18),
                                                  match: .sameRecordingOtherFormat, reason: "The same recording as MP3")]
        var audience = shelf[0]
        audience.isFavorite = false
        audience.show.id = "0-aud"
        audience.show.source.kind = .audience
        audience.show.source.taper = "R. Pell"
        audience.show.otherSources = ["0-0"]
        audience.show.duplicates = []
        shelf.insert(audience, at: 1)
        shelf[4].show.place = .unknown
        shelf[4].show.place.evidence = []
        shelf[4].isConfirmed = true

        // Three that need a person.
        var who = item("look-band", folder: drive, band: nil, date: ShowDate(1996, 3, 2), place: places[2], seed: 23)
        who.show.questions = [Question(.band, "Who is playing? The folder is only named “96-03-02 board”.", choices: ["Gristmill Telegraph", "Orchard Static"])]
        var when = item("look-date", folder: drive, band: "Low Pines Committee", date: ShowDate(2012, 7, 8), place: places[5], seed: 27)
        when.show.date.certainty = .unsure
        when.show.questions = [Question(.date, "Is this July 8 or August 7? The folder says 7-8-12 and the text file says 8/7/12.", choices: ["2012-07-08", "2012-08-07"]),
                               Question(.venue, "Which room was it?", choices: ["Quillback Hall, Brackwater, MA", "The Copperwick Room, Port Ansel, CA"])]
        var order = item("look-songs", folder: drive, band: "Velvet Tollbooth", date: ShowDate(1984, 9, 1), place: places[3], seed: 31)
        order.show.order = .unsure
        order.show.tracks[4].title = .unknown
        return shelf + [who, when, order]
    }

    private static func item(_ id: String, folder: UUID, band: String?, date: ShowDate, place: Place, seed: Int, isAvailable: Bool = true) -> ShelfShow {
        let count = 14 + seed % 5
        let tracks = (0..<count).map { n -> SortedTrack in
            let set: SetName = n < 7 ? .set(1) : n < count - 1 ? .set(2) : .encore(1)
            return SortedTrack(number: n + 1, set: set, title: Finding(songs[(seed * 7 + n * 3) % songs.count], n == 5 ? .likely : .sure, evidence: ["text file"]),
                               segue: n == 2 || n == 8 || n == 9, file: "\(n + 1).flac", seconds: Double(190 + (seed * 53 + n * 97) % 560),
                               note: n == 3 ? "with Ada Quill on fiddle" : nil)
        }
        var source = SourceInfo()
        source.kind = [.soundboard, .audience, .matrix, .soundboard, .unknown][seed % 5]
        source.taper = seed % 2 == 0 ? "J. Marchetti" : nil
        source.lineage = "Master reel → DAT → FLAC"
        source.shnid = "\(900_100 + seed)"
        return ShelfShow(folderID: folder,
                         show: SortedShow(id: id, band: Finding(band, .sure, evidence: ["folder name"]), date: Finding(date, .sure, evidence: ["folder name", "text file"]),
                                          place: Finding(place, .sure, evidence: ["text file"]), tracks: tracks, order: .sure, source: source,
                                          folders: ["\(band ?? "board")/\(date.text)"], textFile: "\(date.text).txt"),
                         isEdited: false, addedAt: Date(timeIntervalSince1970: Double(seed) * 86_400), isFavorite: false, isAvailable: isAvailable)
    }
}
#endif
