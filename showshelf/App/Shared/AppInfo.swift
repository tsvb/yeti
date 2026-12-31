import Foundation

/// The product name comes from the bundle, so choosing the final name is a one-line change in project.yml.
enum AppInfo {
    static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Show player"
    }
}
