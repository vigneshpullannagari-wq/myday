import SwiftUI
import SwiftData

/// Everything in one calendar: tasks, school deadlines, study sessions, events and gym days.
struct CalendarTabView: View {
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @Query(sort: \PlanEvent.start) private var events: [PlanEvent]
    @Query(sort: \SplitDay.order) private var splitDays: [SplitDay]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var month = Date().startOfMonth
    @State private var selected = Date()
    @State private var editingTask: TaskItem?
    @State private var editingEvent: PlanEvent?
    @State private var addEvent = false
    @State private var addTask = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Card {
                        MonthGrid(month: $month, selected: $selected) { day in dots(for: day) }
                    }
                    legend
                    dayAgenda
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Calendar")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Today") {
                        withAnimation(.snappy) { selected = Date(); month = Date().startOfMonth }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { addEvent = true } label: { Label("Event or study session", systemImage: "calendar.badge.plus") }
                        Button { addTask = true } label: { Label("Task", systemImage: "checklist") }
                    } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                }
            }
            .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
            .sheet(item: $editingEvent) { EventEditorSheet(existing: $0) }
            .sheet(isPresented: $addEvent) { EventEditorSheet(defaultDate: selected) }
            .sheet(isPresented: $addTask) { TaskEditorSheet(defaultDue: selected.startOfDay.addingTimeInterval(12 * 3600)) }
        }
    }

    private func dots(for day: Date) -> [Color] {
        var c: [Color] = []
        if events.contains(where: { $0.start.isSameDay(as: day) && !$0.isStudy }) { c.append(Theme.strain) }
        if events.contains(where: { $0.start.isSameDay(as: day) && $0.isStudy }) { c.append(Color(hex: "8C78FA")) }
        if tasks.contains(where: { !$0.isDone && ($0.due?.isSameDay(as: day) ?? false) }) { c.append(Theme.accent) }
        if gymDay(day) != nil { c.append(Theme.good) }
        return c
    }

    private func gymDay(_ day: Date) -> String? {
        if let s = sessions.first(where: { $0.start.isSameDay(as: day) && $0.isFinished }) { return s.dayName }
        guard day.startOfDay >= Date().startOfDay else { return nil }
        return splitDays.first { $0.weekdays.contains(day.weekday) }?.name
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem("Events", Theme.strain)
            legendItem("Study", Color(hex: "8C78FA"))
            legendItem("Due", Theme.accent)
            legendItem("Gym", Theme.good)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    private func legendItem(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t) }
    }

    private var dayAgenda: some View {
        let dayEvents = events.filter { $0.start.isSameDay(as: selected) }
        let dayTasks = tasks.filter { $0.due?.isSameDay(as: selected) ?? false }
            .sorted { ($0.isDone ? 1 : 0, $0.due ?? .distantFuture) < ($1.isDone ? 1 : 0, $1.due ?? .distantFuture) }
        let gym = gymDay(selected)
        return VStack(spacing: 14) {
            HStack {
                Text(Fmt.relativeDay(selected) == Fmt.dayMonth.string(from: selected) ? Fmt.weekdayDayMonth.string(from: selected) : "\(Fmt.relativeDay(selected)) · \(Fmt.dayMonth.string(from: selected))")
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal, 4)

            if dayEvents.isEmpty && dayTasks.isEmpty && gym == nil {
                Card { EmptyStateView(systemImage: "calendar", title: "Free day", message: "Tap + to add an event, study session or task.") }
            }
            if let gym {
                Card {
                    HStack(spacing: 12) {
                        Image(systemName: "dumbbell.fill").foregroundStyle(Theme.good)
                        Text("\(gym) day").font(.subheadline.weight(.semibold))
                        Spacer()
                        if sessions.contains(where: { $0.start.isSameDay(as: selected) && $0.isFinished }) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good)
                        }
                    }
                }
            }
            if !dayEvents.isEmpty {
                Card {
                    SectionTitle(title: "Schedule", systemImage: "clock")
                    ForEach(dayEvents) { e in
                        Button { editingEvent = e } label: { EventRow(event: e) }.buttonStyle(.plain)
                        if e.id != dayEvents.last?.id { Divider() }
                    }
                }
            }
            if !dayTasks.isEmpty {
                Card {
                    SectionTitle(title: "Due", systemImage: "checklist")
                    ForEach(dayTasks) { t in
                        TaskRow(task: t) { editingTask = t }
                        if t.id != dayTasks.last?.id { Divider().padding(.leading, 36) }
                    }
                }
            }
        }
    }
}
