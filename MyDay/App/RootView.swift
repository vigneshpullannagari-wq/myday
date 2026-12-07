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

    var body: some View {
        ZStack {
            TabView(selection: $router.tab) {
                Tab("Today", systemImage: "sun.max.fill", value: AppTab.today) {
                    TodayView()
                }
                Tab("Calendar", systemImage: "calendar", value: AppTab.calendar) {
                    CalendarTabView()
                }
                Tab("School", systemImage: "graduationcap.fill", value: AppTab.school) {
                    SchoolView()
                }
                Tab("Gym", systemImage: "dumbbell.fill", value: AppTab.gym) {
                    GymView()
                }
                Tab("More", systemImage: "square.grid.2x2.fill", value: AppTab.more) {
                    MoreView()
                }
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
        .fullScreenCover(isPresented: Binding(get: { !onboarded && !lock.isLocked }, set: { _ in })) {
            OnboardingView()
        }
        .task {
            if DemoData.requestedScreen == "timer" {
                if StudyTimer.shared.phase == .idle { StudyTimer.shared.start(subject: "Physics HL") }
                try? await Task.sleep(for: .milliseconds(600))
                router.showStudyTimer = true
            }
            Seeder.seedIfNeeded(context)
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
            case "expense": router.tab = .more; router.showAddExpense = true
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
            VStack(spacing: 18) {
                Spacer()
                ZStack {
                    Ring(progress: 0.78, color: Theme.accent, lineWidth: 12).frame(width: 84, height: 84)
                    Circle().fill(Theme.mint).frame(width: 22, height: 22)
                }
                Text("My Day").font(.largeTitle.bold())
                Text("Locked").foregroundStyle(.secondary)
                Spacer()
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Label("Unlock with \(lock.biometryName)", systemImage: lock.biometryName == "Face ID" ? "faceid" : "lock.open.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
            }
        }
    }
}
