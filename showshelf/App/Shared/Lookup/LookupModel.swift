import Foundation
import Observation
import ShowKit

/// The optional online lookup: the listener's permission, and one batch at a time. It exists only when the app was built with
/// an address, and sends nothing until the listener has agreed, owns the unlock and presses the button.
@MainActor @Observable
final class LookupModel {
    /// What it needs from the shelf, the purchase and the demo.
    struct Shelf {
        /// Shows that are still open and have no answer yet.
        var waiting: @MainActor () -> [String]
        var request: @MainActor (String) async -> (folderID: UUID, request: LookupRequest)?
        /// Saves an answer. It shows once `show` is called, so questions don't change under someone's finger.
        var keep: @MainActor (LookupAnswer) -> Void
        var show: @MainActor () async -> Void
        var isUnlocked: @MainActor () -> Bool
        var proof: @MainActor () async -> String?
    }
    struct Progress: Equatable { var done = 0, total = 0 }
    /// How the last batch ended.
    struct Ending: Equatable {
        var answered = 0, unread = 0
        var failure: LookupFailure?
        /// When a service that is busy for long takes questions again.
        var until: Date?
    }

    static let atOnce = 3
    /// Raise it when the permission sheet names something new to send or somebody new to send it to: everyone is asked again.
    static let terms = 1
    /// Up to this long the batch waits by itself. After longer it stops, so nothing spins for hours.
    private static let longestPause: TimeInterval = 300
    /// Even short pauses must lead to an answer some time.
    private static let patience: TimeInterval = 1800

    /// The listener has said yes, and has not turned it off since.
    private(set) var isOn = false
    private(set) var progress: Progress?
    private(set) var isPausing = false
    private(set) var ending: Ending?
    /// What the service last said is left this month. nil when it hasn't said.
    var allowanceLeft: Int? { record.month == Self.month(.now) ? record.left : nil }
    var isRunning: Bool { work != nil }
    /// How many shows a press would send.
    var waiting: Int { open.count }

    private struct Record: Codable, Equatable { var agreedTo: Int?; var left: Int?; var month: String? }
    private var record = Record() { didSet { if record != oldValue { try? files.save(record, "settings") } } }
    private var work: Task<Void, Never>?
    /// Shows that could not be read this time round. Offering them again at once would only fail again.
    private var refused: Set<String> = []
    /// "Not available" can mean the service is down, or that it could not read this one show. Several shows in a row mean the
    /// first. These stay open and are offered again behind the others, so one difficult show never holds up the rest.
    private var stalled: Set<String> = []
    @ObservationIgnored private var stallsInARow = 0
    @ObservationIgnored private var queue: ArraySlice<String> = []
    @ObservationIgnored private var tally = Ending()
    @ObservationIgnored private var busyUntil = Date.distantPast
    @ObservationIgnored private var lastAnswer = Date.distantPast
    @ObservationIgnored private let secondTryAfter: TimeInterval
    @ObservationIgnored private let service: LookupService
    @ObservationIgnored private let shelf: Shelf
    @ObservationIgnored private let files: LibraryFiles

    init(service: LookupService, shelf: Shelf, directory: URL = LibraryFiles.standardDirectory.appendingPathComponent("Lookups", isDirectory: true),
         secondTryAfter: TimeInterval = 5) {
        self.service = service
        self.secondTryAfter = secondTryAfter
        self.shelf = shelf
        files = LibraryFiles(directory: directory)
        record = files.load(Record.self, "settings") ?? Record()
        isOn = record.agreedTo == Self.terms
    }

    private var open: [String] {
        let ids = shelf.waiting().filter { !refused.contains($0) }
        return ids.filter { !stalled.contains($0) } + ids.filter(stalled.contains)
    }

    // MARK: Permission

    func agree() {
        record.agreedTo = Self.terms
        isOn = true
    }

    /// Stops everything that is waiting or on its way.
    func turnOff() {
        record.agreedTo = nil
        isOn = false
        ending = nil
        stop()
    }

    // MARK: Looking up

    func start() {
        guard isOn, shelf.isUnlocked(), work == nil else { return }
        let ids = open
        guard !ids.isEmpty else { return }
        queue = ids[...]
        tally = Ending()
        ending = nil
        busyUntil = .distantPast
        lastAnswer = .now
        stallsInARow = 0
        stalled = []
        progress = Progress(total: ids.count)
        work = Task { await run() }
    }

    /// Answers that have arrived are kept.
    func stop() {
        queue = []
        work?.cancel()
    }

    private func run() async {
        if let proof = await shelf.proof() {
            await withTaskGroup(of: Void.self) { group in
                for _ in 0..<Self.atOnce { group.addTask { await self.takeTurns(proof) } }
            }
        } else if !Task.isCancelled { tally.failure = .notUnlocked }
        if tally.failure == nil, !stalled.isEmpty {
            if tally.answered == 0 { tally.failure = .unavailable } else { tally.unread += stalled.count }
        }
        if tally.answered > 0 { await shelf.show() }
        ending = isOn ? tally : nil
        progress = nil
        isPausing = false
        work = nil
    }

    private var maySend: Bool { isOn && !Task.isCancelled && tally.failure == nil && shelf.isUnlocked() }

    private func takeTurns(_ proof: String) async {
        while maySend, let id = queue.popFirst() {
            await lookUp(id, proof)
            progress?.done += 1
        }
    }

    private func lookUp(_ id: String, _ proof: String) async {
        // The listener may have settled it meanwhile.
        guard shelf.waiting().contains(id) else { return }
        guard let (folderID, request) = await shelf.request(id) else { return giveUp(on: id) }
        var isSecondTry = false
        while true {
            while busyUntil > .now, maySend {
                isPausing = true
                try? await Task.sleep(for: .seconds(max(0.01, busyUntil.timeIntervalSinceNow)))
            }
            isPausing = false
            guard maySend, shelf.waiting().contains(id) else { return }
            do {
                let reply = try await service.send(request, proof)
                // Turned off or stopped while it was on its way.
                guard isOn, !Task.isCancelled else { return }
                stallsInARow = 0
                lastAnswer = .now
                note(left: reply.allowance?.left)
                // The listener's own answer came first.
                guard shelf.waiting().contains(id) else { return }
                shelf.keep(LookupAnswer(folderID: folderID, request: request, reply: reply))
                tally.answered += 1
                return
            } catch LookupFailure.refused { return giveUp(on: id) } catch LookupFailure.busy(let seconds) where seconds <= Self.longestPause && lastAnswer.timeIntervalSinceNow > -Self.patience {
                busyUntil = max(busyUntil, Date.now.addingTimeInterval(seconds))
            } catch LookupFailure.unavailable where !isSecondTry {
                isSecondTry = true
                try? await Task.sleep(for: .seconds(secondTryAfter))
            } catch LookupFailure.unavailable where !Task.isCancelled && stallsInARow < Self.atOnce - 1 {
                stallsInARow += 1
                stalled.insert(id)
                return
            } catch let failure as LookupFailure {
                if failure == .unavailable { stalled.insert(id) }
                if failure == .allowanceUsed { note(left: 0) }
                if tally.failure == nil, !Task.isCancelled {
                    tally.failure = failure
                    if case .busy(let seconds) = failure, seconds > Self.longestPause { tally.until = .now.addingTimeInterval(seconds) }
                }
                queue = []
                return
            } catch {
                if !Task.isCancelled { giveUp(on: id) }
                return
            }
        }
    }

    private func giveUp(on id: String) {
        refused.insert(id)
        tally.unread += 1
    }

    private func note(left: Int?) {
        guard let left else { return }
        let month = Self.month(.now)
        // Three replies can arrive out of order. Within a month the number only goes down.
        record.left = record.month == month ? min(left, record.left ?? left) : left
        record.month = month
    }

    private static func month(_ date: Date) -> String { String(ISO8601DateFormatter().string(from: date).prefix(7)) }
}
