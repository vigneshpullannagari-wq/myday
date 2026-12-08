import SwiftUI
import SwiftData
import Charts

/// Health tab: WHOOP recovery, habits and screen time in one place.
struct HealthView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Query(sort: \ScreenTimeLog.day, order: .reverse) private var screenLogs: [ScreenTimeLog]
    @State private var whoop = WhoopService.shared
    @State private var showScreen = false
    @State private var addHabit = false
    @AppStorage(Prefs.screenGoal) private var screenGoal = 180

    private var active: [Habit] { habits.filter { !$0.isArchived } }

    var body: some View {
        NavigationStack {
            List {
                recoverySection
                habitsSection
                screenSection
            }
            .listSectionSpacing(.compact)
            .navigationTitle("Health")
            .refreshable { await whoop.refresh(force: true) }
            .sheet(isPresented: $showScreen) { ScreenTimeSheet() }
            .sheet(isPresented: $addHabit) { HabitEditorSheet(habit: nil, nextOrder: (habits.map(\.order).max() ?? 0) + 1) }
        }
    }

    // MARK: Recovery

    @ViewBuilder
    private var recoverySection: some View {
        if whoop.isConnected {
            let score = whoop.todayRecovery?.score
            let rec = score?.recoveryScore
            Section {
                HStack(spacing: 18) {
                    ScoreRing(value: rec, color: Theme.recoveryColor(rec), label: "Recovery", lineWidth: 11)
                        .frame(width: 112, height: 112)
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
                        GridRow {
                            GlassMetric(icon: "flame.fill", color: Theme.strain, value: whoop.currentCycle?.score?.strain.map { String(format: "%.1f", $0) } ?? "–", label: "Strain")
                            GlassMetric(icon: "moon.fill", color: Theme.sleep, value: whoop.lastSleep.map { Fmt.duration(ms: $0.asleepMilli) } ?? "–", label: "Sleep")
                        }
                        GridRow {
                            GlassMetric(icon: "waveform.path.ecg", color: Theme.mint, value: score?.hrvRmssdMilli.map { "\(Int($0))" } ?? "–", label: "HRV")
                            GlassMetric(icon: "heart.fill", color: .red, value: score?.restingHeartRate.map { "\(Int($0))" } ?? "–", label: "RHR")
                        }
                    }
                }
                .padding(.vertical, 8)
                NavigationLink { BodyView() } label: { Label("Recovery, Sleep and Strain Trends", systemImage: "chart.xyaxis.line") }
            } footer: {
                if let rec { Text(recoveryAdvice(rec)) }
            }
        } else {
            Section {
                NavigationLink { WhoopSetupView() } label: {
                    HStack(spacing: 12) {
                        IconTile(systemName: "waveform.path.ecg", color: .green, size: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Connect WHOOP")
                            Text("Recovery, sleep, HRV and strain").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func recoveryAdvice(_ r: Double) -> String {
        if r >= 67 { return "You're well recovered. A good day for a hard session." }
        if r >= 34 { return "Moderately recovered. Train as planned and keep sleep on track." }
        return "Low recovery. Keep training light and aim for an early night."
    }

    // MARK: Habits

    private var habitsSection: some View {
        Section {
            ForEach(active) { h in
                NavigationLink { HabitDetailView(habit: h) } label: { HabitRow(habit: h, day: Date()) }
            }
            Button { addHabit = true } label: { Label("New Habit", systemImage: "plus.circle.fill") }
        } header: {
            HStack {
                Text("Habits Today")
                Spacer()
                NavigationLink("History") { HabitsView() }.font(.subheadline).textCase(nil)
            }
        }
    }

    // MARK: Screen time

    private var screenSection: some View {
        let today = ScreenTime.minutes(on: Date(), screenLogs)
        let week = (0..<7).reversed().map { i -> (date: Date, value: Int?) in
            let d = Date().startOfDay.adding(days: -i)
            return (d, ScreenTime.minutes(on: d, screenLogs))
        }
        let logged = week.compactMap(\.value)
        let avg = logged.isEmpty ? nil : logged.reduce(0, +) / logged.count
        return Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today").font(.subheadline).foregroundStyle(.secondary)
                    Text(today.map { Fmt.duration(seconds: Double($0 * 60)) } ?? "Not logged")
                        .font(.system(.title2, design: .rounded).weight(.semibold))
                        .foregroundStyle(today.map { $0 > screenGoal ? Color.red : .primary } ?? .secondary)
                }
                Spacer()
                Button(today == nil ? "Log" : "Edit") { showScreen = true }
                    .buttonStyle(.bordered).buttonBorderShape(.capsule)
            }
            if logged.count > 1 {
                Chart {
                    ForEach(week, id: \.date) { p in
                        BarMark(x: .value("Day", p.date, unit: .day), y: .value("Minutes", p.value ?? 0))
                            .foregroundStyle((p.value ?? 0) > screenGoal ? Color.red.gradient : Color.indigo.gradient)
                            .cornerRadius(4)
                    }
                    RuleMark(y: .value("Goal", screenGoal))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                .chartYAxis {
                    AxisMarks { v in
                        AxisGridLine()
                        AxisValueLabel { if let m = v.as(Int.self) { Text("\(m / 60)h") } }
                    }
                }
                .frame(height: 140)
                .padding(.vertical, 6)
            }
            Stepper("Daily goal: \(Fmt.duration(seconds: Double(screenGoal * 60)))", value: $screenGoal, in: 30...600, step: 15)
        } header: {
            Text("Screen Time")
        } footer: {
            Text((avg.map { "7-day average \(Fmt.duration(seconds: Double($0 * 60))). " } ?? "") + "iOS doesn't let apps read Screen Time, so log it from Settings → Screen Time. You'll get a reminder each evening.")
        }
    }
}
