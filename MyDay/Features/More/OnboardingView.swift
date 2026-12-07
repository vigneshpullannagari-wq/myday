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
                Text(page < 2 ? "Continue" : "Let's go").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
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
            Text("Your personal assistant for training, school, money and recovery.")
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
            Text("Everything in one place").font(.title.bold()).padding(.bottom, 6)
            feature("sun.max.fill", Theme.accent, "Today", "A daily briefing from your recovery, tasks, study and budget.")
            feature("graduationcap.fill", Color(hex: "8C78FA"), "School", "To-dos by subject, a study calendar and a focus timer.")
            feature("dumbbell.fill", Theme.good, "Gym", "Your split, weight suggestions, rest timer and PRs.")
            feature("waveform.path.ecg", Theme.bad, "WHOOP", "Recovery, sleep, HRV and strain trends.")
            feature("indianrupeesign.circle.fill", Theme.warn, "Money", "Budget tracking with paste-a-bank-SMS.")
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private var permissions: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "bell.badge.fill").font(.system(size: 60)).foregroundStyle(Theme.accent)
            Text("Stay on track").font(.title.bold())
            Text("Allow notifications for your morning briefing, due-date reminders, study sessions and timers. Face ID keeps everything private.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 32)
            Spacer()
            Spacer()
        }
    }

    private func feature(_ icon: String, _ color: Color, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.title2).foregroundStyle(color).frame(width: 36)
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
