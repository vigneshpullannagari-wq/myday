import Foundation
import Observation
import SwiftData

/// Pomodoro study timer. Survives the app being closed by storing its end time.
@MainActor
@Observable
final class StudyTimer {
    static let shared = StudyTimer()

    enum Phase: String { case idle, focus, rest }

    var phase: Phase = .idle
    var subject: String = ""
    var endDate: Date?
    var startedAt: Date?
    var pausedRemaining: TimeInterval?
    var completedBlocks = 0
    var focusMinutes: Int { max(1, UserDefaults.standard.integer(forKey: Prefs.focusMinutes)) }
    var breakMinutes: Int { max(1, UserDefaults.standard.integer(forKey: Prefs.breakMinutes)) }

    private let key = "studyTimer.state"
    var onFocusComplete: ((String, Date, Int) -> Void)?

    private init() { restore() }

    var isRunning: Bool { phase != .idle && pausedRemaining == nil }
    var isPaused: Bool { pausedRemaining != nil }

    func remaining(at now: Date = Date()) -> TimeInterval {
        if let p = pausedRemaining { return p }
        guard let end = endDate else { return 0 }
        return max(0, end.timeIntervalSince(now))
    }

    var totalSeconds: TimeInterval { TimeInterval((phase == .rest ? breakMinutes : focusMinutes) * 60) }

    func start(subject: String) {
        self.subject = subject
        phase = .focus
        startedAt = Date()
        endDate = Date().addingTimeInterval(TimeInterval(focusMinutes * 60))
        pausedRemaining = nil
        notifyEnd()
        save()
        StudyActivity.startOrUpdate()
    }

    func pause() {
        guard let end = endDate, pausedRemaining == nil else { return }
        pausedRemaining = max(0, end.timeIntervalSinceNow)
        NotificationService.cancel(["timer.study"])
        save()
        StudyActivity.startOrUpdate()
    }

    func resume() {
        guard let p = pausedRemaining else { return }
        endDate = Date().addingTimeInterval(p)
        pausedRemaining = nil
        notifyEnd()
        save()
        StudyActivity.startOrUpdate()
    }

    func stop(logPartial: Bool = true) {
        if logPartial, phase == .focus, let started = startedAt {
            let elapsed = totalSeconds - remaining()
            let mins = Int(elapsed / 60)
            if mins >= 5 { onFocusComplete?(subject, started, mins) }
        }
        phase = .idle
        endDate = nil
        pausedRemaining = nil
        startedAt = nil
        NotificationService.cancel(["timer.study"])
        save()
        StudyActivity.end()
    }

    func skipBreak() {
        guard phase == .rest else { return }
        start(subject: subject)
    }

    /// Call every second from the UI (and on foreground) to advance phases.
    func tick(now: Date = Date()) {
        guard phase != .idle, pausedRemaining == nil, let end = endDate, now >= end else { return }
        if phase == .focus {
            completedBlocks += 1
            onFocusComplete?(subject, startedAt ?? end.addingTimeInterval(-totalSeconds), focusMinutes)
            phase = .rest
            startedAt = end
            endDate = end.addingTimeInterval(TimeInterval(breakMinutes * 60))
            if endDate! <= now {
                // break also finished while away
                phase = .idle; endDate = nil; startedAt = nil
                StudyActivity.end()
            } else {
                notifyEnd()
                StudyActivity.startOrUpdate()
            }
        } else {
            phase = .idle
            endDate = nil
            startedAt = nil
            StudyActivity.end()
        }
        save()
    }

    private func notifyEnd() {
        guard let end = endDate else { return }
        let title = phase == .focus ? "Focus block done 🎯" : "Break's over"
        let body = phase == .focus ? "\(focusMinutes) min of \(SubjectStyle.short(subject)) logged. Take \(breakMinutes)." : "Ready for another \(SubjectStyle.short(subject)) block?"
        NotificationService.cancel(["timer.study"])
        NotificationService.scheduleIn(id: "timer.study", title: title, body: body, seconds: end.timeIntervalSinceNow)
    }

    private func save() {
        let dict: [String: Any] = [
            "phase": phase.rawValue,
            "subject": subject,
            "end": endDate?.timeIntervalSince1970 ?? 0,
            "start": startedAt?.timeIntervalSince1970 ?? 0,
            "paused": pausedRemaining ?? -1
        ]
        UserDefaults.standard.set(dict, forKey: key)
    }

    private func restore() {
        guard let dict = UserDefaults.standard.dictionary(forKey: key),
              let p = Phase(rawValue: dict["phase"] as? String ?? "idle"), p != .idle else { return }
        phase = p
        subject = dict["subject"] as? String ?? ""
        let e = dict["end"] as? Double ?? 0
        endDate = e > 0 ? Date(timeIntervalSince1970: e) : nil
        let s = dict["start"] as? Double ?? 0
        startedAt = s > 0 ? Date(timeIntervalSince1970: s) : nil
        let paused = dict["paused"] as? Double ?? -1
        pausedRemaining = paused >= 0 ? paused : nil
    }
}

/// Gym rest timer.
@MainActor
@Observable
final class RestTimer {
    static let shared = RestTimer()
    var endDate: Date?
    var duration: TimeInterval = 120

    func start(seconds: Int? = nil) {
        let s = seconds ?? max(15, UserDefaults.standard.integer(forKey: Prefs.restSeconds))
        duration = TimeInterval(s)
        endDate = Date().addingTimeInterval(duration)
        NotificationService.cancel(["timer.rest"])
        NotificationService.scheduleIn(id: "timer.rest", title: "Rest over 💪", body: "Time for your next set.", seconds: duration)
    }

    func add(_ seconds: TimeInterval) {
        guard let e = endDate else { return }
        endDate = e.addingTimeInterval(seconds)
        duration += seconds
        NotificationService.cancel(["timer.rest"])
        NotificationService.scheduleIn(id: "timer.rest", title: "Rest over 💪", body: "Time for your next set.", seconds: endDate!.timeIntervalSinceNow)
    }

    func stop() {
        endDate = nil
        NotificationService.cancel(["timer.rest"])
    }

    func remaining(at now: Date) -> TimeInterval {
        guard let e = endDate else { return 0 }
        return max(0, e.timeIntervalSince(now))
    }
}

/// Placeholder hooks for the v1.1 widget + Live Activity; no-ops until those targets are added.
@MainActor
enum StudyActivity {
    static func startOrUpdate() {}
    static func end() {}
}

@MainActor
enum SharedSnapshot {
    static func update() {}
}
