import SwiftUI
import SwiftData

struct MoreView: View {
    @State private var router = AppRouter.shared
    @State private var path = NavigationPath()
    @State private var whoop = WhoopService.shared
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Query(sort: \Note.updatedAt, order: .reverse) private var notes: [Note]

    enum Dest: String, Hashable { case money, habits, body, notes, review, settings }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    row(.money, "Money", "indianrupeesign", .green, detail: monthSpent)
                    row(.habits, "Habits", "flame.fill", .orange, detail: habitsDone)
                    row(.body, "Body", "heart.fill", .pink, detail: whoop.todayRecovery?.score?.recoveryScore.map { "\(Int($0))% recovery" })
                    row(.notes, "Notes", "note.text", .yellow, detail: notes.isEmpty ? nil : "\(notes.count)")
                }
                Section {
                    row(.review, "Weekly Review", "chart.bar.xaxis", .indigo, detail: nil)
                }
                Section {
                    row(.settings, "Settings", "gearshape.fill", .gray, detail: nil)
                }
            }
            .navigationTitle("More")
            .navigationDestination(for: Dest.self) { d in
                switch d {
                case .money: MoneyView()
                case .habits: HabitsView()
                case .body: BodyView()
                case .notes: NotesView()
                case .review: WeeklyReviewView()
                case .settings: SettingsView()
                }
            }
            .onAppear {
                if let screen = DemoData.requestedScreen, path.isEmpty, let d = Dest(rawValue: screen) { path.append(d) }
                consumeDestination()
            }
            .onChange(of: router.moreDestination) { _, _ in consumeDestination() }
            .onChange(of: router.showAddExpense) { _, show in
                if show && path.isEmpty { path.append(Dest.money) }
            }
        }
    }

    private func consumeDestination() {
        guard let s = router.moreDestination, let d = Dest(rawValue: s) else { return }
        router.moreDestination = nil
        path = NavigationPath()
        path.append(d)
    }

    private var monthSpent: String? {
        let start = Date().startOfMonth
        let spent = expenses.filter { !$0.isIncome && $0.date >= start }.reduce(0) { $0 + $1.amount }
        return spent > 0 ? Fmt.money(spent) : nil
    }

    private var habitsDone: String? {
        let active = habits.filter { !$0.isArchived }
        guard !active.isEmpty else { return nil }
        return "\(active.filter { $0.isComplete(on: Date()) }.count) of \(active.count)"
    }

    private func row(_ d: Dest, _ title: String, _ icon: String, _ color: Color, detail: String?) -> some View {
        NavigationLink(value: d) {
            HStack(spacing: 12) {
                IconTile(systemName: icon, color: color)
                Text(title)
                Spacer()
                if let detail { Text(detail).foregroundStyle(.secondary).monospacedDigit() }
            }
        }
    }
}
