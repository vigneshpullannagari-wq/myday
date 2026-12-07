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
            List {
                if let u = unfinished { resumeSection(u) }
                if days.isEmpty {
                    setupSection
                } else {
                    todaySection
                    splitSection
                }
                statsSection
                if !finished.isEmpty { historySection }
                if !finished.isEmpty { progressSection }
            }
            .listSectionSpacing(.compact)
            .navigationTitle("Gym")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { startEmpty() } label: { Label("Empty Workout", systemImage: "plus") }
                        Button { addDay() } label: { Label("Add Split Day", systemImage: "calendar.badge.plus") }
                        Button { showTemplates = true } label: { Label("Split Templates", systemImage: "square.grid.2x2") }
                    } label: { Image(systemName: "ellipsis") }
                }
            }
            .fullScreenCover(item: $activeSession) { s in WorkoutSessionView(session: s) }
            .sheet(isPresented: $showTemplates) { TemplatePickerView() }
            .sheet(item: $editingDay) { d in NavigationStack { SplitDayEditor(day: d) } }
        }
    }

    // MARK: Sections

    private func resumeSection(_ s: WorkoutSession) -> some View {
        Section {
            Button { activeSession = s } label: {
                HStack(spacing: 12) {
                    IconTile(systemName: "figure.strengthtraining.traditional", color: .orange, size: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Workout in Progress").foregroundStyle(.primary)
                        Text("\(s.dayName) · \(s.doneSetCount) sets done").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("Resume").font(.body.weight(.semibold)).foregroundStyle(Color.accentColor)
                }
            }
            .tint(.primary)
        }
    }

    private var setupSection: some View {
        Section {
            ContentUnavailableView {
                Label("Set Up Your Split", systemImage: "dumbbell")
            } description: {
                Text("Start from Push/Pull/Legs, Upper/Lower, Bro or Full Body, then edit it, or build your own.")
            } actions: {
                Button("Choose a Template") { showTemplates = true }.buttonStyle(.borderedProminent)
                Button("Build My Own") { addDay() }
            }
        }
    }

    private var todaySection: some View {
        let doneToday = finished.first { $0.start.isSameDay(as: Date()) }
        let rec = whoop.todayRecovery?.score?.recoveryScore
        return Section {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(todayDay?.name ?? "Rest Day")
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        if let d = todayDay {
                            Text(d.sortedExercises.prefix(3).map(\.name).joined(separator: ", ") + (d.sortedExercises.count > 3 ? " +\(d.sortedExercises.count - 3)" : ""))
                                .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        } else {
                            Text("Recover, walk, stretch, or start any day below.").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if let rec {
                        ZStack {
                            Ring(progress: rec / 100, color: Theme.recoveryColor(rec), lineWidth: 6)
                            Text("\(Int(rec))").font(.system(.subheadline, design: .rounded).weight(.bold))
                        }
                        .frame(width: 48, height: 48)
                    }
                }
                weekStrip
                if let d = doneToday {
                    Label("Done · \(d.doneSetCount) sets · \(Fmt.duration(seconds: d.duration))", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green).font(.subheadline.weight(.semibold))
                } else if let d = todayDay, unfinished == nil {
                    Button { start(d) } label: {
                        Text("Start Workout").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                }
            }
            .padding(.vertical, 6)
        } footer: {
            if let rec, todayDay != nil, doneToday == nil {
                Text(rec >= 67 ? "Recovery is high. Aim to beat last session." : rec >= 34 ? "Recovery is moderate. Hit your sets, skip grinding reps." : "Recovery is low. Consider one fewer set per exercise.")
            }
        }
    }

    private var weekStrip: some View {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                let day = weekStart.adding(days: i)
                let planned = days.first { $0.weekdays.contains(day.weekday) }
                let done = finished.contains { $0.start.isSameDay(as: day) }
                let isToday = day.isSameDay(as: Date())
                VStack(spacing: 5) {
                    Text(Fmt.shortWeekday.string(from: day).prefix(1))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isToday ? Color.accentColor : .secondary)
                    ZStack {
                        Circle().fill(done ? Color.green : (planned != nil ? Color(.tertiarySystemFill) : .clear))
                        if done { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) }
                        else if let p = planned { Text(String(p.name.prefix(1))).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                        else { Circle().fill(Color(.quaternaryLabel)).frame(width: 4, height: 4) }
                    }
                    .frame(width: 30, height: 30)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var splitSection: some View {
        Section("Your Split") {
            ForEach(days) { d in
                Button { editingDay = d } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(d.name).foregroundStyle(.primary)
                            Text(d.weekdays.isEmpty ? "Not scheduled" : d.weekdays.map { Calendar.current.shortWeekdaySymbols[$0 - 1] }.joined(separator: ", "))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(d.sortedExercises.count) exercises").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .tint(.primary)
                .swipeActions(edge: .leading) {
                    Button { start(d) } label: { Label("Start", systemImage: "play.fill") }.tint(.accentColor)
                }
                .contextMenu {
                    Button("Start \(d.name)", systemImage: "play.fill") { start(d) }
                    Button("Edit", systemImage: "pencil") { editingDay = d }
                }
            }
        }
    }

    private var statsSection: some View {
        let monthStart = Date().startOfMonth
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let thisWeek = finished.filter { $0.start >= weekStart }.count
        let thisMonth = finished.filter { $0.start >= monthStart }.count
        let prs = finished.filter { $0.start >= monthStart }.flatMap { ($0.sets ?? []).filter(\.isPR) }.count
        return Section {
            HStack {
                stat("\(thisWeek)", "This Week")
                Divider()
                stat("\(thisMonth)", "This Month")
                Divider()
                stat("\(prs)", "PRs")
            }
            .padding(.vertical, 4)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var historySection: some View {
        Section {
            ForEach(finished.prefix(4)) { s in
                NavigationLink { WorkoutDetailView(session: s) } label: { WorkoutRow(session: s) }
            }
            NavigationLink("All Workouts") { WorkoutHistoryView() }.foregroundStyle(Color.accentColor)
        } header: { Text("History") }
    }

    private var progressSection: some View {
        let names = Array(Set(finished.flatMap(\.exerciseNames))).sorted()
        return Section("Progress") {
            ForEach(names.prefix(6), id: \.self) { n in
                NavigationLink { ExerciseProgressView(exercise: n) } label: {
                    HStack {
                        Text(n)
                        Spacer()
                        if let best = GymEngine.progress(for: n, sessions: sessions).map(\.top).max() {
                            Text("\(Fmt.weight(best)) kg").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                }
            }
            if names.count > 6 {
                NavigationLink("All Exercises") { ExerciseListView(names: names) }.foregroundStyle(Color.accentColor)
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
                Text(Fmt.shortWeekday.string(from: session.start).uppercased()).font(.system(size: 9, weight: .semibold)).foregroundStyle(.red)
                Text("\(Calendar.current.component(.day, from: session.start))").font(.system(.title3, design: .rounded).weight(.semibold))
            }
            .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(session.dayName)
                    if (session.sets ?? []).contains(where: \.isPR) {
                        Image(systemName: "trophy.fill").font(.caption).foregroundStyle(.yellow)
                    }
                }
                Text("\(session.doneSetCount) sets · \(Fmt.number(session.volume)) kg · \(Fmt.duration(seconds: session.duration))")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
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
