import Foundation
import LocalAuthentication
import Observation

/// Face ID / passcode lock for the whole app.
@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()

    var isLocked: Bool
    var isAuthenticating = false
    private var backgroundedAt: Date?
    /// Short grace period so quick app switches (share sheet, WHOOP login) don't re-lock.
    private let grace: TimeInterval = 15

    private init() {
        isLocked = UserDefaults.standard.bool(forKey: Prefs.appLock)
    }

    var isEnabled: Bool { UserDefaults.standard.bool(forKey: Prefs.appLock) }

    var biometryName: String {
        let ctx = LAContext()
        _ = ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch ctx.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    func didEnterBackground() {
        backgroundedAt = Date()
    }

    func willEnterForeground() {
        guard isEnabled else { isLocked = false; return }
        if let t = backgroundedAt, Date().timeIntervalSince(t) > grace { isLocked = true }
        backgroundedAt = nil
    }

    func unlock() async {
        guard isEnabled else { isLocked = false; return }
        guard !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let ctx = LAContext()
        ctx.localizedCancelTitle = "Cancel"
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            isLocked = false   // no passcode set on device; don't trap the user
            return
        }
        do {
            let ok = try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock My Day")
            if ok { isLocked = false }
        } catch {
            // stay locked; user can tap to retry
        }
    }
}
