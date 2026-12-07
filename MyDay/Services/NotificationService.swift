import Foundation
import UserNotifications
import SwiftData

@MainActor
enum NotificationService {
    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    static func schedule(id: String, title: String, body: String, at date: Date, sound: Bool = true) {
        guard date > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if sound { content.sound = .default }
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func scheduleIn(id: String, title: String, body: String, seconds: TimeInterval) {
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel(_ ids: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// Rebuilds every planned notification from current data. Cheap; called when the app goes to background or data changes.
    static func rescheduleAll(context: ModelContext) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            let ours = reqs.map(\.identifier).filter { $0.hasPrefix("plan.") }
            center.removePendingNotificationRequests(withIdentifiers: ours)
            Task { @MainActor in buildPlan(context: context) }
        }
    }

    private static func buildPlan(context: ModelContext) {
        let d = UserDefaults.standard
        let now = Date()
        let cal = Calendar.current
        let tasks = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).filter { !$0.isDone }
        let events = (try? context.fetch(FetchDescriptor<PlanEvent>())) ?? []
        let habits = ((try? context.fetch(FetchDescriptor<Habit>())) ?? []).filter { !$0.isArchived }
        let splitDays = (try? context.fetch(FetchDescriptor<SplitDay>())) ?? []
        let wakeH = d.integer(forKey: Prefs.wakeHour), wakeM = d.integer(forKey: Prefs.wakeMinute)
        let bedH = d.integer(forKey: Prefs.bedHour), bedM = d.integer(forKey: Prefs.bedMinute)
        var count = 0
        func add(_ id: String, _ title: String, _ body: String, _ date: Date) {
            guard count < 58, date > now else { return }
            schedule(id: "plan.\(id)", title: title, body: body, at: date)
            count += 1
        }

        // Morning briefing for the next 7 days
        if d.bool(forKey: Prefs.notifyMorning) {
            for offset in 0..<7 {
                let day = now.startOfDay.adding(days: offset)
                guard let at = cal.date(bySettingHour: wakeH, minute: wakeM, second: 0, of: day)?.addingTimeInterval(15 * 60) else { continue }
                var parts: [String] = []
                if let split = splitDays.first(where: { $0.weekdays.contains(day.weekday) }) { parts.append("\(split.name) day") }
                let due = tasks.filter { $0.due?.isSameDay(as: day) ?? false }
                if !due.isEmpty { parts.append("\(due.count) due today") }
                let study = events.filter { $0.isStudy && $0.start.isSameDay(as: day) }
                if !study.isEmpty { parts.append("\(study.count) study \(study.count == 1 ? "block" : "blocks")") }
                let body = parts.isEmpty ? "Tap to see your recovery and today's plan." : parts.joined(separator: " · ") + ". Tap for your recovery and full briefing."
                add("morning.\(offset)", "Good morning, \(Prefs.userName) ☀️", body, at)
            }
        }

        // Evening wrap-up, 45 min before bedtime, tonight + next 6
        if d.bool(forKey: Prefs.notifyEvening) {
            for offset in 0..<7 {
                let day = now.startOfDay.adding(days: offset)
                guard let bed = cal.date(bySettingHour: bedH, minute: bedM, second: 0, of: day) else { continue }
                let at = bed.addingTimeInterval(-45 * 60)
                if offset == 0 {
                    let left = habits.filter { !$0.isComplete(on: now) }.count
                    let dueLeft = tasks.filter { $0.due?.isSameDay(as: now) ?? false }.count
                    var parts: [String] = []
                    if dueLeft > 0 { parts.append("\(dueLeft) task\(dueLeft == 1 ? "" : "s") still due today") }
                    if left > 0 { parts.append("\(left) habit\(left == 1 ? "" : "s") left") }
                    let body = parts.isEmpty ? "Everything's done. Wind down and hit your bedtime 🌙" : parts.joined(separator: ", ") + ". Wrap up, then wind down."
                    add("evening.0", "Evening wrap-up", body, at)
                } else {
                    add("evening.\(offset)", "Evening wrap-up", "Check off today's habits and tasks, then wind down 🌙", at)
                }
            }
        }

        // Due reminders: day before (evening) + on the day (morning / or 1h before a timed task)
        if d.bool(forKey: Prefs.notifyDue) {
            let upcoming = tasks.filter { ($0.due ?? .distantPast) > now.startOfDay && ($0.due ?? .distantFuture) < now.adding(days: 14) }
                .sorted { ($0.due ?? now) < ($1.due ?? now) }
            for t in upcoming.prefix(18) {
                guard let due = t.due else { continue }
                let label = t.subject.map { "\(SubjectStyle.short($0)): " } ?? ""
                if let eve = cal.date(bySettingHour: 19, minute: 0, second: 0, of: due.adding(days: -1)) {
                    add("due.\(t.id.uuidString).before", "Due tomorrow", "\(label)\(t.title)", eve)
                }
                if t.hasTime {
                    add("due.\(t.id.uuidString).day", "Due in 1 hour", "\(label)\(t.title)", due.addingTimeInterval(-3600))
                } else if let morning = cal.date(bySettingHour: wakeH, minute: wakeM, second: 0, of: due)?.addingTimeInterval(30 * 60) {
                    add("due.\(t.id.uuidString).day", "Due today", "\(label)\(t.title)", morning)
                }
            }
        }

        // Study session starts + personal events
        if d.bool(forKey: Prefs.notifyStudy) {
            let soon = events.filter { $0.start > now && $0.start < now.adding(days: 7) }.sorted { $0.start < $1.start }
            for e in soon.prefix(12) {
                if e.isStudy {
                    add("study.\(e.id.uuidString)", "Study time 📚", "\(e.subject ?? e.title) · \(e.minutes) min. Open My Day to start the timer.", e.start)
                } else {
                    add("event.\(e.id.uuidString)", e.title, "Starts at \(Fmt.time.string(from: e.start))", e.start.addingTimeInterval(-15 * 60))
                }
            }
        }
    }
}
