import SwiftUI
import SwiftData

// MARK: - Task row

struct TaskRow: View {
    @Environment(\.modelContext) private var context
    @Bindable var task: TaskItem
    var showSubject = true
    var onTap: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) {
                    task.isDone.toggle()
                    task.doneAt = task.isDone ? Date() : nil
                    try? context.save()
                }
            } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Theme.good : (task.isHigh ? Theme.accent : .secondary))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: task.isDone)

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if showSubject, let s = task.subject { SubjectChip(subject: s) }
                    if let due = task.due {
                        Label(dueText(due), systemImage: "calendar")
                            .font(.caption)
                            .foregroundStyle(task.isOverdue ? Theme.bad : .secondary)
                            .labelStyle(.titleOnly)
                    }
                    if task.isHigh && !task.isDone {
                        Image(systemName: "flag.fill").font(.caption2).foregroundStyle(Theme.accent)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .onTapGesture { onTap?() }
    }

    private func dueText(_ d: Date) -> String {
        let day = Fmt.relativeDay(d)
        return task.hasTime ? "\(day), \(Fmt.time.string(from: d))" : day
    }
}

struct SubjectChip: View {
    let subject: String
    var body: some View {
        let c = Color(hex: SubjectStyle.colorHex(subject))
        Text(SubjectStyle.short(subject))
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .foregroundStyle(c)
            .background(c.opacity(0.15), in: Capsule())
    }
}

// MARK: - Task editor

struct TaskEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var existing: TaskItem? = nil
    var defaultSubject: String? = nil
    var defaultDue: Date? = nil
    var forceSchool = false

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDue = false
    @State private var due = Date()
    @State private var hasTime = false
    @State private var isSchool = false
    @State private var subject = ""
    @State private var isHigh = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What needs doing?", text: $title, axis: .vertical)
                        .font(.title3)
                        .focused($focused)
                    TextField("Notes", text: $notes, axis: .vertical)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Toggle(isOn: $isSchool.animation()) { Label("School", systemImage: "graduationcap") }
                    if isSchool {
                        Picker("Subject", selection: $subject) {
                            ForEach(Prefs.subjectList, id: \.self) { s in
                                Label(s, systemImage: SubjectStyle.icon(s)).tag(s)
                            }
                        }
                    }
                }
                Section {
                    Toggle(isOn: $hasDue.animation()) { Label("Due date", systemImage: "calendar") }
                    if hasDue {
                        DatePicker("Date", selection: $due, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                        Toggle(isOn: $hasTime.animation()) { Label("Time", systemImage: "clock") }
                        if hasTime { DatePicker("Time", selection: $due, displayedComponents: .hourAndMinute) }
                        quickDates
                    }
                    Toggle(isOn: $isHigh) { Label("Important", systemImage: "flag") }
                }
                if let existing {
                    Section {
                        Button("Delete task", role: .destructive) {
                            context.delete(existing)
                            try? context.save()
                            NotificationService.rescheduleAll(context: context)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "New task" : "Edit task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.bold().disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private var quickDates: some View {
        HStack {
            ForEach([("Today", 0), ("Tomorrow", 1), ("In 3 days", 3), ("Next week", 7)], id: \.1) { pair in
                let label = pair.0
                let days = pair.1
                Button(label) {
                    let base = Date().adding(days: days)
                    if hasTime {
                        let t = Calendar.current.dateComponents([.hour, .minute], from: due)
                        due = Calendar.current.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0, second: 0, of: base) ?? base
                    } else { due = base }
                }
                .buttonStyle(.bordered)
                .font(.caption)
            }
        }
    }

    private func load() {
        if let t = existing {
            title = t.title; notes = t.notes
            hasDue = t.due != nil; due = t.due ?? Date(); hasTime = t.hasTime
            isSchool = t.subject != nil; subject = t.subject ?? Prefs.subjectList.first ?? ""
            isHigh = t.isHigh
        } else {
            isSchool = forceSchool || defaultSubject != nil
            subject = defaultSubject ?? Prefs.subjectList.first ?? ""
            if let d = defaultDue { hasDue = true; due = d }
            focused = true
        }
    }

    private func save() {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let dueValue: Date? = hasDue ? (hasTime ? due : due.startOfDay.addingTimeInterval(12 * 3600)) : nil
        let subj: String? = isSchool && !subject.isEmpty ? subject : nil
        if let t = existing {
            t.title = clean; t.notes = notes; t.due = dueValue; t.hasTime = hasDue && hasTime
            t.subject = subj; t.isHigh = isHigh
        } else {
            context.insert(TaskItem(title: clean, due: dueValue, hasTime: hasDue && hasTime, subject: subj, isHigh: isHigh, notes: notes))
        }
        try? context.save()
        NotificationService.rescheduleAll(context: context)
        dismiss()
    }
}

// MARK: - Event / study session editor

struct EventEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var existing: PlanEvent? = nil
    var defaultDate: Date = Date()
    var studyOnly = false

    @State private var kind = "study"
    @State private var title = ""
    @State private var subject = ""
    @State private var start = Date()
    @State private var minutes = 60
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Form {
                if !studyOnly {
                    Picker("Type", selection: $kind) {
                        Text("Study session").tag("study")
                        Text("Event").tag("event")
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }
                Section {
                    if kind == "study" {
                        Picker("Subject", selection: $subject) {
                            ForEach(Prefs.subjectList, id: \.self) { s in Label(s, systemImage: SubjectStyle.icon(s)).tag(s) }
                        }
                        TextField("Focus (e.g. Kinematics past paper)", text: $title)
                    } else {
                        TextField("Title", text: $title)
                    }
                }
                Section {
                    DatePicker("Starts", selection: $start)
                    Stepper(value: $minutes, in: 15...480, step: 15) {
                        HStack { Text("Duration"); Spacer(); Text(Fmt.duration(seconds: Double(minutes * 60))).foregroundStyle(.secondary) }
                    }
                    HStack {
                        ForEach([30, 45, 60, 90, 120], id: \.self) { m in
                            Button("\(m)m") { minutes = m }
                                .buttonStyle(.bordered)
                                .tint(minutes == m ? Theme.accent : .secondary)
                                .font(.caption)
                        }
                    }
                }
                Section { TextField("Notes", text: $notes, axis: .vertical) }
                if let existing {
                    Section {
                        Button("Delete", role: .destructive) {
                            context.delete(existing); try? context.save()
                            NotificationService.rescheduleAll(context: context)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? (kind == "study" ? "Plan study" : "New event") : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.bold()
                        .disabled(kind == "event" && title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        if let e = existing {
            kind = e.kind; title = e.title; subject = e.subject ?? Prefs.subjectList.first ?? ""
            start = e.start; minutes = max(15, e.minutes); notes = e.notes
        } else {
            kind = "study"
            subject = Prefs.subjectList.first ?? ""
            // default: next round hour on the chosen day (or 5 pm on future days)
            let cal = Calendar.current
            if defaultDate.isSameDay(as: Date()) {
                let next = cal.nextDate(after: Date(), matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? Date()
                start = next
            } else {
                start = cal.date(bySettingHour: 17, minute: 0, second: 0, of: defaultDate) ?? defaultDate
            }
        }
        if studyOnly { kind = "study" }
    }

    private func save() {
        let end = start.addingTimeInterval(TimeInterval(minutes * 60))
        let finalTitle = title.trimmingCharacters(in: .whitespaces).isEmpty ? (kind == "study" ? subject : "Event") : title
        if let e = existing {
            e.kind = kind; e.title = finalTitle; e.subject = kind == "study" ? subject : nil
            e.start = start; e.end = end; e.notes = notes
        } else {
            context.insert(PlanEvent(title: finalTitle, start: start, end: end, kind: kind, subject: kind == "study" ? subject : nil, notes: notes))
        }
        try? context.save()
        NotificationService.rescheduleAll(context: context)
        dismiss()
    }
}

// MARK: - Event row

struct EventRow: View {
    let event: PlanEvent
    var body: some View {
        let color = event.isStudy ? Color(hex: SubjectStyle.colorHex(event.subject)) : Theme.strain
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.isStudy ? (event.title == event.subject ? "Study · \(SubjectStyle.short(event.subject ?? ""))" : event.title) : event.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text("\(Fmt.time.string(from: event.start)) – \(Fmt.time.string(from: event.end))")
                    if event.isStudy, let s = event.subject, event.title != s { Text("·"); Text(SubjectStyle.short(s)) }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: event.isStudy ? SubjectStyle.icon(event.subject) : "calendar")
                .foregroundStyle(color)
        }
    }
}

// MARK: - Month calendar grid

struct MonthGrid: View {
    @Binding var month: Date
    @Binding var selected: Date
    /// Colours of dots to show under each day.
    var dots: (Date) -> [Color]

    private let cal = Calendar.current
    private var days: [Date?] {
        let start = month.startOfMonth
        let count = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        let leading = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        var out: [Date?] = Array(repeating: nil, count: leading)
        for i in 0..<count { out.append(start.adding(days: i)) }
        while out.count % 7 != 0 { out.append(nil) }
        return out
    }
    private var symbols: [String] {
        let s = cal.veryShortWeekdaySymbols
        let first = cal.firstWeekday - 1
        return Array(s[first...] + s[..<first])
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(Fmt.monthYear.string(from: month)).font(.title3.bold())
                Spacer()
                Button { withAnimation(.snappy) { month = month.adding(months: -1) } } label: {
                    Image(systemName: "chevron.left").frame(width: 32, height: 32)
                }
                Button { withAnimation(.snappy) { month = month.adding(months: 1) } } label: {
                    Image(systemName: "chevron.right").frame(width: 32, height: 32)
                }
            }
            HStack(spacing: 0) {
                ForEach(Array(symbols.enumerated()), id: \.offset) { _, s in
                    Text(s).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(day)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.width < -40 { withAnimation(.snappy) { month = month.adding(months: 1) } }
            if v.translation.width > 40 { withAnimation(.snappy) { month = month.adding(months: -1) } }
        })
    }

    private func dayCell(_ day: Date) -> some View {
        let isSel = day.isSameDay(as: selected)
        let isToday = day.isSameDay(as: Date())
        let colors = Array(dots(day).prefix(3))
        return Button {
            withAnimation(.snappy) { selected = day }
        } label: {
            VStack(spacing: 3) {
                Text("\(cal.component(.day, from: day))")
                    .font(.callout.weight(isToday || isSel ? .bold : .regular))
                    .foregroundStyle(isSel ? Color.white : (isToday ? Theme.accent : .primary))
                    .frame(width: 32, height: 32)
                    .background {
                        if isSel { Circle().fill(Theme.accent) }
                        else if isToday { Circle().stroke(Theme.accent.opacity(0.5), lineWidth: 1.5) }
                    }
                HStack(spacing: 3) {
                    ForEach(Array(colors.enumerated()), id: \.offset) { _, c in
                        Circle().fill(c).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSel)
    }
}
