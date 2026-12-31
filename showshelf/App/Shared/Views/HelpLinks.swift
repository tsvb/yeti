import SwiftUI
import WebKit

/// Privacy and Support: on the web once the addresses are set, and from the app's own copy until then.
struct HelpLinks: View {
    var pages: [HelpPage] = [.privacy, .support]
    var body: some View { ForEach(pages) { HelpLink(page: $0) } }
}

private struct HelpLink: View {
    var page: HelpPage
    @State private var isShown = false

    var body: some View {
        if let address = page == .privacy ? AppInfo.privacyURL : AppInfo.supportURL {
            Link(page.name, destination: address)
        } else {
            Button(page.name) { isShown = true }
                .accessibilityIdentifier("open-\(page.rawValue)")
                .sheet(isPresented: $isShown) {
                    NavigationStack {
                        HelpText(page: page)
                            .navigationTitle(page.name)
                            #if os(iOS)
                            .navigationBarTitleDisplayMode(.inline)
                            #endif
                            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { isShown = false } } }
                    }
                    #if os(macOS)
                    .frame(width: 560, height: 560)
                    #endif
                }
        }
    }
}

enum HelpPage: String, Identifiable {
    case privacy, support
    var id: Self { self }
    var name: LocalizedStringKey { self == .privacy ? "Privacy" : "Support" }

    @MainActor var html: String { html(offersLookup: ShelfModel.main.lookup != nil) }

    /// The bundled page with the app's own facts filled in. Anything the owner has not decided says so.
    func html(offersLookup: Bool) -> String {
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "html"), let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        let facts = ["APP_NAME": AppInfo.name, "DEVELOPER_NAME": AppInfo.developer, "SUPPORT_EMAIL": AppInfo.supportEmail]
        let filled = facts.reduce(Self.page(text, offersLookup: offersLookup)) { $0.replacingOccurrences(of: "{{\($1.key)}}", with: $1.value ?? "[not set yet]") }
        return filled.replacingOccurrences(of: #"\{\{[A-Z_]+\}\}"#, with: "[not set yet]", options: .regularExpression)
    }

    /// Each page holds both wordings. As it stands it is true without the online lookup; what is only true with it sits in
    /// `<!--LOOKUP … LOOKUP-->` comments, which no browser shows, and takes the place of the `NO-LOOKUP` parts.
    static func page(_ text: String, offersLookup: Bool) -> String {
        guard offersLookup else { return text }
        return text.replacingOccurrences(of: "<!--NO-LOOKUP-->[\\s\\S]*?<!--/NO-LOOKUP-->", with: "", options: .regularExpression)
            .replacingOccurrences(of: "<!--LOOKUP", with: "").replacingOccurrences(of: "LOOKUP-->", with: "")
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
