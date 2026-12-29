import SwiftUI
import LocalAuthentication

/// Face ID, Touch ID or passcode for the whole app.
@MainActor
final class Lock: ObservableObject {
    static let shared = Lock()
    @Published var on = UserDefaults.standard.bool(forKey: "lock") { didSet { UserDefaults.standard.set(on, forKey: "lock") } }
    @Published var locked = UserDefaults.standard.bool(forKey: "lock")
    private var away: Date?
    private var busy = false

    var name: String {
        let c = LAContext(); _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch c.biometryType { case .faceID: return "Face ID"; case .touchID: return "Touch ID"; case .opticID: return "Optic ID"; default: return "passcode" }
    }
    func left() { if away == nil { away = Date() } }
    func back() {
        if on, let a = away, Date().timeIntervalSince(a) > 60 { locked = true }
        away = nil
        if locked { Task { await unlock() } }
    }
    func unlock() async {
        guard on else { locked = false; return }
        guard !busy else { return }
        busy = true; defer { busy = false }
        let c = LAContext(); var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { locked = false; return }
        if (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Open your planner")) == true { locked = false }
    }
}

struct LockScreen: View {
    @ObservedObject var lock: Lock
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThickMaterial).ignoresSafeArea()
            if lock.locked {
                VStack(spacing: 22) {
                    Text("2027").font(.system(size: 88, weight: .semibold)).tracking(-5)
                    Button { Task { await lock.unlock() } } label: { Text("Unlock").font(.title3.weight(.semibold)).padding(.horizontal, 26).padding(.vertical, 8) }
                        .buttonStyle(.borderedProminent).tint(Color(red: 1, green: 0.69, blue: 0.4)).foregroundStyle(.black)
                }
            }
        }
    }
}
