import Foundation
import SwiftData

// MARK: - Tasks (personal + school)

@Model
final class TaskItem {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var due: Date? = nil
    var hasTime: Bool = false
    /// Optional end time for planner blocks ("4–5:30").
    var endDue: Date? = nil
    /// nil = personal task, otherwise the school subject name.
    var subject: String? = nil
    var isDone: Bool = false
    var doneAt: Date? = nil
    var isHigh: Bool = false
    var createdAt: Date = Date()

    init(title: String, due: Date? = nil, hasTime: Bool = false, subject: String? = nil, isHigh: Bool = false, notes: String = "") {
        self.id = UUID()
        self.title = title
        self.due = due
        self.hasTime = hasTime
        self.subject = subject
        self.isHigh = isHigh
        self.notes = notes
        self.createdAt = Date()
    }

    var isSchool: Bool { subject != nil }
    var isOverdue: Bool {
        guard let due, !isDone else { return false }
        return hasTime ? due < Date() : due.startOfDay < Date().startOfDay
    }
}

// MARK: - Calendar events (study sessions + personal events)

@Model
final class PlanEvent {
    var id: UUID = UUID()
    var title: String = ""
    var start: Date = Date()
    var end: Date = Date()
    /// "study" | "event"
    var kind: String = "event"
    var subject: String? = nil
    var notes: String = ""
    var isDone: Bool = false
    var createdAt: Date = Date()

    init(title: String, start: Date, end: Date, kind: String, subject: String? = nil, notes: String = "") {
        self.id = UUID()
        self.title = title
        self.start = start
        self.end = end
        self.kind = kind
        self.subject = subject
        self.notes = notes
        self.createdAt = Date()
    }

    var isStudy: Bool { kind == "study" }
    var minutes: Int { max(0, Int(end.timeIntervalSince(start) / 60)) }
}

/// A completed focus (Pomodoro) block.
@Model
final class StudyLog {
    var id: UUID = UUID()
    var subject: String = ""
    var start: Date = Date()
    var minutes: Int = 0

    init(subject: String, start: Date, minutes: Int) {
        self.id = UUID()
        self.subject = subject
        self.start = start
        self.minutes = minutes
    }
}

// MARK: - Notes

@Model
final class Note {
    var id: UUID = UUID()
    var text: String = ""
    var isPinned: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(text: String) {
        self.id = UUID()
        self.text = text
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    var title: String {
        let first = text.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? ""
        return first.isEmpty ? "New note" : first
    }
    var preview: String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        return lines.dropFirst().joined(separator: " ")
    }
}

// MARK: - Habits

@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    var icon: String = "checkmark"
    var colorHex: String = "FF8A3D"
    /// "check" or "count"
    var kind: String = "check"
    var target: Double = 1
    var step: Double = 1
    var unit: String = ""
    /// "gym" | "sleep" | "study" | "water" | "protein" | "" — lets the app auto-fill it.
    var autoKey: String = ""
    var order: Int = 0
    var isArchived: Bool = false
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \HabitLog.habit) var logs: [HabitLog]? = []

    init(name: String, icon: String, colorHex: String, kind: String, target: Double = 1, step: Double = 1, unit: String = "", autoKey: String = "", order: Int = 0) {
        self.id = UUID()
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.kind = kind
        self.target = target
        self.step = step
        self.unit = unit
        self.autoKey = autoKey
        self.order = order
        self.createdAt = Date()
    }

    var isCount: Bool { kind == "count" }

    func value(on day: Date) -> Double {
        let d = day.startOfDay
        return (logs ?? []).filter { $0.day == d }.reduce(0) { $0 + $1.value }
    }

    func isComplete(on day: Date) -> Bool { value(on: day) >= max(target, 0.0001) }

    func progress(on day: Date) -> Double { (value(on: day) / max(target, 0.0001)).clamped01 }

    /// Consecutive completed days ending today (today counts only if complete; an incomplete today doesn't break it).
    var currentStreak: Int {
        var streak = 0
        var day = Date().startOfDay
        if !isComplete(on: day) { day = day.adding(days: -1) }
        while isComplete(on: day) {
            streak += 1
            day = day.adding(days: -1)
            if streak > 3650 { break }
        }
        return streak
    }

    var bestStreak: Int {
        let days = Set((logs ?? []).map(\.day)).sorted()
        var best = 0, run = 0
        var prev: Date? = nil
        for d in days where isComplete(on: d) {
            if let p = prev, p.adding(days: 1) == d { run += 1 } else { run = 1 }
            best = max(best, run)
            prev = d
        }
        return best
    }
}

@Model
final class HabitLog {
    var id: UUID = UUID()
    var day: Date = Date().startOfDay
    var value: Double = 0
    var habit: Habit?

    init(day: Date, value: Double) {
        self.id = UUID()
        self.day = day.startOfDay
        self.value = value
    }
}

// MARK: - Money

@Model
final class Expense {
    var id: UUID = UUID()
    var amount: Double = 0
    var category: String = "Other"
    /// "UPI" | "Cash" | "Card"
    var method: String = "UPI"
    var note: String = ""
    var date: Date = Date()
    var isIncome: Bool = false
    /// "expense" | "income" | "transfer"
    var kind: String = "expense"
    /// Account the money left (expense/transfer) or arrived in (income). nil = default account.
    var accountID: UUID? = nil
    /// Destination for transfers.
    var toAccountID: UUID? = nil

    init(amount: Double, category: String, method: String, note: String, date: Date = Date(), isIncome: Bool = false, kind: String? = nil, accountID: UUID? = nil, toAccountID: UUID? = nil) {
        self.id = UUID()
        self.amount = amount
        self.category = category
        self.method = method
        self.note = note
        self.date = date
        self.isIncome = isIncome
        self.kind = kind ?? (isIncome ? "income" : "expense")
        self.accountID = accountID
        self.toAccountID = toAccountID
    }

    var isTransfer: Bool { kind == "transfer" }
    var isSpend: Bool { !isIncome && !isTransfer }
}

@Model
final class MoneyAccount {
    var id: UUID = UUID()
    var name: String = ""
    /// "bank" | "cash"
    var type: String = "bank"
    var startingBalance: Double = 0
    var order: Int = 0
    var createdAt: Date = Date()

    init(name: String, type: String, startingBalance: Double, order: Int) {
        self.id = UUID()
        self.name = name
        self.type = type
        self.startingBalance = startingBalance
        self.order = order
        self.createdAt = Date()
    }

    var icon: String { type == "cash" ? "banknote.fill" : "building.columns.fill" }
}

@Model
final class Budget {
    var id: UUID = UUID()
    var category: String = ""
    var limit: Double = 0

    init(category: String, limit: Double) {
        self.id = UUID()
        self.category = category
        self.limit = limit
    }
}

@Model
final class RecurringItem {
    var id: UUID = UUID()
    var title: String = ""
    var amount: Double = 0
    var category: String = "Bills"
    var isIncome: Bool = false
    var accountID: UUID? = nil
    var dayOfMonth: Int = 1
    var lastApplied: Date? = nil

    init(title: String, amount: Double, category: String, isIncome: Bool, accountID: UUID?, dayOfMonth: Int) {
        self.id = UUID()
        self.title = title
        self.amount = amount
        self.category = category
        self.isIncome = isIncome
        self.accountID = accountID
        self.dayOfMonth = dayOfMonth
    }
}

@Model
final class ScreenTimeLog {
    var id: UUID = UUID()
    var day: Date = Date().startOfDay
    var minutes: Int = 0

    init(day: Date, minutes: Int) {
        self.id = UUID()
        self.day = day.startOfDay
        self.minutes = minutes
    }
}

@Model
final class FoodEntry {
    var id: UUID = UUID()
    var name: String = ""
    /// "breakfast" | "lunch" | "snacks" | "dinner"
    var meal: String = "snacks"
    var servings: Double = 1
    var calories: Double = 0     // per serving
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0
    var date: Date = Date()

    init(name: String, meal: String, servings: Double, calories: Double, protein: Double, carbs: Double, fat: Double, date: Date = Date()) {
        self.id = UUID()
        self.name = name
        self.meal = meal
        self.servings = servings
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.date = date
    }

    var totalCalories: Double { calories * servings }
    var totalProtein: Double { protein * servings }
    var totalCarbs: Double { carbs * servings }
    var totalFat: Double { fat * servings }
}

@Model
final class SATScore {
    var id: UUID = UUID()
    var date: Date = Date()
    var math: Int = 0
    var readingWriting: Int = 0
    var note: String = ""

    init(date: Date, math: Int, readingWriting: Int, note: String = "") {
        self.id = UUID()
        self.date = date
        self.math = math
        self.readingWriting = readingWriting
        self.note = note
    }
    var total: Int { math + readingWriting }
}

@Model
final class SavedFood {
    var id: UUID = UUID()
    var name: String = ""
    var serving: String = "1 serving"
    var calories: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0

    init(name: String, serving: String, calories: Double, protein: Double, carbs: Double, fat: Double) {
        self.id = UUID()
        self.name = name
        self.serving = serving
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }
}

@Model
final class CustomExercise {
    var id: UUID = UUID()
    var name: String = ""
    var muscle: String = "Other"
    var equipment: String = "Other"

    init(name: String, muscle: String, equipment: String) {
        self.id = UUID()
        self.name = name
        self.muscle = muscle
        self.equipment = equipment
    }
}

// MARK: - Gym

@Model
final class SplitDay {
    var id: UUID = UUID()
    var name: String = ""
    var order: Int = 0
    /// Weekdays this day is scheduled on, 1 = Sunday … 7 = Saturday, stored as "2,5".
    var weekdaysRaw: String = ""
    var notes: String = ""
    var colorHex: String = "FF8A3D"
    @Relationship(deleteRule: .cascade, inverse: \TemplateExercise.day) var exercises: [TemplateExercise]? = []

    init(name: String, order: Int, weekdays: [Int] = []) {
        self.id = UUID()
        self.name = name
        self.order = order
        self.weekdaysRaw = weekdays.map(String.init).joined(separator: ",")
    }

    var weekdays: [Int] {
        get { weekdaysRaw.split(separator: ",").compactMap { Int($0) } }
        set { weekdaysRaw = newValue.sorted().map(String.init).joined(separator: ",") }
    }

    var sortedExercises: [TemplateExercise] { (exercises ?? []).sorted { $0.order < $1.order } }
}

@Model
final class TemplateExercise {
    var id: UUID = UUID()
    var name: String = ""
    var sets: Int = 3
    var repLow: Int = 8
    var repHigh: Int = 12
    var restSeconds: Int = 90
    var targetWeight: Double = 0
    var order: Int = 0
    var day: SplitDay?

    init(name: String, sets: Int, repLow: Int, repHigh: Int, order: Int) {
        self.id = UUID()
        self.name = name
        self.sets = sets
        self.repLow = repLow
        self.repHigh = repHigh
        self.order = order
    }
}

@Model
final class WorkoutSession {
    var id: UUID = UUID()
    var dayName: String = ""
    var templateID: UUID? = nil
    var start: Date = Date()
    var end: Date? = nil
    var notes: String = ""
    @Relationship(deleteRule: .cascade, inverse: \SetEntry.session) var sets: [SetEntry]? = []

    init(dayName: String) {
        self.id = UUID()
        self.dayName = dayName
        self.start = Date()
    }

    var isFinished: Bool { end != nil }
    var sortedSets: [SetEntry] { (sets ?? []).sorted { ($0.exerciseOrder, $0.setIndex) < ($1.exerciseOrder, $1.setIndex) } }
    var exerciseNames: [String] {
        var seen = Set<String>(); var out: [String] = []
        for s in sortedSets where !seen.contains(s.exercise) { seen.insert(s.exercise); out.append(s.exercise) }
        return out
    }
    var volume: Double { (sets ?? []).filter(\.isDone).reduce(0) { $0 + $1.weight * Double($1.reps) } }
    var doneSetCount: Int { (sets ?? []).filter(\.isDone).count }
    var duration: TimeInterval { (end ?? Date()).timeIntervalSince(start) }
}

@Model
final class SetEntry {
    var id: UUID = UUID()
    var exercise: String = ""
    var exerciseOrder: Int = 0
    var setIndex: Int = 0
    var weight: Double = 0
    var reps: Int = 0
    var repLow: Int = 8
    var repHigh: Int = 12
    var isDone: Bool = false
    var isPR: Bool = false
    var restSeconds: Int = 90
    var doneAt: Date? = nil
    var session: WorkoutSession?

    init(exercise: String, exerciseOrder: Int, setIndex: Int, weight: Double, reps: Int, repLow: Int, repHigh: Int) {
        self.id = UUID()
        self.exercise = exercise
        self.exerciseOrder = exerciseOrder
        self.setIndex = setIndex
        self.weight = weight
        self.reps = reps
        self.repLow = repLow
        self.repHigh = repHigh
    }

    /// Epley estimated one-rep max.
    var e1RM: Double { reps <= 0 ? 0 : weight * (1 + Double(reps) / 30) }
}

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        TaskItem.self, PlanEvent.self, StudyLog.self, Note.self,
        Habit.self, HabitLog.self, Expense.self,
        SplitDay.self, TemplateExercise.self, WorkoutSession.self, SetEntry.self,
        MoneyAccount.self, Budget.self, RecurringItem.self, ScreenTimeLog.self, CustomExercise.self,
        FoodEntry.self, SavedFood.self, SATScore.self
    ]
}
