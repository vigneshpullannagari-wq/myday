import SwiftUI
import SwiftData
import Charts

struct WeeklyReviewView: View {
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \StudyLog.start, order: .reverse) private var studyLogs: [StudyLog]
    @State private var whoop = WhoopService.shared
    @State private var weekOffset = 0

    private var weekStart: Date {
        let start = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return start.adding(days: 7 * weekOffset)
    }
    private var weekEnd: Date { weekStart.adding(days: 7) }
    private func inWeek(_ d: Date) -> Bool { d >= weekStart && d < weekEnd }

    var body: some View {
        let workouts = sessions.filter { $0.isFinished && inWeek($0.start) }
        let studyMin = studyLogs.filter { inWeek($0.start) }.reduce(0) { $0 + $1.minutes }
        let tasksDone = tasks.filter { $0.isDone && inWeek($0.doneAt ?? .distantPast) }.count
        let spent = expenses.filter { !$0.isIncome && inWeek($0.date) }.reduce(0) { $0 + $1.amount }
        let recs = whoop.snapshot.recoveries.compactMap { r -> Double? in
            guard let d = r.createdAt, inWeek(d) else { return nil }
            return r.score?.recoveryScore
        }
        let avgRec = recs.isEmpty ? nil : recs.reduce(0, +) / Double(recs.count)
        let sleeps = whoop.snapshot.sleeps.filter { !$0.isNap && inWeek($0.end) }
        let avgSleep = sleeps.isEmpty ? nil : sleeps.map(\.asleepMilli).reduce(0, +) / Double(sleeps.count)
        let active = habits.filter { !$0.isArchived }
        let days = (0..<7).map { weekStart.adding(days: $0) }.filter { $0 <= Date() }

        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Button { weekOffset -= 1 } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text("\(Fmt.dayMonth.string(from: weekStart)) – \(Fmt.dayMonth.string(from: weekEnd.adding(days: -1)))").font(.headline)
                    Spacer()
                    Button { weekOffset += 1 } label: { Image(systemName: "chevron.right") }.disabled(weekOffset >= 0)
                }
                .padding(.horizontal, 6)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    tile("Workouts", "\(workouts.count)", "dumbbell.fill", Theme.accent)
                    tile("Studied", Fmt.duration(seconds: Double(studyMin * 60)), "book.fill", Color(hex: "8C78FA"))
                    tile("Tasks done", "\(tasksDone)", "checkmark.circle.fill", Theme.good)
                    tile("Spent", Fmt.money(spent), "indianrupeesign", Theme.warn)
                    tile("Avg recovery", avgRec.map { "\(Int($0))%" } ?? "–", "heart.fill", Theme.recoveryColor(avgRec))
                    tile("Avg sleep", avgSleep.map { Fmt.duration(ms: $0) } ?? "–", "moon.fill", Theme.sleep)
                }

                if !active.isEmpty && !days.isEmpty {
                    Card {
                        SectionTitle(title: "Habits", systemImage: "flame")
                        ForEach(active) { h in
                            let rate = Double(days.filter { h.isComplete(on: $0) }.count) / Double(days.count)
                            HStack {
                                Image(systemName: h.icon).foregroundStyle(Color(hex: h.colorHex)).frame(width: 22)
                                Text(h.name).font(.subheadline)
                                Spacer()
                                HStack(spacing: 3) {
                                    ForEach(days, id: \.self) { d in
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(h.isComplete(on: d) ? Color(hex: h.colorHex) : Color(.tertiarySystemFill))
                                            .frame(width: 14, height: 14)
                                    }
                                }
                                Text("\(Int(rate * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 36, alignment: .trailing)
                            }
                        }
                    }
                }

                Card {
                    SectionTitle(title: "Coach's take", systemImage: "sparkles")
                    Text(summary(workouts: workouts.count, studyMin: studyMin, avgRec: avgRec, avgSleep: avgSleep, spent: spent))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Weekly review")
    }

    private func tile(_ title: String, _ value: String, _ icon: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).foregroundStyle(color)
            Text(value).font(.title2.bold().monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func summary(workouts: Int, studyMin: Int, avgRec: Double?, avgSleep: Double?, spent: Double) -> String {
        var parts: [String] = []
        if workouts >= 4 { parts.append("Strong training week with \(workouts) sessions.") }
        else if workouts > 0 { parts.append("\(workouts) workout\(workouts == 1 ? "" : "s") this week. One more would keep momentum up.") }
        else { parts.append("No workouts logged yet this week. Even one session counts.") }
        if studyMin >= 600 { parts.append("Over \(studyMin / 60) hours of focused study, which is great consistency.") }
        else if studyMin > 0 { parts.append("\(Fmt.duration(seconds: Double(studyMin * 60))) studied. Short daily blocks add up fast.") }
        if let s = avgSleep {
            let h = s / 3_600_000
            parts.append(h >= 7.5 ? "Sleep averaged \(Fmt.duration(ms: s)), nicely recovered." : "Sleep averaged \(Fmt.duration(ms: s)). Getting to bed 30 min earlier would help recovery.")
        }
        if let r = avgRec, r < 50 { parts.append("Recovery ran low (\(Int(r))%), so keep intensity sensible.") }
        let budget = UserDefaults.standard.double(forKey: Prefs.monthlyBudget)
        if budget > 0 && spent > budget / 4 { parts.append("Spending was above a quarter of your monthly budget.") }
        return parts.joined(separator: " ")
    }
}
