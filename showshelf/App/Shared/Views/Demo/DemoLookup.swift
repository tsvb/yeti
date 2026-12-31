#if DEBUG
import Foundation
import ShowKit

/// `-lookup <kind>` gives the demo a pretend online lookup. It answers from here and never touches the network.
enum DemoLookup: String {
    /// `changed`: a show on which the lookup has already replaced the band.
    case answers, slow, offline, used, busy, today, down, changed

    static var kind: DemoLookup? { UserDefaults.standard.string(forKey: "lookup").flatMap(DemoLookup.init) }

    static let note = "Gristmill Telegraph\nMarch 2, 1996\nboard tape, first set cuts in"

    /// The made-up files behind an invented show.
    static func files(of show: SortedShow) -> [InputFile] {
        var info = AudioInfo()
        info.sampleRate = 44_100
        return show.tracks.map { track in
            info.frames = Int64((track.seconds ?? 0) * 44_100)
            info.tags.title = track.title.value
            return InputFile(path: track.file, size: 1, audio: info)
        } + [InputFile(path: show.textFile ?? "notes.txt", size: Int64(note.utf8.count), text: show.id == "look-band" ? [UInt8](note.utf8) : [])]
    }

    static func reply(to request: LookupRequest) -> LookupReply {
        var reply = LookupReply(allowance: .init(left: 497))
        if request.asking.contains(.band) { reply.band = .init("Gristmill Telegraph", .stated, quote: "Gristmill Telegraph") }
        if request.asking.contains(.date) { reply.date = .init("2012-08-07", .guess, quote: "") }
        let songs = request.files.compactMap { file in file.tags?["title"].map { LookupReply.Song(file: file.n, $0, .stated, quote: $0) } }
        if songs.count == request.files.count { reply.songs = songs }
        return reply
    }

    var service: LookupService {
        let tries = Tries()
        return LookupService { request, _ in
            switch self {
            case .offline: throw LookupFailure.noConnection
            case .used: throw LookupFailure.allowanceUsed
            case .down: throw LookupFailure.unavailable
            case .today: throw LookupFailure.busy(8 * 3600)
            case .busy: if await tries.next() <= 2 { throw LookupFailure.busy(1) }
            case .slow: try await Task.sleep(for: .seconds(60))
            case .answers, .changed: break
            }
            try await Task.sleep(for: .milliseconds(700))
            return Self.reply(to: request)
        }
    }

    private actor Tries {
        private var count = 0
        func next() -> Int { count += 1; return count }
    }
}
#endif
