import Foundation
import AuthenticationServices
import UIKit
import Observation

/// Talks to the official WHOOP Developer API (v2) using OAuth 2.0.
/// Your client ID/secret and tokens live in the iOS Keychain; data is cached on-device.
@MainActor
@Observable
final class WhoopService {
    static let shared = WhoopService()

    static let redirectURI = "myday://whoop"
    private static let authURL = "https://api.prod.whoop.com/oauth/oauth2/auth"
    private static let tokenURL = "https://api.prod.whoop.com/oauth/oauth2/token"
    private static let apiBase = "https://api.prod.whoop.com/developer"
    private static let scopes = "offline read:recovery read:cycles read:sleep read:workout read:profile read:body_measurement"

    private enum K {
        static let clientID = "whoop.clientID"
        static let clientSecret = "whoop.clientSecret"
        static let access = "whoop.access"
        static let refresh = "whoop.refresh"
        static let expiry = "whoop.expiry"
    }

    var snapshot = WhoopSnapshot()
    var isLoading = false
    var lastError: String?
    var isConnected = false
    private var refreshTask: Task<String, Error>?
    private let presenter = AuthPresenter()
    private var authSession: ASWebAuthenticationSession?

    private init() {
        isConnected = Keychain.get(K.refresh) != nil || Keychain.get(K.access) != nil
        loadCache()
    }

    // MARK: Credentials

    var clientID: String { Keychain.get(K.clientID) ?? "" }
    var hasCredentials: Bool { !(Keychain.get(K.clientID) ?? "").isEmpty && !(Keychain.get(K.clientSecret) ?? "").isEmpty }

    func saveCredentials(clientID: String, secret: String) {
        Keychain.set(clientID.trimmingCharacters(in: .whitespacesAndNewlines), for: K.clientID)
        Keychain.set(secret.trimmingCharacters(in: .whitespacesAndNewlines), for: K.clientSecret)
    }

    func disconnect() {
        Keychain.set(nil, for: K.access)
        Keychain.set(nil, for: K.refresh)
        Keychain.set(nil, for: K.expiry)
        isConnected = false
        snapshot = WhoopSnapshot()
        try? FileManager.default.removeItem(at: cacheURL)
    }

    // MARK: OAuth

    func connect() async {
        lastError = nil
        guard hasCredentials else { lastError = "Add your WHOOP Client ID and Secret first."; return }
        let state = String((0..<8).map { _ in "abcdefghijklmnopqrstuvwxyz0123456789".randomElement()! })
        var comps = URLComponents(string: Self.authURL)!
        comps.queryItems = [
            .init(name: "response_type", value: "code"),
            .init(name: "client_id", value: clientID),
            .init(name: "redirect_uri", value: Self.redirectURI),
            .init(name: "scope", value: Self.scopes),
            .init(name: "state", value: state)
        ]
        guard let url = comps.url else { return }

        do {
            let callback: URL = try await withCheckedThrowingContinuation { cont in
                let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "myday") { url, error in
                    if let url { cont.resume(returning: url) }
                    else { cont.resume(throwing: error ?? URLError(.cancelled)) }
                }
                presenter.anchor = currentKeyWindow()
                session.presentationContextProvider = presenter
                session.prefersEphemeralWebBrowserSession = false
                self.authSession = session
                session.start()
            }
            let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let err = items.first(where: { $0.name == "error" })?.value {
                let desc = items.first(where: { $0.name == "error_description" })?.value ?? err
                throw WhoopError.message(desc.replacingOccurrences(of: "+", with: " "))
            }
            guard items.first(where: { $0.name == "state" })?.value == state else { throw WhoopError.message("Login check failed. Try again.") }
            guard let code = items.first(where: { $0.name == "code" })?.value else { throw WhoopError.message("WHOOP didn't return a login code.") }
            try await exchange(params: [
                "grant_type": "authorization_code",
                "code": code,
                "redirect_uri": Self.redirectURI
            ])
            isConnected = true
            await refresh(force: true)
        } catch let e as ASWebAuthenticationSessionError where e.code == .canceledLogin {
            // user closed the sheet
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func exchange(params: [String: String]) async throws {
        var p = params
        p["client_id"] = Keychain.get(K.clientID) ?? ""
        p["client_secret"] = Keychain.get(K.clientSecret) ?? ""
        var req = URLRequest(url: URL(string: Self.tokenURL)!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = p.map { "\($0.key)=\(Self.formEncode($0.value))" }.joined(separator: "&").data(using: .utf8)
        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            if status == 400 || status == 401 { throw WhoopError.message("WHOOP rejected the login (\(status)). Check your Client ID/Secret and that the redirect URI is exactly \(Self.redirectURI). \(body.prefix(120))") }
            throw WhoopError.message("WHOOP token error \(status)")
        }
        struct Token: Decodable { let access_token: String; let refresh_token: String?; let expires_in: Double? }
        let t = try JSONDecoder().decode(Token.self, from: data)
        Keychain.set(t.access_token, for: K.access)
        if let r = t.refresh_token { Keychain.set(r, for: K.refresh) }
        Keychain.set(String(Date().addingTimeInterval((t.expires_in ?? 3600) - 60).timeIntervalSince1970), for: K.expiry)
    }

    private static func formEncode(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    /// Returns a valid access token, refreshing it once if needed (WHOOP invalidates old refresh tokens, so never refresh twice in parallel).
    private func validToken() async throws -> String {
        if let access = Keychain.get(K.access),
           let exp = Keychain.get(K.expiry).flatMap(Double.init),
           Date().timeIntervalSince1970 < exp {
            return access
        }
        if let running = refreshTask { return try await running.value }
        guard let refresh = Keychain.get(K.refresh) else { throw WhoopError.notConnected }
        let task = Task<String, Error> { @MainActor in
            try await self.exchange(params: ["grant_type": "refresh_token", "refresh_token": refresh, "scope": "offline"])
            return Keychain.get(K.access) ?? ""
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    // MARK: Fetching

    func refresh(force: Bool = false) async {
        guard isConnected, !DemoData.isScreenshotMode else { return }
        if !force, let f = snapshot.fetchedAt, Date().timeIntervalSince(f) < 10 * 60 { return }
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }
        lastError = nil
        let start = Date().adding(days: -35)
        do {
            async let rec: [WhoopRecovery] = fetchAll("/v2/recovery", since: start)
            async let cyc: [WhoopCycle] = fetchAll("/v2/cycle", since: start)
            async let slp: [WhoopSleep] = fetchAll("/v2/activity/sleep", since: start)
            async let wo: [WhoopWorkout] = fetchAll("/v2/activity/workout", since: start)
            var snap = WhoopSnapshot()
            snap.recoveries = try await rec
            snap.cycles = try await cyc
            snap.sleeps = try await slp
            snap.workouts = try await wo
            snap.profile = try? await (fetchOne("/v2/user/profile/basic") as WhoopProfile)
            snap.fetchedAt = Date()
            snapshot = snap
            saveCache()
            SharedSnapshot.update()
        } catch WhoopError.notConnected {
            isConnected = false
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func fetchAll<T: Codable>(_ path: String, since: Date) async throws -> [T] {
        var out: [T] = []
        var next: String? = nil
        var pages = 0
        repeat {
            var comps = URLComponents(string: Self.apiBase + path)!
            var q: [URLQueryItem] = [
                .init(name: "limit", value: "25"),
                .init(name: "start", value: Self.iso.string(from: since))
            ]
            if let next { q.append(.init(name: "nextToken", value: next)) }
            comps.queryItems = q
            let page: WhoopPage<T> = try await get(comps.url!)
            out += page.records
            next = (page.nextToken?.isEmpty == false) ? page.nextToken : nil
            pages += 1
        } while next != nil && pages < 6
        return out
    }

    private func fetchOne<T: Codable>(_ path: String) async throws -> T {
        try await get(URL(string: Self.apiBase + path)!)
    }

    private func get<T: Decodable>(_ url: URL, retried: Bool = false) async throws -> T {
        let token = try await validToken()
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 20
        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 && !retried {
            Keychain.set("0", for: K.expiry)       // force a refresh, then retry once
            return try await get(url, retried: true)
        }
        if status == 429 { throw WhoopError.message("WHOOP is rate-limiting. Try again in a minute.") }
        guard (200..<300).contains(status) else { throw WhoopError.message("WHOOP error \(status)") }
        return try Self.decoder.decode(T.self, from: data)
    }

    // MARK: Derived values

    var latestRecovery: WhoopRecovery? {
        snapshot.recoveries
            .filter { $0.score?.recoveryScore != nil }
            .max { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
    }
    /// Only counts as "today's" recovery if created today.
    var todayRecovery: WhoopRecovery? {
        guard let r = latestRecovery, let c = r.createdAt, c.isSameDay(as: Date()) || Date().timeIntervalSince(c) < 18 * 3600 else { return nil }
        return r
    }
    var currentCycle: WhoopCycle? { snapshot.cycles.max { $0.start < $1.start } }
    var lastSleep: WhoopSleep? { snapshot.sleeps.filter { !$0.isNap && $0.score != nil }.max { $0.end < $1.end } }
    var recentWorkouts: [WhoopWorkout] { snapshot.workouts.sorted { $0.start > $1.start } }

    func recoveries(days: Int) -> [(date: Date, value: Double)] {
        let cutoff = Date().adding(days: -days).startOfDay
        return snapshot.recoveries.compactMap { r in
            guard let d = r.createdAt, d >= cutoff, let v = r.score?.recoveryScore else { return nil }
            return (date: d.startOfDay, value: v)
        }.sorted { $0.date < $1.date }
    }
    func hrv(days: Int) -> [(date: Date, value: Double)] {
        let cutoff = Date().adding(days: -days).startOfDay
        return snapshot.recoveries.compactMap { r in
            guard let d = r.createdAt, d >= cutoff, let v = r.score?.hrvRmssdMilli else { return nil }
            return (date: d.startOfDay, value: v)
        }.sorted { $0.date < $1.date }
    }
    func rhr(days: Int) -> [(date: Date, value: Double)] {
        let cutoff = Date().adding(days: -days).startOfDay
        return snapshot.recoveries.compactMap { r in
            guard let d = r.createdAt, d >= cutoff, let v = r.score?.restingHeartRate else { return nil }
            return (date: d.startOfDay, value: v)
        }.sorted { $0.date < $1.date }
    }
    func sleepHours(days: Int) -> [(date: Date, value: Double)] {
        let cutoff = Date().adding(days: -days).startOfDay
        return snapshot.sleeps.filter { !$0.isNap && $0.end >= cutoff }
            .map { (date: $0.end.startOfDay, value: $0.asleepMilli / 3_600_000) }
            .sorted { $0.date < $1.date }
    }
    func strain(days: Int) -> [(date: Date, value: Double)] {
        let cutoff = Date().adding(days: -days).startOfDay
        return snapshot.cycles.compactMap { c in
            guard c.start >= cutoff, let s = c.score?.strain else { return nil }
            return (date: c.start.startOfDay, value: s)
        }.sorted { $0.date < $1.date }
    }
    func workouts(on day: Date) -> [WhoopWorkout] { snapshot.workouts.filter { $0.start.isSameDay(as: day) } }

    // MARK: Cache

    private var cacheURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("whoop-cache.json")
    }
    private func saveCache() {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .secondsSince1970
        if let data = try? enc.encode(snapshot) { try? data.write(to: cacheURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }
    private func loadCache() {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .secondsSince1970
        if let data = try? Data(contentsOf: cacheURL), let s = try? dec.decode(WhoopSnapshot.self, from: data) { snapshot = s }
    }

    static var decoder: JSONDecoder { WhoopDates.decoder }
    static var iso: ISO8601DateFormatter { WhoopDates.iso }
}

enum WhoopDates {
    static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    static let isoNoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { dec in
            let c = try dec.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = WhoopDates.iso.date(from: s) ?? WhoopDates.isoNoFrac.date(from: s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Bad date \(s)")
        }
        return d
    }()
}

enum WhoopError: LocalizedError {
    case notConnected
    case message(String)
    var errorDescription: String? {
        switch self {
        case .notConnected: return "WHOOP isn't connected."
        case .message(let m): return m
        }
    }
}

final class AuthPresenter: NSObject, ASWebAuthenticationPresentationContextProviding {
    var anchor: ASPresentationAnchor?
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        anchor ?? ASPresentationAnchor()
    }
}

@MainActor
func currentKeyWindow() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
}
