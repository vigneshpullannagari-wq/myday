import SwiftUI
import SwiftData
import Charts

struct GymView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SplitDay.order) private var days: [SplitDay]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var activeSession: WorkoutSession?
    @State private var showTemplates = false
    @State private var editingDay: SplitDay?
    @State private var whoop = WhoopService.shared

    private var unfinished: WorkoutSession? { sessions.first { !$0.isFinished } }
    private var todayDay: SplitDay? { days.first { $0.weekdays.contains(Date().weekday) } }
    private var finished: [WorkoutSession] { sessions.filter(\.isFinished) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let u = unfinished { resumeCard(u) }
                    if days.isEmpty {
                        setupCard
                    } else {
                        todayCard
                        weekStrip
                        splitCard
                    }
                    statsCard
                    if !finished.isEmpty { historyCard }
                    if !finished.isEmpty { progressCard }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Gym")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { startEmpty() } label: { Label("Empty workout", systemImage: "plus") }
                        Button { showTemplates = true } label: { Label("Choose split template", systemImage: "square.grid.2x2") }
                        Button { addDay() } label: { Label("Add split day", systemImage: "calendar.badge.plus") }
                    } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                }
            }
            .fullScreenCover(item: $activeSession) { s in WorkoutSessionView(session: s) }
            .sheet(isPresented: $showTemplates) { TemplatePickerView() }
            .sheet(item: $editingDay) { d in NavigationStack { SplitDayEditor(day: d) } }
        }
    }

    // MARK: Cards

    private func resumeCard(_ s: WorkoutSession) -> some View {
        Button { activeSession = s } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.strengthtraining.traditional").font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Workout in progress").font(.headline)
                    Text("\(s.dayName) · \(s.doneSetCount) sets done").font(.subheadline).opacity(0.85)
                }
                Spacer()
                Text("Resume").font(.subheadline.bold())
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var setupCard: some View {
        Card {
            EmptyStateView(systemImage: "dumbbell", title: "Set up your split", message: "Pick a template (PPL, Upper/Lower, Bro, Full Body) and edit it, or build your own from scratch.")
            HStack {
                Button { showTemplates = true } label: { Label("Templates", systemImage: "square.grid.2x2").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                Button { addDay() } label: { Label("Custom", systemImage: "plus").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
            }
            .controlSize(.large)
        }
    }

    private var todayCard: some View {
        let doneToday = finished.first { $0.start.isSameDay(as: Date()) }
        let rec = whoop.todayRecovery?.score?.recoveryScore
        return Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TODAY").font(.caption.bold()).foregroundStyle(.secondary)
                    Text(todayDay?.name ?? "Rest day").font(.title.bold())
                    if let d = todayDay {
                        Text(d.sortedExercises.prefix(4).map(\.name).joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    } else {
                        Text("Recover, walk, stretch. Or start any day below.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let rec {
                    VStack(spacing: 2) {
                        ZStack {
                            Ring(progress: rec / 100, color: Theme.recoveryColor(rec), lineWidth: 6)
                            Text("\(Int(rec))").font(.caption.bold())
                        }.frame(width: 44, height: 44)
                        Text("Recovery").font(.system(size: 9)).foregroundStyle(.secondary)
                    }
                }
            }
            if let rec, todayDay != nil, doneToday == nil {
                Text(rec >= 67 ? "Green recovery: go for progression on your main lift." : rec >= 34 ? "Moderate recovery: hit your sets, skip the grinders." : "Low recovery: consider dropping a set per exercise today.")
                    .font(.caption).foregroundStyle(Theme.recoveryColor(rec))
            }
            if let d = doneToday {
                Label("Done · \(d.doneSetCount) sets · \(Fmt.duration(seconds: d.duration))", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Theme.good).font(.subheadline.weight(.semibold))
            } else if let d = todayDay, unfinished == nil {
                Button { start(d) } label: {
                    Label("Start \(d.name)", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
    }

    private var weekStrip: some View {
        let cal = Calendar.current
        let weekStart = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let day = weekStart.adding(days: i)
                let planned = days.first { $0.weekdays.contains(day.weekday) }
                let done = finished.contains { $0.start.isSameDay(as: day) }
                let isToday = day.isSameDay(as: Date())
                VStack(spacing: 4) {
                    Text(Fmt.shortWeekday.string(from: day).prefix(1)).font(.caption2.bold()).foregroundStyle(.secondary)
                    ZStack {
                        Circle().fill(done ? Theme.good : (planned != nil ? Theme.accent.opacity(0.15) : Color(.tertiarySystemFill)))
                        if done { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) }
                        else if let p = planned { Text(String(p.name.prefix(1))).font(.caption.bold()).foregroundStyle(Theme.accent) }
                    }
                    .frame(width: 34, height: 34)
                    .overlay(Circle().stroke(isToday ? Theme.accent : .clear, lineWidth: 2))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var splitCard: some View {
        Card {
            SectionTitle(title: "Your split", systemImage: "list.bullet.rectangle", trailing: AnyView(
                Button { addDay() } label: { Image(systemName: "plus.circle.fill").font(.title3) }
            ))
            ForEach(days) { d in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.name).font(.subheadline.weight(.semibold))
                        Text(d.weekdays.isEmpty ? "No days set" : d.weekdays.map { Calendar.current.shortWeekdaySymbols[$0 - 1] }.joined(separator: ", "))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(d.sortedExercises.count) ex").font(.caption).foregroundStyle(.secondary)
                    Button { editingDay = d } label: { Image(systemName: "pencil.circle").font(.title3) }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                    Button { start(d) } label: { Image(systemName: "play.circle.fill").font(.title2) }
                        .buttonStyle(.plain).foregroundStyle(Theme.accent)
                        .disabled(unfinished != nil)
                }
                if d.id != days.last?.id { Divider() }
            }
        }
    }

    private var statsCard: some View {
        let monthStart = Date().startOfMonth
        let thisMonth = finished.filter { $0.start >= monthStart }
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let thisWeek = finished.filter { $0.start >= weekStart }
        let prs = finished.filter { $0.start >= monthStart }.flatMap { ($0.sets ?? []).filter(\.isPR) }.count
        return HStack(spacing: 10) {
            stat("This week", "\(thisWeek.count)", "workouts")
            stat("This month", "\(thisMonth.count)", "workouts")
            stat("PRs", "\(prs)", "this month")
        }
    }

    private func stat(_ title: String, _ value: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold().monospacedDigit())
            Text(sub).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var historyCard: some View {
        Card {
            SectionTitle(title: "History", systemImage: "clock.arrow.circlepath", trailing: AnyView(
                NavigationLink("All") { WorkoutHistoryView() }.font(.subheadline)
            ))
            ForEach(finished.prefix(4)) { s in
                NavigationLink { WorkoutDetailView(session: s) } label: { WorkoutRow(session: s) }
                    .buttonStyle(.plain)
                if s.id != finished.prefix(4).last?.id { Divider() }
            }
        }
    }

    private var progressCard: some View {
        let names = Array(Set(finished.flatMap(\.exerciseNames))).sorted()
        return Card {
            SectionTitle(title: "Progress", systemImage: "chart.line.uptrend.xyaxis")
            ForEach(names.prefix(6), id: \.self) { n in
                NavigationLink { ExerciseProgressView(exercise: n) } label: {
                    HStack {
                        Text(n).font(.subheadline)
                        Spacer()
                        if let best = GymEngine.progress(for: n, sessions: sessions).map(\.top).max() {
                            Text("\(Fmt.weight(best)) kg").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
            }
            if names.count > 6 {
                NavigationLink("See all exercises") { ExerciseListView(names: names) }.font(.subheadline)
            }
        }
    }

    // MARK: Actions

    private func start(_ day: SplitDay) {
        guard unfinished == nil else { activeSession = unfinished; return }
        activeSession = GymEngine.start(day: day, context: context, sessions: sessions)
    }

    private func startEmpty() {
        if let u = unfinished { activeSession = u; return }
        activeSession = GymEngine.start(day: nil, context: context, sessions: sessions)
    }

    private func addDay() {
        let d = SplitDay(name: "Day \(days.count + 1)", order: (days.map(\.order).max() ?? -1) + 1)
        context.insert(d)
        try? context.save()
        editingDay = d
    }
}

struct WorkoutRow: View {
    let session: WorkoutSession
    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(Fmt.shortWeekday.string(from: session.start).uppercased()).font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.accent)
                Text("\(Calendar.current.component(.day, from: session.start))").font(.headline)
            }
            .frame(width: 40, height: 40)
            .background(Theme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(session.dayName).font(.subheadline.weight(.semibold))
                    if (session.sets ?? []).contains(where: \.isPR) {
                        Text("PR").font(.system(size: 9, weight: .heavy)).padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Theme.warn, in: Capsule()).foregroundStyle(.black)
                    }
                }
                Text("\(session.doneSetCount) sets · \(Fmt.number(session.volume)) kg · \(Fmt.duration(seconds: session.duration))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
    }
}

struct WorkoutHistoryView: View {
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @Environment(\.modelContext) private var context
    var body: some View {
        List {
            ForEach(sessions.filter(\.isFinished)) { s in
                NavigationLink { WorkoutDetailView(session: s) } label: { WorkoutRow(session: s) }
            }
            .onDelete { idx in
                let f = sessions.filter(\.isFinished)
                idx.map { f[$0] }.forEach { context.delete($0) }
                try? context.save()
            }
        }
        .navigationTitle("History")
    }
}

struct WorkoutDetailView: View {
    let session: WorkoutSession
    var body: some View {
        List {
            Section {
                LabeledContent("Date", value: Fmt.weekdayDayMonth.string(from: session.start))
                LabeledContent("Duration", value: Fmt.duration(seconds: session.duration))
                LabeledContent("Volume", value: "\(Fmt.number(session.volume)) kg")
            }
            ForEach(session.exerciseNames, id: \.self) { name in
                Section(name) {
                    ForEach(session.sortedSets.filter { $0.exercise == name && $0.isDone }) { s in
                        HStack {
                            Text("Set \(s.setIndex + 1)").foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Fmt.weight(s.weight)) kg × \(s.reps)").monospacedDigit()
                            if s.isPR { Image(systemName: "trophy.fill").foregroundStyle(Theme.warn) }
                        }
                    }
                }
            }
            if !session.notes.isEmpty { Section("Notes") { Text(session.notes) } }
        }
        .navigationTitle(session.dayName)
    }
}

struct ExerciseListView: View {
    let names: [String]
    var body: some View {
        List(names, id: \.self) { n in NavigationLink(n) { ExerciseProgressView(exercise: n) } }
            .navigationTitle("Exercises")
    }
}

struct ExerciseProgressView: View {
    let exercise: String
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]

    var body: some View {
        let points = GymEngine.progress(for: exercise, sessions: sessions)
        List {
            Section {
                if points.count < 2 {
                    Text("Log this exercise a couple more times to see a trend.").foregroundStyle(.secondary)
                } else {
                    Chart(points, id: \.date) { p in
                        LineMark(x: .value("Date", p.date), y: .value("Est. 1RM", p.e1rm))
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(Theme.accent)
                        PointMark(x: .value("Date", p.date), y: .value("Est. 1RM", p.e1rm))
                            .foregroundStyle(Theme.accent)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 200)
                }
            } header: { Text("Estimated 1-rep max") }
            Section {
                LabeledContent("Heaviest", value: "\(Fmt.weight(points.map(\.top).max() ?? 0)) kg")
                LabeledContent("Best est. 1RM", value: "\(Fmt.weight((points.map(\.e1rm).max() ?? 0).rounded())) kg")
                LabeledContent("Sessions", value: "\(points.count)")
            }
            Section("Recent") {
                ForEach(points.reversed().prefix(10), id: \.date) { p in
                    LabeledContent(Fmt.dayMonth.string(from: p.date), value: "\(Fmt.weight(p.top)) kg top")
                }
            }
        }
        .navigationTitle(exercise)
    }
}
