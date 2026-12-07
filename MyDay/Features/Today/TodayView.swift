import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @Query(sort: \PlanEvent.start) private var events: [PlanEvent]
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @Query(sort: \SplitDay.order) private var splitDays: [SplitDay]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var whoop = WhoopService.shared
    @State private var router = AppRouter.shared
    @State private var editingTask: TaskItem?
    @State private var showProtein = false
    @State private var showNote = false
    @State private var showEvent = false
    @State private var showExpense = false

    private var activeHabits: [Habit] { habits.filter { !$0.isArchived } }
    private var todaysTasks: [TaskItem] {
        let now = Date()
        return tasks.filter { t in
            if t.isDone { return t.doneAt?.isSameDay(as: now) ?? false }
            guard let d = t.due else { return !t.isSchool }   // undated personal tasks always visible
            return d.startOfDay <= now.startOfDay
        }
        .sorted { a, b in
            if a.isDone != b.isDone { return !a.isDone }
            if a.isHigh != b.isHigh { return a.isHigh }
            return (a.due ?? .distantFuture) < (b.due ?? .distantFuture)
        }
    }
    private var upcomingSchool: [TaskItem] {
        let now = Date()
        return tasks.filter { !$0.isDone && $0.isSchool && ($0.due ?? .distantPast) > now.endOfDay && ($0.due ?? .distantFuture) <= now.adding(days: 7).endOfDay }
            .sorted { ($0.due ?? now) < ($1.due ?? now) }
    }
    private var todaysEvents: [PlanEvent] { events.filter { $0.start.isSameDay(as: Date()) } }
    private var todaySplit: SplitDay? { splitDays.first { $0.weekdays.contains(Date().weekday) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    BriefingCard(briefing: Briefing.make(tasks: tasks, events: events, habits: activeHabits, expenses: expenses, splitDays: splitDays, sessions: sessions))
                    QuickActions(
                        onTask: { router.showQuickAddTask = true },
                        onStudy: { router.showStudyTimer = true },
                        onWater: logWater,
                        onProtein: { showProtein = true },
                        onExpense: { showExpense = true },
                        onNote: { showNote = true }
                    )
                    TimerBanner()
                    WhoopTodayCard()
                    if !activeHabits.isEmpty { HabitsTodayCard(habits: activeHabits) }
                    scheduleCard
                    tasksCard
                    if let split = todaySplit { WorkoutTodayCard(day: split, sessions: sessions) }
                    if !upcomingSchool.isEmpty { upcomingCard }
                    MoneyMiniCard(expenses: expenses)
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(Fmt.weekdayDayMonth.string(from: Date()))
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await whoop.refresh(force: true)
                await HealthService.shared.refresh()
                HabitEngine.autoSync(context: context)
            }
            .sheet(isPresented: $router.showQuickAddTask) { TaskEditorSheet() }
            .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
            .sheet(isPresented: $showProtein) { ProteinSheet().presentationDetents([.medium]) }
            .sheet(isPresented: $showNote) { NavigationStack { NoteEditorView(note: nil) } }
            .sheet(isPresented: $showEvent) { EventEditorSheet() }
            .sheet(isPresented: $showExpense) { ExpenseEditorSheet() }
        }
    }

    private func logWater() {
        if let h = HabitEngine.habit("water", context: context) { HabitEngine.add(h, h.step, context: context) }
    }

    private var scheduleCard: some View {
        Card {
            SectionTitle(title: "Schedule", systemImage: "clock", trailing: AnyView(
                Button { showEvent = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
            ))
            if todaysEvents.isEmpty {
                Text("Nothing planned. Tap + to plan a study block.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(todaysEvents) { e in
                    EventRow(event: e)
                        .opacity(e.end < Date() ? 0.45 : 1)
                    if e.id != todaysEvents.last?.id { Divider() }
                }
            }
        }
    }

    private var tasksCard: some View {
        Card {
            SectionTitle(title: "To-do", systemImage: "checklist", trailing: AnyView(
                Button { router.showQuickAddTask = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
            ))
            if todaysTasks.isEmpty {
                Text("All clear. Enjoy it, or add something.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(todaysTasks) { t in
                    TaskRow(task: t) { editingTask = t }
                    if t.id != todaysTasks.last?.id { Divider().padding(.leading, 36) }
                }
            }
        }
    }

    private var upcomingCard: some View {
        Card {
            SectionTitle(title: "Coming up at school", systemImage: "graduationcap")
            ForEach(upcomingSchool.prefix(4)) { t in
                TaskRow(task: t) { editingTask = t }
                if t.id != upcomingSchool.prefix(4).last?.id { Divider().padding(.leading, 36) }
            }
        }
    }
}

// MARK: - Briefing

struct BriefingCard: View {
    let briefing: Briefing
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(briefing.greeting).font(.title2.bold())
                    Spacer()
                    Image(systemName: "sparkles").foregroundStyle(Theme.accent)
                }
                Text(briefing.headline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !briefing.rows.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(briefing.rows, id: \.self) { row in
                        HStack(spacing: 10) {
                            Image(systemName: row.icon)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Color(hex: row.colorHex))
                                .frame(width: 26, height: 26)
                                .background(Color(hex: row.colorHex).opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            Text(row.text)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }
            }
            if let tip = briefing.trainingTip {
                Label(tip, systemImage: "figure.strengthtraining.traditional")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.accent)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(Theme.accent.opacity(0.10)).frame(width: 160).offset(x: 60, y: -70).blur(radius: 6)
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .padding(.top, 6)
    }
}

// MARK: - Quick actions

struct QuickActions: View {
    var onTask: () -> Void
    var onStudy: () -> Void
    var onWater: () -> Void
    var onProtein: () -> Void
    var onExpense: () -> Void
    var onNote: () -> Void
    @State private var waterTap = 0

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                pill("Task", "plus", Theme.accent, onTask)
                pill("Study", "timer", Color(hex: "8C78FA"), onStudy)
                pill("+250 ml", "drop.fill", Theme.strain) { waterTap += 1; onWater() }
                pill("Protein", "bolt.heart.fill", Theme.warn, onProtein)
                pill("Expense", "indianrupeesign", Theme.good, onExpense)
                pill("Note", "square.and.pencil", Color(hex: "F25C78"), onNote)
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
        .sensoryFeedback(.impact(weight: .light), trigger: waterTap)
    }

    private func pill(_ title: String, _ icon: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundStyle(color)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Running study timer banner

struct TimerBanner: View {
    @State private var timer = StudyTimer.shared
    @State private var router = AppRouter.shared

    var body: some View {
        if timer.phase != .idle {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Button { router.showStudyTimer = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: timer.phase == .focus ? "brain.head.profile" : "cup.and.saucer.fill")
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(timer.phase == .focus ? "Focusing · \(SubjectStyle.short(timer.subject))" : "Break")
                                .font(.subheadline.weight(.semibold))
                            Text(timer.isPaused ? "Paused" : "Tap to open").font(.caption).opacity(0.8)
                        }
                        Spacer()
                        Text(Fmt.timer(Int(timer.remaining(at: ctx.date))))
                            .font(.title2.monospacedDigit().bold())
                    }
                    .foregroundStyle(.white)
                    .padding(14)
                    .background(Color(hex: timer.phase == .focus ? "8C78FA" : "3DD9B4"), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .onChange(of: Int(ctx.date.timeIntervalSince1970)) { _, _ in timer.tick() }
            }
        }
    }
}

// MARK: - WHOOP card

struct WhoopTodayCard: View {
    @State private var whoop = WhoopService.shared
    @State private var health = HealthService.shared
    @State private var router = AppRouter.shared

    var body: some View {
        if whoop.isConnected {
            NavigationLink { BodyView() } label: { content }
                .buttonStyle(.plain)
        } else {
            NavigationLink { WhoopSetupView() } label: {
                Card {
                    HStack(spacing: 14) {
                        Image(systemName: "waveform.path.ecg").font(.title2).foregroundStyle(Theme.good)
                            .frame(width: 44, height: 44)
                            .background(Theme.good.opacity(0.12), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Connect WHOOP").font(.headline)
                            Text("See recovery, strain and sleep here").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var content: some View {
        let rec = whoop.todayRecovery?.score?.recoveryScore
        let strain = whoop.currentCycle?.score?.strain
        let sleep = whoop.lastSleep
        return Card {
            HStack(spacing: 16) {
                ZStack {
                    Ring(progress: (rec ?? 0) / 100, color: Theme.recoveryColor(rec), lineWidth: 11)
                    VStack(spacing: 0) {
                        Text(rec.map { "\(Int($0.rounded()))%" } ?? "–").font(.title3.bold().monospacedDigit())
                        Text("Recovery").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 86, height: 86)

                VStack(alignment: .leading, spacing: 10) {
                    metric("Strain", strain.map { String(format: "%.1f", $0) } ?? "–", Theme.strain, "flame.fill")
                    metric("Sleep", sleep.map { Fmt.duration(ms: $0.asleepMilli) } ?? "–", Theme.sleep, "moon.fill")
                    if let s = health.stepsToday {
                        metric("Steps", Fmt.number(s), Theme.mint, "figure.walk")
                    } else if let p = sleep?.score?.sleepPerformancePercentage {
                        metric("Sleep perf.", "\(Int(p))%", Theme.sleep, "bed.double.fill")
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    if whoop.isLoading { ProgressView() }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
            }
            if let hrv = whoop.todayRecovery?.score?.hrvRmssdMilli, let rhr = whoop.todayRecovery?.score?.restingHeartRate {
                HStack(spacing: 16) {
                    Label("HRV \(Int(hrv)) ms", systemImage: "waveform.path.ecg")
                    Label("RHR \(Int(rhr))", systemImage: "heart.fill")
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            }
            if let err = whoop.lastError {
                Text(err).font(.caption).foregroundStyle(Theme.bad)
            }
        }
    }

    private func metric(_ title: String, _ value: String, _ color: Color, _ icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.caption).foregroundStyle(color).frame(width: 16)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit())
        }
    }
}

// MARK: - Habits

struct HabitsTodayCard: View {
    @Environment(\.modelContext) private var context
    let habits: [Habit]

    var body: some View {
        let done = habits.filter { $0.isComplete(on: Date()) }.count
        Card {
            SectionTitle(title: "Habits", systemImage: "flame", trailing: AnyView(
                NavigationLink { HabitsView() } label: {
                    Text("\(done)/\(habits.count)").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
            ))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 10)], spacing: 12) {
                ForEach(habits) { h in HabitBubble(habit: h) }
            }
        }
    }
}

struct HabitBubble: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    @State private var bump = 0

    var body: some View {
        let color = Color(hex: habit.colorHex)
        let p = habit.progress(on: Date())
        let complete = habit.isComplete(on: Date())
        Button {
            bump += 1
            withAnimation(.snappy) { HabitEngine.toggle(habit, context: context) }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Ring(progress: p, color: color, lineWidth: 5)
                    Image(systemName: complete ? "checkmark" : habit.icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(complete ? color : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 50, height: 50)
                Text(habit.isCount ? shortValue : habit.name)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            if habit.isCount {
                Button("Add \(Fmt.number(habit.step)) \(habit.unit)") { HabitEngine.add(habit, habit.step, context: context) }
                Button("Remove \(Fmt.number(habit.step)) \(habit.unit)") { HabitEngine.add(habit, -habit.step, context: context) }
            }
            Button("Reset today", role: .destructive) { HabitEngine.setValue(habit, 0, context: context) }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: bump)
    }

    private var shortValue: String {
        let v = habit.value(on: Date())
        if habit.unit == "ml" { return String(format: "%.1f/%.0fL", v / 1000, habit.target / 1000) }
        return "\(Fmt.number(v))/\(Fmt.number(habit.target))\(habit.unit)"
    }
}

// MARK: - Workout today

struct WorkoutTodayCard: View {
    let day: SplitDay
    let sessions: [WorkoutSession]
    @State private var router = AppRouter.shared

    var body: some View {
        let today = sessions.first { $0.start.isSameDay(as: Date()) }
        Button { router.tab = .gym } label: {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: today?.isFinished == true ? "checkmark.seal.fill" : "dumbbell.fill")
                        .font(.title2)
                        .foregroundStyle(today?.isFinished == true ? Theme.good : Theme.accent)
                        .frame(width: 44, height: 44)
                        .background((today?.isFinished == true ? Theme.good : Theme.accent).opacity(0.12), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(today?.isFinished == true ? "\(day.name) done" : "\(day.name) day").font(.headline)
                        if let s = today, s.isFinished {
                            Text("\(s.doneSetCount) sets · \(Fmt.number(s.volume)) kg volume").font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Text("\(day.sortedExercises.count) exercises · tap to start").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Money mini

struct MoneyMiniCard: View {
    let expenses: [Expense]
    @AppStorage(Prefs.monthlyBudget) private var budget = 8000.0

    var body: some View {
        let monthStart = Date().startOfMonth
        let spent = expenses.filter { !$0.isIncome && $0.date >= monthStart }.reduce(0) { $0 + $1.amount }
        let today = expenses.filter { !$0.isIncome && $0.date.isSameDay(as: Date()) }.reduce(0) { $0 + $1.amount }
        let cal = Calendar.current
        let daysLeft = max(1, (cal.range(of: .day, in: .month, for: Date())?.count ?? 30) - cal.component(.day, from: Date()) + 1)
        let perDay = max(0, budget - spent) / Double(daysLeft)
        NavigationLink { MoneyView() } label: {
            Card {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Spent today").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.money(today)).font(.title3.bold().monospacedDigit())
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Daily allowance").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.money(perDay)).font(.title3.bold().monospacedDigit()).foregroundStyle(spent > budget ? Theme.bad : Theme.good)
                    }
                }
                ProgressView(value: min(spent, budget), total: max(budget, 1))
                    .tint(spent > budget * 0.9 ? Theme.bad : Theme.good)
                Text("\(Fmt.money(spent)) of \(Fmt.money(budget)) this month").font(.caption).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Protein quick add

struct ProteinSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var custom = ""
    @State private var added = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let h = HabitEngine.habit("protein", context: context) {
                        HStack {
                            Text("Today").foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Fmt.number(h.value(on: Date()))) / \(Fmt.number(h.target)) g").font(.headline.monospacedDigit())
                        }
                        ProgressView(value: h.progress(on: Date())).tint(Theme.warn)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                        ForEach(ProteinFood.all) { f in
                            Button { add(f.grams) } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: f.icon).font(.title3).foregroundStyle(Theme.warn)
                                    Text(f.name).font(.caption.weight(.medium)).lineLimit(1)
                                    Text("+\(Int(f.grams))g").font(.caption2).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack {
                        TextField("Custom grams", text: $custom).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                        Button("Add") { if let g = Double(custom) { add(g); custom = "" } }.buttonStyle(.borderedProminent)
                    }
                }
                .padding()
            }
            .navigationTitle("Log protein")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sensoryFeedback(.success, trigger: added)
        }
    }

    private func add(_ g: Double) {
        guard let h = HabitEngine.habit("protein", context: context) else { return }
        HabitEngine.add(h, g, context: context)
        added += 1
    }
}
