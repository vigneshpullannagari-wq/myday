import SwiftUI
import SwiftData

@main
struct MyDayApp: App {
    let container: ModelContainer

    init() {
        Prefs.registerDefaults()
        container = AppContainer.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Theme.accent)
        }
        .modelContainer(container)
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

enum AppTab: Hashable { case today, calendar, school, gym, more }

@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()
    var tab: AppTab = .today
    var showStudyTimer = false
    var showQuickAddTask = false
    var showAddExpense = false
}
