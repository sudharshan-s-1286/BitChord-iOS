#if canImport(WebKit)
import Foundation
import WebKit
import BitChordCore

// The WebKit half of auth/YtMusicLoginScreen.kt and auth/WebSession.kt (BrowserSession). The app's
// sign-in screen hosts `webView` (a UIViewRepresentable) and a Confirm button wired to `capture()`.

/// The in-app browser's own Google login, which is not the app's.
///
/// These are separate stores and the difference is invisible until it bites: signing out forgets the
/// cookie the app makes requests with and leaves the browser's copy untouched, so the next sign-in
/// is waved straight through as the account just signed out of. Hence clearing on sign-out and
/// before every fresh sign-in.
@MainActor
public enum YouTubeBrowserCookies {
    /// Forgets the Google login the browser holds — Google's and YouTube's cookies only, never the
    /// Discord or Last.fm logins sharing the jar. Deleting is local: Google's logout endpoint is never
    /// visited, because that would invalidate previously saved accounts on Google's side.
    public static func clearGoogleCookies(in store: WKHTTPCookieStore) async {
        let cookies = await store.allCookies()
        var cleared = 0
        for cookie in cookies where YouTubeWebLogin.isGoogleCookie(cookie) {
            await store.deleteCookie(cookie)
            cleared += 1
        }
        DebugLog.d("InnerTube", "cleared \(cleared) browser cookies for Google")
    }

    /// Makes the in-app YouTube page use a saved account, without asking Google to sign any account
    /// out: the jar's Google cookies are replaced by that account's snapshot. The browser has one jar,
    /// so opening the channel picker after selecting an older account would otherwise show whichever
    /// account happened to sign in most recently.
    public static func installGoogleCookies(_ cookieHeader: String, in store: WKHTTPCookieStore) async {
        await clearGoogleCookies(in: store)
        let cookies = YouTubeWebLogin.browserCookies(fromHeader: cookieHeader)
        for cookie in cookies { await store.setCookie(cookie) }
        DebugLog.d("InnerTube", "restored \(cookies.count) browser cookies for the selected account")
    }

    /// The default data store's jar (the one the login screen uses).
    public static var defaultStore: WKHTTPCookieStore { WKWebsiteDataStore.default().httpCookieStore }
}

/// Drives the sign-in / channel-switch web view: what to load, when confirmation becomes possible,
/// and how the session is taken from the page. The credential itself never passes through app code
/// other than to be stored.
@MainActor
public final class YouTubeLoginWebController: NSObject, WKNavigationDelegate, WKUIDelegate {
    public let mode: WebSessionMode
    public let webView: WKWebView
    private let initialCookie: String?

    /// True once a signed-in YouTube Music page has finished loading and confirmation can be offered.
    public private(set) var isPageReady = false {
        didSet { if oldValue != isPageReady { onPageReadyChange?(isPageReady) } }
    }

    /// True between ``tearDown()`` and ``resume()``: the page is not loading and its media is suspended.
    public private(set) var isTornDown = false
    private var loadWasInterrupted = false
    /// Where the interrupted load was heading, so ``resume()`` can open it as a plain GET.
    private var interruptedURL: URL?
    /// The top-level GET navigation in flight, or nil when none is (a form POST is never recorded).
    private var inFlightURL: URL?
    /// The last successfully loaded web page, used only to recover a lost render, never to replay it.
    private var lastWebURL: URL?
    /// Invalidates a slower readiness probe when a newer navigation has started.
    private var confirmationCheckID = 0

    /// Told whenever ``isPageReady`` changes.
    public var onPageReadyChange: ((Bool) -> Void)?

    /// - Parameters:
    ///   - mode: sign in fresh, or switch the channel of an existing account.
    ///   - initialCookie: for ``WebSessionMode/switchChannel``, the saved account's cookie snapshot to
    ///     install before opening YouTube Music.
    ///   - dataStore: the website data store; nil for the default one, which the app uses.
    public init(mode: WebSessionMode, initialCookie: String? = nil, dataStore: WKWebsiteDataStore? = nil) {
        self.mode = mode
        self.initialCookie = initialCookie
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = dataStore ?? .default()
        configuration.applicationNameForUserAgent = YouTubeWebLogin.safariApplicationName
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    /// Prepares the cookie jar and loads the start page. Clearing the local jar is enough to show a
    /// fresh Google login; switching channel installs the saved account's cookies first.
    public func start() async {
        let store = webView.configuration.websiteDataStore.httpCookieStore
        switch mode {
        case .signIn:
            await YouTubeBrowserCookies.clearGoogleCookies(in: store)
        case .switchChannel:
            if let initialCookie { await YouTubeBrowserCookies.installGoogleCookies(initialCookie, in: store) }
        }
        loadRecovered(YouTubeWebLogin.startURL(for: mode))
    }

    /// Takes the session from the page as it stands — call when the listener confirms. A failure
    /// means "leave the screen open".
    public func capture() async -> Result<CapturedSession, WebSessionCaptureFailure> {
        let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
        let header = YouTubeWebLogin.cookieHeader(from: cookies, for: YouTubeWebLogin.musicURL)
        guard let header, SAPISIDAuth.hasSigningSecret(header) else { return .failure(.noSigningCookie) }
        // The completion-handler form, because a page without ytcfg answers null, which the async
        // overload reports as an error rather than as the fine answer it is.
        let probe: [String: String]? = await withCheckedContinuation { continuation in
            webView.evaluateJavaScript(YouTubeWebLogin.ytcfgProbeScript) { result, _ in
                continuation.resume(returning: YouTubeWebLogin.probeValues(result))
            }
        }
        let outcome = YouTubeWebLogin.captureSession(cookieHeader: header, probeResult: probe)
        if case .failure = outcome {
            DebugLog.w("InnerTube", "confirmation requested before the page exposed a signed-in identity")
        }
        return outcome
    }

    // MARK: WKNavigationDelegate

    /// Stops any media a page started, so a track played inside the sign-in web view cannot outlive
    /// the screen, and stops the page loading. Called when the screen goes away; ``resume()``
    /// undoes it if the screen comes back mid sign-in.
    public func tearDown() {
        if !isTornDown {
            loadWasInterrupted = webView.isLoading
            interruptedURL = inFlightURL ?? webView.url
        }
        isTornDown = true
        webView.pauseAllMediaPlayback()
        webView.setAllMediaPlaybackSuspended(true)
        webView.stopLoading()
    }

    /// Recovery shared by view lifecycle and app foreground returns. Never replays a POST; see
    /// ``resume()``. Safe to call when the view is already visible.
    public func recoverAfterReturning() {
        if isTornDown { resume() } else { recoverPageIfNeeded() }
    }

    /// Undoes ``tearDown()`` when the screen comes back: media may play again, and a page that was
    /// still loading is opened again, so a multi-step sign-in carries on instead of stalling. A lost
    /// or blank render is reloaded as a plain GET. Never `reload()`, which would replay the last
    /// committed request (a form POST Google already received).
    public func resume() {
        guard isTornDown else { return }
        isTornDown = false
        webView.setAllMediaPlaybackSuspended(false)
        if loadWasInterrupted {
            let target = interruptedURL ?? lastWebURL ?? YouTubeWebLogin.startURL(for: mode)
            loadWasInterrupted = false
            interruptedURL = nil
            loadRecovered(target)
            return
        }
        loadWasInterrupted = false
        interruptedURL = nil
        recoverPageIfNeeded()
    }

    // The completion-handler form, not `async`: the async one answers from a main-actor task, so the
    // navigation waits until the main queue is free to run it.
    public func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        let scheme = url?.scheme?.lowercased()
        let mainFrame = navigationAction.targetFrame?.isMainFrame != false
        log(
            "navigation-request",
            url: url,
            detail: "type=\(Self.navigationTypeName(navigationAction.navigationType)) main=\(mainFrame) method=\(navigationAction.request.httpMethod ?? "GET")"
        )

        // YouTube ships app-link redirects (notably `vnd.youtube.music://music.youtube.com/...`).
        // Swallow the external-app hand-off and open the corresponding HTTPS page in this web view.
        if let recovered = YouTubeWebLogin.embeddedWebURL(for: url) {
            decisionHandler(.cancel)
            log("external-app-link-kept-in-webview", url: recovered)
            loadRecovered(recovered)
            return
        }

        if let scheme, !Self.isSupportedWebScheme(scheme) {
            // Never call UIApplication.open; authentication and YouTube pages must stay embedded.
            decisionHandler(.cancel)
            log("external-app-launch-blocked", url: url, detail: "scheme=\(scheme)")
            restoreReadyStateAfterCancelledNavigation()
            return
        }

        if mainFrame {
            inFlightURL = navigationAction.request.httpMethod == "GET" ? url : nil
        }
        decisionHandler(.allow)
    }

    /// `window.open` / `target=_blank` stays in the existing web view; no second external browser or
    /// app is ever asked to open. Only web URLs can be routed; external schemes are simply dropped.
    public func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        let url = navigationAction.request.url
        log("new-window-kept-in-webview", url: url)
        if let recovered = YouTubeWebLogin.embeddedWebURL(for: url) {
            loadRecovered(recovered)
        } else if let url, Self.isSupportedWebScheme(url.scheme?.lowercased() ?? ""), url.scheme?.lowercased() != "javascript" {
            // Preserve a form POST in a new-window request where possible by letting WKWebView carry
            // its own request into this view; no external application is launched.
            webView.load(navigationAction.request)
        } else if let url, url.scheme?.lowercased() == "javascript" {
            // A script-only new-window request has no separate page to open.
        } else {
            restoreReadyStateAfterCancelledNavigation()
        }
        return nil
    }

    public func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        confirmationCheckID += 1
        isPageReady = false
        log("navigation-start", url: webView.url)
    }

    public func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        log("navigation-redirect", url: webView.url)
    }

    public func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        log("navigation-commit", url: webView.url)
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        inFlightURL = nil
        let finishedURL = webView.url
        if let finishedURL, Self.isWebURL(finishedURL) { lastWebURL = finishedURL }
        log("navigation-finished", url: finishedURL)
        confirmationCheckID += 1
        let checkID = confirmationCheckID

        guard let finishedURL, YouTubeWebLogin.isReadyForConfirmation(finishedURL) else {
            isPageReady = false
            return
        }

        // Reaching Music is necessary but not sufficient: verify both cookies and the live page's
        // signed-in identity. A multi-channel login can still choose Personal or Brand; capture()
        // rechecks every field it needs, and confirmation can still fail safely.
        Task { [weak self] in
            await self?.refreshConfirmationReadiness(checkID: checkID)
        }
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        inFlightURL = nil
        handleNavigationFailure(error, event: "navigation-failed")
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        inFlightURL = nil
        handleNavigationFailure(error, event: "navigation-failed-provisional")

        let nsError = error as NSError
        // The navigation policy already cancels app-link/custom-scheme navigation. Only recover an
        // unsupported web navigation here, and only when no replacement navigation is already live.
        if nsError.code == NSURLErrorUnsupportedURL, !webView.isLoading {
            let failingURL = Self.failingURL(from: nsError) ?? webView.url
            if let recovered = YouTubeWebLogin.embeddedWebURL(for: failingURL) {
                loadRecovered(recovered)
            }
        }
    }

    /// A killed rendering process can leave a permanently white view. Reopen the current web page
    /// (or the last good one), as a GET, while keeping Google authentication cookies intact.
    public func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        isPageReady = false
        log("content-process-terminated", url: webView.url)
        let current = webView.url.flatMap { Self.isWebURL($0) ? $0 : YouTubeWebLogin.embeddedWebURL(for: $0) }
        loadRecovered(current ?? lastWebURL ?? YouTubeWebLogin.startURL(for: mode))
    }

    // MARK: Page recovery + readiness

    private func handleNavigationFailure(_ error: Error, event: String) {
        let nsError = error as NSError
        isPageReady = false
        log(
            event,
            url: Self.failingURL(from: nsError) ?? webView.url,
            detail: "domain=\(nsError.domain) code=\(nsError.code)"
        )

        // A cancelled navigation often leaves the previously committed, ready page in place.
        if nsError.code == NSURLErrorCancelled { restoreReadyStateAfterCancelledNavigation() }
    }

    private func restoreReadyStateAfterCancelledNavigation() {
        if YouTubeWebLogin.isReadyForConfirmation(webView.url), lastWebURL != nil, !webView.isLoading {
            let checkID = confirmationCheckID
            Task { [weak self] in await self?.refreshConfirmationReadiness(checkID: checkID) }
        }
    }

    private func refreshConfirmationReadiness(checkID: Int) async {
        // YouTube Music can finish HTML loading just before its `ytcfg` identity is populated.
        // Retry briefly, cancelling immediately if a newer navigation supersedes this check.
        let attempts = 4
        for attempt in 0..<attempts {
            guard checkID == confirmationCheckID else { return }
            guard let url = webView.url, YouTubeWebLogin.isReadyForConfirmation(url), !webView.isLoading else {
                isPageReady = false
                return
            }
            if await canCaptureSignedInIdentity() {
                guard checkID == confirmationCheckID else { return }
                isPageReady = true
                log("page-ready", url: webView.url, detail: "signedIn=true attempt=\(attempt + 1)")
                return
            }
            if attempt + 1 < attempts {
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        guard checkID == confirmationCheckID else { return }
        isPageReady = false
        log("page-ready", url: webView.url, detail: "signedIn=false")
    }

    private func canCaptureSignedInIdentity() async -> Bool {
        let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
        let header = YouTubeWebLogin.cookieHeader(from: cookies, for: YouTubeWebLogin.musicURL)
        guard let header, SAPISIDAuth.hasSigningSecret(header) else { return false }
        let probe: [String: String]? = await withCheckedContinuation { continuation in
            webView.evaluateJavaScript(YouTubeWebLogin.ytcfgProbeScript) { result, _ in
                continuation.resume(returning: YouTubeWebLogin.probeValues(result))
            }
        }
        if case .success = YouTubeWebLogin.captureSession(cookieHeader: header, probeResult: probe) { return true }
        return false
    }

    /// If a view returns blank (including from a cancelled app-link navigation or a lifecycle pause),
    /// reopen what is already there, or the last good page. Requires actual rendered content; a
    /// loading page is left alone. Nothing is reloaded when it isn't needed.
    private func recoverPageIfNeeded() {
        guard !webView.isLoading else { return }
        if let current = webView.url, let recovered = YouTubeWebLogin.embeddedWebURL(for: current) {
            loadRecovered(recovered)
            return
        }
        if let current = webView.url, !Self.isWebURL(current), current.scheme?.lowercased() != "about" {
            loadRecovered(lastWebURL ?? YouTubeWebLogin.startURL(for: mode))
            return
        }

        let current = webView.url
        let fallback = current.flatMap { Self.isWebURL($0) ? $0 : nil }
            ?? lastWebURL ?? YouTubeWebLogin.startURL(for: mode)
        webView.evaluateJavaScript(Self.blankPageProbeScript) { [weak self] result, _ in
            let status = result as? String ?? "unknown"
            Task { @MainActor [weak self] in
                guard let self, !self.webView.isLoading else { return }
                if status == "blank" { self.loadRecovered(fallback) }
            }
        }
    }

    private func loadRecovered(_ url: URL?) {
        let start = YouTubeWebLogin.startURL(for: mode)
        let target: URL
        if let url, let recovered = YouTubeWebLogin.embeddedWebURL(for: url), Self.isWebURL(recovered) {
            target = recovered
        } else if let url, Self.isWebURL(url) {
            target = url
        } else {
            target = lastWebURL ?? start
        }
        log("navigation-load", url: target)
        webView.load(URLRequest(url: target))
    }

    private func log(_ event: String, url: URL? = nil, detail: String? = nil) {
        var message = "sign-in web \(event)"
        if let safeURL = Self.safeLogURL(url) { message += " url=\(safeURL)" }
        if let detail { message += " \(detail)" }
        DebugLog.d("InnerTube", message)
    }

    private static func navigationTypeName(_ type: WKNavigationType) -> String {
        switch type {
        case .linkActivated: return "link"
        case .formSubmitted: return "formSubmitted"
        case .backForward: return "backForward"
        case .reload: return "reload"
        case .formResubmitted: return "formResubmitted"
        case .other: return "other"
        @unknown default: return "unknown"
        }
    }

    private static func failingURL(from error: NSError) -> URL? {
        if let value = error.userInfo[NSErrorFailingURLStringKey] as? String, let url = URL(string: value) { return url }
        if let value = error.userInfo[NSErrorFailingURLStringKey] as? URL { return value }
        if let url = error.userInfo["NSErrorFailingURLKey"] as? URL { return url }
        return nil
    }

    private static func isSupportedWebScheme(_ scheme: String) -> Bool {
        switch scheme.lowercased() {
        case "http", "https", "about", "blob", "data", "javascript": return true
        default: return false
        }
    }

    private static func isWebURL(_ url: URL?) -> Bool {
        guard let scheme = url?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    /// URLs suitable for diagnostics only: origin + path; queries, fragments, userinfo and opaque
    /// payloads are removed. Authentication codes/tokens/cookies never enter logs.
    private static func safeLogURL(_ url: URL?) -> String? {
        guard let url else { return nil }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "data" || scheme == "javascript" { return "\(scheme):<redacted>" }
        if scheme == "about" { return url.absoluteString }
        if scheme == "blob", let inner = URL(string: String(url.absoluteString.dropFirst(5))) {
            return "blob:\(safeLogURL(inner) ?? "<redacted>")"
        }
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        components.query = nil
        components.fragment = nil
        components.user = nil
        components.password = nil
        if scheme != "http" && scheme != "https" {
            return "\(scheme):<host=\(components.host ?? "redacted") path=\(components.path.isEmpty ? "" : "<path>")>"
        }
        return components.url?.absoluteString
    }

    private static let blankPageProbeScript = """
    (function () {
      try {
        if (!document.documentElement) return "blank";
        if (document.readyState === "loading") return "loading";
        var body = document.body;
        if (!body) return "blank";
        var text = (body.innerText || body.textContent || "").trim();
        var renderedControl = body.querySelector(
          "img,svg,canvas,iframe,input,button,a,video,audio,[role='button'],[role='link'],[role='textbox']"
        );
        if (text === "" && !renderedControl) return "blank";
        return "ok";
      } catch (e) {
        return "unknown";
      }
    })()
    """
}
#endif
