import SwiftUI
import WebKit

/// Serves the planner's own files from inside the app, so it opens without internet.
final class Files: NSObject, WKURLSchemeHandler {
    static let scheme = "planner"
    static let home = URL(string: "planner://app/index.html")!
    private let types = ["html": "text/html", "js": "text/javascript", "css": "text/css", "jpg": "image/jpeg", "woff2": "font/woff2", "png": "image/png"]
    func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
        guard let u = t.request.url, let www = Bundle.main.resourceURL?.appendingPathComponent("www") else { return }
        let f = www.appendingPathComponent(u.path).standardizedFileURL
        let own = u.path.hasPrefix("/img/") ? Hub.shared.picture(String(u.path.dropFirst(5))) : nil
        guard f.path.hasPrefix(www.standardizedFileURL.path + "/"), let d = own ?? (try? Data(contentsOf: f)), let type = types[f.pathExtension] else {
            t.didReceive(HTTPURLResponse(url: u, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil)!); t.didFinish(); return
        }
        t.didReceive(HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type + (type.hasPrefix("text") ? "; charset=utf-8" : ""), "Content-Length": "\(d.count)", "Cache-Control": "no-cache"])!)
        t.didReceive(d); t.didFinish()
    }
    func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
}

struct PlannerWeb: UIViewRepresentable {
    func makeCoordinator() -> Guide { Guide() }
    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(Files(), forURLScheme: Files.scheme)
        c.mediaTypesRequiringUserActionForPlayback = []; c.allowsInlineMediaPlayback = true
        c.userContentController.add(Hub.shared, name: "nat")
        c.userContentController.addUserScript(Hub.shared.startScript())
        let w = WKWebView(frame: .zero, configuration: c)
        w.navigationDelegate = context.coordinator; w.uiDelegate = context.coordinator
        w.isOpaque = false; w.backgroundColor = UIColor(red: 0.027, green: 0.031, blue: 0.051, alpha: 1); w.underPageBackgroundColor = w.backgroundColor
        w.scrollView.contentInsetAdjustmentBehavior = .never; w.scrollView.bounces = false; w.allowsLinkPreview = false
        #if DEBUG
        w.isInspectable = true
        #endif
        Hub.shared.web = w
        w.load(URLRequest(url: Files.home))
        return w
    }
    func updateUIView(_ w: WKWebView, context: Context) {}
    static func dismantleUIView(_ w: WKWebView, coordinator: Guide) {
        w.stopLoading(); w.navigationDelegate = nil; w.uiDelegate = nil; w.configuration.userContentController.removeScriptMessageHandler(forName: "nat")
    }

    final class Guide: NSObject, WKNavigationDelegate, WKUIDelegate {
        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            guard let u = a.request.url else { return decisionHandler(.cancel) }
            if u.scheme == Files.scheme { return decisionHandler(.allow) }
            if u.scheme == "https", a.navigationType == .linkActivated { UIApplication.shared.open(u) }
            decisionHandler(.cancel)
        }
        func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let u = a.request.url, u.scheme == "https" { UIApplication.shared.open(u) }
            return nil
        }
        /// iPadOS can stop the page to free memory. Start it again with the newest saved data.
        func webViewWebContentProcessDidTerminate(_ w: WKWebView) {
            let c = w.configuration.userContentController; c.removeAllUserScripts(); c.addUserScript(Hub.shared.startScript()); w.load(URLRequest(url: Files.home))
        }
    }
}
