import SwiftUI
import SwiftData

struct SplitDayEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var day: SplitDay
    @State private var showPicker = false
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section("Name") {
                TextField("Push, Pull, Legs…", text: $day.name)
            }
            Section("Scheduled on") {
                HStack(spacing: 6) {
                    ForEach(1...7, id: \.self) { wd in
                        let on = day.weekdays.contains(wd)
                        Button {
                            var w = day.weekdays
                            if on { w.removeAll { $0 == wd } } else { w.append(wd) }
                            day.weekdays = w
                        } label: {
                            Text(Calendar.current.veryShortWeekdaySymbols[wd - 1])
                                .font(.subheadline.bold())
                                .frame(width: 36, height: 36)
                                .foregroundStyle(on ? .white : .primary)
                                .background(on ? Theme.accent : Color(.tertiarySystemFill), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            Section {
                ForEach(day.sortedExercises) { ex in
                    TemplateExerciseRow(ex: ex)
                }
                .onDelete { idx in
                    let list = day.sortedExercises
                    idx.map { list[$0] }.forEach { context.delete($0) }
                    try? context.save()
                }
                .onMove { from, to in
                    var list = day.sortedExercises
                    list.move(fromOffsets: from, toOffset: to)
                    for (i, e) in list.enumerated() { e.order = i }
                }
                Button { showPicker = true } label: { Label("Add exercise", systemImage: "plus.circle.fill") }
            } header: {
                Text("Exercises")
            } footer: {
                Text("Sets × rep range. When you hit the top of the range on every set, My Day suggests adding weight.")
            }
            Section {
                Button("Delete this day", role: .destructive) { confirmDelete = true }
            }
        }
        .navigationTitle(day.name.isEmpty ? "Split day" : day.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { EditButton() }
            ToolbarItem(placement: .confirmationAction) { Button("Done") { try? context.save(); dismiss() }.bold() }
        }
        .sheet(isPresented: $showPicker) {
            ExercisePickerView { name in
                let ex = TemplateExercise(name: name, sets: 3, repLow: 8, repHigh: 12, order: (day.sortedExercises.last?.order ?? -1) + 1)
                context.insert(ex)
                ex.day = day
                try? context.save()
            }
        }
        .confirmationDialog("Delete \(day.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { context.delete(day); try? context.save(); dismiss() }
        }
    }
}

struct TemplateExerciseRow: View {
    @Bindable var ex: TemplateExercise
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(ex.name).font(.subheadline.weight(.semibold))
            HStack(spacing: 14) {
                Stepper("\(ex.sets) sets", value: $ex.sets, in: 1...10).fixedSize()
                Spacer()
                Menu {
                    ForEach(Self.ranges, id: \.self) { r in
                        Button("\(r.lo)–\(r.hi)") { ex.repLow = r.lo; ex.repHigh = r.hi }
                    }
                } label: {
                    Text("\(ex.repLow)–\(ex.repHigh) reps").font(.subheadline.weight(.medium))
                }
            }
            .font(.subheadline)
        }
        .padding(.vertical, 2)
    }

    struct RepRange: Hashable { let lo: Int; let hi: Int }
    static let ranges: [RepRange] = [(3, 5), (4, 6), (5, 8), (6, 8), (6, 10), (8, 10), (8, 12), (10, 12), (10, 15), (12, 15), (15, 20)].map { RepRange(lo: $0.0, hi: $0.1) }
}

struct TemplatePickerView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var existing: [SplitDay]
    @State private var pending: SplitTemplate?

    var body: some View {
        NavigationStack {
            List {
                ForEach(SplitTemplate.all) { t in
                    Button { if existing.isEmpty { apply(t) } else { pending = t } } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(t.name).font(.headline)
                            Text(t.summary).font(.subheadline).foregroundStyle(.secondary)
                            Text(t.days.map(\.0).joined(separator: " · ")).font(.caption).foregroundStyle(Theme.accent)
                        }
                        .padding(.vertical, 4)
                    }
                    .foregroundStyle(.primary)
                }
                Section {
                    Text("You can rename days, change weekdays, and add or remove exercises after picking.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Split templates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .confirmationDialog("Replace your current split?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
                Button("Replace", role: .destructive) { if let p = pending { apply(p) } }
            } message: { Text("Your workout history is kept.") }
        }
    }

    private func apply(_ t: SplitTemplate) {
        GymEngine.apply(template: t, context: context, existing: existing)
        dismiss()
    }
}
