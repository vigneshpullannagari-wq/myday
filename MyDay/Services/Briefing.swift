import Foundation
import SwiftData

/// Builds the friendly-coach summary at the top of Today.
/// Plain, factual summary rows for the top of Today.
struct Briefing {
    enum Target { case body, gym, tasks, school, money, study }
    struct Row: Identifiable {
        var id: String { title }
        var icon: String
        var colorHex: String
        var title: String
        var detail: String?
        var target: Target
    }
    var greeting: String
    var rows: [Row]

    @MainActor
    static func make(tasks: [TaskItem], events: [PlanEvent], habits: [Habit], expenses: [Expense], splitDays: [SplitDay], sessions: [WorkoutSession]) -> Briefing {
        let now = Date()
        let hour = Calendar.current.component(.hour, from: now)
        let greeting: String
        switch hour {
        case 4..<12: greeting = "Good morning"
        case 12..<17: greeting = "Good afternoon"
        default: greeting = "Good evening"
        }

        var rows: [Row] = []
        let whoop = WhoopService.shared
        let todaySplit = splitDays.first { $0.weekdays.contains(now.weekday) }
        let trainedToday = sessions.contains { $0.start.isSameDay(as: now) && $0.isFinished }
        let rec = whoop.todayRecovery?.score?.recoveryScore

        // Training
        if trainedToday {
            rows.append(Row(icon: "checkmark", colorHex: "34C759", title: "Workout done", detail: nil, target: .gym))
        } else if let d = todaySplit {
            var detail = "\(d.sortedExercises.count) exercises"
            if let rec {
                detail = rec >= 67 ? "Recovered. Go for progress" : rec >= 34 ? "Moderate recovery" : "Low recovery. Go lighter"
            }
            rows.append(Row(icon: "dumbbell.fill", colorHex: "FF8A3D", title: "\(d.name) day", detail: detail, target: .gym))
        }

        // Tasks
        let open = tasks.filter { !$0.isDone }
        let overdue = open.filter(\.isOverdue)
        let dueToday = open.filter { ($0.due?.isSameDay(as: now) ?? false) }
        if !overdue.isEmpty {
            rows.append(Row(icon: "exclamationmark.circle.fill", colorHex: "FF453A", title: "\(overdue.count) overdue", detail: overdue[0].title, target: .tasks))
        }
        if !dueToday.isEmpty {
            rows.append(Row(icon: "checklist", colorHex: "FF9F0A", title: "\(dueToday.count) due today", detail: dueToday[0].title, target: .tasks))
        }

        // Next school deadline
        let soonSchool = open.filter { t in
            guard t.isSchool, let d = t.due else { return false }
            return d > now.endOfDay && d <= now.adding(days: 4).endOfDay
        }.sorted { ($0.due ?? now) < ($1.due ?? now) }
        if let next = soonSchool.first, let d = next.due {
            let when = Fmt.relativeDay(d) == "Tomorrow" ? "Tomorrow" : Fmt.shortWeekday.string(from: d)
            rows.append(Row(icon: "graduationcap.fill", colorHex: SubjectStyle.colorHex(next.subject), title: next.title, detail: "\(next.subject.map(SubjectStyle.short) ?? "School") · due \(when)", target: .school))
        }

        // Study
        let studyToday = events.filter { $0.isStudy && $0.start.isSameDay(as: now) && $0.end > now }.sorted { $0.start < $1.start }
        if let s = studyToday.first {
            let subj = s.subject.map(SubjectStyle.short) ?? s.title
            rows.append(Row(icon: "book.fill", colorHex: SubjectStyle.colorHex(s.subject), title: "\(subj) study", detail: Fmt.time.string(from: s.start) + (studyToday.count > 1 ? " · \(studyToday.count - 1) more today" : ""), target: .study))
        }

        // Money
        let budget = UserDefaults.standard.double(forKey: Prefs.monthlyBudget)
        if budget > 0 {
            let spent = expenses.filter { !$0.isIncome && $0.date >= now.startOfMonth }.reduce(0) { $0 + $1.amount }
            let daysInMonth = Calendar.current.range(of: .day, in: .month, for: now)?.count ?? 30
            let expected = budget * Double(Calendar.current.component(.day, from: now)) / Double(daysInMonth)
            let diff = expected - spent
            if spent > budget {
                rows.append(Row(icon: "indianrupeesign", colorHex: "FF453A", title: "\(Fmt.money(spent - budget)) over budget", detail: "This month", target: .money))
            } else if diff < 0 {
                rows.append(Row(icon: "indianrupeesign", colorHex: "FF9F0A", title: "\(Fmt.money(-diff)) ahead of pace", detail: "\(Fmt.money(budget - spent)) left this month", target: .money))
            }
        }
        return Briefing(greeting: greeting, rows: rows)
    }
}
