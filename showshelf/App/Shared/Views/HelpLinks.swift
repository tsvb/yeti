import SwiftUI
import WebKit

/// Privacy and Support: on the web once the addresses are set, and from the app's own copy until then.
struct HelpLinks: View {
    @State private var page: HelpPage?

    var body: some View {
        link("Privacy", to: AppInfo.privacyURL, or: .privacy)
        link("Support", to: AppInfo.supportURL, or: .support)
            .sheet(item: $page) { page in
                NavigationStack {
                    HelpText(page: page)
                        .navigationTitle(page == .privacy ? "Privacy" : "Support")
                        #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { self.page = nil } } }
                }
                #if os(macOS)
                .frame(width: 560, height: 560)
                #endif
            }
    }

    @ViewBuilder private func link(_ name: LocalizedStringKey, to address: URL?, or page: HelpPage) -> some View {
        if let address { Link(name, destination: address) } else { Button(name) { self.page = page }.accessibilityIdentifier("open-\(page.rawValue)") }
    }
}

enum HelpPage: String, Identifiable {
    case privacy, support
    var id: Self { self }

    /// The bundled page with the app's own facts filled in. Anything the owner has not decided says so.
    var html: String {
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "html"), let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        let facts = ["APP_NAME": AppInfo.name, "DEVELOPER_NAME": AppInfo.developer, "SUPPORT_EMAIL": AppInfo.supportEmail]
        let filled = facts.reduce(text) { $0.replacingOccurrences(of: "{{\($1.key)}}", with: $1.value ?? "[not set yet]") }
        return filled.replacingOccurrences(of: #"\{\{[A-Z_]+\}\}"#, with: "[not set yet]", options: .regularExpression)
    }
}

/// Shows a bundled page. Links to the other bundled page work; web and mail links open outside the app.
private struct HelpText {
    var page: HelpPage

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ web: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard action.navigationType == .linkActivated, let url = action.request.url else { return .allow }
            if let page = HelpPage(rawValue: url.deletingPathExtension().lastPathComponent) {
                web.loadHTMLString(page.html, baseURL: Bundle.main.resourceURL)
            } else {
                #if os(macOS)
                NSWorkspace.shared.open(url)
                #else
                await UIApplication.shared.open(url)
                #endif
            }
            return .cancel
        }
    }

    @MainActor func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor private func web(_ coordinator: Coordinator) -> WKWebView {
        let web = WKWebView()
        web.navigationDelegate = coordinator
        web.loadHTMLString(page.html, baseURL: Bundle.main.resourceURL)
        return web
    }
}

#if os(macOS)
extension HelpText: NSViewRepresentable {
    func makeNSView(context: Context) -> WKWebView { web(context.coordinator) }
    func updateNSView(_ web: WKWebView, context: Context) {}
}
#else
extension HelpText: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView { web(context.coordinator) }
    func updateUIView(_ web: WKWebView, context: Context) {}
}
#endif
