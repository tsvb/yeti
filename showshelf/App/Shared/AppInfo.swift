import Foundation

/// The product name comes from the bundle, so choosing the final name is a one-line change in project.yml.
enum AppInfo {
    static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Show player"
    }
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    // For the owner to fill in before release. Until a web address is set, the copy bundled from `store/` opens in the app.
    static let privacyURL: URL? = nil
    static let supportURL: URL? = nil
    static let developer: String? = nil
    static let supportEmail: String? = nil
}
