import Foundation
import SwiftData

@MainActor
enum HabitEngine {
    static func setValue(_ habit: Habit, _ value: Double, on day: Date = Date(), context: ModelContext) {
        let d = day.startOfDay
        for log in (habit.logs ?? []) where log.day == d { context.delete(log) }
        if value > 0 {
            let log = HabitLog(day: d, value: value, habit: habit)
            context.insert(log)
            if habit.logs == nil { habit.logs = [] }
            habit.logs?.append(log)
        }
        try? context.save()
        SharedSnapshot.update()
    }

    static func add(_ habit: Habit, _ delta: Double, on day: Date = Date(), context: ModelContext) {
        setValue(habit, max(0, habit.value(on: day) + delta), on: day, context: context)
    }

    static func toggle(_ habit: Habit, on day: Date = Date(), context: ModelContext) {
        if habit.isCount {
            add(habit, habit.step, on: day, context: context)
        } else {
            setValue(habit, habit.isComplete(on: day) ? 0 : 1, on: day, context: context)
        }
    }

    static func habit(_ key: String, context: ModelContext) -> Habit? {
        let all = (try? context.fetch(FetchDescriptor<Habit>())) ?? []
        return all.first { $0.autoKey == key && !$0.isArchived }
    }

    /// Fills auto habits from real data. Only ever raises values, never lowers what you logged.
    static func autoSync(context: ModelContext) {
        let today = Date()
        let whoop = WhoopService.shared

        if let gym = habit("gym", context: context), !gym.isComplete(on: today) {
            let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
            let didLift = sessions.contains { $0.start.isSameDay(as: today) && $0.isFinished && $0.doneSetCount > 0 }
            let whoopWorkout = whoop.workouts(on: today).contains { ($0.score?.strain ?? 0) >= 5 }
            if didLift || whoopWorkout { setValue(gym, 1, on: today, context: context) }
        }

        if let study = habit("study", context: context) {
            let logs = (try? context.fetch(FetchDescriptor<StudyLog>())) ?? []
            let mins = Double(logs.filter { $0.start.isSameDay(as: today) }.reduce(0) { $0 + $1.minutes })
            if mins > study.value(on: today) { setValue(study, mins, on: today, context: context) }
        }

        if let sleep = habit("sleep", context: context), !sleep.isComplete(on: today),
           let s = whoop.lastSleep, s.end.isSameDay(as: today) {
            let d = UserDefaults.standard
            let bedH = d.integer(forKey: Prefs.bedHour), bedM = d.integer(forKey: Prefs.bedMinute)
            // target bedtime on the evening before the sleep ended
            var comps = Calendar.current.dateComponents([.year, .month, .day], from: s.end.adding(days: bedH < 12 ? 0 : -1))
            comps.hour = bedH; comps.minute = bedM
            if let target = Calendar.current.date(from: comps), s.start <= target.addingTimeInterval(30 * 60) {
                setValue(sleep, 1, on: today, context: context)
            }
        }
    }
}
