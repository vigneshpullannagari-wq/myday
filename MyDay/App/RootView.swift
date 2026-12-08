import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var lock = AppLock.shared
    @State private var router = AppRouter.shared
    @State private var whoop = WhoopService.shared
    @State private var timer = StudyTimer.shared
    @AppStorage(Prefs.onboarded) private var onboarded = false
    @AppStorage(Prefs.appearance) private var appearance = "light"

    var body: some View {
        ZStack {
            TabView(selection: $router.tab) {
                Tab("Today", systemImage: "sun.max.fill", value: AppTab.today) { TodayView() }
                Tab("School", systemImage: "graduationcap.fill", value: AppTab.school) { SchoolView() }
                Tab("Gym", systemImage: "dumbbell.fill", value: AppTab.gym) { GymView() }
                Tab("Money", systemImage: "indianrupeesign.circle.fill", value: AppTab.money) { MoneyView() }
                Tab("Health", systemImage: "heart.fill", value: AppTab.health) { HealthView() }
            }
            .sheet(isPresented: $router.showStudyTimer) {
                StudyTimerView()
                    .presentationDetents([.large])
            }

            if lock.isEnabled && (lock.isLocked || scenePhase == .background) {
                LockScreenView()
                    .transition(.opacity)
                    .zIndex(10)
            } else if lock.isEnabled && scenePhase == .inactive && !lock.isAuthenticating {
                // hides your data in the app switcher
                Rectangle().fill(.ultraThinMaterial).ignoresSafeArea().zIndex(9)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: lock.isLocked)
        .preferredColorScheme(appearance == "dark" ? .dark : (appearance == "light" ? .light : nil))
        .environment(\.defaultMinListRowHeight, 52)
        .fullScreenCover(isPresented: Binding(get: { !onboarded && !lock.isLocked }, set: { _ in })) {
            OnboardingView()
        }
        .task {
            if DemoData.requestedScreen == "workout" {
                let ws = ((try? context.fetch(FetchDescriptor<SplitDay>())) ?? []).sorted { $0.order < $1.order }
                if let w = ws.first {
                    let s = GymEngine.start(day: w, context: context, sessions: [])
                    if let first = GymEngine.currentSet(in: s) { GymEngine.complete(first, in: s, context: context) }
                    try? await Task.sleep(for: .milliseconds(400))
                    router.pendingWorkoutID = nil
                    router.tab = .gym
                    router.resumeSessionNow = true
                }
            }
            if DemoData.requestedScreen == "timer" {
                if StudyTimer.shared.phase == .idle { StudyTimer.shared.start(subject: "Physics HL") }
                try? await Task.sleep(for: .milliseconds(600))
                router.showStudyTimer = true
            }
            Seeder.seedIfNeeded(context)
            Seeder.migrate(context)
            MoneyEngine.applyRecurring(context)
            timer.onFocusComplete = { subject, start, minutes in
                let log = StudyLog(subject: subject, start: start, minutes: minutes)
                context.insert(log)
                try? context.save()
                HabitEngine.autoSync(context: context)
            }
            timer.tick()
            if lock.isLocked { await lock.unlock() }
            await whoop.refresh()
            await HealthService.shared.refresh()
            HabitEngine.autoSync(context: context)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                lock.didEnterBackground()
                NotificationService.rescheduleAll(context: context)
                SharedSnapshot.update()
            case .active:
                lock.willEnterForeground()
                timer.tick()
                Task {
                    if lock.isLocked { await lock.unlock() }
                    await whoop.refresh()
                    await HealthService.shared.refresh()
                    HabitEngine.autoSync(context: context)
                }
            default: break
            }
        }
        .onOpenURL { url in
            // myday://study, myday://task, myday://expense (used by widgets / shortcuts)
            switch url.host {
            case "study": router.showStudyTimer = true
            case "task": router.tab = .today; router.showQuickAddTask = true
            case "expense": router.tab = .money; router.showAddExpense = true
            case "gym": router.tab = .gym
            default: break
            }
        }
    }
}

struct LockScreenView: View {
    @State private var lock = AppLock.shared

    var body: some View {
        ZStack {
            Rectangle().fill(.background).ignoresSafeArea()
            VStack(spacing: 14) {
                Spacer()
                Image(systemName: "lock.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .symbolEffect(.bounce, value: lock.isAuthenticating)
                Text("My Day is Locked").font(.title3.weight(.semibold))
                Spacer()
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Text("Unlock with \(lock.biometryName)").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .padding(.horizontal, 40)
                .padding(.bottom, 40)
            }
        }
    }
}
