import SwiftUI
import SwiftData
import Charts

/// School: a to-do list + its own study calendar.
struct SchoolView: View {
    enum Mode: String, CaseIterable { case todo = "To-Do", calendar = "Study Calendar" }

    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var allTasks: [TaskItem]
    @Query(sort: \PlanEvent.start) private var allEvents: [PlanEvent]
    @Query(sort: \StudyLog.start, order: .reverse) private var studyLogs: [StudyLog]
    @State private var mode: Mode = .todo
    @State private var subjectFilter: String? = nil
    @State private var showDone = false
    @State private var editingTask: TaskItem?
    @State private var addTask = false
    @State private var addStudy = false
    @State private var editingEvent: PlanEvent?
    @State private var month = Date().startOfMonth
    @State private var selected = Date()
    @State private var router = AppRouter.shared

    private var tasks: [TaskItem] { allTasks.filter { $0.isSchool && (subjectFilter == nil || $0.subject == subjectFilter) } }
    private var studyEvents: [PlanEvent] { allEvents.filter { $0.isStudy && (subjectFilter == nil || $0.subject == subjectFilter) } }

    var body: some View {
        NavigationStack {
            List {
                Picker("View", selection: $mode.animation(.snappy)) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if mode == .todo { todoSections } else { calendarSections }
            }
            .listSectionSpacing(.compact)
            .navigationTitle(subjectFilter.map(SubjectStyle.short) ?? "School")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { filterMenu }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { if mode == .todo { addTask = true } else { addStudy = true } } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $addTask) { TaskEditorSheet(defaultSubject: subjectFilter, forceSchool: true) }
            .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
            .sheet(isPresented: $addStudy) { EventEditorSheet(defaultDate: selected, studyOnly: true) }
            .sheet(item: $editingEvent) { EventEditorSheet(existing: $0, studyOnly: true) }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Subject", selection: $subjectFilter.animation(.snappy)) {
                Text("All Subjects").tag(String?.none)
                ForEach(Prefs.subjectList, id: \.self) { s in
                    Label(s, systemImage: SubjectStyle.icon(s)).tag(String?.some(s))
                }
            }
        } label: {
            Image(systemName: subjectFilter == nil ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
        }
    }

    // MARK: To-do

    @ViewBuilder
    private var todoSections: some View {
        let open = tasks.filter { !$0.isDone }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let done = tasks.filter(\.isDone).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
        let overdue = open.filter(\.isOverdue)
        let thisWeek = open.filter { !$0.isOverdue && ($0.due ?? .distantFuture) <= Date().adding(days: 7).endOfDay }
        let later = open.filter { !$0.isOverdue && ($0.due ?? .distantFuture) > Date().adding(days: 7).endOfDay }

        studySection

        if open.isEmpty {
            Section {
                ContentUnavailableView {
                    Label("Nothing Due", systemImage: "graduationcap")
                } description: {
                    Text("Homework, IA drafts and anything else for school.")
                } actions: {
                    Button("New To-Do") { addTask = true }.buttonStyle(.borderedProminent)
                }
            }
        }
        taskSection("Overdue", overdue, color: .red)
        taskSection("This Week", thisWeek, color: nil)
        taskSection("Later", later, color: nil)
        if !done.isEmpty {
            Section(isExpanded: $showDone) {
                ForEach(done.prefix(30)) { t in row(t) }
            } header: {
                Text("Completed (\(done.count))")
            }
        }
    }

    @ViewBuilder
    private func taskSection(_ title: String, _ items: [TaskItem], color: Color?) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { t in row(t) }
            } header: {
                Text(title).foregroundStyle(color ?? .secondary)
            }
        }
    }

    private func row(_ t: TaskItem) -> some View {
        TaskRow(task: t, showSubject: subjectFilter == nil) { editingTask = t }
            .swipeActions(edge: .leading) {
                Button { withAnimation { t.isDone.toggle(); t.doneAt = t.isDone ? Date() : nil }; try? context.save() } label: {
                    Label(t.isDone ? "Undo" : "Done", systemImage: t.isDone ? "arrow.uturn.backward" : "checkmark")
                }
                .tint(.green)
            }
            .swipeActions {
                Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") }
            }
    }

    // MARK: Study this week

    private var studySection: some View {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date().adding(days: -6)
        let logs = studyLogs.filter { $0.start >= weekStart && (subjectFilter == nil || $0.subject == subjectFilter) }
        let total = logs.reduce(0) { $0 + $1.minutes }
        var bySubject: [String: Int] = [:]
        for l in logs { bySubject[l.subject, default: 0] += l.minutes }
        let rows = bySubject.sorted { $0.value > $1.value }
        return Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Studied this week").font(.subheadline).foregroundStyle(.secondary)
                    Text(Fmt.duration(seconds: Double(total * 60)))
                        .font(.system(.title, design: .rounded).weight(.semibold))
                        .contentTransition(.numericText())
                }
                Spacer()
                Button { router.showStudyTimer = true } label: {
                    Label("Focus", systemImage: "timer").font(.body.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(.purple)
            }
            if !rows.isEmpty {
                Chart(rows, id: \.key) { row in
                    BarMark(x: .value("Minutes", row.value), y: .value("Subject", SubjectStyle.short(row.key)))
                        .foregroundStyle(Color(hex: SubjectStyle.colorHex(row.key)).gradient)
                        .cornerRadius(5)
                        .annotation(position: .trailing) {
                            Text(Fmt.duration(seconds: Double(row.value * 60))).font(.caption2).foregroundStyle(.secondary)
                        }
                }
                .chartXAxis(.hidden)
                .chartYAxis { AxisMarks { _ in AxisValueLabel() } }
                .frame(height: CGFloat(max(1, rows.count)) * 30)
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: Study calendar

    @ViewBuilder
    private var calendarSections: some View {
        let dayEvents = studyEvents.filter { $0.start.isSameDay(as: selected) }
        let dayTasks = tasks.filter { $0.due?.isSameDay(as: selected) ?? false }
        Section {
            MonthGrid(month: $month, selected: $selected) { day in
                var c: [Color] = []
                let subjects = Set(studyEvents.filter { $0.start.isSameDay(as: day) }.compactMap(\.subject))
                c += subjects.sorted().prefix(2).map { Color(hex: SubjectStyle.colorHex($0)) }
                if tasks.contains(where: { !$0.isDone && ($0.due?.isSameDay(as: day) ?? false) }) { c.append(.orange) }
                return c
            }
            .padding(.vertical, 6)
        }
        Section {
            ForEach(dayEvents) { e in
                HStack {
                    Button { editingEvent = e } label: { EventRow(event: e) }.buttonStyle(.plain)
                    if e.start.isSameDay(as: Date()) && e.end > Date() {
                        Button {
                            StudyTimer.shared.start(subject: e.subject ?? e.title)
                            router.showStudyTimer = true
                        } label: { Image(systemName: "play.circle.fill").font(.title) }
                        .buttonStyle(.borderless)
                        .tint(Color(hex: SubjectStyle.colorHex(e.subject)))
                    }
                }
                .swipeActions { Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
            }
            ForEach(dayTasks) { t in row(t) }
            Button { addStudy = true } label: { Label("Plan Study Session", systemImage: "plus.circle.fill") }
        } header: {
            Text(selected.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        }
    }
}
