import Foundation
import SwiftData

/// Builds the friendly-coach summary at the top of Today.
struct Briefing {
    var greeting: String
    var lines: [String]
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

        var lines: [String] = []
        let whoop = WhoopService.shared
        var tip: String? = nil
        let todaySplit = splitDays.first { $0.weekdays.contains(now.weekday) }
        let trainedToday = sessions.contains { $0.start.isSameDay(as: now) && $0.isFinished }

        // Body
        if let rec = whoop.todayRecovery?.score?.recoveryScore {
            let r = Int(rec.rounded())
            var sleepBit = ""
            if let s = whoop.lastSleep, s.end.isSameDay(as: now) {
                sleepBit = " after \(Fmt.duration(ms: s.asleepMilli)) of sleep"
            }
            if rec >= 67 {
                lines.append("Recovery's green at \(r)%\(sleepBit). Your body's ready, so make it count.")
                if let d = todaySplit, !trainedToday { tip = "Good day to push \(d.name). Go for a PR on your first lift." }
            } else if rec >= 34 {
                lines.append("Recovery's \(r)%\(sleepBit). Solid, not peak: train smart today.")
                if let d = todaySplit, !trainedToday { tip = "\(d.name) as planned, but stop a rep or two before failure." }
            } else {
                lines.append("Recovery's low at \(r)%\(sleepBit). Take it easy and prioritise sleep tonight.")
                if todaySplit != nil, !trainedToday { tip = "Go lighter today: drop a set per exercise, or swap for a walk and mobility." }
            }
        } else if whoop.isConnected {
            lines.append("Your WHOOP recovery isn't in yet. It usually lands after you wake up.")
        }

        // Training
        if trainedToday {
            lines.append("Workout done today. Nice work.")
        } else if let d = todaySplit, tip == nil {
            lines.append("It's \(d.name) day.")
        }

        // Tasks
        let open = tasks.filter { !$0.isDone }
        let overdue = open.filter(\.isOverdue)
        let dueToday = open.filter { ($0.due?.isSameDay(as: now) ?? false) }
        let soonSchool = open.filter { t in
            guard t.isSchool, let d = t.due else { return false }
            return d > now.endOfDay && d <= now.adding(days: 3).endOfDay
        }.sorted { ($0.due ?? now) < ($1.due ?? now) }

        if !overdue.isEmpty {
            lines.append("\(overdue.count) overdue \(overdue.count == 1 ? "task" : "tasks"): start with \"\(overdue[0].title)\".")
        }
        if !dueToday.isEmpty {
            let names = dueToday.prefix(2).map { "\"\($0.title)\"" }.joined(separator: " and ")
            lines.append(dueToday.count > 2 ? "\(dueToday.count) things due today, including \(names)." : "Due today: \(names).")
        }
        if let next = soonSchool.first, let d = next.due {
            let subj = next.subject.map { SubjectStyle.short($0) + " " } ?? ""
            lines.append("Heads up: \(subj)\"\(next.title)\" is due \(Fmt.relativeDay(d).lowercased() == "tomorrow" ? "tomorrow" : Fmt.shortWeekday.string(from: d)).")
        }

        // Study
        let studyToday = events.filter { $0.isStudy && $0.start.isSameDay(as: now) && $0.end > now }.sorted { $0.start < $1.start }
        if let s = studyToday.first {
            lines.append("Study block: \(s.subject.map(SubjectStyle.short) ?? s.title) at \(Fmt.time.string(from: s.start)).")
        }

        // Money
        let budget = UserDefaults.standard.double(forKey: Prefs.monthlyBudget)
        if budget > 0 {
            let monthStart = now.startOfMonth
            let spent = expenses.filter { !$0.isIncome && $0.date >= monthStart }.reduce(0) { $0 + $1.amount }
            let daysInMonth = Calendar.current.range(of: .day, in: .month, for: now)?.count ?? 30
            let day = Calendar.current.component(.day, from: now)
            let expected = budget * Double(day) / Double(daysInMonth)
            let diff = expected - spent
            if spent > budget {
                lines.append("You're \(Fmt.money(spent - budget)) over budget this month. Easy on spending.")
            } else if diff >= 0 {
                lines.append("Money's on track: \(Fmt.money(diff)) under pace this month.")
            } else {
                lines.append("Spending is \(Fmt.money(-diff)) ahead of pace. Maybe skip the extra order today.")
            }
        }

        if lines.isEmpty {
            lines.append("Clear day so far. Add a task or plan a study block to get going.")
        }
        return Briefing(greeting: greeting, lines: lines, trainingTip: tip)
    }
}
