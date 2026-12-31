import Foundation
#if os(iOS)
import UIKit
#endif

/// Keeps the device from dozing off while a show is copied, and reports when the app leaves the screen.
@MainActor final class SyncAwake {
    #if os(iOS)
    private var extra = UIBackgroundTaskIdentifier.invalid
    private var watchers: [Task<Void, Never>] = []

    /// `leave` runs when iOS is about to suspend the app; `back` when it is on screen again.
    func watch(isBusy: @escaping @MainActor () -> Bool, leave: @escaping @MainActor () -> Void, back: @escaping @MainActor () -> Void) {
        watchers = [
            Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: UIApplication.didEnterBackgroundNotification).map({ _ in () }) {
                    guard isBusy() else { leave(); continue }
                    // iOS grants about half a minute, or longer while music plays. Use it, then stop cleanly.
                    self?.extra = UIApplication.shared.beginBackgroundTask {
                        MainActor.assumeIsolated { leave(); self?.endExtra() }
                    }
                }
            },
            Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: UIApplication.willEnterForegroundNotification).map({ _ in () }) {
                    self?.endExtra()
                    back()
                }
            },
        ]
    }
    private func endExtra() {
        guard extra != .invalid else { return }
        UIApplication.shared.endBackgroundTask(extra)
        extra = .invalid
    }
    /// The screen stays lit, since a locked phone stops copying.
    var isCopying = false {
        didSet {
            guard oldValue != isCopying else { return }
            UIApplication.shared.isIdleTimerDisabled = isCopying
            if !isCopying { endExtra() }
        }
    }
    #elseif os(macOS)
    private var activity: (any NSObjectProtocol)?
    func watch(isBusy: @escaping @MainActor () -> Bool, leave: @escaping @MainActor () -> Void, back: @escaping @MainActor () -> Void) {}
    var isCopying = false {
        didSet {
            guard oldValue != isCopying else { return }
            if isCopying { activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Copying shows") }
            else if let activity { ProcessInfo.processInfo.endActivity(activity); self.activity = nil }
        }
    }
    #else
    func watch(isBusy: @escaping @MainActor () -> Bool, leave: @escaping @MainActor () -> Void, back: @escaping @MainActor () -> Void) {}
    var isCopying = false
    #endif
}
