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
    @Query(sort: \FoodEntry.date, order: .reverse) private var food: [FoodEntry]
    @Query(sort: \StudyLog.start, order: .reverse) private var studyLogs: [StudyLog]
    @State private var whoop = WhoopService.shared
    @State private var weather = WeatherService.shared
    @State private var router = AppRouter.shared
    @State private var timer = StudyTimer.shared
    @State private var editingTask: TaskItem?
    @State private var editingEvent: PlanEvent?
    @State private var sheet: SheetKind?
    @AppStorage(Prefs.monthlyBudget) private var monthlyBudget = 8000.0
    @AppStorage(Prefs.kcalTarget) private var kcalTarget = 2500.0
    @AppStorage(Prefs.waterTarget) private var waterTarget = 3000.0

    enum SheetKind: String, Identifiable { case settings, calendar, screenTime, addPlan, food, expense; var id: String { rawValue } }

    private var recovery: Double? { whoop.todayRecovery?.score?.recoveryScore }
    private var now: Date { Date() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    briefingCard
                    if let next = nextUp { upNextCard(next) }
                    ringsGrid
                    let suggestions = makeSuggestions()
                    if !suggestions.isEmpty { suggestionsCard(suggestions) }
                    TodayTimelineCard(tasks: tasks, events: events, onEditTask: { editingTask = $0 }, onEditEvent: { editingEvent = $0 }, onAdd: { sheet = .addPlan })
                    HStack(alignment: .top, spacing: 14) {
                        moneyTile
                        habitsTile
                    }
                    linksRow
                }
                .padding(.horizontal)
                .padding(.bottom, 90)
            }
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) { CommandBar() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { sheet = .settings } label: { Image(systemName: "person.crop.circle") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { sheet = .calendar } label: { Image(systemName: "calendar") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { sheet = .addPlan } label: { Label("Add to Plan", systemImage: "plus") }
                        Button { sheet = .food } label: { Label("Log Food", systemImage: "fork.knife") }
                        Button { sheet = .expense } label: { Label("Add Expense", systemImage: "indianrupeesign") }
                        Button { router.showStudyTimer = true } label: { Label("Start Focus", systemImage: "timer") }
                    } label: { Image(systemName: "plus") }
                }
            }
            .refreshable {
                await whoop.refresh(force: true)
                await weather.refresh()
                HabitEngine.autoSync(context: context)
            }
            .task { await weather.refresh() }
            .sheet(isPresented: $router.showQuickAddTask) { TaskEditorSheet() }
            .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
            .sheet(item: $editingEvent) { EventEditorSheet(existing: $0) }
            .sheet(item: $sheet) { kind in
                switch kind {
                case .settings: NavigationStack { SettingsView().toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { sheet = nil } } } }
                case .calendar: CalendarTabView()
                case .screenTime: ScreenTimeSheet()
                case .addPlan: PlanItemSheet(day: Date())
                case .food: FoodPickerSheet(meal: Meal.now, day: Date())
                case .expense: QuickExpenseSheet()
                }
            }
        }
    }

    // MARK: Header + weather

    private var header: some View {
        let hour = Calendar.current.component(.hour, from: now)
        let greeting = hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
        return VStack(alignment: .leading, spacing: 8) {
            Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text("\(greeting), \(Prefs.userName)").font(.largeTitle.bold())
            if let t = weather.temperature {
                NavigationLink { WeatherDetailView() } label: {
                HStack(spacing: 8) {
                    Image(systemName: weather.symbol).symbolRenderingMode(.multicolor).font(.title3)
                    Text("\(Int(t.rounded()))°").font(.system(.title3, design: .rounded).weight(.semibold))
                    Text(weather.condition).foregroundStyle(.secondary)
                    if let h = weather.high, let l = weather.low {
                        Text("· H \(Int(h.rounded()))° L \(Int(l.rounded()))°").foregroundStyle(.secondary)
                    }
                    if let r = weather.rainChance, r >= 30 {
                        Label("\(Int(r))%", systemImage: "umbrella.fill").foregroundStyle(Tint.water).labelStyle(.titleAndIcon)
                    }
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .font(.subheadline)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    // MARK: Briefing (in-depth daily rundown)

    struct BriefLine: Identifiable {
        var id: String { title }
        var icon: String
        var tint: Color
        var title: String
        var lines: [String]
    }

    private var briefingCard: some View {
        TintCard(tint: Theme.accent) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(LinearGradient(colors: [Theme.accent, Tint.focus], startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text("Daily Briefing").font(.headline)
                    Text(headline).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            ForEach(briefLines) { l in
                briefRow(l)
            }
        }
    }

    @ViewBuilder
    private func briefDestination(_ title: String) -> some View {
        switch title {
        case "Sleep": MetricDetailView(metric: .sleep)
        case "Body": MetricDetailView(metric: .recovery)
        case "Schedule": DayPlannerView()
        case "Food": NutritionHistoryView()
        case "Weather": WeatherDetailView()
        default: EmptyView()
        }
    }

    @ViewBuilder
    private func briefRow(_ l: BriefLine) -> some View {
        if l.title == "School" || l.title == "Money" {
            Button { router.tab = l.title == "School" ? .school : .money } label: { briefRowLabel(l) }.buttonStyle(.plain)
        } else {
            NavigationLink { briefDestination(l.title) } label: { briefRowLabel(l) }.buttonStyle(.plain)
        }
    }

    private func briefRowLabel(_ l: BriefLine) -> some View {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: l.icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(l.tint)
                        .frame(width: 28, height: 28)
                        .background(l.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(l.title).font(.subheadline.weight(.semibold))
                        ForEach(Array(l.lines.enumerated()), id: \.offset) { pair in
                            Text(pair.element).font(.subheadline).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary).padding(.top, 8)
                }
                .contentShape(Rectangle())
    }

    private var headline: String {
        let left = tasks.filter { !$0.isDone && ($0.due?.isSameDay(as: now) ?? false) }.count + events.filter { $0.start.isSameDay(as: now) && $0.end > now }.count
        var p = [left == 0 ? "Nothing left on the plan" : "\(left) thing\(left == 1 ? "" : "s") left today"]
        if let t = weather.temperature { p.append("\(Int(t.rounded()))° \(weather.condition.lowercased())") }
        return p.joined(separator: " · ")
    }

    private var briefLines: [BriefLine] {
        var out: [BriefLine] = []
        let hour = Calendar.current.component(.hour, from: now)

        // Sleep
        if whoop.isConnected, let s = whoop.lastSleep {
            var l: [String] = []
            var first = "Slept \(Fmt.duration(ms: s.asleepMilli))"
            if let need = s.neededMilli { first += " of \(Fmt.duration(ms: need)) needed" }
            if let perf = s.score?.sleepPerformancePercentage { first += " (\(Int(perf))%)" }
            l.append(first + ".")
            let debt = WhoopInsights.sleepDebtMilli
            if debt > 10 * 60_000 { l.append("Sleep debt \(Fmt.duration(ms: debt)).") }
            l.append("Ideal bedtime tonight: \(Fmt.time.string(from: WhoopInsights.idealBedtime)) to wake at \(Fmt.time.string(from: WhoopInsights.nextWake)).")
            out.append(BriefLine(icon: "moon.fill", tint: Theme.sleep, title: "Sleep", lines: l))
        }

        // Body
        if let r = recovery {
            var l: [String] = []
            let target = WhoopInsights.strainTarget(r)
            l.append("Recovery \(Int(r))%. Aim for strain \(Int(target.lowerBound))–\(Int(target.upperBound)) today" + (whoop.currentCycle?.score?.strain.map { ", now \(String(format: "%.1f", $0))." } ?? "."))
            var t: [String] = []
            if let h = WhoopInsights.trend(whoop.hrv(days: 8)) { t.append("HRV \(Int(h.today)) ms (\(h.pct >= 0 ? "+" : "")\(Int(h.pct))% vs week)") }
            if let rh = WhoopInsights.trend(whoop.rhr(days: 8)) { t.append("RHR \(Int(rh.today)) (\(rh.pct >= 0 ? "+" : "")\(Int(rh.pct))%)") }
            if !t.isEmpty { l.append(t.joined(separator: " · ")) }
            if let w = workouts.first(where: { $0.weekdays.contains(now.weekday) }), !sessions.contains(where: { $0.isFinished && $0.start.isSameDay(as: now) }) {
                l.append(r >= 67 ? "\(w.name) today: try adding weight on your first lift." : r >= 34 ? "\(w.name) today: train as planned, leave a rep in reserve." : "\(w.name) today: drop a set per exercise, or swap for mobility.")
            }
            out.append(BriefLine(icon: "heart.fill", tint: Theme.recoveryColor(r), title: "Body", lines: l))
        }

        // Schedule
        let upcoming: [(Date, String)] =
            (events.filter { $0.start.isSameDay(as: now) && $0.end > now }.map { ($0.start, $0.isStudy ? "\(SubjectStyle.short($0.subject ?? $0.title)) study" : $0.title) } +
             tasks.filter { !$0.isDone && $0.hasTime && ($0.due?.isSameDay(as: now) ?? false) && ($0.due ?? now) > now.addingTimeInterval(-1800) }.map { ($0.due!, $0.title) })
            .sorted { $0.0 < $1.0 }
        if !upcoming.isEmpty {
            out.append(BriefLine(icon: "clock.fill", tint: Theme.accent, title: "Schedule",
                                 lines: upcoming.prefix(3).map { "\(Fmt.time.string(from: $0.0))  \($0.1)" } + (upcoming.count > 3 ? ["+\(upcoming.count - 3) more"] : [])))
        }

        // School
        let soon = tasks.filter { !$0.isDone && $0.isSchool && ($0.due ?? .distantFuture) <= now.adding(days: 3).endOfDay }
            .sorted { ($0.due ?? now) < ($1.due ?? now) }
        let studied = studyLogs.filter { $0.start.isSameDay(as: now) }.reduce(0) { $0 + $1.minutes }
        if !soon.isEmpty || studied > 0 {
            var l: [String] = soon.prefix(3).map { t in
                let when = t.isOverdue ? "overdue" : (t.due.map { Fmt.relativeDay($0).lowercased() == "today" ? "today" : Fmt.shortWeekday.string(from: $0) } ?? "")
                return "\(SubjectStyle.short(t.subject ?? "")): \(t.title) · \(when)"
            }
            if soon.count > 3 { l.append("+\(soon.count - 3) more due in 3 days") }
            l.append(studied > 0 ? "Studied \(Fmt.duration(seconds: Double(studied * 60))) today." : "No study logged yet today.")
            out.append(BriefLine(icon: "graduationcap.fill", tint: Tint.focus, title: "School", lines: l))
        }

        // Food
        let n = DayNutrition.of(food, on: now)
        if n.calories > 0 || hour >= 10 {
            let pLeft = max(0, NutritionTargets.protein - n.protein)
            var l = ["\(Int(n.calories)) of \(Int(NutritionTargets.calories)) kcal · \(Int(n.protein)) of \(Int(NutritionTargets.protein)) g protein."]
            if pLeft >= 20 {
                l.append("\(Int(pLeft)) g protein to go: " + proteinIdeas(pLeft))
            }
            if let w = habits.first(where: { $0.autoKey == "water" }) {
                l.append("Water \(String(format: "%.1f", w.value(on: now) / 1000)) of \(String(format: "%.1f", waterTarget / 1000)) L.")
            }
            out.append(BriefLine(icon: "fork.knife", tint: Tint.food, title: "Food", lines: l))
        }

        // Money
        if monthlyBudget > 0 {
            let spent = MoneyEngine.spent(in: now, transactions)
            let cal = Calendar.current
            let daysLeft = max(1, (cal.range(of: .day, in: .month, for: now)?.count ?? 30) - cal.component(.day, from: now) + 1)
            let allowance = max(0, monthlyBudget - spent) / Double(daysLeft)
            let today = transactions.filter { $0.isSpend && $0.date.isSameDay(as: now) }.reduce(0) { $0 + $1.amount }
            var l = ["Today's allowance \(Fmt.money(allowance)), spent \(Fmt.money(today))."]
            l.append("\(Fmt.money(max(0, monthlyBudget - spent))) left this month · balance \(Fmt.money(MoneyEngine.total(accounts: accounts, transactions: transactions))).")
            out.append(BriefLine(icon: "indianrupeesign", tint: Tint.money, title: "Money", lines: l))
        }

        // Weather
        if let h = weather.high, let lo = weather.low {
            var l = "\(weather.condition), \(Int(lo.rounded()))–\(Int(h.rounded()))°."
            if let r = weather.rainChance, r >= 30 { l += " \(Int(r))% chance of rain, so take an umbrella." }
            else if h >= 35 { l += " Hot day, so drink extra water." }
            out.append(BriefLine(icon: weather.symbol, tint: .orange, title: "Weather", lines: [l]))
        }
        return out
    }

    private func proteinIdeas(_ grams: Double) -> String {
        if grams >= 60 { return "chicken breast (46 g) + a whey shake (24 g)." }
        if grams >= 40 { return "paneer bhurji (22 g) + 3 egg whites (11 g), or chicken breast (46 g)." }
        return "a whey scoop (24 g) or Greek yogurt (15 g)."
    }

    // MARK: Up next

    struct NextItem { var title: String; var start: Date; var icon: String; var tint: Color }

    private var nextUp: NextItem? {
        let candidates: [NextItem] =
            events.filter { $0.start > now && $0.start.isSameDay(as: now) }.map { NextItem(title: $0.isStudy ? "\(SubjectStyle.short($0.subject ?? $0.title)) study" : $0.title, start: $0.start, icon: $0.isStudy ? "book.fill" : "calendar", tint: $0.isStudy ? Tint.focus : Theme.accent) } +
            tasks.filter { !$0.isDone && $0.hasTime && ($0.due ?? .distantPast) > now && ($0.due?.isSameDay(as: now) ?? false) }.map { NextItem(title: $0.title, start: $0.due!, icon: "clock.fill", tint: Theme.accent) }
        return candidates.min { $0.start < $1.start }
    }

    private func upNextCard(_ n: NextItem) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { ctx in
            let mins = max(0, Int(n.start.timeIntervalSince(ctx.date) / 60))
            TintCard(tint: n.tint) {
                HStack(spacing: 14) {
                    Image(systemName: n.icon).font(.title2).foregroundStyle(n.tint)
                        .frame(width: 48, height: 48)
                        .background(n.tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("UP NEXT").font(.caption.weight(.bold)).foregroundStyle(n.tint)
                        Text(n.title).font(.headline).lineLimit(1)
                        Text(Fmt.time.string(from: n.start)).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(mins >= 60 ? "\(mins / 60)h \(mins % 60)m" : "\(mins)m")
                            .font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text("to go").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: Rings

    private var ringsGrid: some View {
        let n = DayNutrition.of(food, on: now)
        let water = habits.first { $0.autoKey == "water" }?.value(on: now) ?? 0
        let focusMin = studyLogs.filter { $0.start.isSameDay(as: now) }.reduce(0) { $0 + $1.minutes }
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            NavigationLink { MetricDetailView(metric: .recovery) } label: {
                RingTile(title: "Recovery", value: recovery.map { "\(Int($0))%" } ?? "–",
                         detail: whoop.lastSleep.map { "\(Fmt.duration(ms: $0.asleepMilli)) sleep" } ?? (whoop.isConnected ? "Waiting" : "Connect WHOOP"),
                         progress: (recovery ?? 0) / 100, tint: Theme.recoveryColor(recovery), icon: "heart.fill")
            }
            NavigationLink { NutritionHistoryView() } label: {
                RingTile(title: "Calories", value: "\(Int(n.calories))", detail: "\(Int(n.protein)) g protein",
                         progress: n.calories / max(kcalTarget, 1), tint: Tint.food, icon: "flame.fill")
            }
            NavigationLink { WaterHistoryView() } label: {
                RingTile(title: "Water", value: String(format: "%.1f L", water / 1000), detail: "of \(String(format: "%.1f", waterTarget / 1000)) L",
                         progress: water / max(waterTarget, 1), tint: Tint.water, icon: "drop.fill")
            }
            NavigationLink { FocusHistoryView() } label: {
                RingTile(title: "Focus", value: Fmt.duration(seconds: Double(focusMin * 60)), detail: timer.phase == .idle ? "today" : "Running",
                         progress: Double(focusMin) / 120, tint: Tint.focus, icon: "brain.head.profile")
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Suggestions

    struct Suggestion: Identifiable {
        var id: String
        var icon: String
        var color: Color
        var title: String
        var detail: String?
        var actionTitle: String?
        var action: (() -> Void)?
    }

    private func suggestionsCard(_ list: [Suggestion]) -> some View {
        TintCard {
            CardHeader(title: "Right Now", icon: "bolt.fill", tint: Theme.accent)
            ForEach(list) { s in
                SuggestionRow(s: s)
                if s.id != list.last?.id { Divider() }
            }
        }
    }

    private func makeSuggestions() -> [Suggestion] {
        let hour = Calendar.current.component(.hour, from: now)
        var out: [Suggestion] = []
        if timer.phase != .idle {
            out.append(Suggestion(id: "timer", icon: "timer", color: Tint.focus,
                                  title: timer.phase == .focus ? "Focusing on \(SubjectStyle.short(timer.subject))" : "On a break",
                                  detail: timer.isPaused ? "Paused" : "\(Int(timer.remaining() / 60) + 1) min left", actionTitle: "Open", action: { router.showStudyTimer = true }))
        }
        let unfinished = sessions.first { !$0.isFinished }
        let doneToday = sessions.contains { $0.isFinished && $0.start.isSameDay(as: now) }
        if let u = unfinished {
            out.append(Suggestion(id: "resume", icon: "figure.strengthtraining.traditional", color: .orange, title: "\(u.dayName) in progress",
                                  detail: "\(u.doneSetCount) sets done", actionTitle: "Resume", action: { router.openGym() }))
        } else if !doneToday, let w = workouts.first(where: { $0.weekdays.contains(now.weekday) }) {
            out.append(Suggestion(id: "workout", icon: "dumbbell.fill", color: .orange, title: "\(w.name) today",
                                  detail: "\(w.sortedExercises.count) exercises · ~\(GymEngine.estimatedMinutes(w)) min",
                                  actionTitle: "Start", action: { router.pendingWorkoutID = w.id; router.openGym() }))
        }
        let soon = tasks.filter { !$0.isDone && $0.isSchool && ($0.due ?? .distantFuture) <= now.adding(days: 2).endOfDay && ($0.due ?? .distantPast) >= now.startOfDay }
            .sorted { ($0.due ?? now) < ($1.due ?? now) }
        if let t = soon.first, let d = t.due {
            out.append(Suggestion(id: "school", icon: "graduationcap.fill", color: Tint.focus, title: t.title,
                                  detail: "\(SubjectStyle.short(t.subject ?? "School")) · due \(Fmt.relativeDay(d).lowercased())",
                                  actionTitle: "Focus", action: { StudyTimer.shared.start(subject: t.subject ?? "Study"); router.showStudyTimer = true }))
        }
        let n = DayNutrition.of(food, on: now)
        if hour >= 9, n.calories == 0 {
            out.append(Suggestion(id: "food", icon: "fork.knife", color: Tint.food, title: "Log what you've eaten", detail: "Keeps your protein on track",
                                  actionTitle: "Log", action: { sheet = .food }))
        }
        if hour >= 11, hour < 22, let w = habits.first(where: { $0.autoKey == "water" }) {
            let expected = waterTarget * Double(hour - 7) / 15
            if w.value(on: now) + 250 < expected {
                out.append(Suggestion(id: "water", icon: "drop.fill", color: Tint.water, title: "Drink some water",
                                      detail: "\(String(format: "%.1f", w.value(on: now) / 1000)) of \(String(format: "%.1f", waterTarget / 1000)) L so far",
                                      actionTitle: "+250", action: { HabitEngine.add(w, 250, context: context) }))
            }
        }
        if hour >= 20, ScreenTime.minutes(on: now, screenLogs) == nil {
            out.append(Suggestion(id: "screen", icon: "iphone", color: .indigo, title: "Log today's screen time",
                                  detail: "Goal under \(Fmt.duration(seconds: Double(ScreenTime.goal * 60)))", actionTitle: "Log", action: { sheet = .screenTime }))
        }
        return Array(out.prefix(4))
    }

    // MARK: Tiles

    private var moneyTile: some View {
        let total = MoneyEngine.total(accounts: accounts, transactions: transactions)
        let spentToday = transactions.filter { $0.isSpend && $0.date.isSameDay(as: now) }.reduce(0) { $0 + $1.amount }
        let spentMonth = MoneyEngine.spent(in: now, transactions)
        return Button { router.tab = .money } label: {
            TintCard(tint: Tint.money, padding: 16) {
                Label("Money", systemImage: "indianrupeesign.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.money)
                Text(Fmt.money(total)).font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text("\(Fmt.money(spentToday)) today").font(.caption).foregroundStyle(.secondary)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Tint.money.opacity(0.15))
                        Capsule().fill(Tint.money).frame(width: g.size.width * min(1, spentMonth / max(monthlyBudget, 1)))
                    }
                }
                .frame(height: 6)
            }
        }
        .buttonStyle(.plain)
    }

    private var habitsTile: some View {
        let bed = WhoopInsights.idealBedtime
        return NavigationLink { MetricDetailView(metric: .sleep) } label: {
            TintCard(tint: Theme.sleep, padding: 16) {
                Label("Bedtime", systemImage: "bed.double.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.sleep)
                Text(Fmt.time.string(from: bed)).font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text("for \(Fmt.duration(ms: WhoopInsights.tonightNeedMilli)) sleep").font(.caption).foregroundStyle(.secondary)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.sleep.opacity(0.15))
                        Capsule().fill(Theme.sleep).frame(width: g.size.width * min(1, (whoop.lastSleep?.asleepMilli ?? 0) / max(WhoopInsights.lastNeedMilli ?? 1, 1)))
                    }
                }
                .frame(height: 6)
            }
        }
        .buttonStyle(.plain)
    }

    private var linksRow: some View {
        HStack(spacing: 12) {
            NavigationLink { DayPlannerView() } label: { linkChip("Planner", "calendar.day.timeline.left") }
            NavigationLink { NotesView() } label: { linkChip("Notes", "note.text") }
            NavigationLink { WeeklyReviewView() } label: { linkChip("Review", "chart.bar.xaxis") }
        }
        .buttonStyle(.plain)
    }

    private func linkChip(_ t: String, _ icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.title3).foregroundStyle(Theme.accent)
            Text(t).font(.caption.weight(.medium))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Visual timeline of today

struct TodayTimelineCard: View {
    @Environment(\.modelContext) private var context
    let tasks: [TaskItem]
    let events: [PlanEvent]
    var onEditTask: (TaskItem) -> Void
    var onEditEvent: (PlanEvent) -> Void
    var onAdd: () -> Void

    private enum Item: Identifiable {
        case task(TaskItem), event(PlanEvent)
        var id: String { switch self { case .task(let t): "t\(t.id)"; case .event(let e): "e\(e.id)" } }
        var start: Date { switch self { case .task(let t): t.due ?? .distantFuture; case .event(let e): e.start } }
        var end: Date? { switch self { case .task(let t): t.endDue; case .event(let e): e.end } }
    }

    var body: some View {
        let now = Date()
        let timed: [Item] = (tasks.filter { $0.hasTime && ($0.due?.isSameDay(as: now) ?? false) }.map(Item.task) +
                             events.filter { $0.start.isSameDay(as: now) }.map(Item.event)).sorted { $0.start < $1.start }
        let anytime = tasks.filter { t in
            if t.hasTime { return false }
            if let d = t.due { return d.isSameDay(as: now) || (!t.isDone && d < now.startOfDay) }
            return !t.isSchool && (!t.isDone || (t.doneAt?.isSameDay(as: now) ?? false))
        }
        .sorted { ($0.isDone ? 1 : 0, $0.due ?? .distantPast) < ($1.isDone ? 1 : 0, $1.due ?? .distantPast) }

        TintCard {
            HStack {
                CardHeader(title: "Your Day", icon: "list.bullet.rectangle.fill", tint: Theme.accent)
                Button(action: onAdd) { Image(systemName: "plus.circle.fill").font(.title2) }.tint(Theme.accent)
            }
            if timed.isEmpty && anytime.isEmpty {
                Text("Nothing planned yet. Tap + or type below, like \"gym 6pm\".").font(.subheadline).foregroundStyle(.secondary)
            }
            if !timed.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(timed.enumerated()), id: \.element.id) { pair in
                        let idx = pair.offset
                        let item = pair.element
                        let isPast = (item.end ?? item.start) < now
                        let isNow = item.start <= now && (item.end ?? item.start.addingTimeInterval(1800)) > now
                        HStack(alignment: .top, spacing: 12) {
                            Text(item.start.formatted(.dateTime.hour().minute()))
                                .font(.caption.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(isNow ? Theme.accent : .secondary)
                                .frame(width: 54, alignment: .trailing)
                                .padding(.top, 3)
                            VStack(spacing: 0) {
                                Circle()
                                    .fill(isPast ? Color(.tertiaryLabel) : (isNow ? Theme.accent : Color(.secondarySystemGroupedBackground)))
                                    .overlay(Circle().stroke(isPast ? .clear : Theme.accent, lineWidth: 2))
                                    .frame(width: 12, height: 12)
                                    .padding(.top, 4)
                                if idx < timed.count - 1 {
                                    Rectangle().fill(Color(.separator)).frame(width: 2).frame(maxHeight: .infinity)
                                }
                            }
                            .frame(width: 12)
                            row(item, isNow: isNow)
                                .opacity(isPast ? 0.5 : 1)
                                .padding(.bottom, 14)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if !anytime.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("ANYTIME").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    ForEach(anytime) { t in
                        TaskRow(task: t, showSubject: true, showDue: !(t.due?.isSameDay(as: now) ?? true)) { onEditTask(t) }
                            .contextMenu { menu(t) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ item: Item, isNow: Bool) -> some View {
        switch item {
        case .task(let t):
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).strikethrough(t.isDone).font(.body.weight(isNow ? .semibold : .regular))
                    HStack(spacing: 6) {
                        if let e = t.endDue { Text("until \(e.formatted(.dateTime.hour().minute()))") }
                        if let s = t.subject { SubjectChip(subject: s) }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { withAnimation { t.isDone.toggle(); t.doneAt = t.isDone ? Date() : nil }; try? context.save() } label: {
                    Image(systemName: t.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.title3.weight(.light))
                        .foregroundStyle(t.isDone ? Theme.accent : Color(.tertiaryLabel))
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
            }
            .contentShape(Rectangle())
            .onTapGesture { onEditTask(t) }
            .contextMenu { menu(t) }
        case .event(let e):
            VStack(alignment: .leading, spacing: 2) {
                Text(e.isStudy ? "\(SubjectStyle.short(e.subject ?? e.title)) study" : e.title).font(.body.weight(isNow ? .semibold : .regular))
                Text("\(e.minutes) min").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((e.isStudy ? Tint.focus : Theme.accent).opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .onTapGesture { onEditEvent(e) }
            .contextMenu {
                if e.isStudy { Button("Start Focus", systemImage: "timer") { StudyTimer.shared.start(subject: e.subject ?? e.title); AppRouter.shared.showStudyTimer = true } }
                Button("Delete", systemImage: "trash", role: .destructive) { context.delete(e); try? context.save() }
            }
        }
    }

    @ViewBuilder
    private func menu(_ t: TaskItem) -> some View {
        Button(t.isDone ? "Mark Not Done" : "Done", systemImage: "checkmark") { t.isDone.toggle(); t.doneAt = t.isDone ? Date() : nil; try? context.save() }
        Button("Move to Tomorrow", systemImage: "arrow.forward") {
            let base = t.due ?? Date().startOfDay.addingTimeInterval(12 * 3600)
            t.due = max(base, Date().startOfDay).adding(days: 1)
            if let e = t.endDue { t.endDue = e.adding(days: 1) }
            try? context.save()
        }
        Button("Delete", systemImage: "trash", role: .destructive) { context.delete(t); try? context.save() }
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
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(s.color)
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
