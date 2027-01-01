import SwiftUI
import WebKit
import WidgetKit
import Security
import UserNotifications

/// Joins the planner page and the iPad: storage, the private link, alerts, widgets and drawing pages.
@MainActor
final class Hub: NSObject, ObservableObject, WKScriptMessageHandler {
    static let shared = Hub()
    @Published var asking: String?
    weak var web: WKWebView?
    @Published private(set) var ready = false
    /// Goes up when the page has to be started again.
    @Published private(set) var turn = 0
    private var waiting: [String] = []
    private let disk = DispatchQueue(label: "planner.disk", qos: .utility)
    private var alertsNow = ""

    static let folder: URL = {
        let u = URL.applicationSupportDirectory.appendingPathComponent("Planner", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    private func read(_ n: String) -> String {
        guard let d = try? Data(contentsOf: Self.folder.appendingPathComponent(n)), (try? JSONSerialization.jsonObject(with: d)) != nil else { return "null" }
        return String(decoding: d, as: UTF8.self)
    }
    private func write(_ n: String, _ s: String) {
        let u = Self.folder.appendingPathComponent(n)
        disk.async { try? Data(s.utf8).write(to: u, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }
    /// Note pages are one small file each, so writing on one page never rewrites the rest.
    static func safe(_ id: String) -> Bool { !id.isEmpty && id.count < 90 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "_" || $0 == "-") } && !id.hasPrefix(".") }
    private static func sub(_ n: String) -> URL { let u = folder.appendingPathComponent(n, isDirectory: true); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }
    private func pages() -> String {
        let l = (try? FileManager.default.contentsOfDirectory(at: Self.sub("pages"), includingPropertiesForKeys: nil)) ?? []
        return "{" + l.filter { $0.pathExtension == "json" }.compactMap { u in
            guard let d = try? Data(contentsOf: u), (try? JSONSerialization.jsonObject(with: d)) != nil else { return nil }
            return Self.js(u.deletingPathExtension().lastPathComponent) + ":" + String(decoding: d, as: UTF8.self)
        }.joined(separator: ",") + "}"
    }
    private func keepPage(_ v: String) {
        struct P: Decodable { var id: String }
        guard let p = try? JSONDecoder().decode(P.self, from: Data(v.utf8)), Self.safe(p.id) else { return }
        write("pages/\(p.id).json", v)
    }
    private func keepPicture(_ v: String) {
        struct P: Decodable { var id: String; var j: String }
        guard let p = try? JSONDecoder().decode(P.self, from: Data(v.utf8)), Self.safe(p.id), let c = p.j.firstIndex(of: ","), let d = Data(base64Encoded: String(p.j[p.j.index(after: c)...])) else { return }
        let u = Self.sub("img").appendingPathComponent(p.id + ".jpg")
        disk.async { try? d.write(to: u, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }
    func picture(_ name: String) -> Data? {
        guard name.hasSuffix(".jpg"), Self.safe(name) else { return nil }
        disk.sync {}; return try? Data(contentsOf: Self.sub("img").appendingPathComponent(name))
    }
    private func share(_ v: String) {
        struct S: Decodable { var n: String; var j: String }
        guard let s = try? JSONDecoder().decode(S.self, from: Data(v.utf8)), let d = Data(base64Encoded: s.j), var top = web?.window?.rootViewController else { return }
        let u = FileManager.default.temporaryDirectory.appendingPathComponent(s.n.filter { $0.isLetter || $0.isNumber || " ._-".contains($0) })
        guard (try? d.write(to: u)) != nil else { return }
        while let p = top.presentedViewController { top = p }
        let a = UIActivityViewController(activityItems: [u], applicationActivities: nil)
        a.popoverPresentationController?.sourceView = top.view; a.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: 90, width: 1, height: 1)
        top.present(a, animated: true)
    }
    static func js(_ s: String) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: [s]), let a = String(data: d, encoding: .utf8) else { return "\"\"" }
        return String(a.dropFirst().dropLast())
    }

    /// Runs before the page: hands it everything saved on this iPad.
    func startScript() -> WKUserScript {
        _ = Self.sub("pages"); disk.sync {}
        if ready { ready = false }
        let s = """
        window.NAT={data:\(read("planner.json")),pgs:\(pages()),sync:\(read("sync.json")),link:\(Self.js(Keychain.get("link") ?? "")),bio:\(Self.js(Lock.shared.name)),lock:\(Lock.shared.on),
        post(t,v){window.webkit.messageHandlers.nat.postMessage([t,String(v)])}};
        try{Object.defineProperty(navigator,'clipboard',{value:{writeText:async t=>NAT.post('copy',t)}})}catch{}
        """
        return WKUserScript(source: s, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard m.webView === web, m.frameInfo.isMainFrame, m.frameInfo.securityOrigin.protocol == Files.scheme, let a = m.body as? [String], a.count == 2 else { return }
        let v = a[1]
        switch a[0] {
        case "save": write("planner.json", v)
        case "sync": write("sync.json", v)
        case "link": Keychain.set(v.isEmpty ? nil : v, "link")
        case "copy": UIPasteboard.general.string = v
        case "lock": Lock.shared.on = !v.isEmpty
        case "ask": Alerts.ask()
        case "brief": brief(v)
        case "ink": InkPage.present(v)
        case "pg": keepPage(v)
        case "img": keepPicture(v)
        case "share": share(v)
        case "ready": ready = true; print("PLANNER ready"); waiting.forEach(run); waiting = []; Tests.go()
        case "log": print("PLANNER " + v)
        default: break
        }
    }
    /// iPadOS now and then never starts the page, which leaves a black screen. Start it again instead of waiting for ever.
    func watch() async {
        let waits = [12, 25, 45]; guard !ready, turn < waits.count else { return }
        try? await Task.sleep(for: .seconds(waits[turn]))
        guard !Task.isCancelled, !ready else { return }
        print("PLANNER starting the page again"); turn += 1
    }
    func run(_ s: String) {
        guard ready, let web else { waiting.append(s); return }
        web.evaluateJavaScript(s + "\n;null") { _, e in if let e { print("PLANNER js error", e) } }
    }

    private func brief(_ v: String) {
        struct In: Codable { var alerts: [Alerts.Item]; var widget: Brief }
        guard let i = try? JSONDecoder().decode(In.self, from: Data(v.utf8)) else { print("PLANNER brief unreadable"); return }
        i.widget.save(); print("PLANNER widget file", Brief.load()?.next.count ?? -1, "alerts", i.alerts.count); WidgetCenter.shared.reloadAllTimelines()
        let key = i.alerts.map { "\($0.id)\($0.at)\($0.t)\($0.b)" }.joined()
        if key != alertsNow { alertsNow = key; Alerts.set(i.alerts) }
    }

    // MARK: Private link

    static func valid(_ s: String) -> Bool {
        if s.range(of: #"^https://[A-Za-z0-9.-]+/c/[a-f0-9]{48}$"#, options: .regularExpression) != nil { return true }
        #if DEBUG
        return s.range(of: #"^http://localhost:\d+/c/[a-f0-9]{48}$"#, options: .regularExpression) != nil
        #else
        return false
        #endif
    }
    func open(_ url: URL) {
        guard url.scheme == "planner27" else { return }
        if url.host() == "link", let u = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "u" })?.value, Self.valid(u) { asking = u }
        else if let p = url.host(), ["today", "week", "school", "spanish", "body", "fit", "money"].contains(p) { run("go('\(p)')") }
    }
    func connect(_ u: String) { asking = nil; run("NAT.setLink(\(Self.js(u)))") }

    /// Leaving the app: save and send the last changes.
    func leaving() {
        var id = UIBackgroundTaskIdentifier.invalid
        let end = { if id != .invalid { UIApplication.shared.endBackgroundTask(id); id = .invalid } }
        id = UIApplication.shared.beginBackgroundTask { end() }
        run("NAT.bye()")
        Task { try? await Task.sleep(for: .seconds(12)); end() }
    }
}

enum Keychain {
    /// Some ways of signing the app leave it without a keychain. Then the value stays in the app's own protected folder.
    private static func spare(_ k: String) -> URL { URL.applicationSupportDirectory.appendingPathComponent("Planner/\(k).txt") }
    private static func q(_ k: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "planner", kSecAttrAccount as String: k] }
    static func get(_ k: String) -> String? {
        var o: AnyObject?; var a = q(k); a[kSecReturnData as String] = true
        if SecItemCopyMatching(a as CFDictionary, &o) == errSecSuccess, let d = o as? Data { return String(decoding: d, as: UTF8.self) }
        return try? String(contentsOf: spare(k), encoding: .utf8)
    }
    static func set(_ v: String?, _ k: String) {
        SecItemDelete(q(k) as CFDictionary); try? FileManager.default.removeItem(at: spare(k)); guard let v else { return }
        var a = q(k); a[kSecValueData as String] = Data(v.utf8); a[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let r = SecItemAdd(a as CFDictionary, nil); print("PLANNER keychain", r)
        if r != errSecSuccess { try? Data(v.utf8).write(to: spare(k), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }
}

enum Alerts {
    struct Item: Codable { var id: String; var t: String; var b: String; var at: Double }
    static func ask() { UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in if !ok { DispatchQueue.main.async { Hub.shared.run("setCfg({aon:0});toast('Alerts are off for Planner in the iPad\\'s Settings')") } } } }
    static func set(_ l: [Item]) {
        let c = UNUserNotificationCenter.current(); c.removeAllPendingNotificationRequests()
        for i in l.prefix(60) {
            let wait = i.at / 1000 - Date().timeIntervalSince1970; guard wait > 1 else { continue }
            let n = UNMutableNotificationContent(); n.title = i.t; n.body = i.b; n.sound = .default
            c.add(UNNotificationRequest(identifier: i.id, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
        }
    }
}

/// Only does something when a test build asks for it.
@MainActor
enum Tests {
    static func go() {
        #if DEBUG
        let d = UserDefaults.standard
        let un = { (k: String) in d.string(forKey: k).flatMap { Data(base64Encoded: $0) }.map { String(decoding: $0, as: UTF8.self) } }
        if d.bool(forKey: "testland") { (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) }
        if let l = un("testlink"), Hub.valid(l) { Hub.shared.connect(l) }
        if let j = un("testjs") { Hub.shared.run(j) }
        if d.bool(forKey: "testink") { InkPage.selfTest() }
        #endif
    }
}
