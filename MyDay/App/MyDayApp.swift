import SwiftUI
import SwiftData

@main
struct MyDayApp: App {
    let container: ModelContainer

    init() {
        Prefs.registerDefaults()
        if DemoData.isScreenshotMode {
            UserDefaults.standard.set(false, forKey: Prefs.appLock)
            UserDefaults.standard.set(true, forKey: Prefs.onboarded)
        }
        container = AppContainer.shared
        if DemoData.isScreenshotMode {
            DemoData.prepare(context: container.mainContext)
            if let t = DemoData.requestedTab { AppRouter.shared.tab = t }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Theme.accent)
        }
        .modelContainer(container)
        .backgroundTask(.appRefresh(BackgroundRefresh.id)) {
            await BackgroundRefresh.run()
        }
    }
}

enum AppContainer {
    @MainActor static let shared: ModelContainer = {
        let schema = Schema(AppSchema.models)
        let config = ModelConfiguration(schema: schema)
        if let c = try? ModelContainer(for: schema, configurations: [config]) { return c }
        // Last resort: keep the app usable even if the store is damaged.
        let mem = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: [mem])
    }()
}

enum AppTab: Hashable { case today, school, health, money, habits }
enum HealthSegment: String, CaseIterable { case body = "Body", nutrition = "Nutrition", gym = "Gym" }

@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()
    var tab: AppTab = .today
    var showStudyTimer = false
    var showQuickAddTask = false
    var showAddExpense = false
    /// "money" | "body" | "habits" — opens a page inside More.
    var moreDestination: String? = nil
    /// A workout the Gym tab should start when it next appears (from Today's "Start" button).
    var pendingWorkoutID: UUID? = nil
    var healthSegment: HealthSegment = .body
    /// Jump to the Gym part of Health.
    func openGym() { tab = .health; healthSegment = .gym }
    /// Opens the in-progress workout (used by screenshots / deep links).
    var resumeSessionNow = false
}

import BackgroundTasks

/// Refreshes WHOOP early in the morning so the morning notification has real recovery numbers.
enum BackgroundRefresh {
    static let id = "com.vignesh.myday.refresh"

    static func schedule() {
        let req = BGAppRefreshTaskRequest(identifier: id)
        let d = UserDefaults.standard
        let cal = Calendar.current
        var wake = cal.date(bySettingHour: d.integer(forKey: Prefs.wakeHour), minute: d.integer(forKey: Prefs.wakeMinute), second: 0, of: Date()) ?? Date()
        if wake < Date() { wake = wake.adding(days: 1) }
        req.earliestBeginDate = wake.addingTimeInterval(-40 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }

    @MainActor
    static func run() async {
        schedule()
        await WhoopService.shared.refresh(force: true)
        let context = AppContainer.shared.mainContext
        MoneyEngine.applyRecurring(context)
        NotificationService.rescheduleAll(context: context)
        SharedSnapshot.update()
    }
}
