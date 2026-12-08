import Foundation
import SwiftData

enum Seeder {
    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Prefs.didSeed) else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Habit>())) ?? 0
        if existing == 0 {
            let habits: [Habit] = [
                Habit(name: "Water", icon: "drop.fill", colorHex: "4C8DFF", kind: "count", target: 3000, step: 250, unit: "ml", autoKey: "water", order: 0),
                Habit(name: "Protein", icon: "fork.knife", colorHex: "F5C431", kind: "count", target: 140, step: 20, unit: "g", autoKey: "protein", order: 1),
                Habit(name: "Screen time", icon: "iphone", colorHex: "F25C78", kind: "check", autoKey: "screen", order: 2),
                Habit(name: "Read", icon: "book.fill", colorHex: "8C78FA", kind: "count", target: 20, step: 10, unit: "min", order: 3)
            ]
            habits.forEach { context.insert($0) }
        }
        try? context.save()
        defaults.set(true, forKey: Prefs.didSeed)
    }

    /// Small data fixes for people upgrading from an earlier build.
    @MainActor
    static func migrate(_ context: ModelContext) {
        let habits = (try? context.fetch(FetchDescriptor<Habit>())) ?? []
        for h in habits where h.autoKey.isEmpty && h.name.lowercased().hasPrefix("screen time") { h.autoKey = "screen"; h.name = "Screen time" }
        // SAT + Misc study areas
        var subs = Prefs.subjectList
        if !UserDefaults.standard.bool(forKey: "migrate.subjects.v2") {
            for extra in ["SAT", "Misc"] where !subs.contains(extra) { subs.append(extra) }
            Prefs.setSubjects(subs)
            UserDefaults.standard.set(true, forKey: "migrate.subjects.v2")
        }
        // Gym, sleep and study are tracked in Health, WHOOP and School now.
        if !UserDefaults.standard.bool(forKey: "migrate.habits.v2") {
            for h in habits where ["gym", "sleep", "study"].contains(h.autoKey) { h.isArchived = true }
            if !habits.contains(where: { $0.name == "Read" }) {
                context.insert(Habit(name: "Read", icon: "book.fill", colorHex: "8C78FA", kind: "count", target: 20, step: 10, unit: "min", order: (habits.map(\.order).max() ?? 0) + 1))
            }
            UserDefaults.standard.set(true, forKey: "migrate.habits.v2")
        }
        try? context.save()
    }
}
