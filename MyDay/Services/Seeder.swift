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
                Habit(name: "Gym", icon: "dumbbell.fill", colorHex: "FF8A3D", kind: "check", autoKey: "gym", order: 0),
                Habit(name: "Water", icon: "drop.fill", colorHex: "4C8DFF", kind: "count", target: 3000, step: 250, unit: "ml", autoKey: "water", order: 1),
                Habit(name: "Protein", icon: "bolt.heart.fill", colorHex: "F5C431", kind: "count", target: 140, step: 10, unit: "g", autoKey: "protein", order: 2),
                Habit(name: "Study", icon: "book.fill", colorHex: "8C78FA", kind: "count", target: 120, step: 15, unit: "min", autoKey: "study", order: 3),
                Habit(name: "Sleep on time", icon: "moon.stars.fill", colorHex: "3DD9B4", kind: "check", autoKey: "sleep", order: 4),
                Habit(name: "Screen time < 3h", icon: "iphone", colorHex: "F25C78", kind: "check", order: 5)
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
        for h in habits where h.autoKey.isEmpty && h.name.lowercased().hasPrefix("screen time") { h.autoKey = "screen" }
        try? context.save()
    }
}
