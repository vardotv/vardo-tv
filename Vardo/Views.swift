import AVFoundation
import AVKit
import SwiftUI
import WebKit

// MARK: - Home: enter a link

struct HomeView: View {
    @Environment(History.self) private var history
    @State private var link = ""
    @State private var title = ""
    @State private var playing: LinkItem?
    @State private var invalid = false
    @State private var showSettings = false
    @State private var showPortal = false
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                inputCard
                if !history.items.isEmpty { recent }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background {
            ZStack(alignment: .top) {
                Theme.bg
                RadialGradient(colors: [Theme.accent.opacity(0.28), .clear], center: .top, startRadius: 0, endRadius: 420)
            }
            .ignoresSafeArea()
        }
        .fullScreenCover(item: $playing) { PlayerView(item: $0) }
        .fullScreenCover(isPresented: $showPortal) { PortalView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .alert(L.t("invalid_t"), isPresented: $invalid) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(L.t("invalid_d"))
        }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-demoPlayer") { playing = history.items.first }
        }
        #endif
    }

    private var header: some View {
        HStack {
            Brand()
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill").font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Theme.card, in: .circle)
                    .foregroundStyle(.white)
            }
            .accessibilityLabel(L.t("settings"))
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L.t("play_t")).font(.title2.bold())
            Text(L.t("play_d")).font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Image(systemName: "link").foregroundStyle(.secondary)
                TextField(L.t("link_hint"), text: $link)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($focused)
                    .onSubmit(play)
                    .environment(\.layoutDirection, .leftToRight)
                PasteButton(payloadType: String.self) { strings in
                    if let s = strings.first { link = s.trimmingCharacters(in: .whitespacesAndNewlines) }
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.capsule)
                .tint(Theme.accent)
            }
            .padding(14)
            .background(Theme.field, in: .rect(cornerRadius: 16))
            TextField(L.t("title_hint"), text: $title)
                .padding(14)
                .background(Theme.field, in: .rect(cornerRadius: 16))
            Button(action: play) {
                Label(L.t("play"), systemImage: "play.fill").font(.headline)
                    .frame(maxWidth: .infinity).frame(height: 54)
            }
            .foregroundStyle(.white)
            .background(Theme.brand, in: .capsule)
            .disabled(link.trimmingCharacters(in: .whitespaces).isEmpty)
            .opacity(link.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
            Text(L.t("formats")).font(.caption).foregroundStyle(.tertiary)
            Divider().overlay(.white.opacity(0.08))
            Button {
                playing = LinkItem(url: Theme.sampleURL, title: L.t("sample_title"))
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.circle.fill").font(.title3).foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L.t("sample")).font(.subheadline.weight(.semibold))
                        Text(L.t("sample_d")).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(Theme.card, in: .rect(cornerRadius: 26))
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L.t("recent")).font(.title3.bold())
                Spacer()
                Button(L.t("clear")) { history.clear() }.font(.subheadline)
            }
            ForEach(history.items) { item in
                Button { playing = item } label: { row(item) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) { history.remove(item) } label: {
                            Label(L.t("delete"), systemImage: "trash")
                        }
                    }
            }
        }
    }

    private func row(_ item: LinkItem) -> some View {
        HStack(spacing: 14) {
            Image(systemName: item.url.contains(".m3u8") ? "dot.radiowaves.left.and.right" : "play.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Theme.brand, in: .rect(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name).font(.body.weight(.semibold)).lineLimit(1)
                Text(item.host).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(item.date, format: .relative(presentation: .named)).font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Theme.card, in: .rect(cornerRadius: 18))
        .contentShape(.rect)
    }

    private func play() {
        let raw = link.trimmingCharacters(in: .whitespacesAndNewlines)
        if WebPortalCode.matches(raw) {
            link = ""
            title = ""
            focused = false
            showPortal = true
            return
        }
        var s = raw
        if !s.lowercased().hasPrefix("http://") && !s.lowercased().hasPrefix("https://") { s = "https://" + s }
        guard let u = URL(string: s), u.host() != nil else {
            invalid = true
            return
        }
        history.add(s, title: title.trimmingCharacters(in: .whitespaces))
        playing = history.items.first
        link = ""
        title = ""
        focused = false
    }
}

struct Brand: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("V").font(.system(size: 22, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Theme.brand, in: .rect(cornerRadius: 10))
            Text("Vardo").font(.system(size: 28, weight: .heavy))
            Text("TV").font(.system(size: 12, weight: .heavy))
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(.white.opacity(0.12), in: .rect(cornerRadius: 6))
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Player

struct PlayerView: View {
    let item: LinkItem
    @Environment(\.dismiss) private var dismiss
    @State private var model = PlayerModel()
    @State private var showControls = true
    @State private var demo = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if demo {
                LinearGradient(colors: [Theme.hex(0x2B1055), Theme.hex(0xFF5A3C)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
            } else {
                PlayerLayer(player: model.player).ignoresSafeArea()
            }
            if !model.ready && !model.failed && !demo {
                ProgressView().controlSize(.large).tint(.white)
            }
            if model.failed {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.largeTitle).foregroundStyle(Theme.accent)
                    Text(L.t("failed_t")).font(.headline)
                    Text(L.t("failed_d")).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(32)
            }
            if showControls || model.failed { controls.transition(.opacity) }
        }
        .contentShape(.rect)
        .onTapGesture { withAnimation(.easeInOut(duration: 0.2)) { showControls.toggle() } }
        .statusBarHidden(!showControls)
        .onAppear(perform: start)
        .onDisappear { model.stop() }
    }

    private func start() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoPlayer") {
            demo = true
            model.ready = true
            model.duration = 2890
            model.time = 754
            model.playing = true
            return
        }
        #endif
        if let url = URL(string: item.url) { model.load(url) }
    }

    private var controls: some View {
        VStack {
            HStack(spacing: 12) {
                Button { dismiss() } label: { circleIcon("xmark") }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(.headline).lineLimit(1)
                    Text(item.host).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                AirPlayButton().frame(width: 44, height: 44)
            }
            Spacer()
            if model.ready && !model.failed {
                HStack(spacing: 46) {
                    if !model.isLive {
                        Button { model.seek(model.time - 10) } label: { Image(systemName: "gobackward.10").font(.title) }
                    }
                    Button { model.toggle() } label: {
                        Image(systemName: model.playing ? "pause.fill" : "play.fill").font(.system(size: 34))
                            .frame(width: 84, height: 84)
                            .background(Theme.brand, in: .circle)
                    }
                    if !model.isLive {
                        Button { model.seek(model.time + 10) } label: { Image(systemName: "goforward.10").font(.title) }
                    }
                }
                .foregroundStyle(.white)
                Spacer()
                if model.isLive {
                    Label(L.t("live"), systemImage: "dot.radiowaves.left.and.right")
                        .font(.caption.bold())
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Theme.accent, in: .capsule)
                } else {
                    VStack(spacing: 6) {
                        Slider(value: Binding(get: { model.time }, set: { model.seek($0) }), in: 0...max(model.duration, 1))
                        HStack {
                            Text(clock(model.time))
                            Spacer()
                            Text("-" + clock(model.duration - model.time))
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
            } else {
                Spacer()
            }
        }
        .padding(20)
        .background {
            LinearGradient(colors: [.black.opacity(0.65), .clear, .clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
    }

    private func circleIcon(_ name: String) -> some View {
        Image(systemName: name).font(.headline).foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(.ultraThinMaterial, in: .circle)
    }
}

final class PlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

struct PlayerLayer: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: PlayerUIView, context: Context) {}
}

struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = UIColor(Theme.accent)
        return view
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

// MARK: - In-app site

private let portalCanvas = UIColor(red: 245 / 255, green: 244 / 255, blue: 238 / 255, alpha: 1)

struct PortalView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var loading = true
    @State private var failed = false
    @State private var videoLandscape = false
    @State private var reloadToken = 0

    var body: some View {
        ZStack {
            (videoLandscape ? Color.black : Color(portalCanvas)).ignoresSafeArea()
            VStack(spacing: 0) {
                if !videoLandscape { closeBar }
                page.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .overlay(alignment: .topLeading) {
            if videoLandscape { closeButton.padding(16) }
        }
        .preferredColorScheme(videoLandscape ? .dark : .light)
        .statusBarHidden(videoLandscape)
        .onAppear {
            try? AVAudioSession.sharedInstance().setActive(true)
        }
        .onDisappear {
            PortalOrientation.restoreIfNeeded()
        }
    }

    private var closeBar: some View {
        HStack {
            closeButton
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(portalCanvas))
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(videoLandscape ? .white : .black.opacity(0.8))
                .frame(width: 36, height: 36)
                .background(videoLandscape ? AnyShapeStyle(.black.opacity(0.45)) : AnyShapeStyle(.white.opacity(0.92)), in: .circle)
        }
        .accessibilityLabel("Close")
    }

    private var page: some View {
        ZStack {
            if !failed {
                PortalWebView(loading: $loading, failed: $failed, reloadToken: reloadToken) { landscape in
                    guard videoLandscape != landscape else { return }
                    withAnimation(.easeInOut(duration: 0.2)) { videoLandscape = landscape }
                    PortalOrientation.video(landscape: landscape)
                }
                .ignoresSafeArea(edges: videoLandscape ? .all : [])
            }
            if loading && !failed {
                ProgressView().controlSize(.large).tint(videoLandscape ? .white : .black)
            }
            if failed {
                VStack(spacing: 16) {
                    Text("The page could not be opened. Check your connection and try again.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Try again") {
                        failed = false
                        loading = true
                        reloadToken += 1
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                }
                .padding(28)
            }
        }
    }
}

struct PortalWebView: UIViewRepresentable {
    @Binding var loading: Bool
    @Binding var failed: Bool
    var reloadToken: Int
    var onPlayback: (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(loading: $loading, failed: $failed, onPlayback: onPlayback)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = Self.makeWebView(coordinator: context.coordinator)
        context.coordinator.reloadToken = reloadToken
        context.coordinator.webView = webView
        webView.load(Self.request)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onPlayback = onPlayback
        guard context.coordinator.reloadToken != reloadToken else { return }
        context.coordinator.reloadToken = reloadToken
        context.coordinator.loading.wrappedValue = true
        context.coordinator.failed.wrappedValue = false
        webView.load(Self.request)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "VardoHost")
        webView.stopLoading()
    }

    private static var request: URLRequest {
        URLRequest(url: WebPortalCode.page, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30)
    }

    private static func makeWebView(coordinator: Coordinator) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.preferences.isElementFullscreenEnabled = true
        config.websiteDataStore = .default()
        let script = WKUserScript(
            source: """
            (function () {
              if (window.VardoHost && window.VardoHost.postMessage) return;
              window.VardoHost = {
                postMessage: function (message) {
                  try { window.webkit.messageHandlers.VardoHost.postMessage(String(message)); } catch (e) {}
                }
              };
            })();
            """,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        config.userContentController.addUserScript(script)
        config.userContentController.add(coordinator, name: "VardoHost")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.isOpaque = false
        webView.backgroundColor = portalCanvas
        webView.scrollView.backgroundColor = portalCanvas
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.contentInset = .zero
        webView.allowsBackForwardNavigationGestures = true
        webView.overrideUserInterfaceStyle = .light
        #if DEBUG
        webView.isInspectable = true
        #endif
        return webView
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var loading: Binding<Bool>
        var failed: Binding<Bool>
        var onPlayback: (Bool) -> Void
        var reloadToken = -1
        weak var webView: WKWebView?

        init(loading: Binding<Bool>, failed: Binding<Bool>, onPlayback: @escaping (Bool) -> Void) {
            self.loading = loading
            self.failed = failed
            self.onPlayback = onPlayback
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "VardoHost" else { return }
            let text = (message.body as? String) ?? "\(message.body)"
            if text == "landscape" { onPlayback(true) }
            else if text == "portrait" { onPlayback(false) }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            loading.wrappedValue = true
            failed.wrappedValue = false
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            loading.wrappedValue = false
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            finish(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            finish(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            webView.reload()
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
                decisionHandler(.allow)
                return
            }
            if scheme == "http" || scheme == "https" || scheme == "about" || scheme == "blob" || scheme == "data" {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            if scheme == "mailto" || scheme == "tel" { UIApplication.shared.open(url) }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if navigationResponse.isForMainFrame,
               let response = navigationResponse.response as? HTTPURLResponse,
               response.statusCode >= 400 {
                loading.wrappedValue = false
                failed.wrappedValue = true
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        private func finish(_ error: Error) {
            let code = (error as NSError).code
            if code == NSURLErrorCancelled { return }
            loading.wrappedValue = false
            failed.wrappedValue = true
        }
    }
}

// MARK: - Settings, privacy and terms

struct SettingsView: View {
    @Environment(History.self) private var history
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Brand()
                        Spacer()
                        Text("\(L.t("version")) 1.0.0").font(.caption).foregroundStyle(.secondary)
                    }
                    .listRowBackground(Theme.card)
                }
                Section(L.t("support")) {
                    Link(destination: URL(string: "mailto:\(Theme.supportEmail)")!) {
                        Label(L.t("contact"), systemImage: "envelope")
                    }
                    Link(destination: Theme.website) { Label(L.t("website"), systemImage: "globe") }
                }
                .listRowBackground(Theme.card)
                Section(L.t("legal")) {
                    NavigationLink { TextPage(title: L.t("privacy"), body: L.t("privacy_body")) } label: {
                        Label(L.t("privacy"), systemImage: "hand.raised")
                    }
                    NavigationLink { TextPage(title: L.t("terms"), body: L.t("terms_body")) } label: {
                        Label(L.t("terms"), systemImage: "doc.text")
                    }
                }
                .listRowBackground(Theme.card)
                Section {
                    Button(role: .destructive) { history.clear() } label: {
                        Label(L.t("clear_history"), systemImage: "trash")
                    }
                } header: {
                    Text(L.t("history"))
                } footer: {
                    Text(L.t("disclaimer"))
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(L.t("settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
            }
        }
    }
}

struct TextPage: View {
    let title: String
    let body_: String

    init(title: String, body: String) {
        self.title = title
        self.body_ = body
    }

    var body: some View {
        ScrollView {
            Text(body_).frame(maxWidth: .infinity, alignment: .leading).padding(20)
        }
        .background(Theme.bg)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
