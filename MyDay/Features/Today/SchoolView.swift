import SwiftUI
import SwiftData
import Charts

/// School: one page with what's due, subjects, SAT, study plan and study time.
struct SchoolView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var allTasks: [TaskItem]
    @Query(sort: \PlanEvent.start) private var allEvents: [PlanEvent]
    @Query(sort: \StudyLog.start, order: .reverse) private var studyLogs: [StudyLog]
    @Query(sort: \SATScore.date) private var satScores: [SATScore]
    @State private var router = AppRouter.shared
    @State private var editingTask: TaskItem?
    @State private var addTask = false
    @State private var addStudy = false
    @State private var editingEvent: PlanEvent?
    @State private var planDay = Date()
    @State private var autoPlan = false

    private var schoolTasks: [TaskItem] { allTasks.filter(\.isSchool) }
    private var weekStart: Date { Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date().adding(days: -6) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    overviewCard
                    dueCard
                    subjectsGrid
                    if Prefs.subjectList.contains("SAT") { satCard }
                    planCard
                    studyChartCard
                    NavigationLink { CompletedSchoolView() } label: {
                        HStack {
                            Label("Completed to-dos", systemImage: "checkmark.circle")
                            Spacer()
                            Text("\(schoolTasks.filter(\.isDone).count)").foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("School")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { addTask = true } label: { Label("School To-Do", systemImage: "checklist") }
                        Button { addStudy = true } label: { Label("Plan Study Session", systemImage: "calendar.badge.plus") }
                        Button { router.showStudyTimer = true } label: { Label("Start Focus", systemImage: "timer") }
                    } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $addTask) { TaskEditorSheet(forceSchool: true) }
            .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
            .sheet(isPresented: $addStudy) { EventEditorSheet(defaultDate: planDay, studyOnly: true) }
            .sheet(item: $editingEvent) { EventEditorSheet(existing: $0, studyOnly: true) }
            .sheet(isPresented: $autoPlan) { AutoPlanSheet() }
        }
    }

    // MARK: Overview

    private var overviewCard: some View {
        let weekMin = studyLogs.filter { $0.start >= weekStart }.reduce(0) { $0 + $1.minutes }
        let lastWeekMin = studyLogs.filter { $0.start >= weekStart.adding(days: -7) && $0.start < weekStart }.reduce(0) { $0 + $1.minutes }
        let open = schoolTasks.filter { !$0.isDone }
        let dueWeek = open.filter { ($0.due ?? .distantFuture) <= Date().adding(days: 7).endOfDay && !$0.isOverdue }.count
        let overdue = open.filter(\.isOverdue).count
        return TintCard(tint: Tint.focus) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Studied this week").font(.subheadline).foregroundStyle(.secondary)
                    Text(Fmt.duration(seconds: Double(weekMin * 60))).font(.system(size: 34, weight: .bold, design: .rounded))
                    if lastWeekMin > 0 {
                        let diff = weekMin - lastWeekMin
                        Text("\(diff >= 0 ? "+" : "−")\(Fmt.duration(seconds: Double(abs(diff) * 60))) vs last week").font(.caption).foregroundStyle(diff >= 0 ? .green : .orange)
                    }
                }
                Spacer()
                Button { router.showStudyTimer = true } label: {
                    Label("Focus", systemImage: "play.fill").font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(Theme.accent)
            }
            HStack(spacing: 0) {
                stat("\(open.count)", "Open")
                stat("\(dueWeek)", "Due this week")
                stat("\(overdue)", "Overdue", color: overdue > 0 ? .red : .primary)
            }
        }
    }

    private func stat(_ v: String, _ t: String, color: Color = .primary) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(color)
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Due soon

    private var dueCard: some View {
        let open = schoolTasks.filter { !$0.isDone }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        return TintCard {
            HStack {
                CardHeader(title: "Due Soon", icon: "checklist", tint: Theme.accent)
                Button { addTask = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.tint(Theme.accent)
            }
            if open.isEmpty {
                Text("Nothing due. Add homework, IA drafts or SAT practice with +.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(open.prefix(6)) { t in
                TaskRow(task: t) { editingTask = t }
                    .contextMenu {
                        Button("Done", systemImage: "checkmark") { t.isDone = true; t.doneAt = Date(); try? context.save() }
                        Button("Delete", systemImage: "trash", role: .destructive) { context.delete(t); try? context.save() }
                    }
                if t.id != open.prefix(6).last?.id { Divider().padding(.leading, 36) }
            }
            if open.count > 6 {
                NavigationLink("All \(open.count) to-dos") { AllSchoolTasksView() }.font(.subheadline)
            }
        }
    }

    // MARK: Subjects

    private var subjectsGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Subjects").font(.title3.weight(.semibold)).padding(.horizontal, 4)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Prefs.subjectList.filter { $0 != "SAT" }, id: \.self) { s in
                    NavigationLink { SubjectDetailView(subject: s) } label: { subjectTile(s) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func subjectTile(_ s: String) -> some View {
        let c = Color(hex: SubjectStyle.colorHex(s))
        let open = schoolTasks.filter { $0.subject == s && !$0.isDone }
        let mins = studyLogs.filter { $0.subject == s && $0.start >= weekStart }.reduce(0) { $0 + $1.minutes }
        let next = open.compactMap(\.due).min()
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: SubjectStyle.icon(s)).font(.headline).foregroundStyle(c)
                    .frame(width: 36, height: 36).background(c.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                Spacer()
                if !open.isEmpty {
                    Text("\(open.count)").font(.caption.weight(.bold)).foregroundStyle(.white)
                        .frame(minWidth: 22, minHeight: 22).background(c, in: Capsule())
                }
            }
            Text(SubjectStyle.short(s)).font(.headline).lineLimit(1)
            Text(next.map { "Next due \(Fmt.relativeDay($0).lowercased())" } ?? (open.isEmpty ? "All clear" : "No due date"))
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(c.opacity(0.15))
                    Capsule().fill(c).frame(width: g.size.width * min(1, Double(mins) / 180))
                }
            }
            .frame(height: 5)
            Text("\(Fmt.duration(seconds: Double(mins * 60))) this week").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
    }

    // MARK: SAT

    private var satCard: some View {
        let c = Color(hex: SubjectStyle.colorHex("SAT"))
        let date = UserDefaults.standard.double(forKey: Prefs.satDate)
        let testDate: Date? = date > 0 ? Date(timeIntervalSince1970: date) : nil
        let target = UserDefaults.standard.integer(forKey: Prefs.satTarget)
        let last = satScores.last
        let mins = studyLogs.filter { $0.subject == "SAT" && $0.start >= weekStart }.reduce(0) { $0 + $1.minutes }
        return NavigationLink { SATView() } label: {
            TintCard(tint: c) {
                CardHeader(title: "SAT", icon: "pencil.and.list.clipboard", tint: c, trailing: testDate.map { "\(max(0, Calendar.current.dateComponents([.day], from: Date().startOfDay, to: $0.startOfDay).day ?? 0)) days to go" } ?? "Set test date")
                HStack(alignment: .bottom, spacing: 20) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Latest").font(.caption).foregroundStyle(.secondary)
                        Text(last.map { "\($0.total)" } ?? "–").font(.system(size: 34, weight: .bold, design: .rounded))
                        Text("Target \(target)").font(.caption).foregroundStyle(.secondary)
                    }
                    if satScores.count >= 2 {
                        Chart(satScores) { s in
                            LineMark(x: .value("Date", s.date), y: .value("Total", s.total)).foregroundStyle(c).interpolationMethod(.catmullRom)
                            PointMark(x: .value("Date", s.date), y: .value("Total", s.total)).foregroundStyle(c)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } else {
                        Text("Log practice-test scores to see your progress.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Text("\(Fmt.duration(seconds: Double(mins * 60))) SAT prep this week").font(.caption).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Study plan

    private var planCard: some View {
        let days = (0..<7).map { Date().startOfDay.adding(days: $0) }
        let sessions = allEvents.filter { $0.isStudy && $0.start.isSameDay(as: planDay) }
        return TintCard {
            HStack {
                CardHeader(title: "Study Plan", icon: "calendar", tint: Tint.focus)
                Button { addStudy = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.tint(Tint.focus)
            }
            Button { autoPlan = true } label: {
                Label("Plan My Week Automatically", systemImage: "wand.and.stars").font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity).padding(.vertical, 4)
            }
            .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(Tint.focus)
            HStack(spacing: 6) {
                ForEach(days, id: \.self) { d in
                    let sel = d.isSameDay(as: planDay)
                    let count = allEvents.filter { $0.isStudy && $0.start.isSameDay(as: d) }.count
                    Button { withAnimation(.snappy) { planDay = d } } label: {
                        VStack(spacing: 3) {
                            Text(Fmt.shortWeekday.string(from: d).prefix(1)).font(.caption2.weight(.semibold))
                            Text("\(Calendar.current.component(.day, from: d))").font(.system(.subheadline, design: .rounded).weight(.semibold))
                            Circle().fill(count > 0 ? (sel ? .white : Tint.focus) : .clear).frame(width: 5, height: 5)
                        }
                        .foregroundStyle(sel ? .white : .primary)
                        .frame(maxWidth: .infinity).frame(height: 56)
                        .background(sel ? Tint.focus : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            if sessions.isEmpty {
                Text("No study planned \(Fmt.relativeDay(planDay).lowercased()).").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(sessions) { e in
                HStack {
                    Button { editingEvent = e } label: { EventRow(event: e) }.buttonStyle(.plain)
                    if e.start.isSameDay(as: Date()) && e.end > Date() {
                        Button { StudyTimer.shared.start(subject: e.subject ?? e.title); router.showStudyTimer = true } label: {
                            Image(systemName: "play.circle.fill").font(.title)
                        }
                        .tint(Tint.focus)
                    }
                }
            }
        }
    }

    // MARK: Study chart

    @ViewBuilder
    private var studyChartCard: some View {
        let days = (0..<14).reversed().map { Date().startOfDay.adding(days: -$0) }
        let data: [(date: Date, subject: String, minutes: Int)] = days.flatMap { d in
            Dictionary(grouping: studyLogs.filter { $0.start.isSameDay(as: d) }, by: \.subject).map { (date: d, subject: $0.key, minutes: $0.value.reduce(0) { $0 + $1.minutes }) }
        }
        if !data.isEmpty {
            TintCard {
                CardHeader(title: "Last 2 Weeks", icon: "chart.bar.fill", tint: Tint.focus)
                Chart {
                    ForEach(Array(data.enumerated()), id: \.offset) { pair in
                        BarMark(x: .value("Day", pair.element.date, unit: .day), y: .value("Minutes", pair.element.minutes))
                            .foregroundStyle(by: .value("Subject", SubjectStyle.short(pair.element.subject)))
                            .cornerRadius(3)
                    }
                }
                .chartForegroundStyleScale(domain: Prefs.subjectList.map(SubjectStyle.short), range: Prefs.subjectList.map { Color(hex: SubjectStyle.colorHex($0)) })
                .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { if let m = v.as(Int.self) { Text("\(m / 60)h") } } } }
                .chartLegend(position: .bottom, spacing: 8)
                .frame(height: 180)
            }
        }
    }
}

// MARK: - Subject detail

struct SubjectDetailView: View {
    let subject: String
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var allTasks: [TaskItem]
    @Query(sort: \PlanEvent.start) private var allEvents: [PlanEvent]
    @Query(sort: \StudyLog.start, order: .reverse) private var logs: [StudyLog]
    @State private var router = AppRouter.shared
    @State private var editingTask: TaskItem?
    @State private var addTask = false
    @State private var addStudy = false

    var body: some View {
        let c = Color(hex: SubjectStyle.colorHex(subject))
        let tasks = allTasks.filter { $0.subject == subject }
        let open = tasks.filter { !$0.isDone }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let done = tasks.filter(\.isDone)
        let mine = logs.filter { $0.subject == subject }
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let weekMin = mine.filter { $0.start >= weekStart }.reduce(0) { $0 + $1.minutes }
        let totalMin = mine.reduce(0) { $0 + $1.minutes }
        let upcoming = allEvents.filter { $0.isStudy && $0.subject == subject && $0.end > Date() }
        let weeks = (0..<6).reversed().map { i -> (week: Date, minutes: Int) in
            let ws = weekStart.adding(days: -7 * i)
            return (ws, mine.filter { $0.start >= ws && $0.start < ws.adding(days: 7) }.reduce(0) { $0 + $1.minutes })
        }
        ScrollView {
            VStack(spacing: 16) {
                TintCard(tint: c) {
                    HStack(spacing: 14) {
                        Image(systemName: SubjectStyle.icon(subject)).font(.title2).foregroundStyle(c)
                            .frame(width: 52, height: 52).background(c.opacity(0.15), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(subject).font(.title2.weight(.bold))
                            Text("\(open.count) open · \(done.count) done").foregroundStyle(.secondary)
                        }
                    }
                    HStack(spacing: 0) {
                        stat(Fmt.duration(seconds: Double(weekMin * 60)), "This week")
                        stat(Fmt.duration(seconds: Double(totalMin * 60)), "All time")
                        stat("\(mine.count)", "Sessions")
                    }
                    Button { StudyTimer.shared.start(subject: subject); router.showStudyTimer = true } label: {
                        Label("Focus on \(SubjectStyle.short(subject))", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(c)
                }
                TintCard {
                    HStack {
                        CardHeader(title: "To-Do", icon: "checklist", tint: c)
                        Button { addTask = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.tint(c)
                    }
                    if open.isEmpty { Text("Nothing open").font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(open) { t in
                        TaskRow(task: t, showSubject: false) { editingTask = t }
                            .contextMenu { Button("Delete", systemImage: "trash", role: .destructive) { context.delete(t); try? context.save() } }
                    }
                    if !done.isEmpty {
                        Text("\(done.count) completed").font(.caption).foregroundStyle(.secondary)
                    }
                }
                TintCard {
                    HStack {
                        CardHeader(title: "Planned Sessions", icon: "calendar", tint: c)
                        Button { addStudy = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.tint(c)
                    }
                    if upcoming.isEmpty { Text("None planned").font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(upcoming.prefix(5)) { e in
                        HStack {
                            Text(Fmt.relativeDay(e.start)).font(.subheadline.weight(.medium)).frame(width: 80, alignment: .leading)
                            EventRow(event: e)
                        }
                    }
                }
                TintCard {
                    CardHeader(title: "Weekly Study Time", icon: "chart.bar.fill", tint: c)
                    Chart(weeks, id: \.week) { w in
                        BarMark(x: .value("Week", w.week, unit: .weekOfYear), y: .value("Minutes", w.minutes))
                            .foregroundStyle(c.gradient).cornerRadius(5)
                    }
                    .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { if let m = v.as(Int.self) { Text("\(m / 60)h") } } } }
                    .frame(height: 150)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(SubjectStyle.short(subject))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $addTask) { TaskEditorSheet(defaultSubject: subject, forceSchool: true) }
        .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
        .sheet(isPresented: $addStudy) { StudyPlanSheet(subject: subject) }
    }

    private func stat(_ v: String, _ t: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.headline, design: .rounded))
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Small wrapper so a subject page can plan a session already set to that subject.
struct StudyPlanSheet: View {
    let subject: String
    var body: some View { EventEditorSheet(studyOnly: true, presetSubject: subject) }
}

// MARK: - SAT

struct SATView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SATScore.date) private var scores: [SATScore]
    @Query(sort: \StudyLog.start, order: .reverse) private var logs: [StudyLog]
    @State private var router = AppRouter.shared
    @State private var adding = false
    @State private var hasDate = false
    @State private var testDate = Date().adding(days: 60)
    @AppStorage(Prefs.satTarget) private var target = 1450

    var body: some View {
        let c = Color(hex: SubjectStyle.colorHex("SAT"))
        let best = scores.map(\.total).max()
        let satMin = logs.filter { $0.subject == "SAT" }.reduce(0) { $0 + $1.minutes }
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(scores.last.map { "\($0.total)" } ?? "–").font(.system(size: 46, weight: .bold, design: .rounded))
                        Text("latest").foregroundStyle(.secondary)
                        Spacer()
                        if hasDate {
                            let days = max(0, Calendar.current.dateComponents([.day], from: Date().startOfDay, to: testDate.startOfDay).day ?? 0)
                            VStack(alignment: .trailing) {
                                Text("\(days)").font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(c)
                                Text("days to test").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let last = scores.last {
                        HStack(spacing: 18) {
                            Label("Math \(last.math)", systemImage: "function")
                            Label("R&W \(last.readingWriting)", systemImage: "text.book.closed")
                        }
                        .font(.subheadline).foregroundStyle(.secondary)
                        Gauge(value: Double(min(last.total, target)), in: 400...Double(max(target, 401))) { EmptyView() }
                            .gaugeStyle(.accessoryLinearCapacity).tint(c)
                        Text(last.total >= target ? "Target reached" : "\(target - last.total) points to your target of \(target)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
                Button { StudyTimer.shared.start(subject: "SAT"); router.showStudyTimer = true } label: { Label("Start SAT Practice", systemImage: "timer") }
            }
            if scores.count >= 2 {
                Section("Progress") {
                    Chart {
                        ForEach(scores) { s in
                            LineMark(x: .value("Date", s.date), y: .value("Score", s.total), series: .value("Part", "Total")).foregroundStyle(c)
                            PointMark(x: .value("Date", s.date), y: .value("Score", s.total)).foregroundStyle(c)
                        }
                        RuleMark(y: .value("Target", target)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .annotation(position: .top, alignment: .leading) { Text("Target").font(.caption2).foregroundStyle(.secondary) }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 180)
                    .padding(.vertical, 6)
                    Chart {
                        ForEach(scores) { s in
                            LineMark(x: .value("Date", s.date), y: .value("Score", s.math), series: .value("Part", "Math")).foregroundStyle(by: .value("Part", "Math"))
                            LineMark(x: .value("Date", s.date), y: .value("Score", s.readingWriting), series: .value("Part", "R&W")).foregroundStyle(by: .value("Part", "R&W"))
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 140)
                    .padding(.vertical, 6)
                }
            }
            Section {
                LabeledContent("Best", value: best.map(String.init) ?? "–")
                LabeledContent("Practice tests", value: "\(scores.count)")
                LabeledContent("Time studied", value: Fmt.duration(seconds: Double(satMin * 60)))
                Stepper(value: $target, in: 800...1600, step: 10) { LabeledContent("Target score", value: "\(target)") }
                Toggle("Test date", isOn: $hasDate)
                if hasDate { DatePicker("Date", selection: $testDate, displayedComponents: .date) }
            }
            Section("Practice Tests") {
                ForEach(scores.reversed()) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(s.total)").font(.headline)
                            Text("Math \(s.math) · R&W \(s.readingWriting)\(s.note.isEmpty ? "" : " · \(s.note)")").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Fmt.dayMonth.string(from: s.date)).foregroundStyle(.secondary)
                    }
                    .swipeActions { Button(role: .destructive) { context.delete(s); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                }
                Button { adding = true } label: { Label("Log Practice Test", systemImage: "plus.circle.fill") }
            }
        }
        .navigationTitle("SAT")
        .onAppear {
            let d = UserDefaults.standard.double(forKey: Prefs.satDate)
            hasDate = d > 0
            if d > 0 { testDate = Date(timeIntervalSince1970: d) }
        }
        .onChange(of: hasDate) { _, v in UserDefaults.standard.set(v ? testDate.timeIntervalSince1970 : 0, forKey: Prefs.satDate) }
        .onChange(of: testDate) { _, v in if hasDate { UserDefaults.standard.set(v.timeIntervalSince1970, forKey: Prefs.satDate) } }
        .sheet(isPresented: $adding) { SATScoreSheet().presentationDetents([.medium]) }
    }
}

struct SATScoreSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var math = 650
    @State private var rw = 650
    @State private var date = Date()
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Stepper(value: $math, in: 200...800, step: 10) { LabeledContent("Math", value: "\(math)") }
                Stepper(value: $rw, in: 200...800, step: 10) { LabeledContent("Reading & Writing", value: "\(rw)") }
                LabeledContent("Total", value: "\(math + rw)")
                DatePicker("Date", selection: $date, displayedComponents: .date)
                TextField("Note (e.g. Bluebook test 3)", text: $note)
            }
            .navigationTitle("Practice Test")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { context.insert(SATScore(date: date, math: math, readingWriting: rw, note: note)); try? context.save(); dismiss() }.fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Lists

struct AllSchoolTasksView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @State private var editing: TaskItem?
    var body: some View {
        let open = tasks.filter { $0.isSchool && !$0.isDone }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        List {
            ForEach(open) { t in
                TaskRow(task: t) { editing = t }
                    .swipeActions { Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
            }
        }
        .navigationTitle("School To-Dos")
        .sheet(item: $editing) { TaskEditorSheet(existing: $0) }
    }
}

struct CompletedSchoolView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    var body: some View {
        let done = tasks.filter { $0.isSchool && $0.isDone }.sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
        List {
            if done.isEmpty { Text("Nothing completed yet").foregroundStyle(.secondary) }
            ForEach(done) { t in
                TaskRow(task: t)
                    .swipeActions { Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
            }
        }
        .navigationTitle("Completed")
    }
}
