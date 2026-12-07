import SwiftUI
import SwiftData

/// Everything in one calendar: tasks, school deadlines, study sessions, events and gym days.
struct CalendarTabView: View {
    @Environment(\.modelContext) private var context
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
        let dayEvents = events.filter { $0.start.isSameDay(as: selected) }
        let dayTasks = tasks.filter { $0.due?.isSameDay(as: selected) ?? false }
            .sorted { ($0.isDone ? 1 : 0, $0.due ?? .distantFuture) < ($1.isDone ? 1 : 0, $1.due ?? .distantFuture) }
        let gym = gymDay(selected)

        NavigationStack {
            List {
                Section {
                    MonthGrid(month: $month, selected: $selected) { day in dots(for: day) }
                        .padding(.vertical, 6)
                } footer: {
                    HStack(spacing: 14) {
                        legend("Events", .blue)
                        legend("Study", .purple)
                        legend("Due", .orange)
                        legend("Gym", .green)
                    }
                }

                Section {
                    if let gym {
                        HStack(spacing: 12) {
                            IconTile(systemName: "dumbbell.fill", color: .green, size: 28)
                            Text("\(gym) day")
                            Spacer()
                            if sessions.contains(where: { $0.start.isSameDay(as: selected) && $0.isFinished }) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            }
                        }
                    }
                    ForEach(dayEvents) { e in
                        Button { editingEvent = e } label: { EventRow(event: e) }
                            .buttonStyle(.plain)
                            .swipeActions { Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    }
                    ForEach(dayTasks) { t in
                        TaskRow(task: t) { editingTask = t }
                            .swipeActions { Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    }
                    if gym == nil && dayEvents.isEmpty && dayTasks.isEmpty {
                        Text("Nothing planned").foregroundStyle(.secondary)
                    }
                } header: {
                    Text(selected.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                }
            }
            .navigationTitle("Calendar")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Today") { withAnimation(.snappy) { selected = Date(); month = Date().startOfMonth } }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { addEvent = true } label: { Label("Event or Study Session", systemImage: "calendar.badge.plus") }
                        Button { addTask = true } label: { Label("To-Do", systemImage: "checklist") }
                    } label: { Image(systemName: "plus") }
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
        if events.contains(where: { $0.start.isSameDay(as: day) && !$0.isStudy }) { c.append(.blue) }
        if events.contains(where: { $0.start.isSameDay(as: day) && $0.isStudy }) { c.append(.purple) }
        if tasks.contains(where: { !$0.isDone && ($0.due?.isSameDay(as: day) ?? false) }) { c.append(.orange) }
        if gymDay(day) != nil { c.append(.green) }
        return c
    }

    private func gymDay(_ day: Date) -> String? {
        if let s = sessions.first(where: { $0.start.isSameDay(as: day) && $0.isFinished }) { return s.dayName }
        guard day.startOfDay >= Date().startOfDay else { return nil }
        return splitDays.first { $0.weekdays.contains(day.weekday) }?.name
    }

    private func legend(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 6, height: 6); Text(t) }
    }
}
