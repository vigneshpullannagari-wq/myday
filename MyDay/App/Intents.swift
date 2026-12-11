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
        context.insert(FoodEntry(name: "Protein", meal: Meal.now.rawValue, servings: 1, calories: Double(grams * 4), protein: Double(grams), carbs: 0, fat: 0))
        try? context.save()
        let total = DayNutrition.of((try? context.fetch(FetchDescriptor<FoodEntry>())) ?? [], on: Date()).protein
        return .result(dialog: "Logged \(grams) g. \(Int(total)) of \(Int(NutritionTargets.protein)) g today.")
    }
}

/// Used by an iPhone Shortcuts automation: when a bank SMS arrives, pass its text here.
struct LogBankSMSIntent: AppIntent {
    static var title: LocalizedStringResource = "Log bank SMS"
    static var description = IntentDescription("Reads a bank or UPI SMS and logs the expense or income in My Day.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Message text")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = AppContainer.shared.mainContext
        guard let r = SMSLogger.log(text, context: context) else {
            return .result(dialog: "No transaction found in that message.")
        }
        return .result(dialog: IntentDialog(stringLiteral: r))
    }
}

/// "Tell My Day …": runs the same command understanding as the bar on Today.
struct TellMyDayIntent: AppIntent {
    static var title: LocalizedStringResource = "Tell My Day"
    static var description = IntentDescription("Add anything: \"250 swiggy\", \"ate 2 roti\", \"gym 6pm\", \"water 500\", \"econ IA due fri\".")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "What", requestValueDialog: "What should I add?")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = AppContainer.shared.mainContext
        guard let o = CommandParser.run(text, context: context) else {
            return .result(dialog: "I couldn't understand that.")
        }
        SharedSnapshot.update()
        return .result(dialog: IntentDialog(stringLiteral: o.message))
    }
}

@MainActor
enum SMSLogger {
    /// Logs a bank SMS. Skips duplicates (same amount within 3 minutes). Returns a short summary.
    static func log(_ text: String, context: ModelContext) -> String? {
        guard let p = SMSParser.parse(text) else { return nil }
        let lower = text.lowercased()
        // Ignore OTPs, balance alerts and declined transactions
        if lower.contains("otp") || lower.contains("declined") || lower.contains("failed") { return nil }
        let recent = ((try? context.fetch(FetchDescriptor<Expense>())) ?? []).filter { abs($0.date.timeIntervalSinceNow) < 180 && $0.amount == p.amount }
        if !recent.isEmpty { return "Already logged \(Fmt.money(p.amount))." }
        MoneyEngine.ensureAccounts(context)
        let accounts = MoneyEngine.accounts(context)
        let accountID = p.method == "Cash" ? accounts.first { $0.type == "cash" }?.id : MoneyEngine.defaultAccountID(accounts)
        let e = Expense(amount: p.amount, category: p.isIncome ? "Income" : p.category, method: p.method, note: p.merchant,
                        date: Date(), isIncome: p.isIncome, accountID: accountID)
        context.insert(e)
        try? context.save()
        SharedSnapshot.update()
        return p.isIncome ? "Logged +\(Fmt.money(p.amount)) received." : "Logged \(Fmt.money(p.amount))\(p.merchant.isEmpty ? "" : " at \(p.merchant)") · \(p.category)."
    }
}

struct MyDayShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogWaterIntent(), phrases: ["Log water in \(.applicationName)", "Add water in \(.applicationName)"], shortTitle: "Log water", systemImageName: "drop.fill")
        AppShortcut(intent: StartStudyIntent(), phrases: ["Start study timer in \(.applicationName)", "Start studying in \(.applicationName)"], shortTitle: "Study timer", systemImageName: "timer")
        AppShortcut(intent: AddTaskIntent(), phrases: ["Add a task in \(.applicationName)", "Add to-do in \(.applicationName)"], shortTitle: "Add task", systemImageName: "checklist")
        AppShortcut(intent: LogProteinIntent(), phrases: ["Log protein in \(.applicationName)"], shortTitle: "Log protein", systemImageName: "bolt.heart.fill")
        AppShortcut(intent: TellMyDayIntent(), phrases: ["Tell \(.applicationName)", "Add to \(.applicationName)", "Log in \(.applicationName)"], shortTitle: "Tell My Day", systemImageName: "sparkles")
        AppShortcut(intent: LogBankSMSIntent(), phrases: ["Log bank message in \(.applicationName)"], shortTitle: "Log bank SMS", systemImageName: "message")
    }
}
