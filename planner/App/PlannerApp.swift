import SwiftUI
import AVFoundation
import UserNotifications

/// Shown only when the page takes more than a moment.
private struct Opening: View {
    @State private var show = false
    var body: some View {
        VStack(spacing: 14) { ProgressView().controlSize(.large); Text("Opening your planner").foregroundStyle(.secondary) }
            .opacity(show ? 1 : 0)
            .task { try? await Task.sleep(for: .seconds(2)); withAnimation { show = true } }
    }
}

@main
struct PlannerApp: App {
    @StateObject private var hub = Hub.shared
    @StateObject private var lock = Lock.shared
    @Environment(\.scenePhase) private var phase

    init() {
        #if DEBUG
        setvbuf(stdout, nil, _IONBF, 0)
        #endif
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                PlannerWeb().ignoresSafeArea().id(hub.turn).task(id: hub.turn) { await hub.watch() }
                if !hub.ready { Opening() }
                if lock.locked || (lock.on && phase != .active) { LockScreen(lock: lock) }
            }
            .background(Color(red: 0.027, green: 0.031, blue: 0.051).ignoresSafeArea())
            .preferredColorScheme(.dark)
            .statusBarHidden(false)
            .onOpenURL { hub.open($0) }
            .alert("Connect this iPad?", isPresented: Binding(get: { hub.asking != nil }, set: { if !$0 { hub.asking = nil } }), presenting: hub.asking) { url in
                Button("Connect") { hub.connect(url) }
                Button("Cancel", role: .cancel) {}
            } message: { url in Text("Your planner will sync with \(URL(string: url)?.host() ?? url). Only continue if this is your own link.") }
            .onChange(of: phase) { _, p in
                if p == .background { hub.leaving(); lock.left() } else if p == .active { lock.back() }
            }
        }
    }
}
