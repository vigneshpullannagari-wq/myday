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
                        Ring(progress: timer.phase == .idle ? 1 : remaining / max(total, 1), color: timer.phase == .rest ? Theme.mint : color, lineWidth: 18)
                        VStack(spacing: 6) {
                            Text(timer.phase == .rest ? "Break" : (timer.phase == .focus ? SubjectStyle.short(timer.subject) : "Ready"))
                                .font(.headline).foregroundStyle(.secondary)
                            Text(Fmt.timer(Int(remaining.rounded(.up))))
                                .font(.system(size: 60, weight: .bold, design: .rounded).monospacedDigit())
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
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Prefs.subjectList, id: \.self) { s in
                    let c = Color(hex: SubjectStyle.colorHex(s))
                    Button { subject = s } label: {
                        Label(SubjectStyle.short(s), systemImage: SubjectStyle.icon(s))
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .foregroundStyle(subject == s ? .white : c)
                            .background(subject == s ? c : c.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private func controls(color: Color) -> some View {
        HStack(spacing: 16) {
            switch timer.phase {
            case .idle:
                Button {
                    timer.start(subject: subject)
                } label: {
                    Label("Start \(focusMinutes) min", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).tint(color).controlSize(.large)
            case .focus:
                Button { timer.isPaused ? timer.resume() : timer.pause() } label: {
                    Label(timer.isPaused ? "Resume" : "Pause", systemImage: timer.isPaused ? "play.fill" : "pause.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).tint(color).controlSize(.large)
                Button(role: .destructive) { timer.stop() } label: {
                    Label("Stop", systemImage: "stop.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered).controlSize(.large)
            case .rest:
                Button { timer.skipBreak() } label: {
                    Label("Next block", systemImage: "forward.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).tint(color).controlSize(.large)
                Button { timer.stop(logPartial: false) } label: {
                    Label("Finish", systemImage: "checkmark").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered).controlSize(.large)
            }
        }
        .sensoryFeedback(.impact, trigger: timer.phase)
    }

    private var lengthPicker: some View {
        HStack(spacing: 10) {
            ForEach([(25, 5), (45, 10), (50, 10), (90, 15)], id: \.0) { pair in
                let f = pair.0
                let b = pair.1
                Button {
                    focusMinutes = f; breakMinutes = b
                } label: {
                    VStack(spacing: 2) {
                        Text("\(f)").font(.headline)
                        Text("+\(b) break").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(focusMinutes == f ? Theme.accent.opacity(0.15) : Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(focusMinutes == f ? Theme.accent : .clear, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var todaySummary: some View {
        let today = logs.filter { $0.start.isSameDay(as: Date()) }
        let total = today.reduce(0) { $0 + $1.minutes }
        return HStack {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.good)
            Text("Today: \(Fmt.duration(seconds: Double(total * 60))) across \(today.count) block\(today.count == 1 ? "" : "s")")
                .font(.subheadline).foregroundStyle(.secondary)
            Spacer()
        }
    }
}
