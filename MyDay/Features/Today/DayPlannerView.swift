import SwiftUI
import SwiftData

/// One day's plan: timed items on a timeline, untimed items under "Anytime".
struct DayPlanList: View {
    @Environment(\.modelContext) private var context
    let day: Date
    let tasks: [TaskItem]
    let events: [PlanEvent]
    var compact = false
    var onEditTask: (TaskItem) -> Void
    var onEditEvent: (PlanEvent) -> Void
    var onAdd: (() -> Void)? = nil

    enum Entry: Identifiable {
        case task(TaskItem), event(PlanEvent)
        var id: String { switch self { case .task(let t): "t\(t.id)"; case .event(let e): "e\(e.id)" } }
        var start: Date { switch self { case .task(let t): t.due ?? .distantFuture; case .event(let e): e.start } }
    }

    private var timed: [Entry] {
        let ts = tasks.filter { $0.hasTime && ($0.due?.isSameDay(as: day) ?? false) }.map(Entry.task)
        let es = events.filter { $0.start.isSameDay(as: day) }.map(Entry.event)
        return (ts + es).sorted { $0.start < $1.start }
    }
    private var anytime: [TaskItem] {
        let isToday = day.isSameDay(as: Date())
        return tasks.filter { t in
            if t.hasTime { return false }
            if let d = t.due { return d.isSameDay(as: day) }
            return isToday && !t.isSchool && (!t.isDone || (t.doneAt?.isSameDay(as: Date()) ?? false))
        }
            .sorted { ($0.isDone ? 1 : 0, $0.isHigh ? 0 : 1, $0.createdAt) < ($1.isDone ? 1 : 0, $1.isHigh ? 0 : 1, $1.createdAt) }
    }
    private var carried: [TaskItem] {
        guard day.isSameDay(as: Date()) else { return [] }
        return tasks.filter { !$0.isDone && ($0.due.map { $0.startOfDay < day.startOfDay } ?? false) }
            .sorted { ($0.due ?? .distantPast) < ($1.due ?? .distantPast) }
    }

    var body: some View {
        if !carried.isEmpty {
            Section {
                ForEach(carried) { t in taskRow(t, showTime: false) }
                Button {
                    withAnimation { carried.forEach { move($0, to: day) } }
                } label: { Label("Move All to Today", systemImage: "arrow.down.to.line") }
            } header: { Text("Carried Over").foregroundStyle(.red) }
        }
        Section {
            if timed.isEmpty && anytime.isEmpty {
                Text("Nothing planned yet").foregroundStyle(.secondary)
            }
            ForEach(timed) { entry in
                switch entry {
                case .task(let t): taskRow(t, showTime: true)
                case .event(let e): eventRow(e)
                }
            }
            if !anytime.isEmpty && !timed.isEmpty {
                Text("ANYTIME").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    .listRowSeparator(.hidden, edges: .bottom)
            }
            ForEach(anytime) { t in taskRow(t, showTime: false) }
            if let onAdd {
                Button { onAdd() } label: { Label("Add to Plan", systemImage: "plus.circle.fill") }
            }
        } header: {
            Text(compact ? "Your Day" : day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        }
    }

    private func taskRow(_ t: TaskItem, showTime: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if showTime, let d = t.due {
                timeLabel(d, end: t.endDue)
            }
            TaskRow(task: t, showSubject: true, showDue: !(t.due?.isSameDay(as: day) ?? false)) { onEditTask(t) }
        }
        .swipeActions(edge: .leading) {
            Button { withAnimation { t.isDone.toggle(); t.doneAt = t.isDone ? Date() : nil }; try? context.save() } label: {
                Label(t.isDone ? "Undo" : "Done", systemImage: t.isDone ? "arrow.uturn.backward" : "checkmark")
            }.tint(.green)
        }
        .swipeActions {
            Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") }
            Button { move(t, to: (t.due ?? day).adding(days: 1)) } label: { Label("Tomorrow", systemImage: "arrow.forward") }.tint(.orange)
        }
    }

    private func eventRow(_ e: PlanEvent) -> some View {
        HStack(alignment: .top, spacing: 12) {
            timeLabel(e.start, end: e.end)
            Button { onEditEvent(e) } label: {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 2).fill(e.isStudy ? Color(hex: SubjectStyle.colorHex(e.subject)) : .blue).frame(width: 4)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.isStudy ? "\(SubjectStyle.short(e.subject ?? e.title)) study" + (e.title != e.subject ? " · \(e.title)" : "") : e.title)
                            .foregroundStyle(.primary).lineLimit(1)
                        Text("\(e.minutes) min").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
        }
        .opacity(e.end < Date() ? 0.5 : 1)
        .swipeActions { Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
    }

    private func timeLabel(_ d: Date, end: Date?) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(d.formatted(.dateTime.hour().minute())).font(.subheadline.weight(.semibold)).monospacedDigit()
            if let end { Text(end.formatted(.dateTime.hour().minute())).font(.caption).foregroundStyle(.secondary).monospacedDigit() }
        }
        .frame(width: 62, alignment: .trailing)
        .padding(.top, 2)
    }

    private func move(_ t: TaskItem, to newDay: Date) {
        let cal = Calendar.current
        if let d = t.due, t.hasTime {
            let c = cal.dateComponents([.hour, .minute], from: d)
            t.due = cal.date(bySettingHour: c.hour ?? 12, minute: c.minute ?? 0, second: 0, of: newDay)
            if let e = t.endDue { let ec = cal.dateComponents([.hour, .minute], from: e); t.endDue = cal.date(bySettingHour: ec.hour ?? 13, minute: ec.minute ?? 0, second: 0, of: newDay) }
        } else {
            t.due = newDay.startOfDay.addingTimeInterval(12 * 3600)
        }
        try? context.save()
    }
}

/// Full planner with a week strip to plan any day.
struct DayPlannerView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @Query(sort: \PlanEvent.start) private var events: [PlanEvent]
    @State var day: Date = Date()
    @State private var editingTask: TaskItem?
    @State private var editingEvent: PlanEvent?
    @State private var adding = false

    var body: some View {
        List {
            Section {
                weekStrip
            }
            DayPlanList(day: day, tasks: tasks, events: events, onEditTask: { editingTask = $0 }, onEditEvent: { editingEvent = $0 }, onAdd: { adding = true })
        }
        .listSectionSpacing(24)
        .navigationTitle("Planner")
        .safeAreaInset(edge: .bottom) { CommandBar(day: day, placeholder: "Plan \(Fmt.relativeDay(day).lowercased()): \"revise econ 4-5:30\"") }
        .sheet(item: $editingTask) { TaskEditorSheet(existing: $0) }
        .sheet(item: $editingEvent) { EventEditorSheet(existing: $0) }
        .sheet(isPresented: $adding) { PlanItemSheet(day: day) }
    }

    private var weekStrip: some View {
        let start = Date().startOfDay
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(0..<14, id: \.self) { i in
                    let d = start.adding(days: i)
                    let sel = d.isSameDay(as: day)
                    let count = tasks.filter { !$0.isDone && ($0.due?.isSameDay(as: d) ?? false) }.count + events.filter { $0.start.isSameDay(as: d) }.count
                    Button { withAnimation(.snappy) { day = d } } label: {
                        VStack(spacing: 4) {
                            Text(Fmt.shortWeekday.string(from: d).uppercased()).font(.caption2.weight(.semibold))
                            Text("\(Calendar.current.component(.day, from: d))").font(.system(.title3, design: .rounded).weight(.semibold))
                            Circle().fill(count > 0 ? (sel ? Color.white : Color.accentColor) : .clear).frame(width: 5, height: 5)
                        }
                        .foregroundStyle(sel ? .white : .primary)
                        .frame(width: 46, height: 66)
                        .background(sel ? Color.accentColor : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Command bar (assistant input)

struct CommandBar: View {
    @Environment(\.modelContext) private var context
    var day: Date = Date()
    var placeholder: String = "Add anything…"
    @State private var text = ""
    @State private var outcome: CommandParser.Outcome?
    @State private var outcomeID = 0
    @State private var hint = 0
    @FocusState private var focused: Bool

    static let examples = ["\"gym 6pm\"", "\"250 swiggy\"", "\"econ IA due fri\"", "\"water 500\"", "\"ate 2 roti\"", "\"protein 30\"", "\"screen 3h20\"", "\"call dad\"", "\"study physics\""]

    var body: some View {
        VStack(spacing: 8) {
            if let o = outcome {
                HStack(spacing: 10) {
                    Image(systemName: o.icon).foregroundStyle(Color.accentColor)
                    Text(o.message).font(.subheadline.weight(.medium)).lineLimit(2)
                    Spacer(minLength: 0)
                    if let undo = o.undo {
                        Button("Undo") { undo(); withAnimation { outcome = nil } }.font(.subheadline.weight(.semibold))
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(.regularMaterial, in: Capsule())
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            HStack(spacing: 10) {
                Image(systemName: "sparkles").foregroundStyle(Color.accentColor)
                TextField(focused ? placeholder : "Add anything… try \(Self.examples[hint % Self.examples.count])", text: $text)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(submit)
                if !text.isEmpty {
                    Button { submit() } label: { Image(systemName: "arrow.up.circle.fill").font(.title2) }
                        .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.08)))
        }
        .padding(.horizontal)
        .padding(.bottom, 6)
        .sensoryFeedback(.success, trigger: outcomeID)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(4))
                if !focused && text.isEmpty { withAnimation { hint += 1 } }
            }
        }
    }

    private func submit() {
        guard let o = CommandParser.run(text, context: context, day: day) else { return }
        text = ""
        withAnimation(.snappy) { outcome = o; outcomeID += 1 }
        let id = outcomeID
        Task {
            try? await Task.sleep(for: .seconds(4))
            if id == outcomeID { withAnimation { outcome = nil } }
        }
    }
}

// MARK: - Screen time entry

struct ScreenTimeSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ScreenTimeLog.day, order: .reverse) private var logs: [ScreenTimeLog]
    var day: Date = Date()
    @State private var hours = 3
    @State private var minutes = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("Open Settings → Screen Time on your iPhone and enter today's total.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal)
                HStack(spacing: 0) {
                    Picker("Hours", selection: $hours) { ForEach(0..<19) { Text("\($0) h").tag($0) } }.pickerStyle(.wheel)
                    Picker("Minutes", selection: $minutes) { ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { Text("\($0) min").tag($0) } }.pickerStyle(.wheel)
                }
                .frame(height: 150)
                Text("Goal: under \(Fmt.duration(seconds: Double(ScreenTime.goal * 60)))").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.top)
            .navigationTitle("Screen Time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { ScreenTime.set(hours * 60 + minutes, on: day, context: context); dismiss() }.fontWeight(.semibold)
                }
            }
            .onAppear {
                if let m = ScreenTime.minutes(on: day, logs) { hours = m / 60; minutes = (m % 60) / 5 * 5 }
            }
        }
        .presentationDetents([.height(340)])
    }
}

// MARK: - Add to plan (optional time slot)

struct PlanItemSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    var day: Date
    @State private var title = ""
    @State private var date = Date()
    @State private var hasSlot = false
    @State private var start = Date()
    @State private var end = Date()
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What do you need to do?", text: $title, axis: .vertical)
                        .font(.title3)
                        .focused($focused)
                }
                Section {
                    DatePicker("Day", selection: $date, displayedComponents: .date)
                    Toggle(isOn: $hasSlot.animation(.snappy)) {
                        Label("Time slot", systemImage: "clock")
                    }
                    if hasSlot {
                        DatePicker("From", selection: $start, displayedComponents: .hourAndMinute)
                        DatePicker("To", selection: $end, in: start..., displayedComponents: .hourAndMinute)
                        HStack(spacing: 8) {
                            ForEach([15, 30, 60, 90, 120], id: \.self) { m in
                                Button(m < 60 ? "\(m)m" : "\(m / 60)\(m % 60 == 0 ? "" : ".5")h") { end = start.addingTimeInterval(Double(m * 60)) }
                                    .buttonStyle(.bordered).buttonBorderShape(.capsule).font(.footnote)
                            }
                        }
                    }
                } footer: {
                    Text(hasSlot ? "Shows on your day's timeline with a reminder." : "No time: it goes under Anytime for that day.")
                }
            }
            .navigationTitle("Add to Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { save() }.fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                date = day
                let cal = Calendar.current
                let base = day.isSameDay(as: Date()) ? (cal.nextDate(after: Date(), matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? Date()) : (cal.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day)
                start = base
                end = base.addingTimeInterval(3600)
                focused = true
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let cal = Calendar.current
        func onDay(_ t: Date) -> Date {
            let c = cal.dateComponents([.hour, .minute], from: t)
            return cal.date(bySettingHour: c.hour ?? 9, minute: c.minute ?? 0, second: 0, of: date) ?? date
        }
        let parsed = CommandParser.subject(in: title.lowercased())
        let t = TaskItem(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                         due: hasSlot ? onDay(start) : date.startOfDay.addingTimeInterval(12 * 3600),
                         hasTime: hasSlot)
        if hasSlot { t.endDue = onDay(end) }
        _ = parsed
        context.insert(t)
        try? context.save()
        NotificationService.rescheduleAll(context: context)
        dismiss()
    }
}
