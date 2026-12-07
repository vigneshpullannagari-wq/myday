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
            List {
                ForEach(session.exerciseNames, id: \.self) { name in
                    ExerciseSection(session: session, exercise: name, sessions: sessions)
                }
                Section {
                    Button { showPicker = true } label: { Label("Add Exercise", systemImage: "plus.circle.fill") }
                }
                Section("Notes") {
                    TextField("How did it feel?", text: $session.notes, axis: .vertical)
                }
                Section {
                    Button("Discard Workout", role: .destructive) { confirmDiscard = true }
                }
            }
            .listSectionSpacing(.compact)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { bottomBar }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "chevron.down") }
                }
                ToolbarItem(placement: .principal) {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        VStack(spacing: 0) {
                            Text(session.dayName).font(.headline)
                            Text(Fmt.timer(Int(ctx.date.timeIntervalSince(session.start)))).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Finish") { confirmFinish = true }
                        .fontWeight(.semibold)
                        .disabled(session.doneSetCount == 0)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                }
            }
            .sheet(isPresented: $showPicker) {
                ExercisePickerView { name in GymEngine.addExercise(name, to: session, context: context, sessions: sessions) }
            }
            .confirmationDialog("Finish workout?", isPresented: $confirmFinish, titleVisibility: .visible) {
                Button("Finish Workout") { prs = GymEngine.finish(session, context: context, sessions: sessions) }
                Button("Keep Going", role: .cancel) {}
            } message: {
                Text("\(session.doneSetCount) sets logged. Sets you didn't tick off are removed.")
            }
            .confirmationDialog("Discard this workout?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) {
                    RestTimer.shared.stop()
                    context.delete(session); try? context.save(); dismiss()
                }
            }
            .alert(prs?.isEmpty == false ? "New Personal Best" : "Workout Saved", isPresented: Binding(get: { prs != nil }, set: { if !$0 { prs = nil; dismiss() } })) {
                Button("OK") { prs = nil; dismiss() }
            } message: {
                if let p = prs, !p.isEmpty { Text(p.joined(separator: ", ")) }
                else { Text("\(session.doneSetCount) sets · \(Fmt.number(session.volume)) kg") }
            }
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        if rest.endDate != nil {
            TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                let remaining = rest.remaining(at: ctx.date)
                HStack(spacing: 14) {
                    ZStack {
                        Circle().stroke(Color.primary.opacity(0.12), lineWidth: 4)
                        Circle().trim(from: 0, to: remaining / max(rest.duration, 1))
                            .stroke(remaining > 0 ? Color.accentColor : .green, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(remaining > 0 ? "Rest" : "Next set").font(.subheadline.weight(.semibold))
                        Text(Fmt.timer(Int(remaining.rounded(.up))))
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                    }
                    Spacer()
                    Button("+30s") { rest.add(30) }.buttonStyle(.bordered).buttonBorderShape(.capsule)
                    Button { rest.stop() } label: { Image(systemName: "xmark") }.buttonStyle(.bordered).buttonBorderShape(.circle)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal)
                .padding(.bottom, 4)
                .sensoryFeedback(.warning, trigger: remaining <= 0)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct ExerciseSection: View {
    @Environment(\.modelContext) private var context
    let session: WorkoutSession
    let exercise: String
    let sessions: [WorkoutSession]

    var body: some View {
        let sets = session.sortedSets.filter { $0.exercise == exercise }
        let last = GymEngine.lastSets(for: exercise, before: session.start, sessions: sessions)
        let low = sets.first?.repLow ?? 8, high = sets.first?.repHigh ?? 12
        let sug = GymEngine.suggestion(for: exercise, repLow: low, repHigh: high, sessions: sessions.filter { $0.id != session.id })
        Section {
            HStack {
                Text("Set").frame(width: 34, alignment: .leading)
                Text("kg").frame(maxWidth: .infinity)
                Text("Reps").frame(maxWidth: .infinity)
                Color.clear.frame(width: 36, height: 1)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            ForEach(sets) { s in
                SetRowView(set: s)
                    .swipeActions { Button(role: .destructive) { context.delete(s); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
            }
            Button { GymEngine.addSet(to: exercise, in: session, context: context) } label: {
                Label("Add Set", systemImage: "plus")
            }
        } header: {
            HStack {
                Text(exercise).font(.headline).foregroundStyle(.primary).textCase(nil)
                Spacer()
                Menu {
                    Button("Add Set", systemImage: "plus") { GymEngine.addSet(to: exercise, in: session, context: context) }
                    Button("Remove Exercise", systemImage: "trash", role: .destructive) {
                        sets.forEach { context.delete($0) }; try? context.save()
                    }
                } label: { Image(systemName: "ellipsis.circle").font(.body) }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 2) {
                if !last.isEmpty {
                    Text("Last time: " + last.map { "\(Fmt.weight($0.weight)) × \($0.reps)" }.joined(separator: ", "))
                }
                HStack(spacing: 4) {
                    Text("\(low)–\(high) reps")
                    if let note = sug.note { Text("· \(note)").foregroundStyle(.green) }
                }
            }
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
                .foregroundStyle(set.isDone ? Color.green : .secondary)
            TextField("0", text: $weightText)
                .keyboardType(.decimalPad)
                .focused($focus, equals: .weight)
                .multilineTextAlignment(.center)
                .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
                .padding(.vertical, 8)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity)
            TextField("0", text: $repsText)
                .keyboardType(.numberPad)
                .focused($focus, equals: .reps)
                .multilineTextAlignment(.center)
                .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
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
                    .foregroundStyle(set.isDone ? Color.green : .secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .frame(width: 36)
            .sensoryFeedback(.success, trigger: set.isDone)
        }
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
