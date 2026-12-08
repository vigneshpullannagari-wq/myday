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
    static func suggestion(for exercise: String, repLow: Int, repHigh: Int, sessions: [WorkoutSession], fallbackWeight: Double = 0) -> (weight: Double, reps: Int, note: String?) {
        let last = lastSets(for: exercise, sessions: sessions)
        guard let top = last.max(by: { $0.weight < $1.weight }) else { return (fallbackWeight, repHigh == repLow ? repLow : repLow, nil) }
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
        session.templateID = day?.id
        context.insert(session)
        if let day {
            for (i, ex) in day.sortedExercises.enumerated() {
                let sug = suggestion(for: ex.name, repLow: ex.repLow, repHigh: ex.repHigh, sessions: sessions, fallbackWeight: ex.targetWeight)
                for n in 0..<max(1, ex.sets) {
                    let set = SetEntry(exercise: ex.name, exerciseOrder: i, setIndex: n, weight: sug.weight, reps: sug.reps, repLow: ex.repLow, repHigh: ex.repHigh)
                    set.restSeconds = ex.restSeconds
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
        let rest = max(30, UserDefaults.standard.integer(forKey: Prefs.restSeconds))
        for n in 0..<sets {
            let set = SetEntry(exercise: name, exerciseOrder: order, setIndex: n, weight: sug.weight, reps: sug.reps, repLow: 8, repHigh: 12)
            set.restSeconds = rest
            context.insert(set)
            set.session = session
        }
        try? context.save()
    }

    static func addSet(to exercise: String, in session: WorkoutSession, context: ModelContext) {
        let existing = session.sortedSets.filter { $0.exercise == exercise }
        guard let last = existing.last else { return }
        let set = SetEntry(exercise: exercise, exerciseOrder: last.exerciseOrder, setIndex: last.setIndex + 1, weight: last.weight, reps: last.reps, repLow: last.repLow, repHigh: last.repHigh)
        set.restSeconds = last.restSeconds
        context.insert(set)
        set.session = session
        try? context.save()
    }

    /// Marks PR sets and closes the session. Returns names of exercises with PRs.
    @discardableResult
    static func finish(_ session: WorkoutSession, context: ModelContext, sessions: [WorkoutSession]) -> [String] {
        // drop sets that were never ticked off
        for s in session.sets ?? [] where !s.isDone { context.delete(s) }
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

    /// The set you should do next (first unticked set in order).
    static func currentSet(in session: WorkoutSession) -> SetEntry? {
        session.sortedSets.first { !$0.isDone }
    }

    /// Ticks a set and starts its rest timer (unless it was the last set).
    static func complete(_ set: SetEntry, in session: WorkoutSession, context: ModelContext) {
        set.isDone = true
        set.doneAt = Date()
        try? context.save()
        if currentSet(in: session) != nil {
            RestTimer.shared.start(seconds: set.restSeconds)
        } else {
            RestTimer.shared.stop()
        }
    }

    /// Does today's session differ from its workout (weights, set counts, new exercises)?
    static func templateChanges(_ session: WorkoutSession, template: SplitDay) -> Bool {
        let done = session.sortedSets.filter(\.isDone)
        let names = session.exerciseNames.filter { n in done.contains { $0.exercise == n } }
        let tNames = template.sortedExercises.map(\.name)
        if names != tNames.filter({ n in names.contains(n) }) || names.contains(where: { !tNames.contains($0) }) { return true }
        for ex in template.sortedExercises {
            let sets = done.filter { $0.exercise == ex.name }
            guard !sets.isEmpty else { continue }
            if sets.count != ex.sets { return true }
            if (sets.map(\.weight).max() ?? 0) != ex.targetWeight { return true }
        }
        return false
    }

    /// Saves today's weights, set counts and added exercises back into the workout.
    static func updateTemplate(_ template: SplitDay, from session: WorkoutSession, context: ModelContext) {
        let done = session.sortedSets.filter(\.isDone)
        var order = (template.sortedExercises.map(\.order).max() ?? -1) + 1
        for name in session.exerciseNames {
            let sets = done.filter { $0.exercise == name }
            guard !sets.isEmpty else { continue }
            if let ex = template.sortedExercises.first(where: { $0.name == name }) {
                ex.sets = sets.count
                ex.targetWeight = sets.map(\.weight).max() ?? ex.targetWeight
                ex.restSeconds = sets.first?.restSeconds ?? ex.restSeconds
            } else {
                let ex = TemplateExercise(name: name, sets: sets.count, repLow: sets.first?.repLow ?? 8, repHigh: sets.first?.repHigh ?? 12, order: order)
                ex.targetWeight = sets.map(\.weight).max() ?? 0
                ex.restSeconds = sets.first?.restSeconds ?? 90
                context.insert(ex)
                ex.day = template
                order += 1
            }
        }
        try? context.save()
    }

    static func estimatedMinutes(_ day: SplitDay) -> Int {
        let secs = day.sortedExercises.reduce(0) { $0 + $1.sets * (45 + $1.restSeconds) }
        return max(5, Int((Double(secs) / 60).rounded()))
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
