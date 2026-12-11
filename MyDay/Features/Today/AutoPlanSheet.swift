import SwiftUI
import SwiftData

struct AutoPlanSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var proposals: [StudyPlanner.Proposal] = []
    @State private var minutes = 60
    @State private var days = 7

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Session length", selection: $minutes) {
                        Text("45 min").tag(45); Text("1 hour").tag(60); Text("90 min").tag(90)
                    }
                    Picker("Plan for", selection: $days) {
                        Text("3 days").tag(3); Text("1 week").tag(7); Text("2 weeks").tag(14)
                    }
                } footer: {
                    Text("Fits sessions into free time (weekdays 4–9 PM, weekends 10–1 and 4–8), around your events and timed plans. Subjects with work due soon, or that you haven't studied in a while, come first.")
                }
                let grouped = Dictionary(grouping: proposals) { $0.start.startOfDay }.sorted { $0.key < $1.key }
                ForEach(grouped, id: \.key) { entry in
                    Section(Fmt.relativeDay(entry.key) + " · " + entry.key.formatted(.dateTime.weekday(.wide))) {
                        ForEach(entry.value) { p in
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 2).fill(Color(hex: SubjectStyle.colorHex(p.subject))).frame(width: 4, height: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(SubjectStyle.short(p.subject)).font(.body.weight(.medium))
                                    Text(p.reason).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Text(Fmt.time.string(from: p.start)).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .swipeActions {
                                Button(role: .destructive) { proposals.removeAll { $0.id == p.id } } label: { Label("Remove", systemImage: "trash") }
                            }
                        }
                    }
                }
                if proposals.isEmpty {
                    Text("No free slots found. Try fewer days or shorter sessions.").foregroundStyle(.secondary)
                }
                Section {
                    Button("Remove Previous Auto-Planned Sessions", role: .destructive) {
                        StudyPlanner.clearAuto(context: context)
                        regenerate()
                    }
                }
            }
            .navigationTitle("Plan My Study")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(proposals.count)") { StudyPlanner.apply(proposals, context: context); dismiss() }
                        .fontWeight(.semibold).disabled(proposals.isEmpty)
                }
            }
            .onAppear(perform: regenerate)
            .onChange(of: minutes) { _, _ in regenerate() }
            .onChange(of: days) { _, _ in regenerate() }
        }
    }

    private func regenerate() {
        proposals = StudyPlanner.propose(days: days, sessionMinutes: minutes, context: context)
    }
}
