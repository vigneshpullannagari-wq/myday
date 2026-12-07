import Foundation
import SwiftData

@MainActor
enum GymEngine {
    /// Last finished sets for an exercise (most recent session that included it).
    static func lastSets(for exercise: String, before date: Date = .distantFuture, sessions: [WorkoutSession]) -> [SetEntry] {
        for s in sessions.sorted(by: { $0.start > $1.start }) where s.isFinished && s.start < date {
            let sets = s.sortedSets.filter { $0.exercise == exercise && $0.isDone }
            if !sets.isEmpty { return sets }
        }
        return []
    }

    /// Double progression: hit the top of the rep range on every set → add weight.
    static func suggestion(for exercise: String, repLow: Int, repHigh: Int, sessions: [WorkoutSession]) -> (weight: Double, reps: Int, note: String?) {
        let last = lastSets(for: exercise, sessions: sessions)
        guard let top = last.max(by: { $0.weight < $1.weight }) else { return (0, repLow, nil) }
        let step = max(0.5, UserDefaults.standard.double(forKey: Prefs.weightStep))
        let workSets = last.filter { $0.weight == top.weight }
        let hitTop = workSets.allSatisfy { $0.reps >= repHigh }
        if hitTop && top.weight > 0 {
            return (top.weight + step, repLow, "Try \(Fmt.weight(top.weight + step)) kg")
        }
        let minReps = workSets.map(\.reps).min() ?? repLow
        return (top.weight, max(repLow, minReps), top.weight > 0 ? "Beat \(minReps) reps" : nil)
    }

    static func start(day: SplitDay?, context: ModelContext, sessions: [WorkoutSession]) -> WorkoutSession {
        let session = WorkoutSession(dayName: day?.name ?? "Workout")
        context.insert(session)
        if let day {
            for (i, ex) in day.sortedExercises.enumerated() {
                let sug = suggestion(for: ex.name, repLow: ex.repLow, repHigh: ex.repHigh, sessions: sessions)
                for n in 0..<max(1, ex.sets) {
                    let set = SetEntry(exercise: ex.name, exerciseOrder: i, setIndex: n, weight: sug.weight, reps: sug.reps, repLow: ex.repLow, repHigh: ex.repHigh)
                    context.insert(set)
                    set.session = session
                }
            }
        }
        try? context.save()
        return session
    }

    static func addExercise(_ name: String, to session: WorkoutSession, sets: Int = 3, context: ModelContext, sessions: [WorkoutSession]) {
        let order = (session.sets ?? []).map(\.exerciseOrder).max().map { $0 + 1 } ?? 0
        let sug = suggestion(for: name, repLow: 8, repHigh: 12, sessions: sessions)
        for n in 0..<sets {
            let set = SetEntry(exercise: name, exerciseOrder: order, setIndex: n, weight: sug.weight, reps: sug.reps, repLow: 8, repHigh: 12)
            context.insert(set)
            set.session = session
        }
        try? context.save()
    }

    static func addSet(to exercise: String, in session: WorkoutSession, context: ModelContext) {
        let existing = session.sortedSets.filter { $0.exercise == exercise }
        guard let last = existing.last else { return }
        let set = SetEntry(exercise: exercise, exerciseOrder: last.exerciseOrder, setIndex: last.setIndex + 1, weight: last.weight, reps: last.reps, repLow: last.repLow, repHigh: last.repHigh)
        context.insert(set)
        set.session = session
        try? context.save()
    }

    /// Marks PR sets and closes the session. Returns names of exercises with PRs.
    @discardableResult
    static func finish(_ session: WorkoutSession, context: ModelContext, sessions: [WorkoutSession]) -> [String] {
        // drop untouched empty sets
        for s in session.sets ?? [] where !s.isDone && s.reps == 0 { context.delete(s) }
        session.end = Date()
        var prs: [String] = []
        for name in session.exerciseNames {
            let mine = session.sortedSets.filter { $0.exercise == name && $0.isDone && $0.weight > 0 }
            guard let best = mine.max(by: { $0.e1RM < $1.e1RM }) else { continue }
            let previousBest = sessions.filter { $0.id != session.id && $0.isFinished }
                .flatMap { ($0.sets ?? []).filter { $0.exercise == name && $0.isDone } }
                .map(\.e1RM).max() ?? 0
            if previousBest > 0 && best.e1RM > previousBest + 0.01 {
                best.isPR = true
                prs.append(name)
            }
        }
        try? context.save()
        RestTimer.shared.stop()
        HabitEngine.autoSync(context: context)
        return prs
    }

    static func apply(template: SplitTemplate, context: ModelContext, existing: [SplitDay]) {
        existing.forEach { context.delete($0) }
        for (i, d) in template.days.enumerated() {
            let day = SplitDay(name: d.0, order: i, weekdays: d.1)
            context.insert(day)
            for (j, e) in d.2.enumerated() {
                let ex = TemplateExercise(name: e.0, sets: e.1, repLow: e.2, repHigh: e.3, order: j)
                context.insert(ex)
                ex.day = day
            }
        }
        try? context.save()
    }

    /// Best estimated 1RM per session for an exercise, oldest first.
    static func progress(for exercise: String, sessions: [WorkoutSession]) -> [(date: Date, e1rm: Double, top: Double)] {
        sessions.filter(\.isFinished).sorted { $0.start < $1.start }.compactMap { s in
            let sets = (s.sets ?? []).filter { $0.exercise == exercise && $0.isDone && $0.weight > 0 }
            guard let best = sets.max(by: { $0.e1RM < $1.e1RM }) else { return nil }
            return (date: s.start, e1rm: best.e1RM, top: sets.map(\.weight).max() ?? 0)
        }
    }
}
