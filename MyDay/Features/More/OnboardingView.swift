import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @AppStorage(Prefs.onboarded) private var onboarded = false
    @AppStorage(Prefs.name) private var name = "Vignesh"
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                features.tag(1)
                permissions.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button {
                if page < 2 { withAnimation { page += 1 } }
                else { finish() }
            } label: {
                Text(page < 2 ? "Continue" : "Get Started").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .interactiveDismissDisabled()
    }

    private var welcome: some View {
        VStack(spacing: 20) {
            Spacer()
            ZStack {
                Ring(progress: 0.78, color: Theme.accent, lineWidth: 16).frame(width: 120, height: 120)
                Circle().fill(Theme.mint).frame(width: 30, height: 30)
            }
            Text("My Day").font(.system(size: 44, weight: .bold, design: .rounded))
            Text("Your day, school, training and recovery in one place.")
                .font(.title3).multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 32)
            TextField("Your name", text: $name)
                .multilineTextAlignment(.center)
                .font(.title3.weight(.semibold))
                .padding(12)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 60)
            Spacer()
            Spacer()
        }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer()
            Text("What's inside").font(.largeTitle.bold()).padding(.bottom, 6)
            feature("sun.max.fill", .orange, "Today", "Recovery, plan and to-dos at a glance.")
            feature("graduationcap.fill", .purple, "School", "To-dos by subject, study calendar, focus timer.")
            feature("dumbbell.fill", .green, "Gym", "Your split, suggested weights, rest timer, PRs.")
            feature("waveform.path.ecg", .pink, "WHOOP", "Recovery, sleep, HRV and strain.")
            feature("indianrupeesign", .teal, "Money", "Budget, categories, paste a bank SMS.")
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private var permissions: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "bell.badge.fill").font(.system(size: 60)).foregroundStyle(Theme.accent)
            Text("Notifications").font(.largeTitle.bold())
            Text("Morning summary, due dates, study sessions and timers. You can change these anytime in Settings.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 32)
            Spacer()
            Spacer()
        }
    }

    private func feature(_ icon: String, _ color: Color, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            IconTile(systemName: icon, color: color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func finish() {
        Task {
            await NotificationService.requestAuthorization()
            NotificationService.rescheduleAll(context: context)
            onboarded = true
        }
    }
}
