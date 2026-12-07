import AppIntents
import SwiftData

struct LogWaterIntent: AppIntent {
    static var title: LocalizedStringResource = "Log water"
    static var description = IntentDescription("Adds 250 ml to today's water in My Day.")

    @Parameter(title: "Millilitres", default: 250)
    var amount: Int

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = AppContainer.shared.mainContext
        guard let h = HabitEngine.habit("water", context: context) else {
            return .result(dialog: "You don't have a water habit set up.")
        }
        HabitEngine.add(h, Double(amount), context: context)
        let total = h.value(on: Date())
        return .result(dialog: "Logged \(amount) ml. You're at \(String(format: "%.1f", total / 1000)) of \(String(format: "%.1f", h.target / 1000)) litres today.")
    }
}

struct AddTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Add task"
    static var description = IntentDescription("Adds a to-do to My Day.")

    @Parameter(title: "Task")
    var text: String

    @Parameter(title: "Due today", default: false)
    var dueToday: Bool

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = AppContainer.shared.mainContext
        let due: Date? = dueToday ? Date().startOfDay.addingTimeInterval(12 * 3600) : nil
        context.insert(TaskItem(title: text, due: due))
        try? context.save()
        return .result(dialog: "Added \"\(text)\".")
    }
}

struct StartStudyIntent: AppIntent {
    static var title: LocalizedStringResource = "Start study timer"
    static var description = IntentDescription("Starts a focus block in My Day.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Subject")
    var subject: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        let s = subject.flatMap { name in Prefs.subjectList.first { $0.localizedCaseInsensitiveContains(name) } } ?? Prefs.subjectList.first ?? "Study"
        StudyTimer.shared.start(subject: s)
        AppRouter.shared.showStudyTimer = true
        return .result()
    }
}

struct LogProteinIntent: AppIntent {
    static var title: LocalizedStringResource = "Log protein"
    static var description = IntentDescription("Adds grams of protein to today.")

    @Parameter(title: "Grams", default: 25)
    var grams: Int

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = AppContainer.shared.mainContext
        guard let h = HabitEngine.habit("protein", context: context) else { return .result(dialog: "No protein habit set up.") }
        HabitEngine.add(h, Double(grams), context: context)
        return .result(dialog: "Logged \(grams) g. \(Int(h.value(on: Date()))) of \(Int(h.target)) g today.")
    }
}

struct MyDayShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogWaterIntent(), phrases: ["Log water in \(.applicationName)", "Add water in \(.applicationName)"], shortTitle: "Log water", systemImageName: "drop.fill")
        AppShortcut(intent: StartStudyIntent(), phrases: ["Start study timer in \(.applicationName)", "Start studying in \(.applicationName)"], shortTitle: "Study timer", systemImageName: "timer")
        AppShortcut(intent: AddTaskIntent(), phrases: ["Add a task in \(.applicationName)", "Add to-do in \(.applicationName)"], shortTitle: "Add task", systemImageName: "checklist")
        AppShortcut(intent: LogProteinIntent(), phrases: ["Log protein in \(.applicationName)"], shortTitle: "Log protein", systemImageName: "bolt.heart.fill")
    }
}
