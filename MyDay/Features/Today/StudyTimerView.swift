import SwiftUI
import SwiftData

struct StudyTimerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \StudyLog.start, order: .reverse) private var logs: [StudyLog]
    @State private var timer = StudyTimer.shared
    @State private var subject = Prefs.subjectList.first ?? "Study"
    @AppStorage(Prefs.focusMinutes) private var focusMinutes = 25
    @AppStorage(Prefs.breakMinutes) private var breakMinutes = 5

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let color = Color(hex: SubjectStyle.colorHex(timer.phase == .idle ? subject : timer.subject))
                VStack(spacing: 24) {
                    if timer.phase == .idle { subjectPicker }

                    ZStack {
                        let total = timer.phase == .idle ? Double(focusMinutes * 60) : timer.totalSeconds
                        let remaining = timer.phase == .idle ? total : timer.remaining(at: ctx.date)
                        Ring(progress: timer.phase == .idle ? 1 : remaining / max(total, 1), color: timer.phase == .rest ? Color.teal : color, lineWidth: 14)
                        VStack(spacing: 6) {
                            Text(timer.phase == .rest ? "Break" : (timer.phase == .focus ? SubjectStyle.short(timer.subject) : "Focus"))
                                .font(.headline).foregroundStyle(.secondary)
                            Text(Fmt.timer(Int(remaining.rounded(.up))))
                                .font(.system(size: 64, weight: .semibold, design: .rounded).monospacedDigit())
                                .contentTransition(.numericText(countsDown: true))
                            if timer.isPaused { Text("Paused").font(.subheadline).foregroundStyle(Theme.warn) }
                        }
                    }
                    .frame(width: 270, height: 270)
                    .padding(.top, 8)

                    controls(color: color)

                    if timer.phase == .idle { lengthPicker }

                    todaySummary
                    Spacer(minLength: 0)
                }
                .padding()
                .onChange(of: Int(ctx.date.timeIntervalSince1970)) { _, _ in timer.tick(now: ctx.date) }
            }
            .navigationTitle("Focus")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var subjectPicker: some View {
        Menu {
            Picker("Subject", selection: $subject) {
                ForEach(Prefs.subjectList, id: \.self) { s in Label(s, systemImage: SubjectStyle.icon(s)).tag(s) }
            }
        } label: {
            HStack(spacing: 6) {
                Circle().fill(Color(hex: SubjectStyle.colorHex(subject))).frame(width: 8, height: 8)
                Text(subject).font(.headline)
                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Color(.tertiarySystemFill), in: Capsule())
        }
    }

    @ViewBuilder
    private func controls(color: Color) -> some View {
        HStack(spacing: 16) {
            switch timer.phase {
            case .idle:
                Button {
                    timer.start(subject: subject)
                } label: {
                    Text("Start").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(color).controlSize(.large)
            case .focus:
                Button { timer.isPaused ? timer.resume() : timer.pause() } label: {
                    Label(timer.isPaused ? "Resume" : "Pause", systemImage: timer.isPaused ? "play.fill" : "pause.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(color).controlSize(.large)
                Button(role: .destructive) { timer.stop() } label: {
                    Label("Stop", systemImage: "stop.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
            case .rest:
                Button { timer.skipBreak() } label: {
                    Label("Next block", systemImage: "forward.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(color).controlSize(.large)
                Button { timer.stop(logPartial: false) } label: {
                    Label("Finish", systemImage: "checkmark").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
            }
        }
        .sensoryFeedback(.impact, trigger: timer.phase)
    }

    private var lengthPicker: some View {
        Picker("Length", selection: Binding(get: { focusMinutes }, set: { v in
            focusMinutes = v
            breakMinutes = v >= 90 ? 15 : (v >= 45 ? 10 : 5)
        })) {
            Text("25 min").tag(25)
            Text("45 min").tag(45)
            Text("60 min").tag(60)
            Text("90 min").tag(90)
        }
        .pickerStyle(.segmented)
    }

    private var todaySummary: some View {
        let today = logs.filter { $0.start.isSameDay(as: Date()) }
        let total = today.reduce(0) { $0 + $1.minutes }
        return HStack {
            Spacer()
            Text("Today: \(Fmt.duration(seconds: Double(total * 60))) · \(today.count) \(today.count == 1 ? "session" : "sessions")")
                .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            Spacer()
        }
    }
}
