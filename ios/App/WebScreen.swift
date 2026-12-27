import SafariServices
import SwiftUI
import WebKit
import WidgetKit

@MainActor
final class WebModel: NSObject, ObservableObject {
    @Published private(set) var isDark = true
    weak var lock: AppLock?

    private let store = RecordStore()
    private var pendingScreen: String?
    private var isReady = false
    private(set) lazy var webView = makeWebView()

    private func makeWebView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        config.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "mygold")
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = UIColor(named: "LaunchBackground")
        view.scrollView.backgroundColor = view.backgroundColor
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.bounces = false
        view.allowsLinkPreview = false
        view.navigationDelegate = self
        view.uiDelegate = self
        #if DEBUG
        view.isInspectable = true
        #endif
        return view
    }

    /// Catatan disisipkan sebelum halaman berjalan, jadi harus dibaca ulang setiap kali halaman dimuat.
    func load() {
        isReady = false
        let content = webView.configuration.userContentController
        content.removeAllUserScripts()
        content.addUserScript(WKUserScript(source: startScript(), injectionTime: .atDocumentStart, forMainFrameOnly: true))
        webView.load(URLRequest(url: BundleSchemeHandler.home))
    }

    private func startScript() -> String {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let boot: [String: Any] = ["records": store.all(), "model": machine, "ios": UIDevice.current.systemVersion]
        let json = String(decoding: (try? JSONSerialization.data(withJSONObject: boot)) ?? Data("{}".utf8), as: UTF8.self)
        return """
        (() => {
          const boot = \(json);
          const records = new Map(Object.entries(boot.records || {}));
          const post = (action, data = {}) => window.webkit.messageHandlers.mygold.postMessage({ action, ...data });
          const storage = {
            getItem: k => records.has(String(k)) ? records.get(String(k)) : null,
            setItem: (k, v) => {
              records.set(String(k), String(v));
              post('simpan', { key: String(k), value: String(v) }).catch(() => window.showToast?.('BELUM tersimpan: memori iPhone penuh. Kosongkan sebagian, lalu coba lagi.'));
            },
            removeItem: k => { records.delete(String(k)); post('hapus', { key: String(k) }); },
            clear: () => { [...records.keys()].forEach(storage.removeItem); },
            key: i => [...records.keys()][i] ?? null,
            get length() { return records.size; }
          };
          Object.defineProperty(window, 'localStorage', { configurable: true, value: storage });
          window.MyGoldNative = { model: boot.model, ios: boot.ios, post };
        })();
        """
    }

    func open(screen: String) {
        guard ["beranda", "harga"].contains(screen) else { return }
        if isReady { webView.evaluateJavaScript("bukaDariWidget('\(screen)')") } else { pendingScreen = screen }
    }

    func dismissSheets() {
        webView.window?.rootViewController?.dismiss(animated: false)
    }

    private var presenter: UIViewController? {
        var top = webView.window?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }

    private func share(_ image: Data, name: String) throws {
        guard let presenter else { return }
        let url = URL.temporaryDirectory.appending(path: (name as NSString).lastPathComponent)
        try image.write(to: url)
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: url) }
        // Di iPad lembar ini berupa popover; tanpa titik asal, aplikasi langsung tertutup
        if let popover = sheet.popoverPresentationController, let view = presenter.view {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        presenter.present(sheet, animated: true)
    }
}

extension WebModel: WKScriptMessageHandlerWithReply {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) async -> (Any?, String?) {
        guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.protocol == BundleSchemeHandler.scheme,
              let body = message.body as? [String: Any], let action = body["action"] as? String else { return (nil, "ditolak") }
        do {
            switch action {
            case "simpan":
                guard let key = body["key"] as? String, let value = body["value"] as? String else { return (nil, "isi kurang") }
                try store.set(value, for: key)
            case "hapus":
                guard let key = body["key"] as? String else { return (nil, "isi kurang") }
                try store.remove(key)
            case "siap":
                isReady = true
                if let screen = pendingScreen { pendingScreen = nil; open(screen: screen) }
                #if DEBUG
                runTestScript()
                #endif
            case "tampilan":
                isDark = body["gelap"] as? Bool ?? false
            case "getar":
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case "bagikan":
                guard let text = body["png"] as? String, let image = Data(base64Encoded: text), let name = body["nama"] as? String else { return (nil, "gambar kosong") }
                try share(image, name: name)
            case "target":
                updateGoal(body)
            case "pengaturan":
                let reminder = await Reminder.current()
                return (["kunci": lock?.isEnabled ?? false, "namaKunci": AppLock.methodName ?? "",
                         "ingat": reminder.enabled, "tanggal": reminder.day, "jam": reminder.hour, "menit": reminder.minute], nil)
            case "kunci":
                return (await lock?.setEnabled(body["nyala"] as? Bool ?? false) ?? false, nil)
            case "pengingat":
                let reminder = Reminder(enabled: body["nyala"] as? Bool ?? false, day: body["tanggal"] as? Int ?? 1,
                                        hour: body["jam"] as? Int ?? 9, minute: body["menit"] as? Int ?? 0)
                return (await reminder.save(), nil)
            case "bukaSetelan":
                if let url = URL(string: UIApplication.openSettingsURLString) { await UIApplication.shared.open(url) }
            default:
                return (nil, "tidak dikenal")
            }
            return (true, nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    #if DEBUG
    /// Pengujian otomatis: menjalankan langkah di halaman, lalu menulis hasilnya ke berkas yang dibaca tes.
    private func runTestScript() {
        let env = ProcessInfo.processInfo.environment
        guard let script = env["UJI_JS"], let path = env["UJI_HASIL"] else { return }
        Task {
            var report: String
            do {
                let value = try await webView.callAsyncJavaScript(script, contentWorld: .page)
                let goal = SharedData.goal.map { "\($0.purpose) \($0.ownedGram)/\($0.targetGram)" } ?? "kosong"
                report = "\(value ?? "") | widget: \(goal) | galat kunci: \(AppLock.lastError)"
            } catch { report = "GAGAL: \(error)" }
            // Mesin uji bisa lambat menggambar; tunggu dua bingkai supaya tangkapan layar tidak kosong.
            _ = try? await webView.callAsyncJavaScript("await Promise.race([new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))), new Promise(r => setTimeout(r, 30000))])", contentWorld: .page)
            try? report.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }
    #endif

    private func updateGoal(_ body: [String: Any]) {
        let next: GoalSnapshot? = (body["tujuan"] as? String).map {
            GoalSnapshot(purpose: $0, targetGram: body["target"] as? Double ?? 0, ownedGram: body["punya"] as? Double ?? 0,
                         hidden: body["sembunyi"] as? Bool ?? false)
        }
        guard next != SharedData.goal else { return }
        SharedData.goal = next
        WidgetCenter.shared.reloadTimelines(ofKind: "GoalWidget")
    }
}

extension WebModel: WKNavigationDelegate, WKUIDelegate {
    // iOS boleh menghentikan halaman saat memori sempit; muat lagi supaya layar tidak kosong.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        if action.targetFrame == nil { return .allow } // diteruskan ke createWebViewWith
        return url.scheme == BundleSchemeHandler.scheme || url.scheme == "about" ? .allow : .cancel
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = action.request.url else { return nil }
        if url.scheme == BundleSchemeHandler.scheme {
            presenter?.present(UINavigationController(rootViewController: PageController(url: url)), animated: true)
        } else if url.scheme == "https" {
            presenter?.present(SFSafariViewController(url: url), animated: true)
        }
        return nil
    }
}

/// Halaman bacaan yang ikut dibawa aplikasi, misalnya Kebijakan Privasi.
final class PageController: UIViewController, WKNavigationDelegate {
    private let url: URL

    init(url: URL) {
        self.url = url
        super.init(nibName: nil, bundle: nil)
        title = "Kebijakan Privasi"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Selesai", primaryAction: UIAction(title: "Selesai") { [weak self] _ in self?.dismiss(animated: true) })
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        let page = WKWebView(frame: .zero, configuration: config)
        page.navigationDelegate = self
        page.load(URLRequest(url: url))
        view = page
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let link = action.request.url else { return .cancel }
        if link.lastPathComponent == url.lastPathComponent { return .allow }
        if link.scheme == BundleSchemeHandler.scheme { dismiss(animated: true) } else { await UIApplication.shared.open(link) }
        return .cancel
    }
}

struct WebScreen: UIViewRepresentable {
    let model: WebModel

    func makeUIView(context: Context) -> WKWebView {
        model.load()
        return model.webView
    }

    func updateUIView(_ view: WKWebView, context: Context) {}
}
