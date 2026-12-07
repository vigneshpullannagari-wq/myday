import SwiftUI
import SwiftData

struct HabitsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.order) private var habits: [Habit]
    @State private var editing: Habit?
    @State private var adding = false
    @State private var day = Date()

    private var active: [Habit] { habits.filter { !$0.isArchived } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                dayStrip
                ForEach(active) { h in
                    NavigationLink { HabitDetailView(habit: h) } label: { HabitCard(habit: h, day: day) }
                        .buttonStyle(.plain)
                }
                if active.isEmpty {
                    Card { EmptyStateView(systemImage: "flame", title: "No habits yet", message: "Add one with +.") }
                }
                let archived = habits.filter(\.isArchived)
                if !archived.isEmpty {
                    DisclosureGroup("Archived (\(archived.count))") {
                        ForEach(archived) { h in
                            HStack { Text(h.name); Spacer(); Button("Restore") { h.isArchived = false; try? context.save() } }
                                .padding(.vertical, 4)
                        }
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Habits")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
            }
        }
        .sheet(isPresented: $adding) { HabitEditorSheet(habit: nil, nextOrder: (habits.map(\.order).max() ?? 0) + 1) }
    }

    private var dayStrip: some View {
        HStack(spacing: 6) {
            ForEach((0..<7).reversed(), id: \.self) { i in
                let d = Date().adding(days: -i)
                let done = active.isEmpty ? 0 : Double(active.filter { $0.isComplete(on: d) }.count) / Double(active.count)
                let sel = d.isSameDay(as: day)
                Button { withAnimation(.snappy) { day = d } } label: {
                    VStack(spacing: 4) {
                        Text(Fmt.shortWeekday.string(from: d).prefix(1)).font(.caption2.bold()).foregroundStyle(.secondary)
                        ZStack {
                            Ring(progress: done, color: Theme.accent, lineWidth: 4)
                            Text("\(Calendar.current.component(.day, from: d))").font(.caption.bold())
                        }
                        .frame(width: 36, height: 36)
                        .padding(3)
                        .background(sel ? Theme.accent.opacity(0.15) : .clear, in: Circle())
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct HabitCard: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    let day: Date
    @State private var tap = 0

    var body: some View {
        let color = Color(hex: habit.colorHex)
        let value = habit.value(on: day)
        let complete = habit.isComplete(on: day)
        HStack(spacing: 14) {
            ZStack {
                Ring(progress: habit.progress(on: day), color: color, lineWidth: 5)
                Image(systemName: habit.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(color)
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name).font(.headline)
                HStack(spacing: 8) {
                    if habit.isCount {
                        Text("\(Fmt.number(value)) / \(Fmt.number(habit.target)) \(habit.unit)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    } else {
                        Text(complete ? "Done" : "Not yet").font(.subheadline).foregroundStyle(.secondary)
                    }
                    if habit.currentStreak > 0 {
                        Label("\(habit.currentStreak)", systemImage: "flame.fill").font(.caption.bold()).foregroundStyle(Theme.accent)
                    }
                    if !habit.autoKey.isEmpty && ["gym", "sleep", "study"].contains(habit.autoKey) {
                        Image(systemName: "bolt.fill").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            Spacer()
            if habit.isCount {
                HStack(spacing: 6) {
                    Button { tap += 1; HabitEngine.add(habit, -habit.step, on: day, context: context) } label: {
                        Image(systemName: "minus").frame(width: 34, height: 34).background(Color(.tertiarySystemFill), in: Circle())
                    }
                    Button { tap += 1; HabitEngine.add(habit, habit.step, on: day, context: context) } label: {
                        Image(systemName: "plus").foregroundStyle(.white).frame(width: 34, height: 34).background(color, in: Circle())
                    }
                }
                .buttonStyle(.plain)
            } else {
                Button { tap += 1; HabitEngine.toggle(habit, on: day, context: context) } label: {
                    Image(systemName: complete ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 30))
                        .foregroundStyle(complete ? color : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .sensoryFeedback(.impact(weight: .light), trigger: tap)
    }
}

struct HabitDetailView: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    @State private var editing = false

    var body: some View {
        let color = Color(hex: habit.colorHex)
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    stat("Current streak", "\(habit.currentStreak)", "days", color)
                    stat("Best streak", "\(habit.bestStreak)", "days", color)
                    stat("Last 30", "\(completionRate(30))%", "complete", color)
                }
                Card {
                    SectionTitle(title: "Last 16 weeks", systemImage: "square.grid.3x3.fill")
                    Heatmap(habit: habit, color: color)
                }
                if habit.isCount {
                    Card {
                        SectionTitle(title: "Daily average (30 days)", systemImage: "chart.bar")
                        let vals = (0..<30).map { habit.value(on: Date().adding(days: -$0)) }
                        Text("\(Fmt.number(vals.reduce(0, +) / 30)) \(habit.unit)").font(.title2.bold())
                    }
                }
            }
            .padding(.horizontal)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(habit.name)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Edit") { editing = true } } }
        .sheet(isPresented: $editing) { HabitEditorSheet(habit: habit, nextOrder: habit.order) }
    }

    private func completionRate(_ days: Int) -> Int {
        let done = (0..<days).filter { habit.isComplete(on: Date().adding(days: -$0)) }.count
        return Int((Double(done) / Double(days) * 100).rounded())
    }

    private func stat(_ t: String, _ v: String, _ s: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Text(v).font(.title2.bold().monospacedDigit()).foregroundStyle(c)
            Text(s).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
        HStack(alignment: .top, spacing: 4) {
            ForEach(0..<weeks, id: \.self) { w in
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { d in
                        let day = start.adding(days: w * 7 + d)
                        let p = habit.progress(on: day)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(day > Date() ? Color.clear : (p > 0 ? color.opacity(0.25 + 0.75 * p) : Color(.tertiarySystemFill)))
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
