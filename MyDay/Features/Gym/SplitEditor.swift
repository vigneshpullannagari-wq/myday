import SwiftUI
import SwiftData

// MARK: - Workout builder

struct WorkoutBuilderView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var workout: SplitDay
    @State private var showPicker = false
    @State private var configuring: TemplateExercise?
    @State private var confirmDelete = false
    @FocusState private var nameFocused: Bool

    private let palette = ["FF8A3D", "4C8DFF", "34C759", "8C78FA", "F25C78", "3DD9B4", "F5C431"]

    var body: some View {
        List {
            Section {
                TextField("Workout name (Push, Legs, Upper…)", text: $workout.name)
                    .font(.title3.weight(.semibold))
                    .focused($nameFocused)
                HStack {
                    ForEach(palette, id: \.self) { c in
                        Button { workout.colorHex = c } label: {
                            Circle().fill(Color(hex: c)).frame(width: 26, height: 26)
                                .overlay(Circle().stroke(Color.primary, lineWidth: workout.colorHex == c ? 2 : 0).padding(-3))
                        }
                        .buttonStyle(.borderless)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                ForEach(workout.sortedExercises) { ex in
                    Button { configuring = ex } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.name)
                                Text(TemplateExerciseSummary.text(ex)).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "slider.horizontal.3").foregroundStyle(.tertiary)
                        }
                    }
                    .tint(.primary)
                }
                .onDelete { idx in
                    let list = workout.sortedExercises
                    idx.map { list[$0] }.forEach { context.delete($0) }
                    try? context.save()
                }
                .onMove { from, to in
                    var list = workout.sortedExercises
                    list.move(fromOffsets: from, toOffset: to)
                    for (i, e) in list.enumerated() { e.order = i }
                }
                Button { showPicker = true } label: { Label("Add Exercises", systemImage: "plus.circle.fill") }
            } header: {
                Text("Exercises")
            } footer: {
                if !workout.sortedExercises.isEmpty {
                    Text("Tap an exercise to set sets, reps, weight and rest. About \(GymEngine.estimatedMinutes(workout)) min.")
                }
            }

            Section {
                HStack(spacing: 6) {
                    ForEach(1...7, id: \.self) { wd in
                        let on = workout.weekdays.contains(wd)
                        Button {
                            var w = workout.weekdays
                            if on { w.removeAll { $0 == wd } } else { w.append(wd) }
                            workout.weekdays = w
                        } label: {
                            Text(Calendar.current.veryShortWeekdaySymbols[wd - 1])
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 34, height: 34)
                                .foregroundStyle(on ? .white : .primary)
                                .background(on ? Color(hex: workout.colorHex) : Color(.tertiarySystemFill), in: Circle())
                        }
                        .buttonStyle(.borderless)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 2)
            } header: { Text("Usually on (optional)") } footer: {
                Text("Shows this workout on Today and in the calendar on these days.")
            }

            Section {
                TextField("Notes", text: $workout.notes, axis: .vertical)
            }
            Section {
                Button("Delete Workout", role: .destructive) { confirmDelete = true }
            }
        }
        .navigationTitle(workout.name.isEmpty ? "New Workout" : workout.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { EditButton() }
            ToolbarItem(placement: .confirmationAction) { Button("Done") { close() }.fontWeight(.semibold) }
        }
        .sheet(isPresented: $showPicker) {
            ExercisePickerView(multiSelect: true) { names in
                var order = (workout.sortedExercises.map(\.order).max() ?? -1) + 1
                let rest = max(30, UserDefaults.standard.integer(forKey: Prefs.restSeconds))
                for n in names {
                    let ex = TemplateExercise(name: n, sets: 3, repLow: 8, repHigh: 12, order: order)
                    ex.restSeconds = rest
                    context.insert(ex)
                    ex.day = workout
                    order += 1
                }
                try? context.save()
            }
        }
        .sheet(item: $configuring) { ex in ExerciseConfigSheet(ex: ex).presentationDetents([.medium, .large]) }
        .confirmationDialog("Delete this workout?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { context.delete(workout); try? context.save(); dismiss() }
        } message: { Text("Your workout history is kept.") }
        .onAppear { if workout.name.isEmpty { nameFocused = true } }
    }

    private func close() {
        if workout.name.trimmingCharacters(in: .whitespaces).isEmpty {
            if workout.sortedExercises.isEmpty { context.delete(workout) } else { workout.name = "Workout" }
        }
        try? context.save()
        dismiss()
    }
}

// MARK: - Per-exercise settings

struct ExerciseConfigSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var ex: TemplateExercise
    @State private var weightText = ""
    static let rests = [30, 45, 60, 75, 90, 120, 150, 180, 240, 300]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $ex.sets, in: 1...12) { LabeledContent("Sets", value: "\(ex.sets)") }
                    Stepper(value: $ex.repLow, in: 1...50) { LabeledContent(ex.repLow == ex.repHigh ? "Reps" : "Reps from", value: "\(ex.repLow)") }
                    Stepper(value: $ex.repHigh, in: 1...60) { LabeledContent("Reps up to", value: "\(ex.repHigh)") }
                } footer: {
                    Text("Set both to the same number for a fixed rep target. When you hit the top on every set, My Day suggests adding weight.")
                }
                Section {
                    HStack {
                        Text("Starting weight")
                        Spacer()
                        TextField("0", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("kg").foregroundStyle(.secondary)
                    }
                } footer: { Text("After your first session, last time's weight is used automatically.") }
                Section("Rest between sets") {
                    Picker("Rest", selection: $ex.restSeconds) {
                        ForEach(Self.rests, id: \.self) { r in Text(Fmt.timer(r)).tag(r) }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 120)
                }
            }
            .navigationTitle(ex.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.fontWeight(.semibold) } }
            .onAppear {
                weightText = ex.targetWeight > 0 ? Fmt.weight(ex.targetWeight) : ""
                if !Self.rests.contains(ex.restSeconds) { ex.restSeconds = 90 }
            }
            .onChange(of: weightText) { _, v in ex.targetWeight = Double(v.replacingOccurrences(of: ",", with: ".")) ?? 0 }
            .onChange(of: ex.repLow) { _, v in if ex.repHigh < v { ex.repHigh = v } }
            .onChange(of: ex.repHigh) { _, v in if ex.repLow > v { ex.repLow = v } }
        }
    }
}

// MARK: - Exercise library picker

struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomExercise.name) private var custom: [CustomExercise]
    var multiSelect: Bool
    var onPick: ([String]) -> Void

    @State private var search = ""
    @State private var muscle: String? = nil
    @State private var selected: [String] = []
    @State private var creating = false

    init(multiSelect: Bool = false, onPick: @escaping ([String]) -> Void) {
        self.multiSelect = multiSelect
        self.onPick = onPick
    }

    init(onPickOne: @escaping (String) -> Void) {
        self.multiSelect = false
        self.onPick = { names in if let n = names.first { onPickOne(n) } }
    }

    private var all: [ExerciseLibrary.Item] {
        custom.map { ExerciseLibrary.Item(name: $0.name, muscle: $0.muscle, equipment: $0.equipment) } + ExerciseLibrary.items
    }

    private var grouped: [(String, [ExerciseLibrary.Item])] {
        let filtered = all.filter { (muscle == nil || $0.muscle == muscle) && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.equipment.localizedCaseInsensitiveContains(search)) }
        var out: [(String, [ExerciseLibrary.Item])] = []
        for m in ExerciseLibrary.muscles {
            let items = filtered.filter { $0.muscle == m }
            if !items.isEmpty { out.append((m, items)) }
        }
        let other = filtered.filter { !ExerciseLibrary.muscles.contains($0.muscle) }
        if !other.isEmpty { out.append(("Other", other)) }
        return out
    }

    var body: some View {
        NavigationStack {
            List {
                if !search.isEmpty && !all.contains(where: { $0.name.localizedCaseInsensitiveCompare(search) == .orderedSame }) {
                    Button { creating = true } label: { Label("Create \"\(search)\"", systemImage: "plus.circle.fill") }
                }
                ForEach(grouped, id: \.0) { group in
                    Section(group.0) {
                        ForEach(group.1, id: \.name) { item in
                            Button { tap(item.name) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.name).foregroundStyle(.primary)
                                        Text(item.equipment).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if selected.contains(item.name) {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor).font(.title3)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search 150+ exercises")
            .navigationTitle(muscle ?? "Exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Muscle", selection: $muscle) {
                            Text("All Muscles").tag(String?.none)
                            ForEach(ExerciseLibrary.muscles, id: \.self) { m in Text(m).tag(String?.some(m)) }
                        }
                        Divider()
                        Button { creating = true } label: { Label("Custom Exercise", systemImage: "plus") }
                    } label: { Image(systemName: muscle == nil ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill") }
                }
                if multiSelect {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(selected.isEmpty ? "Add" : "Add \(selected.count)") { onPick(selected); dismiss() }
                            .fontWeight(.semibold).disabled(selected.isEmpty)
                    }
                }
            }
            .sheet(isPresented: $creating) {
                CustomExerciseSheet(initialName: search) { name in
                    if multiSelect { selected.append(name); search = "" } else { onPick([name]); dismiss() }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func tap(_ name: String) {
        if multiSelect {
            if let i = selected.firstIndex(of: name) { selected.remove(at: i) } else { selected.append(name) }
        } else {
            onPick([name]); dismiss()
        }
    }
}

struct CustomExerciseSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    var initialName: String
    var onCreate: (String) -> Void
    @State private var name = ""
    @State private var muscle = "Chest"
    @State private var equipment = "Machine"

    var body: some View {
        NavigationStack {
            Form {
                TextField("Exercise name", text: $name)
                Picker("Muscle", selection: $muscle) { ForEach(ExerciseLibrary.muscles, id: \.self) { Text($0).tag($0) } }
                Picker("Equipment", selection: $equipment) { ForEach(ExerciseLibrary.equipment, id: \.self) { Text($0).tag($0) } }
            }
            .navigationTitle("Custom Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let n = name.trimmingCharacters(in: .whitespaces)
                        context.insert(CustomExercise(name: n, muscle: muscle, equipment: equipment))
                        try? context.save()
                        onCreate(n)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { name = initialName }
        }
    }
}
