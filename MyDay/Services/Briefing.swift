import Foundation
import SwiftData

/// Builds the friendly-coach summary at the top of Today.
struct Briefing {
    struct Row: Hashable {
        var icon: String
        var colorHex: String
        var text: String
    }
    var greeting: String
    var headline: String
    var rows: [Row]
    var trainingTip: String?

    @MainActor
    static func make(tasks: [TaskItem], events: [PlanEvent], habits: [Habit], expenses: [Expense], splitDays: [SplitDay], sessions: [WorkoutSession]) -> Briefing {
        let now = Date()
        let hour = Calendar.current.component(.hour, from: now)
        let name = Prefs.userName
        let greeting: String
        switch hour {
        case 4..<12: greeting = "Good morning, \(name)"
        case 12..<17: greeting = "Good afternoon, \(name)"
        case 17..<22: greeting = "Good evening, \(name)"
        default: greeting = "Late one, \(name)"
        }

        var rows: [Row] = []
        var headline = ""
        var tip: String? = nil
        let whoop = WhoopService.shared
        let todaySplit = splitDays.first { $0.weekdays.contains(now.weekday) }
        let trainedToday = sessions.contains { $0.start.isSameDay(as: now) && $0.isFinished }

        // Body
        if let rec = whoop.todayRecovery?.score?.recoveryScore {
            let r = Int(rec.rounded())
            var text = "\(r)% recovery"
            if let s = whoop.lastSleep, s.end.isSameDay(as: now) { text += " · \(Fmt.duration(ms: s.asleepMilli)) sleep" }
            rows.append(Row(icon: "heart.fill", colorHex: rec >= 67 ? "34C759" : rec >= 34 ? "F5C431" : "F25C78", text: text))
            if rec >= 67 {
                headline = "Green day. Your body's ready, so make it count."
                if let d = todaySplit, !trainedToday { tip = "Push hard on \(d.name). Go for a PR on your first lift." }
            } else if rec >= 34 {
                headline = "Solid recovery. Train smart, not all-out."
                if let d = todaySplit, !trainedToday { tip = "\(d.name) as planned. Stop a rep or two before failure." }
            } else {
                headline = "Low recovery. Go easy and get to bed early tonight."
                if todaySplit != nil, !trainedToday { tip = "Lighter session today: drop a set per exercise, or walk instead." }
            }
        }

        // Training
        if trainedToday {
            rows.append(Row(icon: "checkmark.seal.fill", colorHex: "34C759", text: "Workout done. Nice work."))
        } else if let d = todaySplit, tip == nil {
            rows.append(Row(icon: "dumbbell.fill", colorHex: "FF8A3D", text: "\(d.name) day · \(d.sortedExercises.count) exercises"))
        }

        // Tasks
        let open = tasks.filter { !$0.isDone }
        let overdue = open.filter(\.isOverdue)
        let dueToday = open.filter { ($0.due?.isSameDay(as: now) ?? false) }
        if !overdue.isEmpty || !dueToday.isEmpty {
            var parts: [String] = []
            if !overdue.isEmpty { parts.append("\(overdue.count) overdue") }
            if !dueToday.isEmpty { parts.append("\(dueToday.count) due today") }
            let first = (overdue.first ?? dueToday.first)!.title
            rows.append(Row(icon: "checklist", colorHex: overdue.isEmpty ? "FF8A3D" : "F25C78", text: parts.joined(separator: ", ") + " · start with \(first)"))
        }

        // Next school deadline
        let soonSchool = open.filter { t in
            guard t.isSchool, let d = t.due else { return false }
            return d > now.endOfDay && d <= now.adding(days: 3).endOfDay
        }.sorted { ($0.due ?? now) < ($1.due ?? now) }
        if let next = soonSchool.first, let d = next.due {
            let when = Fmt.relativeDay(d) == "Tomorrow" ? "tomorrow" : Fmt.shortWeekday.string(from: d)
            rows.append(Row(icon: "graduationcap.fill", colorHex: SubjectStyle.colorHex(next.subject), text: "\(next.title) · due \(when)"))
        }

        // Study
        let studyToday = events.filter { $0.isStudy && $0.start.isSameDay(as: now) && $0.end > now }.sorted { $0.start < $1.start }
        if let s = studyToday.first {
            let subj = s.subject.map(SubjectStyle.short) ?? s.title
            rows.append(Row(icon: "book.fill", colorHex: SubjectStyle.colorHex(s.subject), text: "\(subj) study at \(Fmt.time.string(from: s.start))" + (studyToday.count > 1 ? " +\(studyToday.count - 1) more" : "")))
        }

        // Money
        let budget = UserDefaults.standard.double(forKey: Prefs.monthlyBudget)
        if budget > 0 {
            let spent = expenses.filter { !$0.isIncome && $0.date >= now.startOfMonth }.reduce(0) { $0 + $1.amount }
            let daysInMonth = Calendar.current.range(of: .day, in: .month, for: now)?.count ?? 30
            let expected = budget * Double(Calendar.current.component(.day, from: now)) / Double(daysInMonth)
            let diff = expected - spent
            if spent > budget {
                rows.append(Row(icon: "indianrupeesign", colorHex: "F25C78", text: "\(Fmt.money(spent - budget)) over budget this month"))
            } else if diff >= 0 {
                rows.append(Row(icon: "indianrupeesign", colorHex: "34C759", text: "\(Fmt.money(diff)) under budget pace"))
            } else {
                rows.append(Row(icon: "indianrupeesign", colorHex: "F5C431", text: "\(Fmt.money(-diff)) ahead of budget pace, so go easy"))
            }
        }

        if headline.isEmpty {
            if !overdue.isEmpty { headline = "Let's clear the backlog first." }
            else if !dueToday.isEmpty { headline = "A few things to finish today. You've got this." }
            else if !studyToday.isEmpty { headline = "Study block planned. Protect that time." }
            else if hour >= 21 { headline = "Wind down and hit your bedtime." }
            else { headline = "Clear day so far. Plan a study block or a task." }
        }
        return Briefing(greeting: greeting, headline: headline, rows: Array(rows.prefix(5)), trainingTip: tip)
    }
}
