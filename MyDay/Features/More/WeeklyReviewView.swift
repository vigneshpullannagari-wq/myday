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

        List {
            Section {
                LabeledContent { Text(Fmt.duration(seconds: Double(studyMin * 60))) } label: { Label { Text("Studied") } icon: { IconTile(systemName: "book.fill", color: .purple, size: 28) } }
                LabeledContent { Text("\(workouts.count)") } label: { Label { Text("Workouts") } icon: { IconTile(systemName: "dumbbell.fill", color: .orange, size: 28) } }
                LabeledContent { Text("\(tasksDone)") } label: { Label { Text("To-dos done") } icon: { IconTile(systemName: "checkmark", color: .green, size: 28) } }
                LabeledContent { Text(Fmt.money(spent)) } label: { Label { Text("Spent") } icon: { IconTile(systemName: "indianrupeesign", color: .teal, size: 28) } }
                LabeledContent { Text(avgRec.map { "\(Int($0))%" } ?? "–") } label: { Label { Text("Average recovery") } icon: { IconTile(systemName: "heart.fill", color: .pink, size: 28) } }
                LabeledContent { Text(avgSleep.map { Fmt.duration(ms: $0) } ?? "–") } label: { Label { Text("Average sleep") } icon: { IconTile(systemName: "moon.fill", color: .indigo, size: 28) } }
            } footer: {
                Text(summary(workouts: workouts.count, studyMin: studyMin, avgRec: avgRec, avgSleep: avgSleep, spent: spent))
            }

            if !active.isEmpty && !days.isEmpty {
                Section("Habits") {
                    ForEach(active) { h in
                        let rate = Double(days.filter { h.isComplete(on: $0) }.count) / Double(days.count)
                        HStack {
                            Text(h.name)
                            Spacer()
                            HStack(spacing: 3) {
                                ForEach(days, id: \.self) { d in
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(h.isComplete(on: d) ? Color(hex: h.colorHex) : Color(.tertiarySystemFill))
                                        .frame(width: 13, height: 13)
                                }
                            }
                            Text("\(Int(rate * 100))%").font(.subheadline).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).fixedSize().frame(minWidth: 44, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .navigationTitle("\(Fmt.dayMonth.string(from: weekStart)) – \(Fmt.dayMonth.string(from: weekEnd.adding(days: -1)))")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { weekOffset -= 1 } label: { Image(systemName: "chevron.left") }
                Button { weekOffset += 1 } label: { Image(systemName: "chevron.right") }.disabled(weekOffset >= 0)
            }
        }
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
        if let s = avgSleep, s / 3_600_000 < 7 { parts.append("Sleep averaged under 7 hours.") }
        if let r = avgRec, r < 50 { parts.append("Recovery ran low this week.") }
        if workouts == 0 { parts.append("No workouts logged yet.") }
        let budget = UserDefaults.standard.double(forKey: Prefs.monthlyBudget)
        if budget > 0 && spent > budget / 4 { parts.append("Spending was over a quarter of the monthly budget.") }
        return parts.joined(separator: " ")
    }
}
