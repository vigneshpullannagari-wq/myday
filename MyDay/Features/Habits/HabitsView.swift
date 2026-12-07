import SwiftUI
import SwiftData

struct HabitsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.order) private var habits: [Habit]
    @State private var adding = false
    @State private var day = Date()

    private var active: [Habit] { habits.filter { !$0.isArchived } }

    var body: some View {
        let archived = habits.filter(\.isArchived)
        List {
            Section { dayStrip }
            Section {
                ForEach(active) { h in
                    NavigationLink { HabitDetailView(habit: h) } label: { HabitRow(habit: h, day: day) }
                }
                .onMove { from, to in
                    var list = active
                    list.move(fromOffsets: from, toOffset: to)
                    for (i, h) in list.enumerated() { h.order = i }
                    try? context.save()
                }
            } header: {
                Text(day.isSameDay(as: Date()) ? "Today" : day.formatted(.dateTime.weekday(.wide).day().month()))
            } footer: {
                Text("Gym, Study and Sleep on time tick themselves from your workouts, focus timer and WHOOP.")
            }
            if !archived.isEmpty {
                Section("Archived") {
                    ForEach(archived) { h in
                        HStack {
                            Text(h.name).foregroundStyle(.secondary)
                            Spacer()
                            Button("Restore") { h.isArchived = false; try? context.save() }.buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .listSectionSpacing(.compact)
        .navigationTitle("Habits")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
            ToolbarItem(placement: .topBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $adding) { HabitEditorSheet(habit: nil, nextOrder: (habits.map(\.order).max() ?? 0) + 1) }
    }

    private var dayStrip: some View {
        HStack(spacing: 0) {
            ForEach((0..<7).reversed(), id: \.self) { i in
                let d = Date().adding(days: -i)
                let done = active.isEmpty ? 0 : Double(active.filter { $0.isComplete(on: d) }.count) / Double(active.count)
                let sel = d.isSameDay(as: day)
                Button { withAnimation(.snappy) { day = d } } label: {
                    VStack(spacing: 5) {
                        Text(Fmt.shortWeekday.string(from: d).prefix(1))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(sel ? Color.accentColor : .secondary)
                        ZStack {
                            Ring(progress: done, color: .orange, lineWidth: 4)
                            Text("\(Calendar.current.component(.day, from: d))")
                                .font(.system(.caption, design: .rounded).weight(sel ? .bold : .medium))
                        }
                        .frame(width: 34, height: 34)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
}

struct HabitRow: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    let day: Date
    @State private var tap = 0

    var body: some View {
        let color = Color(hex: habit.colorHex)
        let value = habit.value(on: day)
        let complete = habit.isComplete(on: day)
        HStack(spacing: 12) {
            ZStack {
                Ring(progress: habit.progress(on: day), color: color, lineWidth: 4)
                Image(systemName: habit.icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(color)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                HStack(spacing: 6) {
                    Text(habit.isCount ? "\(Fmt.number(value)) / \(Fmt.number(habit.target)) \(habit.unit)" : (complete ? "Done" : "Not done"))
                        .contentTransition(.numericText())
                    if habit.currentStreak > 1 {
                        Label("\(habit.currentStreak)", systemImage: "flame.fill")
                            .labelStyle(.titleAndIcon)
                            .foregroundStyle(.orange)
                    }
                }
                .lineLimit(1)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
            Spacer()
            if habit.isCount {
                Button { tap += 1; withAnimation { HabitEngine.add(habit, habit.step, on: day, context: context) } } label: {
                    Image(systemName: "plus").font(.body.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .tint(color)
            } else {
                Button { tap += 1; withAnimation { HabitEngine.toggle(habit, on: day, context: context) } } label: {
                    Image(systemName: complete ? "checkmark.circle.fill" : "circle")
                        .font(.title.weight(.light))
                        .foregroundStyle(complete ? color : Color(.tertiaryLabel))
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.borderless)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tap)
        .swipeActions(edge: .leading) {
            if habit.isCount {
                Button { HabitEngine.add(habit, -habit.step, on: day, context: context) } label: { Label("Undo", systemImage: "minus") }
            }
        }
    }
}

struct HabitDetailView: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    @State private var editing = false

    var body: some View {
        let color = Color(hex: habit.colorHex)
        List {
            Section {
                HStack {
                    stat("\(habit.currentStreak)", "Current streak")
                    Divider()
                    stat("\(habit.bestStreak)", "Best streak")
                    Divider()
                    stat("\(completionRate(30))%", "Last 30 days")
                }
                .padding(.vertical, 4)
            }
            Section("Last 16 Weeks") {
                Heatmap(habit: habit, color: color).padding(.vertical, 6)
            }
            if habit.isCount {
                Section {
                    let vals = (0..<30).map { habit.value(on: Date().adding(days: -$0)) }
                    LabeledContent("Daily average (30 days)", value: "\(Fmt.number(vals.reduce(0, +) / 30)) \(habit.unit)")
                }
            }
        }
        .navigationTitle(habit.name)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Edit") { editing = true } } }
        .sheet(isPresented: $editing) { HabitEditorSheet(habit: habit, nextOrder: habit.order) }
    }

    private func completionRate(_ days: Int) -> Int {
        let done = (0..<days).filter { habit.isComplete(on: Date().adding(days: -$0)) }.count
        return Int((Double(done) / Double(days) * 100).rounded())
    }

    private func stat(_ v: String, _ t: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct Heatmap: View {
    let habit: Habit
    let color: Color
    private let weeks = 16

    var body: some View {
        let cal = Calendar.current
        let thisWeek = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let start = thisWeek.adding(days: -7 * (weeks - 1))
        HStack(alignment: .top, spacing: 3) {
            ForEach(0..<weeks, id: \.self) { w in
                VStack(spacing: 3) {
                    ForEach(0..<7, id: \.self) { d in
                        let day = start.adding(days: w * 7 + d)
                        let p = habit.progress(on: day)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(day > Date() ? Color.clear : (p > 0 ? color.opacity(0.3 + 0.7 * p) : Color(.tertiarySystemFill)))
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
    }
}

struct HabitEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let habit: Habit?
    let nextOrder: Int

    @State private var name = ""
    @State private var icon = "checkmark"
    @State private var colorHex = "FF8A3D"
    @State private var isCount = false
    @State private var target = 1.0
    @State private var step = 1.0
    @State private var unit = ""

    static let icons = ["checkmark", "dumbbell.fill", "drop.fill", "book.fill", "moon.stars.fill", "iphone", "bolt.heart.fill", "figure.walk", "leaf.fill", "brain.head.profile", "pills.fill", "bed.double.fill", "cup.and.saucer.fill", "music.note", "pencil", "sun.max.fill", "heart.fill", "flame.fill", "takeoutbag.and.cup.and.straw.fill", "gamecontroller.fill", "nosign", "figure.mind.and.body", "globe", "star.fill"]

    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Habit name", text: $name) }
                Section("Type") {
                    Picker("", selection: $isCount) {
                        Text("Yes / no").tag(false)
                        Text("Amount").tag(true)
                    }
                    .pickerStyle(.segmented)
                    if isCount {
                        HStack { Text("Daily target"); Spacer(); TextField("", value: $target, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90) }
                        HStack { Text("Step per tap"); Spacer(); TextField("", value: $step, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90) }
                        HStack { Text("Unit"); Spacer(); TextField("ml, min, pages…", text: $unit).multilineTextAlignment(.trailing).frame(width: 140) }
                    }
                }
                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(Self.icons, id: \.self) { i in
                            Button { icon = i } label: {
                                Image(systemName: i).font(.title3)
                                    .frame(width: 40, height: 40)
                                    .foregroundStyle(icon == i ? .white : Color(hex: colorHex))
                                    .background(icon == i ? Color(hex: colorHex) : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section("Colour") {
                    HStack {
                        ForEach(Theme.palette, id: \.self) { c in
                            Button { colorHex = c } label: {
                                Circle().fill(Color(hex: c)).frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(.primary, lineWidth: colorHex == c ? 2.5 : 0).padding(-3))
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 4)
                }
                if let habit {
                    Section {
                        Button("Archive habit") { habit.isArchived = true; try? context.save(); dismiss() }
                        Button("Delete habit and history", role: .destructive) { context.delete(habit); try? context.save(); dismiss() }
                    }
                }
            }
            .navigationTitle(habit == nil ? "New habit" : "Edit habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.bold().disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
            .onAppear {
                if let h = habit {
                    name = h.name; icon = h.icon; colorHex = h.colorHex; isCount = h.isCount
                    target = h.target; step = h.step; unit = h.unit
                }
            }
        }
    }

    private func save() {
        let kind = isCount ? "count" : "check"
        let t = isCount ? max(target, 0.1) : 1
        let s = isCount ? max(step, 0.1) : 1
        if let h = habit {
            h.name = name; h.icon = icon; h.colorHex = colorHex; h.kind = kind; h.target = t; h.step = s; h.unit = isCount ? unit : ""
        } else {
            context.insert(Habit(name: name, icon: icon, colorHex: colorHex, kind: kind, target: t, step: s, unit: isCount ? unit : "", order: nextOrder))
        }
        try? context.save()
        dismiss()
    }
}
