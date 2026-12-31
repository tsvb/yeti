import Foundation

/// The product name comes from the bundle, so choosing the final name is a one-line change in project.yml.
enum AppInfo {
    static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Show player"
    }
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    /// The online lookup's service, from the build setting LOOKUP_URL. nil while that is empty: the app then has no trace of it.
    static var lookupURL: URL? { lookupURL(Bundle.main.object(forInfoDictionaryKey: "LookupURL") as? String) }
    static func lookupURL(_ text: String?) -> URL? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), let url = URL(string: text), url.scheme == "https", url.host() != nil else { return nil }
        return url
    }

    // For the owner to fill in before release. Until a web address is set, the copy bundled from `store/` opens in the app.
    static let privacyURL: URL? = nil
    static let supportURL: URL? = nil
    static let developer: String? = nil
    static let supportEmail: String? = nil
}
