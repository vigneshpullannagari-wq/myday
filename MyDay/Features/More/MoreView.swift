import SwiftUI
import SwiftData

struct MoreView: View {
    @State private var router = AppRouter.shared
    @State private var path = NavigationPath()

    enum Dest: Hashable { case money, habits, body, notes, review, settings }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 14) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        tile("Money", "indianrupeesign.circle.fill", Theme.good, .money)
                        tile("Habits", "flame.fill", Theme.accent, .habits)
                        tile("Body", "waveform.path.ecg", Theme.bad, .body)
                        tile("Notes", "note.text", Color(hex: "F5C431"), .notes)
                    }
                    NavigationLink(value: Dest.review) {
                        row("Weekly review", "chart.bar.doc.horizontal.fill", Color(hex: "8C78FA"), "Your week in numbers")
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: Dest.settings) {
                        row("Settings", "gearshape.fill", .gray, "WHOOP, notifications, Face ID, targets")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal)
                .padding(.top, 6)
            }
            .background(Color(.systemGroupedBackground))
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
                guard path.isEmpty, let screen = DemoData.requestedScreen else { return }
                let map: [String: Dest] = ["money": .money, "habits": .habits, "body": .body, "notes": .notes, "review": .review, "settings": .settings]
                if let d = map[screen] { path.append(d) }
            }
            .onChange(of: router.showAddExpense) { _, show in
                if show && path.isEmpty { path.append(Dest.money) }
            }
        }
    }

    private func tile(_ title: String, _ icon: String, _ color: Color, _ dest: Dest) -> some View {
        NavigationLink(value: dest) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                    .frame(width: 44, height: 44)
                    .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(title).font(.headline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func row(_ title: String, _ icon: String, _ color: Color, _ sub: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title3).foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(sub).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
