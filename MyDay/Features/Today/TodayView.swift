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
    @State private var editingEvent: PlanEvent?
    @State private var sheet: SheetKind?
    @State private var waterTaps = 0
    @AppStorage(Prefs.monthlyBudget) private var budget = 8000.0

    enum SheetKind: String, Identifiable { case protein, note, event, expense; var id: String { rawValue } }

    private var activeHabits: [Habit] { habits.filter { !$0.isArchived } }
    private var todaysTasks: [TaskItem] {
        let now = Date()
        return tasks.filter { t in
            if t.isDone { return t.doneAt?.isSameDay(as: now) ?? false }
            guard let d = t.due else { return !t.isSchool }
            return d.startOfDay <= now.startOfDay
        }
        .sorted { a, b in
            if a.isDone != b.isDone { return !a.isDone }
            if a.isHigh != b.isHigh { return a.isHigh }
            return (a.due ?? .distantFuture) < (b.due ?? .distantFuture)
        }
    }
    private var todaysEvents: [PlanEvent] { events.filter { $0.start.isSameDay(as: Date()) } }
    private var recovery: Double? { whoop.todayRecovery?.score?.recoveryScore }

    var body: some View {
        let briefing = Briefing.make(tasks: tasks, events: events, habits: activeHabits, expenses: expenses, splitDays: splitDays, sessions: sessions)
        NavigationStack {
            List {
                header(briefing)
                if StudyTimer.shared.phase != .idle {
                    Section { TimerRow() }
                }
                recoverySection
                if !briefing.rows.isEmpty { summarySection(briefing) }
                scheduleSection
                tasksSection
                if !activeHabits.isEmpty { habitsSection }
                moneySection
            }
            .listSectionSpacing(.compact)
            .scrollContentBackground(.hidden)
            .background(AmbientBackground(tint: whoop.isConnected ? Theme.recoveryColor(recovery) : Theme.accent))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { addMenu }
            }
            .refreshable {
                await whoop.refresh(force: true)
                await HealthService.shared.refresh()
                HabitEngine.autoSync(context: context)
            }
            .sheet(isPresented: $router.showQuickAddTask) { TaskEditorSheet() }
            .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
            .sheet(item: $editingEvent) { EventEditorSheet(existing: $0) }
            .sheet(item: $sheet) { kind in
                switch kind {
                case .protein: ProteinSheet().presentationDetents([.medium, .large])
                case .note: NavigationStack { NoteEditorView(note: nil) }
                case .event: EventEditorSheet()
                case .expense: ExpenseEditorSheet()
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: waterTaps)
        }
    }

    // MARK: Header

    private func header(_ b: Briefing) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(b.greeting), \(Prefs.userName)")
                .font(.largeTitle.bold())
        }
        .padding(.top, 8)
        .clearRow()
    }

    // MARK: Recovery

    @ViewBuilder
    private var recoverySection: some View {
        Section {
            if whoop.isConnected {
                NavigationLink { BodyView() } label: { recoveryContent }
            } else {
                NavigationLink { WhoopSetupView() } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Connect WHOOP")
                            Text("Recovery, strain and sleep on this screen").font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: { IconTile(systemName: "waveform.path.ecg", color: .green) }
                }
            }
        }
    }

    private var recoveryContent: some View {
        let strain = whoop.currentCycle?.score?.strain
        let sleep = whoop.lastSleep
        let score = whoop.todayRecovery?.score
        return HStack(spacing: 18) {
            ScoreRing(value: recovery, color: Theme.recoveryColor(recovery), label: "Recovery", lineWidth: 11)
                .frame(width: 112, height: 112)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
                GridRow {
                    GlassMetric(icon: "flame.fill", color: Theme.strain, value: strain.map { String(format: "%.1f", $0) } ?? "–", label: "Strain")
                    GlassMetric(icon: "moon.fill", color: Theme.sleep, value: sleep.map { Fmt.duration(ms: $0.asleepMilli) } ?? "–", label: "Sleep")
                }
                GridRow {
                    GlassMetric(icon: "waveform.path.ecg", color: Theme.mint, value: score?.hrvRmssdMilli.map { "\(Int($0))" } ?? "–", label: "HRV")
                    GlassMetric(icon: "heart.fill", color: .red, value: score?.restingHeartRate.map { "\(Int($0))" } ?? "–", label: "RHR")
                }
            }
        }
        .padding(.vertical, 8)
    }

    // MARK: Summary

    private func summarySection(_ b: Briefing) -> some View {
        Section {
            ForEach(b.rows) { row in
                Button { open(row.target) } label: {
                    HStack(spacing: 12) {
                        IconTile(systemName: row.icon, color: Color(hex: row.colorHex), size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.title).foregroundStyle(.primary).lineLimit(1)
                            if let d = row.detail { Text(d).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                }
                .tint(.primary)
            }
        } header: { Text("Today") }
    }

    private func open(_ t: Briefing.Target) {
        switch t {
        case .gym: router.tab = .gym
        case .school: router.tab = .school
        case .study: router.showStudyTimer = true
        case .money: router.tab = .more; router.showAddExpense = false; router.moreDestination = "money"
        case .body: router.tab = .more; router.moreDestination = "body"
        case .tasks: break
        }
    }

    // MARK: Schedule

    @ViewBuilder
    private var scheduleSection: some View {
        if !todaysEvents.isEmpty {
            Section("Schedule") {
                ForEach(todaysEvents) { e in
                    Button { editingEvent = e } label: { EventRow(event: e) }
                        .buttonStyle(.plain)
                        .opacity(e.end < Date() ? 0.5 : 1)
                        .swipeActions {
                            Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Delete", systemImage: "trash") }
                        }
                }
            }
        }
    }

    // MARK: Tasks

    private var tasksSection: some View {
        Section {
            ForEach(todaysTasks) { t in
                TaskRow(task: t) { editingTask = t }
                    .swipeActions(edge: .leading) {
                        Button { toggle(t) } label: { Label(t.isDone ? "Undo" : "Done", systemImage: t.isDone ? "arrow.uturn.backward" : "checkmark") }
                            .tint(.green)
                    }
                    .swipeActions {
                        Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") }
                        Button { postpone(t) } label: { Label("Tomorrow", systemImage: "arrow.forward") }.tint(.orange)
                    }
            }
            Button { router.showQuickAddTask = true } label: {
                Label("New To-Do", systemImage: "plus.circle.fill").font(.body.weight(.medium))
            }
        } header: {
            Text("To-Do")
        }
    }

    private func toggle(_ t: TaskItem) {
        withAnimation(.snappy) { t.isDone.toggle(); t.doneAt = t.isDone ? Date() : nil }
        try? context.save()
    }

    private func postpone(_ t: TaskItem) {
        let base = t.due ?? Date().startOfDay.addingTimeInterval(12 * 3600)
        t.due = max(base, Date().startOfDay).adding(days: 1)
        try? context.save()
    }

    // MARK: Habits

    private var habitsSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(activeHabits) { h in HabitBubble(habit: h) }
                }
                .padding(.vertical, 6)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        } header: {
            HStack {
                Text("Habits")
                Spacer()
                NavigationLink("See All") { HabitsView() }.font(.subheadline).textCase(nil)
            }
        }
    }

    // MARK: Money

    private var moneySection: some View {
        let monthStart = Date().startOfMonth
        let spent = expenses.filter { !$0.isIncome && $0.date >= monthStart }.reduce(0) { $0 + $1.amount }
        let today = expenses.filter { !$0.isIncome && $0.date.isSameDay(as: Date()) }.reduce(0) { $0 + $1.amount }
        let cal = Calendar.current
        let daysLeft = max(1, (cal.range(of: .day, in: .month, for: Date())?.count ?? 30) - cal.component(.day, from: Date()) + 1)
        let perDay = max(0, budget - spent) / Double(daysLeft)
        return Section("Money") {
            NavigationLink { MoneyView() } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Spent today").font(.subheadline).foregroundStyle(.secondary)
                            Text(Fmt.money(today)).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Per day left").font(.subheadline).foregroundStyle(.secondary)
                            Text(Fmt.money(perDay)).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                                .foregroundStyle(spent > budget ? .red : .primary)
                        }
                    }
                    Gauge(value: min(spent, budget), in: 0...max(budget, 1)) { EmptyView() }
                        .gaugeStyle(.accessoryLinearCapacity)
                        .tint(spent > budget * 0.9 ? .red : .green)
                    Text("\(Fmt.money(spent)) of \(Fmt.money(budget)) this month").font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: Add menu

    private var addMenu: some View {
        Menu {
            Button { router.showQuickAddTask = true } label: { Label("To-Do", systemImage: "checklist") }
            Button { sheet = .event } label: { Label("Study Session or Event", systemImage: "calendar.badge.plus") }
            Button { router.showStudyTimer = true } label: { Label("Start Focus Timer", systemImage: "timer") }
            Divider()
            Button { logWater() } label: { Label("Water +250 ml", systemImage: "drop.fill") }
            Button { sheet = .protein } label: { Label("Protein", systemImage: "fork.knife") }
            Button { sheet = .expense } label: { Label("Expense", systemImage: "indianrupeesign") }
            Button { sheet = .note } label: { Label("Note", systemImage: "note.text") }
        } label: {
            Image(systemName: "plus")
        }
    }

    private func logWater() {
        if let h = HabitEngine.habit("water", context: context) { HabitEngine.add(h, h.step, context: context); waterTaps += 1 }
    }
}

// MARK: - Running timer row

struct TimerRow: View {
    @State private var timer = StudyTimer.shared
    @State private var router = AppRouter.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            Button { router.showStudyTimer = true } label: {
                HStack(spacing: 12) {
                    IconTile(systemName: timer.phase == .focus ? "brain.head.profile" : "cup.and.saucer.fill",
                             color: timer.phase == .focus ? Color(hex: SubjectStyle.colorHex(timer.subject)) : .teal, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(timer.phase == .focus ? SubjectStyle.short(timer.subject) : "Break").foregroundStyle(.primary)
                        Text(timer.isPaused ? "Paused" : (timer.phase == .focus ? "Focus" : "Back soon")).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Fmt.timer(Int(timer.remaining(at: ctx.date))))
                        .font(.system(.title2, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .foregroundStyle(.primary)
                }
            }
            .tint(.primary)
            .onChange(of: Int(ctx.date.timeIntervalSince1970)) { _, _ in timer.tick() }
        }
    }
}

// MARK: - Habit bubble

struct HabitBubble: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    @State private var bump = 0

    var body: some View {
        let color = Color(hex: habit.colorHex)
        let complete = habit.isComplete(on: Date())
        Button {
            bump += 1
            withAnimation(.snappy) { HabitEngine.toggle(habit, context: context) }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Ring(progress: habit.progress(on: Date()), color: color, lineWidth: 5)
                    Image(systemName: complete ? "checkmark" : habit.icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(complete ? color : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 48, height: 48)
                Text(habit.isCount ? shortValue : habit.name)
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                    .frame(width: 64)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            if habit.isCount {
                Button("Add \(Fmt.number(habit.step)) \(habit.unit)", systemImage: "plus") { HabitEngine.add(habit, habit.step, context: context) }
                Button("Remove \(Fmt.number(habit.step)) \(habit.unit)", systemImage: "minus") { HabitEngine.add(habit, -habit.step, context: context) }
            }
            Button("Reset Today", systemImage: "arrow.counterclockwise", role: .destructive) { HabitEngine.setValue(habit, 0, context: context) }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: bump)
    }

    private var shortValue: String {
        let v = habit.value(on: Date())
        if habit.unit == "ml" { return String(format: "%.1f / %.0f L", v / 1000, habit.target / 1000) }
        return "\(Fmt.number(v)) / \(Fmt.number(habit.target)) \(habit.unit)"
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
            List {
                if let h = HabitEngine.habit("protein", context: context) {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("\(Fmt.number(h.value(on: Date())))")
                                    .font(.system(size: 40, weight: .bold, design: .rounded))
                                    .contentTransition(.numericText())
                                Text("/ \(Fmt.number(h.target)) g").foregroundStyle(.secondary)
                            }
                            Gauge(value: h.progress(on: Date())) { EmptyView() }
                                .gaugeStyle(.accessoryLinearCapacity)
                                .tint(.yellow)
                        }
                    }
                }
                Section("Quick add") {
                    ForEach(ProteinFood.all) { f in
                        Button { add(f.grams) } label: {
                            HStack {
                                Text(f.name).foregroundStyle(.primary)
                                Spacer()
                                Text("+\(Int(f.grams)) g").foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                    }
                }
                Section {
                    HStack {
                        TextField("Custom amount (g)", text: $custom).keyboardType(.numberPad)
                        Button("Add") { if let g = Double(custom) { add(g); custom = "" } }
                            .disabled(Double(custom) == nil)
                    }
                }
            }
            .navigationTitle("Protein")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sensoryFeedback(.success, trigger: added)
        }
    }

    private func add(_ g: Double) {
        guard let h = HabitEngine.habit("protein", context: context) else { return }
        withAnimation { HabitEngine.add(h, g, context: context) }
        added += 1
    }
}
