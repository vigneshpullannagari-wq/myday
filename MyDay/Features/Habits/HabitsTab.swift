import SwiftUI
import SwiftData
import Charts

/// Habits tab: only habits that aren't tracked elsewhere. Tap one to expand its details.
struct HabitsTab: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Query(sort: \ScreenTimeLog.day, order: .reverse) private var screenLogs: [ScreenTimeLog]
    @State private var expanded: Set<UUID> = []
    @State private var adding = false
    @State private var editing: Habit?
    @State private var logScreen = false

    /// Water and protein live in Health → Nutrition now.
    private var active: [Habit] { habits.filter { !$0.isArchived && $0.autoKey != "water" && $0.autoKey != "protein" } }

    var body: some View {
        let done = active.filter { $0.isComplete(on: Date()) }.count
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 18) {
                        ZStack {
                            Ring(progress: active.isEmpty ? 0 : Double(done) / Double(active.count), color: Theme.accent, lineWidth: 9)
                            Text("\(done)/\(active.count)").font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                        }
                        .frame(width: 74, height: 74)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(done == active.count && !active.isEmpty ? "All done today" : "\(active.count - done) left today")
                                .font(.title3.weight(.semibold))
                            Text(bestStreakLine).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }

                ForEach(active) { h in
                    Section {
                        HabitCard(habit: h, expanded: expanded.contains(h.id), screenLogs: screenLogs,
                                  onToggleExpand: {
                                      withAnimation(.snappy) {
                                          if expanded.contains(h.id) { expanded.remove(h.id) } else { expanded.insert(h.id) }
                                      }
                                  },
                                  onLogScreen: { logScreen = true })
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") { editing = h }
                                Button("Archive", systemImage: "archivebox") { h.isArchived = true; try? context.save() }
                            }
                    }
                }

                Section {
                    Button { adding = true } label: { Label("New Habit", systemImage: "plus.circle.fill") }
                } footer: {
                    Text("Water, food, workouts and sleep live in Health, so they aren't habits here.")
                }
            }
            .listSectionSpacing(14)
            .navigationTitle("Habits")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { HabitsView() } label: { Image(systemName: "calendar") }
                }
            }
            .sheet(isPresented: $adding) { HabitEditorSheet(habit: nil, nextOrder: (habits.map(\.order).max() ?? 0) + 1) }
            .sheet(item: $editing) { HabitEditorSheet(habit: $0, nextOrder: $0.order) }
            .sheet(isPresented: $logScreen) { ScreenTimeSheet() }
            .onAppear { if DemoData.isScreenshotMode, let f = active.first { expanded.insert(f.id) } }
        }
    }

    private var bestStreakLine: String {
        guard let best = active.max(by: { $0.currentStreak < $1.currentStreak }), best.currentStreak > 1 else { return "Tap a habit to see its history" }
        return "Longest going: \(best.name), \(best.currentStreak) days"
    }
}

struct HabitCard: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    let expanded: Bool
    let screenLogs: [ScreenTimeLog]
    var onToggleExpand: () -> Void
    var onLogScreen: () -> Void
    @State private var tap = 0

    private var isScreen: Bool { habit.autoKey == "screen" }

    var body: some View {
        let complete = habit.isComplete(on: Date())
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Ring(progress: isScreen ? (complete ? 1 : 0) : habit.progress(on: Date()), color: Theme.accent, lineWidth: 4)
                    Image(systemName: habit.icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.accent)
                }
                .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name).font(.body.weight(.medium))
                    Text(statusText).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                        .contentTransition(.numericText())
                }
                Spacer()
                quickAction(complete: complete)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onToggleExpand)

            if expanded {
                details
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.impact(weight: .light), trigger: tap)
    }

    private var statusText: String {
        if isScreen {
            guard let m = ScreenTime.minutes(on: Date(), screenLogs) else { return "Not logged · goal under \(Fmt.duration(seconds: Double(ScreenTime.goal * 60)))" }
            return "\(Fmt.duration(seconds: Double(m * 60))) today · goal \(Fmt.duration(seconds: Double(ScreenTime.goal * 60)))"
        }
        var s = habit.isCount ? "\(Fmt.number(habit.value(on: Date()))) of \(Fmt.number(habit.target)) \(habit.unit)" : (habit.isComplete(on: Date()) ? "Done today" : "Not done yet")
        if habit.currentStreak > 1 { s += " · \(habit.currentStreak)-day streak" }
        return s
    }

    @ViewBuilder
    private func quickAction(complete: Bool) -> some View {
        if isScreen {
            Button(ScreenTime.minutes(on: Date(), screenLogs) == nil ? "Log" : "Edit") { onLogScreen() }
                .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(Theme.accent)
        } else if habit.isCount {
            Button { tap += 1; withAnimation { HabitEngine.add(habit, habit.step, context: context) } } label: {
                Text("+\(Fmt.number(habit.step))").font(.subheadline.weight(.semibold)).monospacedDigit()
            }
            .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(Theme.accent)
        } else {
            Button { tap += 1; withAnimation { HabitEngine.toggle(habit, context: context) } } label: {
                Image(systemName: complete ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(complete ? Theme.accent : Color(.tertiaryLabel))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.borderless)
        }
    }

    // MARK: Expanded details

    private var details: some View {
        let days = (0..<14).reversed().map { Date().startOfDay.adding(days: -$0) }
        let points: [(date: Date, value: Double)] = days.map { d in
            if isScreen { return (d, Double(ScreenTime.minutes(on: d, screenLogs) ?? 0) / 60) }
            return (d, habit.isCount ? habit.value(on: d) : (habit.isComplete(on: d) ? 1 : 0))
        }
        let target: Double = isScreen ? Double(ScreenTime.goal) / 60 : (habit.isCount ? habit.target : 1)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 0) {
                stat("\(habit.currentStreak)", "Streak")
                Divider().frame(height: 30)
                stat("\(habit.bestStreak)", "Best")
                Divider().frame(height: 30)
                stat("\(rate(30))%", "Last 30 days")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("LAST 14 DAYS").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Chart {
                    ForEach(points, id: \.date) { p in
                        BarMark(x: .value("Day", p.date, unit: .day), y: .value("Value", p.value))
                            .foregroundStyle(barColor(p.value, target: target).gradient)
                            .cornerRadius(4)
                    }
                    if habit.isCount || isScreen {
                        RuleMark(y: .value("Target", target))
                            .foregroundStyle(.secondary)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .annotation(position: .top, alignment: .leading) {
                                Text(isScreen ? "Goal" : "Target").font(.caption2).foregroundStyle(.secondary)
                            }
                    }
                }
                .chartYAxis(habit.isCount || isScreen ? .automatic : .hidden)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 3)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated)) }
                }
                .frame(height: 130)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("LAST 16 WEEKS").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Heatmap(habit: habit, color: Theme.accent)
            }

            if habit.isCount {
                HStack {
                    Button { HabitEngine.add(habit, -habit.step, context: context) } label: { Label("Undo \(Fmt.number(habit.step))", systemImage: "minus") }
                    Spacer()
                    Text("Avg \(Fmt.number(average(30))) \(habit.unit) / day").font(.subheadline).foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .font(.subheadline)
            }
        }
        .padding(.top, 4)
    }

    private func barColor(_ v: Double, target: Double) -> Color {
        if isScreen { return v == 0 ? Color(.tertiarySystemFill) : (v <= target ? Theme.accent : .red.opacity(0.8)) }
        return v >= target ? Theme.accent : Theme.accent.opacity(0.35)
    }

    private func stat(_ v: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func rate(_ days: Int) -> Int {
        let done = (0..<days).filter { habit.isComplete(on: Date().adding(days: -$0)) }.count
        return Int((Double(done) / Double(days) * 100).rounded())
    }

    private func average(_ days: Int) -> Double {
        (0..<days).map { habit.value(on: Date().adding(days: -$0)) }.reduce(0, +) / Double(days)
    }
}
