import SwiftUI
import SwiftData

struct WorkoutSessionView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: WorkoutSession
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var rest = RestTimer.shared
    @State private var showPicker = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var prs: [String]? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(session.exerciseNames, id: \.self) { name in
                        ExerciseBlock(session: session, exercise: name, sessions: sessions)
                    }
                    Button { showPicker = true } label: {
                        Label("Add exercise", systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered).controlSize(.large)

                    TextField("Workout notes", text: $session.notes, axis: .vertical)
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                    Button { confirmFinish = true } label: {
                        Label("Finish workout", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(session.doneSetCount == 0)

                    Button("Discard workout", role: .destructive) { confirmDiscard = true }
                        .font(.subheadline)
                        .padding(.top, 4)
                }
                .padding()
                .padding(.bottom, 90)
            }
            .background(Color(.systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { restBar }
            .navigationTitle(session.dayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "chevron.down") }
                }
                ToolbarItem(placement: .principal) {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        VStack(spacing: 0) {
                            Text(session.dayName).font(.headline)
                            Text(Fmt.timer(Int(ctx.date.timeIntervalSince(session.start)))).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                }
                ToolbarItem(placement: .keyboard) {
                    HStack { Spacer(); Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
                }
            }
            .sheet(isPresented: $showPicker) {
                ExercisePickerView { name in
                    GymEngine.addExercise(name, to: session, context: context, sessions: sessions)
                }
            }
            .confirmationDialog("Finish workout?", isPresented: $confirmFinish, titleVisibility: .visible) {
                Button("Finish") { prs = GymEngine.finish(session, context: context, sessions: sessions) }
                Button("Keep going", role: .cancel) {}
            } message: {
                Text("\(session.doneSetCount) sets logged. Unticked sets will be removed.")
            }
            .confirmationDialog("Discard this workout?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) {
                    RestTimer.shared.stop()
                    context.delete(session); try? context.save(); dismiss()
                }
            }
            .alert(prs?.isEmpty == false ? "New PR! 🏆" : "Workout saved 💪", isPresented: Binding(get: { prs != nil }, set: { if !$0 { prs = nil; dismiss() } })) {
                Button("Nice") { prs = nil; dismiss() }
            } message: {
                if let p = prs, !p.isEmpty { Text("You set a personal best on \(p.joined(separator: ", ")).") }
                else { Text("\(session.doneSetCount) sets · \(Fmt.number(session.volume)) kg total volume.") }
            }
        }
    }

    @ViewBuilder
    private var restBar: some View {
        if rest.endDate != nil {
            TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                let remaining = rest.remaining(at: ctx.date)
                HStack(spacing: 14) {
                    Image(systemName: remaining > 0 ? "timer" : "bell.fill").font(.title3)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(remaining > 0 ? "Rest" : "Go! Next set").font(.subheadline.weight(.semibold))
                        ProgressView(value: max(0, rest.duration - remaining), total: max(rest.duration, 1)).tint(.white)
                    }
                    Text(Fmt.timer(Int(remaining.rounded(.up)))).font(.title2.bold().monospacedDigit())
                    Button { rest.add(30) } label: { Text("+30").font(.subheadline.bold()) }.buttonStyle(.bordered).tint(.white)
                    Button { rest.stop() } label: { Image(systemName: "xmark") }.buttonStyle(.bordered).tint(.white)
                }
                .foregroundStyle(.white)
                .padding(14)
                .background(remaining > 0 ? Theme.accent : Theme.good, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal)
                .padding(.bottom, 6)
                .sensoryFeedback(.warning, trigger: remaining <= 0)
            }
        }
    }
}

struct ExerciseBlock: View {
    @Environment(\.modelContext) private var context
    let session: WorkoutSession
    let exercise: String
    let sessions: [WorkoutSession]

    var body: some View {
        let sets = session.sortedSets.filter { $0.exercise == exercise }
        let last = GymEngine.lastSets(for: exercise, before: session.start, sessions: sessions)
        let low = sets.first?.repLow ?? 8, high = sets.first?.repHigh ?? 12
        let sug = GymEngine.suggestion(for: exercise, repLow: low, repHigh: high, sessions: sessions.filter { $0.id != session.id })
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text(exercise).font(.headline)
                Spacer()
                if let note = sug.note {
                    Text(note).font(.caption.weight(.semibold)).foregroundStyle(Theme.good)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.good.opacity(0.12), in: Capsule())
                }
                Menu {
                    Button { GymEngine.addSet(to: exercise, in: session, context: context) } label: { Label("Add set", systemImage: "plus") }
                    Button(role: .destructive) {
                        sets.forEach { context.delete($0) }; try? context.save()
                    } label: { Label("Remove exercise", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis").padding(6) }
            }
            HStack(spacing: 10) {
                Text("\(low)–\(high) reps").font(.caption).foregroundStyle(.secondary)
                if !last.isEmpty {
                    Text("Last: " + last.map { "\(Fmt.weight($0.weight))×\($0.reps)" }.joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            HStack {
                Text("SET").frame(width: 34, alignment: .leading)
                Text("KG").frame(maxWidth: .infinity)
                Text("REPS").frame(maxWidth: .infinity)
                Text("").frame(width: 40)
            }
            .font(.caption2.bold()).foregroundStyle(.secondary)
            ForEach(sets) { s in SetRowView(set: s) }
            Button { GymEngine.addSet(to: exercise, in: session, context: context) } label: {
                Label("Add set", systemImage: "plus").font(.subheadline.weight(.medium))
            }
            .padding(.top, 2)
        }
    }
}

struct SetRowView: View {
    @Environment(\.modelContext) private var context
    @Bindable var set: SetEntry
    @State private var weightText = ""
    @State private var repsText = ""
    @FocusState private var focus: Field?
    enum Field { case weight, reps }

    var body: some View {
        HStack {
            Text("\(set.setIndex + 1)")
                .font(.subheadline.bold().monospacedDigit())
                .frame(width: 34, alignment: .leading)
                .foregroundStyle(set.isDone ? Theme.good : .secondary)
            TextField("0", text: $weightText)
                .keyboardType(.decimalPad)
                .focused($focus, equals: .weight)
                .multilineTextAlignment(.center)
                .font(.body.monospacedDigit().weight(.semibold))
                .padding(.vertical, 8)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity)
            TextField("0", text: $repsText)
                .keyboardType(.numberPad)
                .focused($focus, equals: .reps)
                .multilineTextAlignment(.center)
                .font(.body.monospacedDigit().weight(.semibold))
                .padding(.vertical, 8)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity)
            Button {
                commit()
                withAnimation(.snappy) { set.isDone.toggle() }
                try? context.save()
                if set.isDone { RestTimer.shared.start() }
            } label: {
                Image(systemName: set.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.isDone ? Theme.good : .secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .frame(width: 40)
            .sensoryFeedback(.success, trigger: set.isDone)
        }
        .padding(.vertical, 2)
        .background(set.isDone ? Theme.good.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 10))
        .onAppear {
            weightText = set.weight > 0 ? Fmt.weight(set.weight) : ""
            repsText = set.reps > 0 ? "\(set.reps)" : ""
        }
        .onChange(of: focus) { _, _ in commit() }
        .onChange(of: weightText) { _, _ in commit() }
        .onChange(of: repsText) { _, _ in commit() }
    }

    private func commit() {
        let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let r = Int(repsText) ?? 0
        if set.weight != w { set.weight = w }
        if set.reps != r { set.reps = r }
    }
}

struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    var onPick: (String) -> Void

    var body: some View {
        NavigationStack {
            List {
                if !search.isEmpty && !ExerciseLibrary.all.contains(where: { $0.localizedCaseInsensitiveCompare(search) == .orderedSame }) {
                    Button { onPick(search.trimmingCharacters(in: .whitespaces)); dismiss() } label: {
                        Label("Add \"\(search)\"", systemImage: "plus.circle.fill")
                    }
                }
                ForEach(ExerciseLibrary.groups, id: \.0) { entry in
                    let group = entry.0
                    let items = entry.1
                    let filtered = search.isEmpty ? items : items.filter { $0.localizedCaseInsensitiveContains(search) }
                    if !filtered.isEmpty {
                        Section(group) {
                            ForEach(filtered, id: \.self) { name in
                                Button(name) { onPick(name); dismiss() }.foregroundStyle(.primary)
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search or type a new exercise")
            .navigationTitle("Add exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
