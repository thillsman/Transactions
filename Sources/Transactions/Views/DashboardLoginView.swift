// Created by Tyler Hillsman on 12/02/26.
import SwiftUI
import WebKit

struct DashboardLoginView: View {
    let connected: () -> Void
    @State private var error: String?
    @State private var connecting = false
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield")
                Text(connecting ? "Verifying transaction access…" : "Sign in to RevenueCat. This window closes when the feed is connected.")
                Spacer()
                if connecting { ProgressView().controlSize(.small) }
            }.font(.callout).foregroundStyle(.secondary).padding(12)
            Divider()
            if let error {
                ContentUnavailableView {
                    Label("Couldn't Verify Transaction Access", systemImage: "network")
                } description: {
                    Text(error)
                } actions: {
                    Button("Retry") {
                        Task {
                            if let candidate = try? SessionVault.read(account: "pending-session") {
                                _ = await verify(sessionToken: candidate)
                            }
                        }
                    }.disabled(connecting)
                    Button("Sign In Again") { self.error = nil; connecting = false }.disabled(connecting)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                DashboardWebView(connected: verify)
            }
        }.frame(minWidth: 720, minHeight: 600)
        .task {
            if let candidate = try? SessionVault.read(account: "pending-session") ?? SessionVault.read() {
                _ = await verify(sessionToken: candidate)
            }
        }
    }
    @MainActor private func verify(sessionToken: String) async -> Bool {
        connecting = true
        do {
            // A transient verification failure must not force another credential entry.
            try SessionVault.save(sessionToken, account: "pending-session")
            try await DashboardAPI().verify(sessionToken: sessionToken)
            try SessionVault.finishConnecting(sessionToken)
            error = nil
            connected()
            return true
        } catch {
            self.error = "Sign-in could not be verified. \(error.localizedDescription)"
            connecting = false
            return false
        }
    }
}

// The dashboard has no public OAuth callback for its private transaction API.
// This host observes first-party HttpOnly cookies; it never injects JavaScript or reads a password.
private struct DashboardWebView: NSViewRepresentable {
    let connected: @MainActor (String) async -> Bool
    func makeCoordinator() -> Coordinator { Coordinator(connected: connected) }
    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator; view.uiDelegate = context.coordinator
        context.coordinator.observeURL(of: view)
        context.coordinator.store = configuration.websiteDataStore.httpCookieStore
        configuration.websiteDataStore.httpCookieStore.add(context.coordinator)
        view.load(URLRequest(url: URL(string: "https://app.revenuecat.com/login")!))
        return view
    }
    func updateNSView(_ view: WKWebView, context: Context) {}
    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        coordinator.store?.remove(coordinator); nsView.stopLoading(); coordinator.closePopups()
    }
    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKHTTPCookieStoreObserver {
        let connected: @MainActor (String) async -> Bool
        var store: WKHTTPCookieStore?
        private var finished = false
        private var verifying = false
        private var signedInNavigation = false
        private var lastCandidate: String?
        private var popups: [NSWindow] = []
        private var urlObservation: NSKeyValueObservation?
        private weak var mainWebView: WKWebView?
        init(connected: @escaping @MainActor (String) async -> Bool) { self.connected = connected }
        func observeURL(of webView: WKWebView) {
            mainWebView = webView
            // RevenueCat uses client-side routing, which doesn't always trigger navigation delegate callbacks.
            urlObservation = webView.observe(\.url, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    guard let self, let view = self.mainWebView, let url = view.url else { return }
                    if url.host == "app.revenuecat.com" && ["/overview", "/projects", "/charts"].contains(where: url.path.hasPrefix) {
                        self.signedInNavigation = true
                        view.isHidden = true
                        self.verifyCookies()
                    }
                }
            }
        }
        func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
            guard signedInNavigation else { return }
            verifyCookies()
        }
        private func verifyCookies() {
            guard !finished, !verifying, let store else { return }
            verifying = true
            store.getAllCookies { [weak self] cookies in
                guard let self else { return }
                let candidates = cookies.filter {
                    let domain = $0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))
                    return (domain == "revenuecat.com" || domain == "app.revenuecat.com") && !$0.value.isEmpty &&
                        DashboardCredential.cookieNames.contains($0.name)
                }
                let header = DashboardCredential.cookieNames.lazy.compactMap { name in candidates.first { $0.name == name }?.value }.first ?? ""
                guard !header.isEmpty, header != self.lastCandidate else { self.verifying = false; return }
                self.lastCandidate = header
                Task { @MainActor in
                    self.finished = await self.connected(header)
                    self.verifying = false
                    if !self.finished { self.mainWebView?.isHidden = false }
                }
            }
        }
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
            let isDashboard = url.host == "app.revenuecat.com" && ["/overview", "/projects", "/charts"].contains(where: url.path.hasPrefix)
            if isDashboard && navigationAction.targetFrame?.isMainFrame == true {
                signedInNavigation = true
                verifyCookies()
                // Complete authentication before showing the dashboard in the sign-in window.
                decisionHandler(.cancel)
            } else { decisionHandler(.allow) }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if let url = webView.url, url.host == "app.revenuecat.com", !url.path.hasPrefix("/login") {
                signedInNavigation = true; verifyCookies()
            }
        }
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            let popup = WKWebView(frame: .zero, configuration: configuration)
            popup.navigationDelegate = self; popup.uiDelegate = self
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 700), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.title = "Sign In to RevenueCat"; window.contentView = popup
            window.isReleasedWhenClosed = false; window.center(); window.makeKeyAndOrderFront(nil)
            popups.append(window)
            return popup
        }
        func webViewDidClose(_ webView: WKWebView) { webView.window?.close() }
        func closePopups() { urlObservation?.invalidate(); for window in popups { window.close() }; popups = [] }
    }
}
