import Foundation
import Observation
import ShowKit
#if os(iOS)
import UIKit
#endif

/// Mac sends, iPhone receives, on the local network only. The phone asks for everything; the Mac serves only the shows
/// the listener picked, to devices it has paired with.
@MainActor @Observable
final class SyncModel {
    enum State: Equatable, Sendable {
        case off, waitingForPhone, looking, connected(name: String)
        case copying(show: String, done: Int64, total: Int64), failed(String)
    }
    enum Role: Sendable { case mac, phone }

    private(set) var state: State = .off { didSet { awake.isCopying = isCopying } }
    /// Names of paired devices.
    private(set) var paired: [String] = []
    /// What the Mac draws as a QR code.
    private(set) var pairingPayload: String?
    /// The same invitation for typing: six groups of four.
    private(set) var pairingCode: String?
    /// Show ids the listener wants on the phone, and those already there.
    private(set) var wanted: Set<String> = []
    private(set) var onPhone: Set<String> = []
    /// One plain sentence to show under the state, when there is something worth saying.
    private(set) var notice: String?
    /// iPhone: shows that did not fit, need the full version, or could not be copied (id to reason).
    private(set) var noRoom: Set<String> = []
    private(set) var needUnlock: Set<String> = []
    private(set) var problems: [String: String] = [:]

    var isCopying: Bool { if case .copying = state { true } else { false } }
    /// iPhone: iOS stops the copy soon after the app leaves the screen or the phone locks. Say so while this is true.
    var mustStayOpen: Bool { role == .phone && isCopying }

    let role: Role
    @ObservationIgnored private weak var library: (any SyncLibrary)?
    @ObservationIgnored private weak var unlock: UnlockStore?
    @ObservationIgnored private let folder: SyncFolder
    @ObservationIgnored private let settingsFile: URL
    @ObservationIgnored private let secrets: any SyncSecrets
    @ObservationIgnored private let transport: any SyncTransport
    @ObservationIgnored private let awake = SyncAwake()
    @ObservationIgnored private var settings: SyncSettings
    // Mac
    @ObservationIgnored private var listener: (any SyncListening)?
    @ObservationIgnored private var sessions: [String: Session] = [:]
    @ObservationIgnored private var invitations: [SyncKey] = []
    @ObservationIgnored private var invitationEnd: Task<Void, Never>?
    @ObservationIgnored private var strangers = 0
    @ObservationIgnored private let hashes = SyncHashes()
    // iPhone
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var line: SyncLine?
    @ObservationIgnored private var current: String?
    @ObservationIgnored private var resumeWhenBack = false

    private struct Session { var link: any SyncLink; var serial: UUID; var acknowledged: Set<String> = [] }

    nonisolated static var deviceRole: Role {
        #if os(iOS)
        .phone
        #else
        .mac
        #endif
    }

    init(role: Role = SyncModel.deviceRole, base: URL? = nil, secrets: any SyncSecrets = SyncKeychain(), transport: any SyncTransport = SyncNetwork()) {
        let base = base ?? URL.applicationSupportDirectory.appending(path: "Sync", directoryHint: .isDirectory)
        self.role = role; self.secrets = secrets; self.transport = transport
        folder = SyncFolder(base: base)
        settingsFile = base.appending(path: "devices.json")
        var trouble: String?
        do {
            let found = try SyncSettings.load(settingsFile)
            settings = found?.settings ?? SyncSettings()
            if found?.isDamaged == true { trouble = "The list of paired devices was damaged. Pair again to go on copying." }
        } catch {
            settings = SyncSettings()
            maySave = false
            trouble = "The list of paired devices couldn't be opened. Quit the app and open it again."
        }
        notice = trouble
        publish()
        if role == .phone { folder.recover() }
        if role == .phone { onPhone = Set(folder.shows().map(\.id)) }
    }

    /// Call once at launch. Starts by itself when a device is already paired; before that, the network is not touched
    /// and iOS has no reason to ask about it.
    func connect(library: any SyncLibrary, unlock: UnlockStore) {
        self.library = library; self.unlock = unlock
        if role == .phone {
            folder.sweep()
            awake.watch(isBusy: { [weak self] in self?.isCopying ?? false }, leave: { [weak self] in self?.pauseForBackground() },
                        back: { [weak self] in self?.resumeFromBackground() })
        }
        if role == .mac {
            library.whenShowsChange { [weak self] in self?.libraryChanged() }
        } else if !onPhone.isEmpty {
            Task { await tellLibrary() }
        }
        guard !settings.devices.isEmpty else { return }
        if role == .mac { startSharing() } else { syncNow() }
    }

    private func publish() {
        paired = settings.devices.sorted { $0.lastSeen > $1.lastSeen }.map(\.name)
        if role == .mac {
            wanted = Set(settings.wanted)
            onPhone = settings.devices.reduce(into: []) { $0.formUnion($1.has) }
        }
    }
    /// Off when the file is there but could not be opened: saving would write over every pairing.
    @ObservationIgnored private var maySave = true
    private func save() {
        publish()
        guard maySave else { return }
        do { try settings.save(settingsFile) } catch { notice = "This couldn't be saved. \(Self.words(error))" }
    }

    private var deviceName: String {
        #if os(iOS)
        UIDevice.current.name.clipped(utf8: SyncLimit.name)
        #elseif os(macOS)
        (Host.current().localizedName ?? "Mac").clipped(utf8: SyncLimit.name)
        #else
        "Device"
        #endif
    }

    // MARK: Both

    func stop() {
        endInvitation()
        listener?.stop(); listener = nil
        for session in sessions.values { session.link.close() }
        sessions = [:]
        endPhoneWork()
        resumeWhenBack = false
        state = .off
        notice = nil
    }

    /// The device can no longer connect. Copies already on a phone stay there.
    func forget(device name: String) {
        guard let device = settings.devices.first(where: { $0.name == name }) else { return }
        // The device is out either way: a key with no entry in the list is never used.
        do { try secrets.remove(device.id); notice = nil } catch { notice = "Its old key is still in the Keychain, unused. \(Self.words(error))" }
        settings.devices.removeAll { $0.id == device.id }
        save()
        if role == .mac {
            sessions.removeValue(forKey: device.id)?.link.close()
            if listener != nil { restartListening() }
            refreshMacState()
        } else {
            endPhoneWork()
            state = .off
            if !settings.devices.isEmpty { syncNow() }
        }
    }

    // MARK: Mac

    func startSharing() {
        guard role == .mac, listener == nil else { return }
        restartListening()
    }

    /// Shows a new code. It works once, for ten minutes.
    func beginPairing() {
        guard role == .mac else { return }
        endInvitation()
        let key = SyncKey.random()
        let code = PairingCode.randomTypedCode()
        guard case .typed(let plain) = PairingCode.parse(code) else { return }
        save() // the id in the code has to survive a restart
        invitations = [key, SyncKey(typed: plain)]
        pairingPayload = PairingCode.payload(macID: settings.deviceID, key: key.secret)
        pairingCode = code
        invitationEnd = Task { [weak self] in
            try? await Task.sleep(for: .seconds(600))
            guard !Task.isCancelled else { return }
            self?.endInvitation()
            self?.restartListening()
        }
        restartListening()
    }

    /// Stops showing the code. Paired devices keep working.
    func endPairing() {
        guard !invitations.isEmpty else { return }
        endInvitation()
        restartListening()
    }

    private func endInvitation() {
        invitationEnd?.cancel(); invitationEnd = nil
        invitations = []
        pairingPayload = nil; pairingCode = nil
    }

    func setWanted(_ on: Bool, showID: String) {
        guard role == .mac, on != settings.wanted.contains(showID) else { return }
        if on {
            guard isFree(showID, besides: wanted) else {
                notice = "Copying more than \(UnlockStore.freeShows) shows needs the full version."
                return
            }
            settings.wanted.append(showID)
            for i in settings.devices.indices { settings.devices[i].declined.remove(showID); settings.devices[i].toRemove.remove(showID) }
        } else {
            settings.wanted.removeAll { $0 == showID }
            for i in settings.devices.indices { settings.devices[i].toRemove.insert(showID) }
        }
        notice = nil
        save()
        sendLists()
    }

    private func libraryChanged() {
        // A scan changes the shelf many times in a row; the phone needs only the end of it.
        settling?.cancel()
        settling = Task { [weak self] in
            try? await Task.sleep(for: .seconds(self?.patience ?? 1))
            if !Task.isCancelled { self?.followChosenShows(); self?.sendLists() }
        }
    }
    @ObservationIgnored private var settling: Task<Void, Never>?

    /// A chosen show that was taken apart or put back together is still chosen, under the ids it has now. The phone lets its old copy go.
    private func followChosenShows() {
        guard let library else { return }
        var isChanged = false
        for id in settings.wanted {
            let now = library.currentIDs(for: id)
            guard !now.isEmpty, now != [id], let at = settings.wanted.firstIndex(of: id) else { continue }
            let chosen = settings.wanted, new = now.filter { !chosen.contains($0) }
            settings.wanted.replaceSubrange(at...at, with: new)
            for i in settings.devices.indices {
                if settings.devices[i].declined.remove(id) != nil { settings.devices[i].declined.formUnion(now) }
                settings.devices[i].toRemove.insert(id)
                settings.devices[i].toRemove.subtract(now)
            }
            isChanged = true
        }
        if isChanged { save() }
    }

    /// The free allowance, counting shows already chosen but not copied yet.
    /// Pairing itself never unlocks anything: each device asks its own App Store account.
    private func isFree(_ id: String, besides chosen: Set<String>) -> Bool {
        guard let unlock, !unlock.isUnlocked else { return true }
        func isCounted(_ id: String) -> Bool { !unlock.freeShowIDs.isDisjoint(with: (unlock.knownIDs?(id) ?? []).union([id])) }
        return isCounted(id) || unlock.freeShowIDs.count + chosen.union([id]).filter { !isCounted($0) }.count <= UnlockStore.freeShows
    }

    private func restartListening() {
        listener?.stop(); listener = nil
        var keys = invitations
        do { for device in settings.devices { if let key = try secrets.key(for: device.id) { keys.append(key) } } } catch {
            state = .failed("Your paired devices couldn't be read. \(Self.words(error))")
            return
        }
        if keys.count < settings.devices.count + invitations.count { notice = "A paired device needs pairing again. For safety, a pairing doesn't move to a new Mac." }
        // With no key there is nobody to let in, so don't open a door.
        guard !keys.isEmpty else { return refreshMacState() }
        do {
            listener = try transport.listen(macID: settings.deviceID, keys: keys, accept: { [weak self] link in
                Task { @MainActor in if let self { await self.serve(link) } else { link.close() } }
            }, failed: { [weak self] problem in
                Task { @MainActor in self?.listeningFailed(problem) }
            })
            refreshMacState()
        } catch { listeningFailed((error as? SyncProblem) ?? .dropped) }
    }

    private func listeningFailed(_ problem: SyncProblem) {
        listener?.stop(); listener = nil
        state = .failed(problem == .notAllowed ? Self.notAllowed : "Sharing on the local network didn't start. Check the network, then try again.")
    }

    private func refreshMacState() {
        if let id = sessions.keys.first, let device = settings.devices.first(where: { $0.id == id }) { state = .connected(name: device.name) }
        else { state = listener == nil ? .off : .waitingForPhone }
    }

    private func serve(_ link: any SyncLink) async {
        // TLS has let them in, so they hold some key of ours. Still, no crowds before we know who it is.
        guard strangers < 8 else { return link.close() }
        strangers += 1
        let serial = UUID()
        var id: String?
        do {
            defer { strangers -= 1 }
            id = try await greet(link, serial: serial)
        } catch { link.close() }
        guard let id else { return }
        do { while true { try await answer(try await link.receive(), from: id, link) } } catch { link.close() }
        // A newer connection from the same phone may have taken this one's place.
        guard sessions[id]?.serial == serial else { return }
        sessions[id] = nil
        served[id] = nil
        refreshMacState()
    }

    private func greet(_ link: any SyncLink, serial: UUID) async throws -> String {
        let nonce = (0..<32).map { _ in UInt8.random(in: .min ... .max) }, me = settings.deviceID
        try await link.send(.challenge(version: SyncMessage.version, macID: me, name: deviceName, nonce: nonce))
        guard case let .hello(version, id, name, isPairing, proof) = try await link.receive(within: 15) else { throw SyncProblem.nonsense }
        guard version == SyncMessage.version else {
            try await link.send(.refused(.wrongVersion))
            throw SyncProblem.nonsense
        }
        let keys = isPairing ? invitations : [try secrets.key(for: id)].compactMap { $0 }
        let isKnown = settings.devices.contains { $0.id == id }
        guard !id.isEmpty, isPairing || isKnown, keys.contains(where: { $0.accepts(proof, nonce: nonce, macID: me, deviceID: id) }) else {
            try await link.send(.refused(.notPaired))
            throw SyncProblem.refused
        }
        if isPairing {
            // From here on a fresh key: whoever photographed the screen has nothing.
            let key = SyncKey.random()
            do { try secrets.save(key, for: id) } catch {
                endInvitation()
                restartListening()
                state = .failed("Pairing couldn't be saved on this Mac. \(Self.words(error))")
                throw error
            }
            if !isKnown { settings.devices.append(.init(id: id, name: settings.freeName(name, for: id), lastSeen: .now)) }
            save()
            try await link.send(.welcome(key: key.secret))
        } else {
            try await link.send(.welcome(key: []))
        }
        guard case let .inventory(have, removed) = try await link.receive(within: 30) else { throw SyncProblem.nonsense }
        // Its inventory means the phone kept the new key, so the code has done its work.
        if isPairing { endInvitation(); restartListening() }
        guard let at = settings.devices.firstIndex(where: { $0.id == id }) else { throw SyncProblem.refused }
        settings.devices[at].lastSeen = .now
        sessions.updateValue(Session(link: link, serial: serial), forKey: id)?.link.close()
        try await record(have: have, removed: removed, for: id, link)
        refreshMacState()
        return id
    }

    private func answer(_ message: SyncMessage, from id: String, _ link: any SyncLink) async throws {
        switch message {
        case let .inventory(have, removed):
            // The phone reports in when it is done with a show, or when one is removed there while another is copied.
            if let show = served[id]?.entry.id, have.contains(show) || removed.isEmpty || !isOffered(show, to: id) { served[id] = nil }
            try await record(have: have, removed: removed, for: id, link)
            if served[id] == nil { refreshMacState() }
        case let .getShow(show):
            do {
                let offer = try await offer(show, to: id)
                state = .copying(show: offer.entry.title, done: 0, total: offer.entry.bytes)
                served[id] = offer
                try await link.send(.show(try await offer.detail(hashes) { try await link.send(.working) }))
            } catch let problem where !Self.isAboutTheLink(problem) {
                served[id] = nil
                try await link.send(.showUnavailable(id: show, reason: Self.words(problem)))
            }
        case let .getFile(show, index, offset):
            guard let offer = served[id], offer.entry.id == show, Int(index) < offer.files.count, isOffered(show, to: id) else {
                return try await link.send(.fileUnavailable(id: show, index: index, reason: "It is no longer chosen on the Mac."))
            }
            let before = offer.files.prefix(Int(index)).reduce(Int64(0)) { $0 + $1.size }, entry = offer.entry
            do {
                let progress = Throttle { [weak self] at in
                    guard let self, self.served[id]?.entry.id == entry.id else { return }
                    self.state = .copying(show: entry.title, done: before + at, total: entry.bytes)
                }
                try await offer.send(Int(index), from: offset, to: link) { progress.report($0) }
            } catch let problem where !Self.isAboutTheLink(problem) {
                try await link.send(.fileUnavailable(id: show, index: index, reason: Self.words(problem)))
            }
        default: throw SyncProblem.nonsense
        }
    }
    /// The show each phone is copying now. Only its files can be asked for.
    @ObservationIgnored private var served: [String: SyncOffer] = [:]

    private func isOffered(_ show: String, to device: String) -> Bool {
        settings.wanted.contains(show) && settings.devices.contains { $0.id == device && !$0.declined.contains(show) }
    }

    private func offer(_ show: String, to device: String) async throws -> SyncOffer {
        guard isOffered(show, to: device), let library else { throw SyncProblem.show("It is no longer chosen on the Mac.") }
        let source = try library.syncSource(showID: show)
        return try await Self.offMain { try SyncOffer(source) }
    }

    private func record(have: [String], removed: [String], for id: String, _ link: any SyncLink) async throws {
        guard let at = settings.devices.firstIndex(where: { $0.id == id }) else { throw SyncProblem.refused }
        let have = Set(have), removed = Set(removed)
        settings.devices[at].has = have
        settings.devices[at].declined.formUnion(removed.intersection(settings.wanted))
        settings.devices[at].toRemove.subtract(removed)
        // Taken off every phone there is: no longer chosen.
        let devices = settings.devices
        settings.wanted.removeAll { show in devices.allSatisfy { $0.declined.contains(show) } }
        // Only shows this Mac offers: the phone may hold others, from another Mac.
        for show in have.intersection(settings.wanted) where !(unlock?.freeShowIDs.contains(show) ?? true) { unlock?.use(showID: show) }
        sessions[id]?.acknowledged.formUnion(removed)
        // What was asked to go in an earlier list and is gone.
        settings.devices[at].toRemove.subtract((asked[id] ?? []).subtracting(have))
        save()
        try await sendList(to: id, link)
    }
    @ObservationIgnored private var asked: [String: Set<String>] = [:]

    private func sendLists() {
        for (id, session) in sessions { Task { try? await sendList(to: id, session.link) } }
    }

    private func sendList(to id: String, _ link: any SyncLink) async throws {
        guard let device = settings.devices.first(where: { $0.id == id }), let library else { return }
        // A show whose drive is unplugged is left out, and the phone keeps its copy.
        let sources = settings.wanted.filter { !device.declined.contains($0) }.compactMap { try? library.syncSource(showID: $0) }
        let entries = await Self.offMain { sources.compactMap { try? SyncOffer($0).entry } }
        // The choice may have changed while the disk was being read.
        let list = SyncList(entries: entries.filter { isOffered($0.id, to: id) }.prefix(SyncLimit.shows).map { $0 },
                            removals: Array((settings.devices.first { $0.id == id }?.toRemove ?? []).sorted().prefix(SyncLimit.shows)),
                            acknowledged: Array((sessions[id]?.acknowledged ?? []).sorted().prefix(SyncLimit.shows)))
        asked[id] = Set(list.removals)
        try await link.send(.list(list))
    }

    // MARK: iPhone

    /// Takes the text of a scanned code, or one typed by hand.
    func pair(scanned payload: String) {
        guard role == .phone else { return }
        guard let code = PairingCode.parse(payload) else {
            state = .failed("That isn't a pairing code from the Mac app. Check it and try again.")
            return
        }
        startPhone(code)
    }

    func syncNow() {
        guard role == .phone else { return }
        guard !settings.devices.isEmpty else {
            state = .failed("Pair with your Mac first: open the app there and scan the code it shows.")
            return
        }
        guard work != nil, let line else { return startPhone(nil) }
        // Connected already. Asking makes the Mac send its list again, for shows that failed or have since been unlocked.
        failed = [:]
        let inventory = inventory()
        Task { try? await line.link.send(inventory) }
    }

    /// Deletes the copy on this phone. The Mac's files are not touched, and the Mac won't send it again by itself.
    func removeFromPhone(showID: String) {
        guard role == .phone else { return }
        folder.remove(showID)
        onPhone.remove(showID)
        settings.removedHere.insert(showID)
        save()
        if let line { Task { try? await line.link.send(inventory()) } }
        Task { await tellLibrary() }
    }

    private func tellLibrary() async { await library?.copiesChanged(in: folder.copies, shows: folder.shows()) }

    private func inventory() -> SyncMessage {
        .inventory(have: Array(onPhone.sorted().prefix(SyncLimit.shows)), removed: Array(settings.removedHere.sorted().prefix(SyncLimit.shows)))
    }

    private func endPhoneWork() {
        work?.cancel(); work = nil
        line?.link.close(); line = nil
        current = nil
    }

    private func pauseForBackground() {
        guard work != nil else { return }
        let wasCopying = isCopying
        endPhoneWork()
        resumeWhenBack = true
        state = .looking
        notice = wasCopying ? "Copying stopped when the app left the screen. It carries on from here when you come back." : nil
    }

    private func resumeFromBackground() {
        guard resumeWhenBack || (work == nil && !settings.devices.isEmpty && state != .off) else { return }
        resumeWhenBack = false
        if !settings.devices.isEmpty { syncNow() }
    }

    private func startPhone(_ code: PairingCode?) {
        endPhoneWork()
        state = .looking
        notice = nil
        // A new start by the listener. Reconnecting by itself keeps them, or a show that can't be copied would be tried for ever.
        failed = [:]
        problems = [:]
        work = Task { [weak self] in
            var code = code, wait = 1.0, refusals = 0
            while !Task.isCancelled {
                guard let self else { return }
                do {
                    try await self.visit(&code) { wait = 1; refusals = 0 }
                } catch where Task.isCancelled {
                    return
                } catch SyncProblem.refused where code == nil && refusals < 2 {
                    // Pairing again is a nuisance, so be certain. The Mac may be changing its keys this moment.
                    refusals += 1
                } catch SyncProblem.refused {
                    self.giveUp(code == nil ? "Your Mac doesn't recognize this device any more. Pair again." :
                        "That code no longer works. Show a new one on the Mac.")
                    return
                } catch SyncProblem.notAllowed {
                    self.giveUp(Self.notAllowed)
                    return
                } catch SyncProblem.show(let reason) {
                    self.giveUp(reason)
                    return
                } catch {}
                guard !Task.isCancelled else { return }
                // Dropped: Wi-Fi came and went, the Mac slept or quit. Nothing is lost; go back to looking.
                self.line?.link.close(); self.line = nil; self.current = nil
                self.state = .looking
                try? await Task.sleep(for: .seconds(wait * self.patience))
                wait = min(wait * 2, 15)
            }
        }
    }
    /// Tests shorten the waits.
    @ObservationIgnored var patience = 1.0

    private func giveUp(_ words: String) {
        line?.link.close(); line = nil; current = nil; work = nil
        state = .failed(words)
    }

    private static let notAllowed = "Local network access is off for this app. Turn it on in Settings, under Privacy & Security, then Local Network."

    /// Find the Mac, connect, and stay until the connection ends.
    private func visit(_ code: inout PairingCode?, met: () -> Void) async throws {
        // A phone restored from a backup remembers its Mac but not the key, which never leaves a device.
        if code == nil, try !settings.devices.contains(where: { try pairingKey($0) != nil }) {
            throw SyncProblem.show("Pair with your Mac again. For safety, a pairing doesn't move to a new or restored device.")
        }
        let hint = Task { [weak self] in
            try await Task.sleep(for: .seconds(12))
            self?.notice = "Still looking. Open the app on your Mac, and check that both are on the same Wi-Fi network."
        }
        defer { hint.cancel() }
        for try await spots in transport.browse() {
            var wasRefused = false
            for (spot, key) in try candidates(spots, code) {
                let link: any SyncLink
                do { link = try await transport.connect(to: spot, key: key) }
                catch SyncProblem.refused { wasRefused = true; continue }
                catch SyncProblem.dropped { continue }
                hint.cancel()
                notice = nil
                defer { link.close() }
                let isPairing = code != nil
                try await withTaskCancellationHandler {
                    try await converse(link, spot: spot, key: key, isPairing: isPairing) { code = nil; met() }
                } onCancel: { link.close() }
                throw SyncProblem.dropped
            }
            try Task.checkCancellation()
            // A typed code is tried on every Mac around, so one refusal says nothing until all have been tried.
            if wasRefused { throw SyncProblem.refused }
            if try !candidates(spots, code).isEmpty { throw SyncProblem.dropped }
        }
        try Task.checkCancellation()
    }

    private func candidates(_ spots: [SyncSpot], _ code: PairingCode?) throws -> [(SyncSpot, SyncKey)] {
        return switch code {
        case .scanned(let mac, let key): spots.filter { $0.macID == mac }.map { ($0, SyncKey(secret: key)) }
        case .typed(let plain):
            spots.map { ($0, SyncKey(typed: plain)) }
        case nil:
            // Most recently used Mac first.
            try settings.devices.sorted { $0.lastSeen > $1.lastSeen }.flatMap { device -> [(SyncSpot, SyncKey)] in
                let here = spots.filter { $0.macID == device.id }
                guard !here.isEmpty else { return [] }
                guard let key = try pairingKey(device) else { return [] }
                return here.map { ($0, key) }
            }
        }
    }

    private func pairingKey(_ device: SyncSettings.Device) throws -> SyncKey? {
        do { return try secrets.key(for: device.id) } catch {
            throw SyncProblem.show("The pairing with your Mac couldn't be read. \(Self.words(error))")
        }
    }

    private func converse(_ link: any SyncLink, spot: SyncSpot, key: SyncKey, isPairing: Bool, met: () -> Void) async throws {
        guard case let .challenge(version, macID, name, nonce) = try await link.receive(within: 15), macID == spot.macID else { throw SyncProblem.nonsense }
        guard version == SyncMessage.version else { throw SyncProblem.show(Self.differentVersions) }
        let me = settings.deviceID
        try await link.send(.hello(version: SyncMessage.version, deviceID: me, name: deviceName, isPairing: isPairing,
                                   proof: key.proof(nonce: nonce, macID: macID, deviceID: me)))
        switch try await link.receive(within: 15) {
        case .welcome(let fresh):
            if isPairing {
                guard fresh.count == 32 else { throw SyncProblem.nonsense }
                do { try secrets.save(SyncKey(secret: fresh), for: macID) } catch {
                    throw SyncProblem.show("Pairing couldn't be saved on this device. \(Self.words(error))")
                }
                settings.devices.removeAll { $0.id == macID }
                settings.devices.append(.init(id: macID, name: settings.freeName(name, for: macID), lastSeen: .now))
            } else if let at = settings.devices.firstIndex(where: { $0.id == macID }) { settings.devices[at].lastSeen = .now }
            save()
        case .refused(.wrongVersion): throw SyncProblem.show(Self.differentVersions)
        case .refused(.notPaired): throw SyncProblem.refused
        default: throw SyncProblem.nonsense
        }
        met()
        let mac = settings.devices.first { $0.id == macID }?.name ?? name
        try await Self.offMain { [folder] in try folder.prepare() }
        let line = SyncLine(link)
        self.line = line
        defer { if self.line === line { self.line = nil } }
        try await link.send(inventory())

        while true {
            state = .connected(name: mac)
            let list = try await line.nextList()
            if try await carryOut(list, line, mac: mac) { try await link.send(inventory()) }
        }
    }
    private static let differentVersions = "The two apps are different versions. Update both, then try again."

    /// Id to the stamps of a show that failed. It is tried again when they change, or when the listener asks.
    @ObservationIgnored private var failed: [String: String] = [:]

    /// Does what the list asks. True when there is something to report back.
    private func carryOut(_ list: SyncList, _ line: SyncLine, mac: String) async throws -> Bool {
        settings.removedHere.subtract(list.acknowledged)
        save()
        let shows = await Self.offMain { [folder] in folder.shows() }
        let copies = Dictionary(shows.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let entries = list.entries.filter { failed[$0.id] != $0.filesStamp + $0.answerStamp }
        let (staged, free) = await Self.offMain { [folder] in
            (Dictionary(entries.map { ($0.id, folder.staged($0.id)) }, uniquingKeysWith: { a, _ in a }), folder.freeSpace())
        }
        var chosen = Set<String>()
        let plan = SyncPlanner.plan(
            SyncList(entries: entries, removals: list.removals),
            copies: copies.mapValues { SyncCopy(filesStamp: $0.filesStamp, answerStamp: $0.answerStamp, bytes: $0.bytes) },
            staged: staged, removedHere: settings.removedHere, free: freeSpace ?? free) { id in
                guard copies[id] != nil || isFree(id, besides: chosen) else { return false }
                chosen.insert(id)
                return true
            }
        noRoom = Set(plan.noRoom.map(\.id)); needUnlock = Set(plan.locked.map(\.id))
        problems = problems.filter { problem in list.entries.contains { $0.id == problem.key } }
        notice = !plan.noRoom.isEmpty ? "\(Self.count(plan.noRoom.count)) didn't fit. Free up some space on this phone, or choose fewer on the Mac."
            : !plan.locked.isEmpty ? "\(Self.count(plan.locked.count)) more can be copied with the full version."
            : list.entries.lazy.compactMap { entry in self.problems[entry.id].map { "\(entry.title) wasn't copied. \($0)" } }.first

        var changed = false
        for id in list.removals { folder.remove(id); changed = onPhone.remove(id) != nil || changed }
        if changed { await tellLibrary() }

        var receiver = SyncReceiver(folder: folder, line: line) { [weak self] in await self?.isCurrent ?? false }
        receiver.failsWriting = failWrites
        for entry in plan.refresh + plan.copy {
            guard !settings.removedHere.contains(entry.id) else { continue }
            current = entry.id
            defer { current = nil }
            do {
                if let old = copies[entry.id], old.filesStamp == entry.filesStamp {
                    _ = try await receiver.refresh(entry, old)
                } else {
                    state = .copying(show: entry.title, done: staged[entry.id] ?? 0, total: entry.bytes)
                    let progress = Throttle { [weak self] done in
                        guard let self, self.current == entry.id else { return }
                        self.state = .copying(show: entry.title, done: done, total: entry.bytes)
                    }
                    _ = try await receiver.copy(entry) { progress.report($0) }
                    unlock?.use(showID: entry.id)
                }
                onPhone.insert(entry.id)
                problems[entry.id] = nil
                changed = true
                await tellLibrary()
            } catch let problem where !Self.isAboutTheLink(problem) {
                try Task.checkCancellation()
                if problem is CancellationError { folder.remove(entry.id); continue } // removed here in the middle
                failed[entry.id] = entry.filesStamp + entry.answerStamp
                problems[entry.id] = Self.words(problem)
                notice = "\(entry.title) wasn't copied. \(Self.words(problem))"
            }
        }
        // The Mac also hears about a show that failed, so it stops saying "copying". Its answer brings no more work.
        return changed || !list.removals.isEmpty || !(plan.refresh + plan.copy).isEmpty
    }
    /// Tests pretend the phone is full.
    @ObservationIgnored var freeSpace: Int64?
    @ObservationIgnored var failWrites: @Sendable (String) -> Bool = { _ in false }

    private var isCurrent: Bool { current.map { !settings.removedHere.contains($0) } ?? false }
    private static func count(_ n: Int) -> String { n == 1 ? "1 show" : "\(n) shows" }

    // MARK: Helpers

    private nonisolated static func offMain<T: Sendable>(_ body: @escaping @Sendable () throws -> T) async rethrows -> T { try body() }

    private static func isAboutTheLink(_ error: any Error) -> Bool {
        switch error {
        case SyncProblem.show: false
        case is SyncProblem, is SyncError: true
        default: false
        }
    }

    private static func words(_ error: any Error) -> String {
        if case SyncProblem.show(let text) = error { return text.clipped(utf8: SyncLimit.reason) }
        if (error as? CocoaError)?.code == .fileWriteOutOfSpace { return "There isn't enough space on this phone." }
        return error.localizedDescription.clipped(utf8: SyncLimit.reason)
    }
}

/// Passes on progress a few times a second instead of hundreds.
private final class Throttle: @unchecked Sendable {
    private let lock = NSLock(), show: @MainActor @Sendable (Int64) -> Void
    private var last = ContinuousClock.now - .seconds(1)
    init(_ show: @escaping @MainActor @Sendable (Int64) -> Void) { self.show = show }
    func report(_ done: Int64) {
        let isDue = lock.withLock {
            guard last.duration(to: .now) > .milliseconds(150) else { return false }
            last = .now
            return true
        }
        if isDue { Task { @MainActor [show] in show(done) } }
    }
}
