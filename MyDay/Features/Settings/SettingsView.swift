import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage(Prefs.name) private var name = "Vignesh"
    @AppStorage(Prefs.appLock) private var appLock = false
    @AppStorage(Prefs.monthlyBudget) private var budget = 8000.0
    @AppStorage(Prefs.notifyMorning) private var notifyMorning = true
    @AppStorage(Prefs.notifyEvening) private var notifyEvening = true
    @AppStorage(Prefs.notifyDue) private var notifyDue = true
    @AppStorage(Prefs.notifyStudy) private var notifyStudy = true
    @AppStorage(Prefs.notifyScreen) private var notifyScreen = true
    @AppStorage(Prefs.appearance) private var appearance = "light"
    @AppStorage(Prefs.restSeconds) private var restSeconds = 120
    @AppStorage(Prefs.weightStep) private var weightStep = 2.5
    @State private var whoop = WhoopService.shared
    @State private var health = HealthService.shared
    @State private var subjects = Prefs.subjectList
    @State private var newSubject = ""
    @State private var wake = Date()
    @State private var bed = Date()
    @State private var exportURL: URL?
    @State private var confirmReset = false

    var body: some View {
        Form {
            Section("You") {
                TextField("Name", text: $name)
                DatePicker("Wake up", selection: $wake, displayedComponents: .hourAndMinute)
                DatePicker("Bedtime", selection: $bed, displayedComponents: .hourAndMinute)
            }

            Section {
                NavigationLink { WhoopSetupView() } label: {
                    HStack {
                        Label("WHOOP", systemImage: "waveform.path.ecg")
                        Spacer()
                        Text(whoop.isConnected ? "Connected" : "Not connected").foregroundStyle(whoop.isConnected ? Theme.good : .secondary)
                    }
                }
                if HealthService.isAvailable {
                    Button { Task { await health.requestAccess() } } label: {
                        HStack {
                            Label("Apple Health", systemImage: "heart.fill")
                            Spacer()
                            Text(health.isAuthorized ? "Connected" : "Connect").foregroundStyle(health.isAuthorized ? Theme.good : Theme.accent)
                        }
                    }
                    .foregroundStyle(.primary)
                }
            } header: { Text("Connections") }

            Section {
                NavigationLink { AutomationGuideView() } label: {
                    Label("Auto-log Bank SMS, Siri and Action Button", systemImage: "wand.and.stars")
                }
            } header: { Text("Automations") }

            Section("Appearance") {
                Picker("Theme", selection: $appearance) {
                    Text("Light").tag("light")
                    Text("Match iPhone").tag("system")
                    Text("Dark").tag("dark")
                }
            }

            Section {
                Toggle(isOn: $appLock) { Label("Lock with \(AppLock.shared.biometryName)", systemImage: "faceid") }
            } header: { Text("Privacy") } footer: { Text("All your data stays on this iPhone.") }

            Section("Notifications") {
                Toggle("Morning briefing", isOn: $notifyMorning)
                Toggle("Evening wrap-up", isOn: $notifyEvening)
                Toggle("Due-date reminders", isOn: $notifyDue)
                Toggle("Study session start", isOn: $notifyStudy)
                Toggle("Screen time reminder", isOn: $notifyScreen)
            }

            Section("Money") {
                HStack {
                    Text("Monthly budget")
                    Spacer()
                    TextField("", value: $budget, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 100)
                }
            }

            Section("Gym") {
                Stepper("Rest timer: \(Fmt.timer(restSeconds))", value: $restSeconds, in: 30...600, step: 15)
                Picker("Weight jump", selection: $weightStep) {
                    Text("1 kg").tag(1.0); Text("1.25 kg").tag(1.25); Text("2.5 kg").tag(2.5); Text("5 kg").tag(5.0)
                }
            }

            Section {
                ForEach(subjects, id: \.self) { s in
                    Label(s, systemImage: SubjectStyle.icon(s)).foregroundStyle(Color(hex: SubjectStyle.colorHex(s)))
                }
                .onDelete { subjects.remove(atOffsets: $0); Prefs.setSubjects(subjects) }
                .onMove { subjects.move(fromOffsets: $0, toOffset: $1); Prefs.setSubjects(subjects) }
                HStack {
                    TextField("Add subject", text: $newSubject)
                    Button("Add") {
                        let s = newSubject.trimmingCharacters(in: .whitespaces)
                        guard !s.isEmpty, !subjects.contains(s) else { return }
                        subjects.append(s); Prefs.setSubjects(subjects); newSubject = ""
                    }
                }
            } header: { Text("School subjects") }

            Section {
                Button { exportURL = Backup.export(context: context) } label: { Label("Export backup (JSON)", systemImage: "square.and.arrow.up") }
                if let exportURL {
                    ShareLink(item: exportURL) { Label("Share \(exportURL.lastPathComponent)", systemImage: "doc") }
                }
                Button("Erase all My Day data", role: .destructive) { confirmReset = true }
            } header: { Text("Data") } footer: {
                Text("My Day 1.0 · built for Vignesh")
            }
        }
        .navigationTitle("Settings")
        .toolbar { EditButton() }
        .onAppear(perform: loadTimes)
        .onChange(of: wake) { _, v in saveTime(v, Prefs.wakeHour, Prefs.wakeMinute) }
        .onChange(of: bed) { _, v in saveTime(v, Prefs.bedHour, Prefs.bedMinute) }
        .onChange(of: notifyMorning) { _, _ in NotificationService.rescheduleAll(context: context) }
        .onChange(of: notifyEvening) { _, _ in NotificationService.rescheduleAll(context: context) }
        .onChange(of: notifyDue) { _, _ in NotificationService.rescheduleAll(context: context) }
        .onChange(of: notifyStudy) { _, _ in NotificationService.rescheduleAll(context: context) }
        .confirmationDialog("Erase everything?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Erase all data", role: .destructive) { Backup.eraseAll(context: context) }
        } message: { Text("Tasks, habits, workouts, money and notes will be deleted. This can't be undone.") }
    }

    private func loadTimes() {
        let d = UserDefaults.standard
        wake = Calendar.current.date(bySettingHour: d.integer(forKey: Prefs.wakeHour), minute: d.integer(forKey: Prefs.wakeMinute), second: 0, of: Date()) ?? Date()
        bed = Calendar.current.date(bySettingHour: d.integer(forKey: Prefs.bedHour), minute: d.integer(forKey: Prefs.bedMinute), second: 0, of: Date()) ?? Date()
    }

    private func saveTime(_ date: Date, _ hk: String, _ mk: String) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        UserDefaults.standard.set(c.hour ?? 0, forKey: hk)
        UserDefaults.standard.set(c.minute ?? 0, forKey: mk)
        NotificationService.rescheduleAll(context: context)
    }
}

@MainActor
enum Backup {
    static func export(context: ModelContext) -> URL? {
        let iso = ISO8601DateFormatter()
        func d(_ x: Date?) -> String { x.map { iso.string(from: $0) } ?? "" }
        var out: [String: Any] = ["app": "My Day", "exportedAt": d(Date())]
        out["tasks"] = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).map {
            ["title": $0.title, "notes": $0.notes, "due": d($0.due), "subject": $0.subject ?? "", "done": $0.isDone] as [String: Any]
        }
        out["events"] = ((try? context.fetch(FetchDescriptor<PlanEvent>())) ?? []).map {
            ["title": $0.title, "kind": $0.kind, "subject": $0.subject ?? "", "start": d($0.start), "end": d($0.end)] as [String: Any]
        }
        out["notes"] = ((try? context.fetch(FetchDescriptor<Note>())) ?? []).map { ["text": $0.text, "updated": d($0.updatedAt)] as [String: Any] }
        out["expenses"] = ((try? context.fetch(FetchDescriptor<Expense>())) ?? []).map {
            ["amount": $0.amount, "category": $0.category, "method": $0.method, "note": $0.note, "date": d($0.date), "income": $0.isIncome] as [String: Any]
        }
        out["habits"] = ((try? context.fetch(FetchDescriptor<Habit>())) ?? []).map { h in
            ["name": h.name, "target": h.target, "unit": h.unit, "logs": (h.logs ?? []).map { ["day": d($0.day), "value": $0.value] as [String: Any] }] as [String: Any]
        }
        out["workouts"] = ((try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []).map { s in
            ["day": s.dayName, "start": d(s.start), "end": d(s.end), "sets": s.sortedSets.map { ["exercise": $0.exercise, "weight": $0.weight, "reps": $0.reps, "done": $0.isDone] as [String: Any] }] as [String: Any]
        }
        out["studyLogs"] = ((try? context.fetch(FetchDescriptor<StudyLog>())) ?? []).map { ["subject": $0.subject, "start": d($0.start), "minutes": $0.minutes] as [String: Any] }
        guard let data = try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]) else { return nil }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MyDay-backup-\(f.string(from: Date())).json")
        try? data.write(to: url)
        return url
    }

    static func eraseAll(context: ModelContext) {
        try? context.delete(model: SetEntry.self)
        try? context.delete(model: WorkoutSession.self)
        try? context.delete(model: TemplateExercise.self)
        try? context.delete(model: SplitDay.self)
        try? context.delete(model: HabitLog.self)
        try? context.delete(model: Habit.self)
        try? context.delete(model: Expense.self)
        try? context.delete(model: Note.self)
        try? context.delete(model: StudyLog.self)
        try? context.delete(model: PlanEvent.self)
        try? context.delete(model: TaskItem.self)
        try? context.save()
        UserDefaults.standard.set(false, forKey: Prefs.didSeed)
        Seeder.seedIfNeeded(context)
    }
}


struct AutomationGuideView: View {
    var body: some View {
        List {
            Section {
                step(1, "Open the Shortcuts app → Automation → New Automation → Message.")
                step(2, "Message Contains: debited. Leave Sender empty. Choose Run Immediately.")
                step(3, "Tap Next → New Blank Automation → Add Action → search \"My Day\" → Log bank SMS.")
                step(4, "Tap the Message text field and pick Shortcut Input → Content. Done.")
                step(5, "Repeat with Message Contains: credited, to log money you receive.")
            } header: {
                Text("Log expenses from bank SMS automatically")
            } footer: {
                Text("Every UPI or card debit SMS is added to Money with the amount, shop and a guessed category. OTPs and declined payments are ignored, and duplicates are skipped.")
            }
            Section {
                step(1, "Say \"Hey Siri, tell My Day\", then say what to add: \"250 Swiggy\", \"ate 2 roti\", \"gym at 6\".")
                step(2, "Action button: Settings → Action Button → Shortcut → My Day → Tell My Day.")
                step(3, "Also available: Log water, Log protein, Start study timer.")
            } header: {
                Text("Siri and the Action Button")
            }
            Section {
                step(1, "Home Screen: long-press → Edit → Add Widget → My Day. Pick Today, Food & Water, or Bedtime.")
                step(2, "Lock Screen: long-press → Customize → Lock Screen → add Recovery, Next up, or Bedtime.")
            } header: { Text("Widgets") }
        }
        .navigationTitle("Automations")
    }

    private func step(_ n: Int, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(.caption.bold()).foregroundStyle(.white).frame(width: 22, height: 22).background(Theme.accent, in: Circle())
            Text(t).font(.subheadline)
        }
        .padding(.vertical, 2)
    }
}
