import UIKit
import WebKit

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

final class WebViewController: UIViewController {
    private var webView: WKWebView!
    private var statusBarHiddenState: Bool = false
    private var statusBarDarkIcons: Bool = true
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    override var prefersStatusBarHidden: Bool {
        return statusBarHiddenState
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return statusBarDarkIcons ? .darkContent : .lightContent
    }

    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation {
        return .fade
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let defaultBg = UIColor(hex: "#FBF7EC") ?? .systemBackground
        view.backgroundColor = defaultBg

        let userContentController = WKUserContentController()
        let weakHandler = WeakScriptMessageHandler(delegate: self)
        userContentController.add(weakHandler, name: "statusBar")
        userContentController.add(weakHandler, name: "fileExport")

        let bridgeScript = WKUserScript(
            source: Self.iosBridgeJavaScript,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        userContentController.addUserScript(bridgeScript)

        let config = WKWebViewConfiguration()
        config.userContentController = userContentController
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.setURLSchemeHandler(LocalAssetSchemeHandler(), forURLScheme: LocalAssetSchemeHandler.scheme)

        let wv = WKWebView(frame: view.bounds, configuration: config)
        wv.translatesAutoresizingMaskIntoConstraints = false
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.isOpaque = false
        wv.backgroundColor = defaultBg
        wv.scrollView.backgroundColor = defaultBg
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.scrollView.bounces = false
        wv.allowsBackForwardNavigationGestures = false

        view.addSubview(wv)
        NSLayoutConstraint.activate([
            wv.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            wv.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wv.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        self.webView = wv
        wv.load(URLRequest(url: LocalAssetSchemeHandler.entryURL))
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "statusBar")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "fileExport")
    }

    private func applyThemeAppearance(hex: String?, darkIcons: Bool?, hidden: Bool?) {
        if let hex = hex, let color = UIColor(hex: hex) {
            view.backgroundColor = color
            webView.backgroundColor = color
            webView.scrollView.backgroundColor = color
            view.window?.backgroundColor = color
        }
        if let darkIcons = darkIcons {
            statusBarDarkIcons = darkIcons
        }
        if let hidden = hidden {
            statusBarHiddenState = hidden
        }
        UIView.animate(withDuration: 0.2) {
            self.setNeedsStatusBarAppearanceUpdate()
        }
    }

    private func presentShareSheet(for fileURL: URL) {
        let activityVC = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        present(activityVC, animated: true)
    }

    private func exportDirectoryURL() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("MannaExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func sanitizedFilename(_ raw: String) -> String {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        return cleaned.isEmpty ? "Manna_export.dat" : cleaned
    }

    private static let iosBridgeJavaScript: String = #"""
    (function () {
      try {
        Object.defineProperty(window.navigator, 'standalone', {
          get: function () { return true; },
          configurable: true
        });
      } catch (e) {}

      try {
        localStorage.setItem('manna-ios-a2hs-dismissed', '1');
      } catch (e) {}

      function postStatusBar(payload) {
        try {
          if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.statusBar) {
            window.webkit.messageHandlers.statusBar.postMessage(payload);
          }
        } catch (e) {}
      }

      window.Capacitor = window.Capacitor || {};
      window.Capacitor.Plugins = window.Capacitor.Plugins || {};
      window.Capacitor.Plugins.StatusBar = {
        hide: function () {
          postStatusBar({ action: 'hide' });
          return Promise.resolve();
        },
        show: function () {
          postStatusBar({ action: 'show' });
          return Promise.resolve();
        },
        setStyle: function (opts) {
          var isDarkIcons = !opts || opts.style !== 'DARK';
          postStatusBar({ action: 'style', darkIcons: isDarkIcons });
          return Promise.resolve();
        },
        setBackgroundColor: function (opts) {
          if (opts && opts.color) {
            postStatusBar({ action: 'color', color: String(opts.color) });
          }
          return Promise.resolve();
        }
      };

      var THEME_MAP = {
        paper: { color: '#f6f5f0', darkIcons: true },
        warmpaper: { color: '#fbf7ec', darkIcons: true },
        sepia: { color: '#f4ecd8', darkIcons: true },
        green: { color: '#e3eddf', darkIcons: true },
        night: { color: '#181c1a', darkIcons: false }
      };

      function syncThemeFromDom() {
        var theme = document.documentElement.getAttribute('data-theme') || 'warmpaper';
        var item = THEME_MAP[theme] || THEME_MAP.warmpaper;
        postStatusBar({ action: 'theme', color: item.color, darkIcons: item.darkIcons });
      }

      document.addEventListener('DOMContentLoaded', function () {
        syncThemeFromDom();
        try {
          var observer = new MutationObserver(syncThemeFromDom);
          observer.observe(document.documentElement, {
            attributes: true,
            attributeFilter: ['data-theme']
          });
        } catch (e) {}
      });

      document.addEventListener('click', function (ev) {
        try {
          var a = ev.target && ev.target.closest ? ev.target.closest('a[download]') : null;
          if (!a) return;
          var href = a.getAttribute('href') || '';
          var filename = a.getAttribute('download') || 'Manna_export';
          if (href.indexOf('data:') === 0) {
            ev.preventDefault();
            window.webkit.messageHandlers.fileExport.postMessage({
              filename: filename,
              dataUrl: href
            });
          } else if (href.indexOf('blob:') === 0) {
            ev.preventDefault();
            fetch(href).then(function (r) { return r.blob(); }).then(function (blob) {
              var reader = new FileReader();
              reader.onloadend = function () {
                if (typeof reader.result === 'string') {
                  window.webkit.messageHandlers.fileExport.postMessage({
                    filename: filename,
                    dataUrl: reader.result
                  });
                }
              };
              reader.readAsDataURL(blob);
            }).catch(function () {});
          }
        } catch (e) {}
      }, true);
    })();
    """#
}

extension WebViewController: WKScriptMessageHandler {
    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        if message.name == "statusBar", let body = message.body as? [String: Any] {
            let action = body["action"] as? String ?? ""
            switch action {
            case "hide":
                applyThemeAppearance(hex: nil, darkIcons: nil, hidden: true)
            case "show":
                applyThemeAppearance(hex: nil, darkIcons: nil, hidden: false)
            case "style":
                applyThemeAppearance(hex: nil, darkIcons: body["darkIcons"] as? Bool, hidden: nil)
            case "color":
                applyThemeAppearance(hex: body["color"] as? String, darkIcons: nil, hidden: nil)
            case "theme":
                applyThemeAppearance(
                    hex: body["color"] as? String,
                    darkIcons: body["darkIcons"] as? Bool,
                    hidden: nil
                )
            default:
                break
            }
            return
        }

        if message.name == "fileExport",
           let body = message.body as? [String: Any],
           let dataUrl = body["dataUrl"] as? String,
           let commaIndex = dataUrl.firstIndex(of: ",") {
            let filename = sanitizedFilename(body["filename"] as? String ?? "Manna_export.dat")
            let meta = String(dataUrl[..<commaIndex])
            let payload = String(dataUrl[dataUrl.index(after: commaIndex)...])
            let fileData: Data?
            if meta.contains(";base64") {
                fileData = Data(base64Encoded: payload, options: .ignoreUnknownCharacters)
            } else {
                fileData = payload.removingPercentEncoding?.data(using: .utf8) ?? payload.data(using: .utf8)
            }
            guard let data = fileData else { return }
            let destURL = exportDirectoryURL().appendingPathComponent(filename)
            try? FileManager.default.removeItem(at: destURL)
            do {
                try data.write(to: destURL, options: .atomic)
                presentShareSheet(for: destURL)
            } catch {}
        }
    }
}

extension WebViewController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }

        guard let url = navigationAction.request.url,
              let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }

        if scheme == LocalAssetSchemeHandler.scheme || scheme == "about" || scheme == "blob" || scheme == "data" {
            decisionHandler(.allow)
            return
        }

        if (scheme == "http" || scheme == "https") && navigationAction.navigationType == .linkActivated {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        if scheme == "mailto" || scheme == "tel" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        download.delegate = self
    }

    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        download.delegate = self
    }
}

extension WebViewController: WKDownloadDelegate {
    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let destURL = exportDirectoryURL().appendingPathComponent(sanitizedFilename(suggestedFilename))
        try? FileManager.default.removeItem(at: destURL)
        downloadDestinations[ObjectIdentifier(download)] = destURL
        completionHandler(destURL)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let destURL = downloadDestinations.removeValue(forKey: ObjectIdentifier(download)) else {
            return
        }
        DispatchQueue.main.async {
            self.presentShareSheet(for: destURL)
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
    }
}

extension WebViewController: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            let scheme = url.scheme?.lowercased() ?? ""
            if scheme == "http" || scheme == "https" {
                UIApplication.shared.open(url)
            } else {
                webView.load(navigationAction.request)
            }
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: "Manna", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let alert = UIAlertController(title: "Manna", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        let alert = UIAlertController(title: "Manna", message: prompt, preferredStyle: .alert)
        alert.addTextField { tf in
            tf.text = defaultText
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        if origin.protocol == LocalAssetSchemeHandler.scheme {
            decisionHandler(.grant)
        } else {
            decisionHandler(.prompt)
        }
    }
}

private extension UIColor {
    convenience init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let rgb = UInt64(cleaned, radix: 16) else {
            return nil
        }
        self.init(
            red: CGFloat((rgb & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((rgb & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(rgb & 0x0000FF) / 255.0,
            alpha: 1.0
        )
    }
}
