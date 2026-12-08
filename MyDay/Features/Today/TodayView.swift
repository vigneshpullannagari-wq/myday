import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @Query(sort: \PlanEvent.start) private var events: [PlanEvent]
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Query(sort: \Expense.date, order: .reverse) private var transactions: [Expense]
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    @Query(sort: \SplitDay.order) private var workouts: [SplitDay]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \ScreenTimeLog.day, order: .reverse) private var screenLogs: [ScreenTimeLog]
    @State private var whoop = WhoopService.shared
    @State private var router = AppRouter.shared
    @State private var timer = StudyTimer.shared
    @State private var editingTask: TaskItem?
    @State private var editingEvent: PlanEvent?
    @State private var sheet: SheetKind?
    @AppStorage(Prefs.monthlyBudget) private var monthlyBudget = 8000.0

    enum SheetKind: String, Identifiable { case settings, calendar, screenTime, protein, addPlan; var id: String { rawValue } }

    private var activeHabits: [Habit] { habits.filter { !$0.isArchived } }
    private var recovery: Double? { whoop.todayRecovery?.score?.recoveryScore }

    var body: some View {
        NavigationStack {
            List {
                header
                let suggestions = makeSuggestions()
                if !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions) { s in SuggestionRow(s: s) }
                    } header: { Text("Right Now") }
                }
                DayPlanList(day: Date(), tasks: tasks, events: events, compact: true,
                            onEditTask: { editingTask = $0 }, onEditEvent: { editingEvent = $0 },
                            onAdd: { sheet = .addPlan })
                glanceSection
            }
            .listSectionSpacing(24)
            .safeAreaInset(edge: .bottom) { CommandBar() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { sheet = .settings } label: { Image(systemName: "person.crop.circle") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { sheet = .addPlan } label: { Label("Add to Plan", systemImage: "plus") }
                        Button { sheet = .calendar } label: { Label("Calendar", systemImage: "calendar") }
                        NavigationLink { DayPlannerView() } label: { Label("Plan Another Day", systemImage: "calendar.day.timeline.left") }
                        NavigationLink { NotesView() } label: { Label("Notes", systemImage: "note.text") }
                        NavigationLink { WeeklyReviewView() } label: { Label("Weekly Review", systemImage: "chart.bar.xaxis") }
                    } label: { Image(systemName: "ellipsis") }
                }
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
                case .settings: NavigationStack { SettingsView().toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { sheet = nil } } } }
                case .calendar: CalendarTabView()
                case .screenTime: ScreenTimeSheet()
                case .protein: ProteinSheet().presentationDetents([.medium, .large])
                case .addPlan: PlanItemSheet(day: Date())
                }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        let hour = Calendar.current.component(.hour, from: Date())
        let greeting = hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
        return VStack(alignment: .leading, spacing: 4) {
            Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(greeting), \(Prefs.userName)")
                .font(.largeTitle.bold())
            Text(summaryLine)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
        .padding(.bottom, 4)
        .clearRow()
    }

    private var summaryLine: String {
        let now = Date()
        let planned = tasks.filter { !$0.isDone && ($0.due?.isSameDay(as: now) ?? false) }.count + events.filter { $0.start.isSameDay(as: now) && $0.end > now }.count
        var parts: [String] = []
        parts.append(planned == 0 ? "Nothing planned yet" : "\(planned) thing\(planned == 1 ? "" : "s") left today")
        if let w = workouts.first(where: { $0.weekdays.contains(now.weekday) }) { parts.append("\(w.name) day") }
        if let r = recovery { parts.append("\(Int(r))% recovered") }
        return parts.joined(separator: " · ")
    }

    // MARK: Suggestions (the assistant part)

    struct Suggestion: Identifiable {
        var id: String
        var icon: String
        var color: Color
        var title: String
        var detail: String?
        var actionTitle: String?
        var action: (() -> Void)?
    }

    private func makeSuggestions() -> [Suggestion] {
        let now = Date()
        let hour = Calendar.current.component(.hour, from: now)
        var out: [Suggestion] = []

        // Running focus timer
        if timer.phase != .idle {
            out.append(Suggestion(id: "timer", icon: "timer", color: .purple,
                                  title: timer.phase == .focus ? "Focusing on \(SubjectStyle.short(timer.subject))" : "On a break",
                                  detail: timer.isPaused ? "Paused" : "\(Int(timer.remaining() / 60) + 1) min left",
                                  actionTitle: "Open", action: { router.showStudyTimer = true }))
        }

        // Workout
        let unfinished = sessions.first { !$0.isFinished }
        let doneToday = sessions.contains { $0.isFinished && $0.start.isSameDay(as: now) }
        if let u = unfinished {
            out.append(Suggestion(id: "resume", icon: "figure.strengthtraining.traditional", color: .orange, title: "\(u.dayName) in progress",
                                  detail: "\(u.doneSetCount) sets done", actionTitle: "Resume", action: { router.openGym() }))
        } else if !doneToday, let w = workouts.first(where: { $0.weekdays.contains(now.weekday) }) {
            var detail = "\(w.sortedExercises.count) exercises · ~\(GymEngine.estimatedMinutes(w)) min"
            if let r = recovery { detail = r >= 67 ? "Recovery \(Int(r))%: push for progress" : (r >= 34 ? "Recovery \(Int(r))%: train as planned" : "Recovery \(Int(r))%: go lighter today") }
            out.append(Suggestion(id: "workout", icon: "dumbbell.fill", color: .orange, title: "\(w.name) today", detail: detail,
                                  actionTitle: "Start", action: { router.pendingWorkoutID = w.id; router.openGym() }))
        }

        // Next study block within 2 hours
        if timer.phase == .idle, let s = events.filter({ $0.isStudy && $0.end > now && $0.start < now.addingTimeInterval(2 * 3600) }).sorted(by: { $0.start < $1.start }).first {
            let mins = Int(s.start.timeIntervalSince(now) / 60)
            out.append(Suggestion(id: "study", icon: "book.fill", color: Color(hex: SubjectStyle.colorHex(s.subject)),
                                  title: "\(SubjectStyle.short(s.subject ?? s.title)) study " + (mins <= 0 ? "now" : "in \(mins) min"),
                                  detail: "\(s.minutes) min planned", actionTitle: "Focus",
                                  action: { StudyTimer.shared.start(subject: s.subject ?? s.title); router.showStudyTimer = true }))
        }

        // School due soon
        let soon = tasks.filter { !$0.isDone && $0.isSchool && ($0.due ?? .distantFuture) <= now.adding(days: 2).endOfDay && ($0.due ?? .distantPast) >= now.startOfDay }
            .sorted { ($0.due ?? now) < ($1.due ?? now) }
        if let t = soon.first, let d = t.due {
            out.append(Suggestion(id: "school", icon: "graduationcap.fill", color: Color(hex: SubjectStyle.colorHex(t.subject)),
                                  title: t.title, detail: "\(SubjectStyle.short(t.subject ?? "School")) · due \(Fmt.relativeDay(d).lowercased())",
                                  actionTitle: "Focus", action: { StudyTimer.shared.start(subject: t.subject ?? "Study"); router.showStudyTimer = true }))
        }

        // Water behind pace (after 11am)
        if hour >= 11, hour < 22, let w = HabitEngine.habit("water", context: context) {
            let expected = w.target * Double(hour - 7) / 15
            if w.value(on: now) + 250 < expected {
                out.append(Suggestion(id: "water", icon: "drop.fill", color: .blue, title: "Drink some water",
                                      detail: "\(String(format: "%.1f", w.value(on: now) / 1000)) of \(String(format: "%.1f", w.target / 1000)) L so far",
                                      actionTitle: "+250 ml", action: { HabitEngine.add(w, 250, context: context) }))
            }
        }

        // Evening: log screen time
        if hour >= 20, ScreenTime.minutes(on: now, screenLogs) == nil {
            out.append(Suggestion(id: "screen", icon: "iphone", color: .indigo, title: "Log today's screen time",
                                  detail: "Goal: under \(Fmt.duration(seconds: Double(ScreenTime.goal * 60)))", actionTitle: "Log", action: { sheet = .screenTime }))
        }

        // Spending pace
        if monthlyBudget > 0 {
            let spent = MoneyEngine.spent(in: now, transactions)
            let cal = Calendar.current
            let days = Double(cal.range(of: .day, in: .month, for: now)?.count ?? 30)
            let expected = monthlyBudget * Double(cal.component(.day, from: now)) / days
            if spent > expected * 1.1 {
                out.append(Suggestion(id: "money", icon: "indianrupeesign", color: .red, title: "Spending ahead of plan",
                                      detail: "\(Fmt.money(spent - expected)) over pace this month", actionTitle: "View", action: { router.tab = .money }))
            }
        }
        return Array(out.prefix(3))
    }

    // MARK: Glance

    private var glanceSection: some View {
        let total = MoneyEngine.total(accounts: accounts, transactions: transactions)
        let spentToday = transactions.filter { $0.isSpend && $0.date.isSameDay(as: Date()) }.reduce(0) { $0 + $1.amount }
        return Section {
            Button { router.tab = .health; router.healthSegment = .body } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Ring(progress: (recovery ?? 0) / 100, color: Theme.recoveryColor(recovery), lineWidth: 5)
                        Text(recovery.map { "\(Int($0))" } ?? "–").font(.system(.caption, design: .rounded).weight(.bold))
                    }
                    .frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(whoop.isConnected ? "Recovery" : "Connect WHOOP")
                        Text(whoop.isConnected ? healthDetail : "See recovery, sleep and strain").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
            .tint(.primary)
            Button { router.tab = .money } label: {
                HStack(spacing: 14) {
                    IconTile(systemName: "indianrupeesign", color: .green, size: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Fmt.money(total)).fontWeight(.semibold).monospacedDigit()
                        Text("Balance · \(Fmt.money(spentToday)) spent today").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
            .tint(.primary)
        }
    }

    private var healthDetail: String {
        var p: [String] = []
        if let s = whoop.lastSleep { p.append("\(Fmt.duration(ms: s.asleepMilli)) sleep") }
        if let st = whoop.currentCycle?.score?.strain { p.append(String(format: "%.1f strain", st)) }
        return p.isEmpty ? "Tap for trends" : p.joined(separator: " · ")
    }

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
                Button("See All") { router.tab = .habits }.font(.subheadline).textCase(nil)
            }
        }
    }
}

struct SuggestionRow: View {
    let s: TodayView.Suggestion
    @State private var tapped = 0

    var body: some View {
        HStack(spacing: 12) {
            IconTile(systemName: s.icon, color: s.color, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(s.title).lineLimit(1)
                if let d = s.detail { Text(d).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 8)
            if let t = s.actionTitle, let a = s.action {
                Button(t) { tapped += 1; withAnimation { a() } }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(Theme.accent)
                    .font(.subheadline.weight(.semibold))
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tapped)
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
                Text(habit.name)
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
