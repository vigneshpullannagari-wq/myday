import Foundation
import SwiftData

/// Fits study sessions into free time over the next days, weighted by what's due and what's been neglected.
@MainActor
enum StudyPlanner {
    struct Proposal: Identifiable {
        let id = UUID()
        var subject: String
        var start: Date
        var minutes: Int
        var reason: String
    }

    static let autoTag = "Auto-planned"

    static func propose(days: Int = 7, sessionMinutes: Int = 60, context: ModelContext) -> [Proposal] {
        let cal = Calendar.current
        let now = Date()
        let events = (try? context.fetch(FetchDescriptor<PlanEvent>())) ?? []
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let logs = (try? context.fetch(FetchDescriptor<StudyLog>())) ?? []
        let subjects = Prefs.subjectList.filter { !["CAS", "Misc"].contains($0) }
        guard !subjects.isEmpty else { return [] }
        let satDate = UserDefaults.standard.double(forKey: Prefs.satDate)

        // Busy intervals: events, timed tasks, existing study sessions
        var busy: [(Date, Date)] = events.map { ($0.start, $0.end) }
        busy += tasks.filter { $0.hasTime && !$0.isDone }.compactMap { t in t.due.map { ($0, t.endDue ?? $0.addingTimeInterval(3600)) } }

        // Score subjects
        func score(_ s: String, plannedSoFar: [String: Int]) -> (Double, String) {
            var sc = 1.0
            var reason = "Keep \(SubjectStyle.short(s)) ticking over"
            let open = tasks.filter { $0.subject == s && !$0.isDone }
            if let soonest = open.compactMap(\.due).min() {
                let daysLeft = max(0, soonest.timeIntervalSince(now) / 86400)
                if daysLeft <= 7 {
                    sc += 6 / (daysLeft + 1)
                    if let t = open.first(where: { $0.due == soonest }) { reason = "\(t.title) due \(Fmt.relativeDay(soonest).lowercased())" }
                }
            }
            sc += Double(open.count) * 0.4
            let last = logs.filter { $0.subject == s }.map(\.start).max()
            let since = last.map { now.timeIntervalSince($0) / 86400 } ?? 14
            if since > 4 && reason.hasPrefix("Keep") { reason = last == nil ? "Not studied yet" : "Last studied \(Int(since)) days ago" }
            sc += min(since, 14) * 0.25
            if s == "SAT", satDate > 0 {
                let d = (satDate - now.timeIntervalSince1970) / 86400
                if d > 0 && d < 90 { sc += 3 * (1 - d / 90) + 1; if reason.hasPrefix("Keep") { reason = "SAT in \(Int(d)) days" } }
            }
            // spread: each already-planned session lowers priority
            sc /= Double(1 + (plannedSoFar[s] ?? 0))
            return (sc, reason)
        }

        var out: [Proposal] = []
        var planned: [String: Int] = [:]
        var lastSubject: String? = nil
        for offset in 0..<days {
            let day = now.startOfDay.adding(days: offset)
            let weekend = cal.isDateInWeekend(day)
            let windows: [(Int, Int)] = weekend ? [(10, 13), (16, 20)] : [(16, 21)]
            let perDay = weekend ? 3 : 2
            var placed = 0
            for (h1, h2) in windows {
                var cursor = cal.date(bySettingHour: h1, minute: 0, second: 0, of: day) ?? day
                let windowEnd = cal.date(bySettingHour: h2, minute: 0, second: 0, of: day) ?? day
                if cursor < now { cursor = cal.nextDate(after: now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? now }
                while placed < perDay, cursor.addingTimeInterval(Double(sessionMinutes * 60)) <= windowEnd {
                    let end = cursor.addingTimeInterval(Double(sessionMinutes * 60))
                    if let clash = busy.first(where: { $0.0 < end && $0.1 > cursor }) {
                        cursor = max(clash.1, cursor.addingTimeInterval(900))
                        // round up to next quarter hour
                        let m = cal.component(.minute, from: cursor)
                        if m % 15 != 0 { cursor = cursor.addingTimeInterval(Double((15 - m % 15) * 60)) }
                        continue
                    }
                    let ranked = subjects.map { ($0, score($0, plannedSoFar: planned)) }
                        .filter { $0.0 != lastSubject || subjects.count == 1 }
                        .sorted { $0.1.0 > $1.1.0 }
                    guard let pick = ranked.first else { break }
                    out.append(Proposal(subject: pick.0, start: cursor, minutes: sessionMinutes, reason: pick.1.1))
                    busy.append((cursor, end))
                    planned[pick.0, default: 0] += 1
                    lastSubject = pick.0
                    placed += 1
                    cursor = end.addingTimeInterval(15 * 60)   // 15 min break
                }
            }
            lastSubject = nil
        }
        return out
    }

    static func apply(_ proposals: [Proposal], context: ModelContext) {
        for p in proposals {
            context.insert(PlanEvent(title: p.subject, start: p.start, end: p.start.addingTimeInterval(Double(p.minutes * 60)), kind: "study", subject: p.subject, notes: "\(autoTag): \(p.reason)"))
        }
        try? context.save()
        NotificationService.rescheduleAll(context: context)
    }

    static func clearAuto(context: ModelContext) {
        let events = (try? context.fetch(FetchDescriptor<PlanEvent>())) ?? []
        for e in events where e.notes.hasPrefix(autoTag) && e.start > Date() { context.delete(e) }
        try? context.save()
    }
}
