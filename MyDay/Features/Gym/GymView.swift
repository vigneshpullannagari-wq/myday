import SwiftUI
import SwiftData
import Charts

struct GymView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SplitDay.order) private var workouts: [SplitDay]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var activeSession: WorkoutSession?
    @State private var editing: SplitDay?
    @State private var previewing: SplitDay?
    @State private var showTimers = false
    @State private var showPlates = false
    @State private var whoop = WhoopService.shared

    private var unfinished: WorkoutSession? { sessions.first { !$0.isFinished } }
    private var scheduledToday: SplitDay? { workouts.first { $0.weekdays.contains(Date().weekday) } }
    private var finished: [WorkoutSession] { sessions.filter(\.isFinished) }
    private var doneToday: WorkoutSession? { finished.first { $0.start.isSameDay(as: Date()) } }

    var body: some View {
        Group {
            List {
                if let u = unfinished { resumeSection(u) }
                else if let today = scheduledToday, doneToday == nil { todaySection(today) }
                else if let d = doneToday { doneSection(d) }

                workoutsSection
                weekSection
                if !finished.isEmpty { muscleSection }
                if !finished.isEmpty { historySection }
                if !finished.isEmpty { progressSection }
            }
            .listSectionSpacing(24)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { showTimers = true } label: { Label("Timers", systemImage: "timer") }
                        Button { showPlates = true } label: { Label("Plate Calculator", systemImage: "circle.grid.2x1") }
                    } label: { Image(systemName: "timer") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { newWorkout() } label: { Label("New Workout", systemImage: "plus") }
                        Button { startEmpty() } label: { Label("Start Empty Workout", systemImage: "play") }
                    } label: { Image(systemName: "plus") }
                }
            }
            .fullScreenCover(item: $activeSession) { s in WorkoutSessionView(session: s) }
            .sheet(item: $editing) { d in NavigationStack { WorkoutBuilderView(workout: d) } }
            .sheet(item: $previewing) { d in
                WorkoutPreviewSheet(workout: d, onStart: { start(d) }, onEdit: { editing = d })
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showTimers) { TimersView() }
            .sheet(isPresented: $showPlates) { PlateCalculatorSheet(target: 60) }
            .onAppear(perform: consumePending)
            .onChange(of: AppRouter.shared.pendingWorkoutID) { _, _ in consumePending() }
            .onChange(of: AppRouter.shared.resumeSessionNow) { _, _ in consumePending() }
        }
    }

    private func consumePending() {
        if AppRouter.shared.resumeSessionNow, let u = unfinished {
            AppRouter.shared.resumeSessionNow = false
            activeSession = u
            return
        }
        guard let id = AppRouter.shared.pendingWorkoutID else { return }
        AppRouter.shared.pendingWorkoutID = nil
        if let w = workouts.first(where: { $0.id == id }) { start(w) }
    }

    // MARK: Hero

    private func resumeSection(_ s: WorkoutSession) -> some View {
        Section {
            Button { activeSession = s } label: {
                HStack(spacing: 12) {
                    IconTile(systemName: "figure.strengthtraining.traditional", color: .orange, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.dayName).font(.headline)
                        Text("In progress · \(s.doneSetCount) of \((s.sets ?? []).count) sets").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("Resume").fontWeight(.semibold).foregroundStyle(Color.accentColor)
                }
            }
            .tint(.primary)
        }
    }

    private func todaySection(_ w: SplitDay) -> some View {
        let rec = whoop.todayRecovery?.score?.recoveryScore
        return Section {
            VStack(alignment: .leading, spacing: 12) {
                Text("TODAY").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(w.name).font(.system(.largeTitle, design: .rounded).weight(.bold))
                Text("\(w.sortedExercises.count) exercises · about \(GymEngine.estimatedMinutes(w)) min").foregroundStyle(.secondary)
                Button { start(w) } label: {
                    Text("Start Workout").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
            }
            .padding(.vertical, 6)
        } footer: {
            if let rec {
                Text(rec >= 67 ? "Recovery \(Int(rec))%. Good day to add weight." : rec >= 34 ? "Recovery \(Int(rec))%. Train as planned, leave a rep in reserve." : "Recovery \(Int(rec))%. Consider dropping a set per exercise.")
            }
        }
    }

    private func doneSection(_ d: WorkoutSession) -> some View {
        Section {
            HStack(spacing: 12) {
                IconTile(systemName: "checkmark", color: .green, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(d.dayName) done").font(.headline)
                    Text("\(d.doneSetCount) sets · \(Fmt.number(d.volume)) kg · \(Fmt.duration(seconds: d.duration))").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: Workouts

    @ViewBuilder
    private var workoutsSection: some View {
        if workouts.isEmpty {
            Section {
                ContentUnavailableView {
                    Label("Build Your First Workout", systemImage: "dumbbell")
                } description: {
                    Text("Pick exercises from 150+, set your sets, reps, weight and rest. Then start it with one tap.")
                } actions: {
                    Button("New Workout") { newWorkout() }.buttonStyle(.borderedProminent)
                    Button("Start Empty Workout") { startEmpty() }
                }
            }
        } else {
            Section {
                ForEach(workouts) { w in
                    Button { previewing = w } label: { workoutRow(w) }
                        .tint(.primary)
                        .swipeActions(edge: .leading) {
                            Button { start(w) } label: { Label("Start", systemImage: "play.fill") }.tint(.accentColor)
                        }
                        .swipeActions {
                            Button(role: .destructive) { context.delete(w); try? context.save() } label: { Label("Delete", systemImage: "trash") }
                            Button { editing = w } label: { Label("Edit", systemImage: "pencil") }.tint(.gray)
                        }
                        .contextMenu {
                            Button("Start", systemImage: "play.fill") { start(w) }
                            Button("Edit", systemImage: "pencil") { editing = w }
                            Button("Duplicate", systemImage: "plus.square.on.square") { duplicate(w) }
                            Button("Delete", systemImage: "trash", role: .destructive) { context.delete(w); try? context.save() }
                        }
                }
                .onMove { from, to in
                    var list = workouts
                    list.move(fromOffsets: from, toOffset: to)
                    for (i, w) in list.enumerated() { w.order = i }
                    try? context.save()
                }
                Button { newWorkout() } label: { Label("New Workout", systemImage: "plus.circle.fill") }
            } header: { Text("My Workouts") }
        }
    }

    private func workoutRow(_ w: SplitDay) -> some View {
        let last = finished.first { $0.templateID == w.id || $0.dayName == w.name }
        return HStack(spacing: 12) {
            Circle().fill(Color(hex: w.colorHex)).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(w.name).font(.body.weight(.medium))
                Text(w.sortedExercises.prefix(3).map(\.name).joined(separator: ", ") + (w.sortedExercises.count > 3 ? "…" : ""))
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                HStack(spacing: 8) {
                    Text("\(w.sortedExercises.count) exercises · ~\(GymEngine.estimatedMinutes(w)) min")
                    if let last { Text("· last \(Fmt.relativeDay(last.start).lowercased())") }
                }
                .font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
            Button { start(w) } label: { Image(systemName: "play.fill").font(.subheadline) }
                .buttonStyle(.bordered).buttonBorderShape(.circle).tint(.accentColor)
        }
        .padding(.vertical, 2)
    }

    // MARK: Week + history

    private var weekSection: some View {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let thisWeek = finished.filter { $0.start >= weekStart }
        let volume = thisWeek.reduce(0) { $0 + $1.volume }
        return Section("This Week") {
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let day = weekStart.adding(days: i)
                    let done = finished.contains { $0.start.isSameDay(as: day) }
                    let isToday = day.isSameDay(as: Date())
                    VStack(spacing: 5) {
                        Text(Fmt.shortWeekday.string(from: day).prefix(1))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isToday ? Color.accentColor : .secondary)
                        ZStack {
                            Circle().fill(done ? Color.green : Color(.tertiarySystemFill))
                            if done { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) }
                        }
                        .frame(width: 28, height: 28)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 4)
            LabeledContent("Workouts", value: "\(thisWeek.count)")
            LabeledContent("Volume", value: "\(Fmt.number(volume)) kg")
            LabeledContent("Sets", value: "\(thisWeek.reduce(0) { $0 + $1.doneSetCount })")
        }
    }

    private var muscleSection: some View {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        var sets: [String: Int] = [:]
        for sess in finished where sess.start >= weekStart {
            for st in (sess.sets ?? []) where st.isDone {
                let m = ExerciseLibrary.muscle(for: st.exercise) ?? "Other"
                sets[m, default: 0] += 1
            }
        }
        let rows = ExerciseLibrary.muscles.filter { $0 != "Cardio" }.map { (muscle: $0, sets: sets[$0] ?? 0) }
        return Section {
            Chart(rows, id: \.muscle) { r in
                BarMark(x: .value("Sets", r.sets), y: .value("Muscle", r.muscle))
                    .foregroundStyle(r.sets >= 10 ? Color.green.gradient : (r.sets > 0 ? Theme.accent.gradient : Color.gray.opacity(0.3).gradient))
                    .cornerRadius(4)
                    .annotation(position: .trailing) { Text("\(r.sets)").font(.caption2).foregroundStyle(.secondary) }
                RuleMark(x: .value("Target", 10)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            .chartXAxis(.hidden)
            .frame(height: CGFloat(rows.count) * 24)
            .padding(.vertical, 6)
        } header: { Text("Sets per Muscle This Week") } footer: { Text("About 10+ hard sets per muscle per week is a common growth target.") }
    }

    private var historySection: some View {
        Section {
            ForEach(finished.prefix(3)) { s in
                NavigationLink { WorkoutDetailView(session: s) } label: { WorkoutRow(session: s) }
            }
            NavigationLink("All Workouts") { WorkoutHistoryView() }.foregroundStyle(Color.accentColor)
        } header: { Text("History") }
    }

    private var progressSection: some View {
        let names = Array(Set(finished.flatMap(\.exerciseNames))).sorted()
        return Section("Progress") {
            ForEach(names.prefix(5), id: \.self) { n in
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
            if names.count > 5 {
                NavigationLink("All Exercises") { ExerciseListView(names: names) }.foregroundStyle(Color.accentColor)
            }
        }
    }

    // MARK: Actions

    private func start(_ w: SplitDay) {
        previewing = nil
        if let u = unfinished { activeSession = u; return }
        activeSession = GymEngine.start(day: w, context: context, sessions: sessions)
    }

    private func startEmpty() {
        if let u = unfinished { activeSession = u; return }
        activeSession = GymEngine.start(day: nil, context: context, sessions: sessions)
    }

    private func newWorkout() {
        let palette = ["FF8A3D", "4C8DFF", "34C759", "8C78FA", "F25C78", "3DD9B4"]
        let w = SplitDay(name: "", order: (workouts.map(\.order).max() ?? -1) + 1)
        w.colorHex = palette[workouts.count % palette.count]
        context.insert(w)
        editing = w
    }

    private func duplicate(_ w: SplitDay) {
        let copy = SplitDay(name: w.name + " copy", order: (workouts.map(\.order).max() ?? -1) + 1)
        copy.colorHex = w.colorHex
        context.insert(copy)
        for ex in w.sortedExercises {
            let e = TemplateExercise(name: ex.name, sets: ex.sets, repLow: ex.repLow, repHigh: ex.repHigh, order: ex.order)
            e.restSeconds = ex.restSeconds; e.targetWeight = ex.targetWeight
            context.insert(e); e.day = copy
        }
        try? context.save()
    }
}

// MARK: - Preview sheet

struct WorkoutPreviewSheet: View {
    let workout: SplitDay
    var onStart: () -> Void
    var onEdit: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(workout.sortedExercises) { ex in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ex.name)
                            Text(TemplateExerciseSummary.text(ex)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    Text("About \(GymEngine.estimatedMinutes(workout)) minutes")
                }
            }
            .navigationTitle(workout.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Edit") { dismiss(); onEdit() } }
                ToolbarItem(placement: .topBarTrailing) { Button("Close") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button { dismiss(); onStart() } label: {
                    Text("Start Workout").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
                .padding()
                .disabled(workout.sortedExercises.isEmpty)
            }
        }
    }
}

enum TemplateExerciseSummary {
    static func text(_ ex: TemplateExercise) -> String {
        let reps = ex.repLow == ex.repHigh ? "\(ex.repLow)" : "\(ex.repLow)–\(ex.repHigh)"
        var s = "\(ex.sets) × \(reps)"
        if ex.targetWeight > 0 { s += " @ \(Fmt.weight(ex.targetWeight)) kg" }
        s += " · rest \(Fmt.timer(ex.restSeconds))"
        return s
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
