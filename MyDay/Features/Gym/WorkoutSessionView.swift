import SwiftUI
import SwiftData

struct WorkoutSessionView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: WorkoutSession
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @Query private var templates: [SplitDay]
    @State private var rest = RestTimer.shared
    @State private var showPicker = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var askUpdateTemplate = false
    @State private var prs: [String]? = nil
    @State private var restEndedTick = 0

    private var template: SplitDay? { templates.first { $0.id == session.templateID } }
    private var current: SetEntry? { GymEngine.currentSet(in: session) }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    progressHeader
                    ForEach(session.exerciseNames, id: \.self) { name in
                        ExerciseSection(session: session, exercise: name, sessions: sessions, currentID: current?.id)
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
                .listSectionSpacing(24)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: current?.id) { _, id in
                    if let id { withAnimation(.snappy) { proxy.scrollTo(id, anchor: .center) } }
                }
            }
            .safeAreaInset(edge: .bottom) { bottomBar.animation(.snappy, value: rest.endDate) }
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
                ExercisePickerView(multiSelect: true) { names in
                    for n in names { GymEngine.addExercise(n, to: session, context: context, sessions: sessions) }
                }
            }
            .confirmationDialog("Finish workout?", isPresented: $confirmFinish, titleVisibility: .visible) {
                Button("Finish Workout") { finish() }
                Button("Keep Going", role: .cancel) {}
            } message: {
                let left = (session.sets ?? []).filter { !$0.isDone }.count
                Text(left > 0 ? "\(left) set\(left == 1 ? "" : "s") not ticked off will be removed." : "All sets done.")
            }
            .confirmationDialog("Update \(template?.name ?? "workout")?", isPresented: $askUpdateTemplate, titleVisibility: .visible) {
                Button("Update Workout") {
                    if let t = template { GymEngine.updateTemplate(t, from: session, context: context) }
                    showSummary()
                }
                Button("Keep It As Is", role: .cancel) { showSummary() }
            } message: {
                Text("Save today's weights, sets and any added exercises so next time starts from here.")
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
                else { Text("\(session.doneSetCount) sets · \(Fmt.number(session.volume)) kg · \(Fmt.duration(seconds: session.duration))") }
            }
            .sensoryFeedback(.success, trigger: restEndedTick)
        }
    }

    @State private var pendingPRs: [String] = []

    private func finish() {
        pendingPRs = GymEngine.finish(session, context: context, sessions: sessions)
        if let t = template, GymEngine.templateChanges(session, template: t) {
            askUpdateTemplate = true
        } else {
            showSummary()
        }
    }

    private func showSummary() { prs = pendingPRs }

    private var progressHeader: some View {
        let total = (session.sets ?? []).count
        let done = session.doneSetCount
        return Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    if let c = current {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("UP NEXT").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text("\(c.exercise) · Set \(c.setIndex + 1)").font(.headline)
                            Text("\(Fmt.weight(c.weight)) kg × \(c.reps)").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("ALL SETS DONE").font(.caption.weight(.semibold)).foregroundStyle(.green)
                            Text("Tap Finish to save").font(.headline)
                        }
                    }
                    Spacer()
                    Text("\(done)/\(total)").font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                        .contentTransition(.numericText())
                }
                ProgressView(value: Double(done), total: Double(max(total, 1)))
                    .tint(.green)
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        if rest.endDate != nil {
            TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                let remaining = rest.remaining(at: ctx.date)
                VStack(spacing: 12) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(remaining > 0 ? "Rest" : "Go").font(.headline)
                            if let c = current {
                                Text("Next: \(c.exercise) · set \(c.setIndex + 1)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        Spacer()
                        Text(Fmt.timer(Int(remaining.rounded(.up))))
                            .font(.system(size: 44, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                            .foregroundStyle(remaining > 0 ? Color.primary : .green)
                    }
                    ProgressView(value: max(0, rest.duration - remaining), total: max(rest.duration, 1))
                        .tint(remaining > 0 ? Color.accentColor : .green)
                    HStack(spacing: 10) {
                        Button("−15s") { rest.add(-15) }.buttonStyle(.bordered)
                        Button("+15s") { rest.add(15) }.buttonStyle(.bordered)
                        Spacer()
                        Button(remaining > 0 ? "Skip Rest" : "Start Set") { rest.stop() }
                            .buttonStyle(.borderedProminent)
                    }
                    .buttonBorderShape(.capsule)
                }
                .padding(16)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .padding(.horizontal)
                .padding(.bottom, 4)
                .onChange(of: remaining <= 0) { _, ended in if ended { restEndedTick += 1 } }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct ExerciseSection: View {
    @Environment(\.modelContext) private var context
    @State private var plateWeight: Double?
    let session: WorkoutSession
    let exercise: String
    let sessions: [WorkoutSession]
    let currentID: UUID?

    var body: some View {
        let sets = session.sortedSets.filter { $0.exercise == exercise }
        let last = GymEngine.lastSets(for: exercise, before: session.start, sessions: sessions)
        let low = sets.first?.repLow ?? 8, high = sets.first?.repHigh ?? 12
        let sug = GymEngine.suggestion(for: exercise, repLow: low, repHigh: high, sessions: sessions.filter { $0.id != session.id })
        let allDone = !sets.isEmpty && sets.allSatisfy(\.isDone)
        Section {
            HStack {
                Text("Set").frame(width: 34, alignment: .leading)
                Text("kg").frame(maxWidth: .infinity)
                Text("Reps").frame(maxWidth: .infinity)
                Color.clear.frame(width: 40, height: 1)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            ForEach(sets) { s in
                SetRowView(set: s, session: session, isCurrent: s.id == currentID)
                    .id(s.id)
                    .listRowBackground(s.id == currentID ? Color.accentColor.opacity(0.12) : nil)
                    .swipeActions { Button(role: .destructive) { context.delete(s); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
            }
            Button { GymEngine.addSet(to: exercise, in: session, context: context) } label: {
                Label("Add Set", systemImage: "plus")
            }
        } header: {
            HStack {
                Text(exercise).font(.headline).foregroundStyle(allDone ? .secondary : .primary).textCase(nil)
                if allDone { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                Spacer()
                Menu {
                    Button("Plate Calculator", systemImage: "circle.grid.2x1") { plateWeight = sets.first(where: { !$0.isDone })?.weight ?? sets.last?.weight ?? 60 }
                    Button("Add Set", systemImage: "plus") { GymEngine.addSet(to: exercise, in: session, context: context) }
                    Menu("Rest Time") {
                        ForEach(ExerciseConfigSheet.rests, id: \.self) { r in
                            Button(Fmt.timer(r)) { sets.forEach { $0.restSeconds = r }; try? context.save() }
                        }
                    }
                    Button("Remove Exercise", systemImage: "trash", role: .destructive) {
                        sets.forEach { context.delete($0) }; try? context.save()
                    }
                } label: { Image(systemName: "ellipsis.circle").font(.body) }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 2) {
                if !last.isEmpty {
                    Text("Last time: " + last.map { "\(Fmt.weight($0.weight))×\($0.reps)" }.joined(separator: ", "))
                }
                HStack(spacing: 4) {
                    Text("\(low == high ? "\(low)" : "\(low)–\(high)") reps · rest \(Fmt.timer(sets.first?.restSeconds ?? 90))")
                    if let note = sug.note { Text("· \(note)").foregroundStyle(.green) }
                }
            }
        }
        .sheet(item: Binding(get: { plateWeight.map { PlateTarget(weight: $0) } }, set: { plateWeight = $0?.weight })) { t in
            PlateCalculatorSheet(target: t.weight)
        }
    }
}

struct PlateTarget: Identifiable { let weight: Double; var id: Double { weight } }

struct SetRowView: View {
    @Environment(\.modelContext) private var context
    @Bindable var set: SetEntry
    let session: WorkoutSession
    let isCurrent: Bool
    @State private var weightText = ""
    @State private var repsText = ""

    var body: some View {
        HStack {
            Text("\(set.setIndex + 1)")
                .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                .frame(width: 34, alignment: .leading)
                .foregroundStyle(set.isDone ? Color.green : (isCurrent ? Color.accentColor : .secondary))
            field($weightText, keyboard: .decimalPad)
            field($repsText, keyboard: .numberPad)
            Button {
                commit()
                withAnimation(.snappy) {
                    if set.isDone {
                        set.isDone = false; set.doneAt = nil
                        try? context.save()
                    } else {
                        GymEngine.complete(set, in: session, context: context)
                    }
                }
            } label: {
                Image(systemName: set.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(set.isDone ? Color.green : (isCurrent ? Color.accentColor : Color(.tertiaryLabel)))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.borderless)
            .frame(width: 40)
            .sensoryFeedback(.success, trigger: set.isDone)
        }
        .opacity(set.isDone ? 0.6 : 1)
        .onAppear {
            weightText = set.weight > 0 ? Fmt.weight(set.weight) : ""
            repsText = set.reps > 0 ? "\(set.reps)" : ""
        }
        .onChange(of: weightText) { _, _ in commit() }
        .onChange(of: repsText) { _, _ in commit() }
    }

    private func field(_ text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        TextField("0", text: text)
            .keyboardType(keyboard)
            .multilineTextAlignment(.center)
            .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
            .padding(.vertical, 8)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .frame(maxWidth: .infinity)
    }

    private func commit() {
        let w = Double(weightText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let r = Int(repsText) ?? 0
        if set.weight != w { set.weight = w }
        if set.reps != r { set.reps = r }
    }
}
