import SwiftUI
import SwiftData
import Charts

/// School: a to-do list + its own study calendar. Kept simple on purpose.
struct SchoolView: View {
    enum Mode: String, CaseIterable { case todo = "To-do", calendar = "Study calendar" }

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

    private var tasks: [TaskItem] {
        allTasks.filter { $0.isSchool && (subjectFilter == nil || $0.subject == subjectFilter) }
    }
    private var studyEvents: [PlanEvent] {
        allEvents.filter { $0.isStudy && (subjectFilter == nil || $0.subject == subjectFilter) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("", selection: $mode.animation(.snappy)) {
                        ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    subjectBar

                    if mode == .todo { todoContent } else { calendarContent }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("School")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { router.showStudyTimer = true } label: { Label("Study timer", systemImage: "timer") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if mode == .todo { addTask = true } else { addStudy = true }
                    } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                }
            }
            .sheet(isPresented: $addTask) { TaskEditorSheet(defaultSubject: subjectFilter, forceSchool: true) }
            .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
            .sheet(isPresented: $addStudy) { EventEditorSheet(defaultDate: selected, studyOnly: true) }
            .sheet(item: $editingEvent) { EventEditorSheet(existing: $0, studyOnly: true) }
        }
    }

    // MARK: Subject filter

    private var subjectBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", nil, color: .primary)
                ForEach(Prefs.subjectList, id: \.self) { s in
                    chip(SubjectStyle.short(s), s, color: Color(hex: SubjectStyle.colorHex(s)))
                }
            }
        }
        .scrollClipDisabled()
    }

    private func chip(_ title: String, _ value: String?, color: Color) -> some View {
        let on = subjectFilter == value
        let count = allTasks.filter { !$0.isDone && $0.isSchool && (value == nil || $0.subject == value) }.count
        return Button {
            withAnimation(.snappy) { subjectFilter = value }
        } label: {
            HStack(spacing: 5) {
                Text(title)
                if count > 0 { Text("\(count)").font(.caption2.bold()).opacity(0.7) }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12).padding(.vertical, 7)
            .foregroundStyle(on ? (value == nil ? Color(.systemBackground) : .white) : color)
            .background(on ? color : color.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: To-do

    private var todoContent: some View {
        let open = tasks.filter { !$0.isDone }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let done = tasks.filter(\.isDone).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
        let overdue = open.filter(\.isOverdue)
        let thisWeek = open.filter { !$0.isOverdue && ($0.due ?? .distantFuture) <= Date().adding(days: 7).endOfDay }
        let later = open.filter { !$0.isOverdue && ($0.due ?? .distantFuture) > Date().adding(days: 7).endOfDay }

        return VStack(spacing: 14) {
            weekStudyCard
            if open.isEmpty {
                Card { EmptyStateView(systemImage: "graduationcap", title: "Nothing due", message: "Add homework, IA drafts or anything school-related with +.") }
            }
            group("Overdue", overdue, tint: Theme.bad)
            group("This week", thisWeek, tint: nil)
            group("Later", later, tint: nil)
            if !done.isEmpty {
                Button { withAnimation(.snappy) { showDone.toggle() } } label: {
                    HStack {
                        Text(showDone ? "Hide completed" : "Show completed (\(done.count))")
                        Image(systemName: showDone ? "chevron.up" : "chevron.down")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                }
                if showDone { group("Done", Array(done.prefix(30)), tint: Theme.good) }
            }
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ items: [TaskItem], tint: Color?) -> some View {
        if !items.isEmpty {
            Card {
                HStack {
                    Text(title).font(.headline).foregroundStyle(tint ?? .primary)
                    Spacer()
                    Text("\(items.count)").font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(items) { t in
                    TaskRow(task: t, showSubject: subjectFilter == nil) { editingTask = t }
                        .swipeActions { Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    if t.id != items.last?.id { Divider().padding(.leading, 36) }
                }
            }
        }
    }

    // MARK: Study this week

    private var weekStudyCard: some View {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date().adding(days: -6)
        let logs = studyLogs.filter { $0.start >= weekStart && (subjectFilter == nil || $0.subject == subjectFilter) }
        let total = logs.reduce(0) { $0 + $1.minutes }
        var bySubject: [String: Int] = [:]
        for l in logs { bySubject[l.subject, default: 0] += l.minutes }
        let rows = bySubject.sorted { $0.value > $1.value }
        return Card {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Studied this week").font(.caption).foregroundStyle(.secondary)
                    Text(Fmt.duration(seconds: Double(total * 60))).font(.title2.bold())
                }
                Spacer()
                Button { router.showStudyTimer = true } label: {
                    Label("Focus", systemImage: "play.fill").font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: "8C78FA"))
            }
            if !rows.isEmpty {
                Chart(rows, id: \.key) { row in
                    BarMark(x: .value("Minutes", row.value), y: .value("Subject", SubjectStyle.short(row.key)))
                        .foregroundStyle(Color(hex: SubjectStyle.colorHex(row.key)))
                        .cornerRadius(4)
                        .annotation(position: .trailing) {
                            Text(Fmt.duration(seconds: Double(row.value * 60))).font(.caption2).foregroundStyle(.secondary)
                        }
                }
                .chartXAxis(.hidden)
                .frame(height: CGFloat(max(1, rows.count)) * 28)
            }
        }
    }

    // MARK: Study calendar

    private var calendarContent: some View {
        let dayEvents = studyEvents.filter { $0.start.isSameDay(as: selected) }
        let dayTasks = tasks.filter { $0.due?.isSameDay(as: selected) ?? false }
        return VStack(spacing: 14) {
            Card {
                MonthGrid(month: $month, selected: $selected) { day in
                    var c: [Color] = []
                    let subjects = Set(studyEvents.filter { $0.start.isSameDay(as: day) }.compactMap(\.subject))
                    c += subjects.prefix(2).map { Color(hex: SubjectStyle.colorHex($0)) }
                    if tasks.contains(where: { !$0.isDone && ($0.due?.isSameDay(as: day) ?? false) }) { c.append(Theme.accent) }
                    return c
                }
            }
            Card {
                SectionTitle(title: Fmt.relativeDay(selected), systemImage: "book", trailing: AnyView(
                    Button { addStudy = true } label: { Label("Plan", systemImage: "plus").font(.subheadline.weight(.semibold)) }
                ))
                if dayEvents.isEmpty && dayTasks.isEmpty {
                    Text("No study planned. Tap Plan to add a session.").font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(dayEvents) { e in
                    HStack {
                        Button { editingEvent = e } label: { EventRow(event: e) }.buttonStyle(.plain)
                        if e.start.isSameDay(as: Date()) && e.end > Date() {
                            Button {
                                StudyTimer.shared.start(subject: e.subject ?? e.title)
                                router.showStudyTimer = true
                            } label: { Image(systemName: "play.circle.fill").font(.title2) }
                            .tint(Color(hex: SubjectStyle.colorHex(e.subject)))
                        }
                    }
                    Divider()
                }
                ForEach(dayTasks) { t in
                    TaskRow(task: t) { editingTask = t }
                }
            }
        }
    }
}
