import Foundation
import SwiftData
import WidgetKit
import ActivityKit

/// Writes the privacy-safe widget summary and refreshes widgets.
@MainActor
enum SharedSnapshot {
    static func update() {
        let context = AppContainer.shared.mainContext
        let whoop = WhoopService.shared
        let now = Date()
        var data = WidgetData()
        data.recovery = whoop.todayRecovery?.score?.recoveryScore
        data.strain = whoop.currentCycle?.score?.strain
        if let s = whoop.lastSleep { data.sleepMinutes = s.asleepMilli / 60_000 }

        let splitDays = (try? context.fetch(FetchDescriptor<SplitDay>())) ?? []
        if let d = splitDays.first(where: { $0.weekdays.contains(now.weekday) }) {
            data.workoutName = d.name
            let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
            data.workoutDone = sessions.contains { $0.isFinished && $0.start.isSameDay(as: now) }
        }

        var items: [(Date, WidgetData.Item)] = []
        let events = (try? context.fetch(FetchDescriptor<PlanEvent>())) ?? []
        for e in events where e.end > now && e.start < now.adding(days: 2) {
            let sub = "\(Fmt.relativeDay(e.start)), \(Fmt.time.string(from: e.start))"
            let title = e.isStudy ? "Study · \(SubjectStyle.short(e.subject ?? e.title))" : e.title
            items.append((e.start, .init(title: title, subtitle: sub, date: e.start, kind: e.isStudy ? "study" : "event",
                                         colorHex: e.isStudy ? SubjectStyle.colorHex(e.subject) : "4C8DFF")))
        }
        let tasks = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).filter { !$0.isDone }
        for t in tasks {
            guard let due = t.due, due < now.adding(days: 7) else { continue }
            let sub = (t.subject.map { SubjectStyle.short($0) + " · " } ?? "") + (t.isOverdue ? "Overdue" : "Due \(Fmt.relativeDay(due).lowercased())")
            items.append((due, .init(title: t.title, subtitle: sub, date: due, kind: t.isSchool ? "school" : "task",
                                     colorHex: t.isSchool ? SubjectStyle.colorHex(t.subject) : "FF8A3D")))
        }
        data.items = items.sorted { $0.0 < $1.0 }.prefix(8).map(\.1)
        data.bedtime = whoop.isConnected ? WhoopInsights.idealBedtime : nil
        let foods = (try? context.fetch(FetchDescriptor<FoodEntry>())) ?? []
        let n = DayNutrition.of(foods, on: now)
        data.calories = n.calories; data.protein = n.protein
        data.caloriesTarget = NutritionTargets.calories; data.proteinTarget = NutritionTargets.protein
        data.water = HabitEngine.habit("water", context: context)?.value(on: now) ?? 0
        data.waterTarget = NutritionTargets.water
        let budget = UserDefaults.standard.double(forKey: Prefs.monthlyBudget)
        if budget > 0 {
            let tx = (try? context.fetch(FetchDescriptor<Expense>())) ?? []
            let spent = MoneyEngine.spent(in: now, tx)
            let cal = Calendar.current
            let daysLeft = max(1, (cal.range(of: .day, in: .month, for: now)?.count ?? 30) - cal.component(.day, from: now) + 1)
            data.allowance = max(0, budget - spent) / Double(daysLeft)
        }
        data.updatedAt = now
        data.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Lock screen / Dynamic Island countdown for the study timer.
@MainActor
enum StudyActivity {
    private static var current: Activity<StudyActivityAttributes>? {
        Activity<StudyActivityAttributes>.activities.first
    }

    static func startOrUpdate() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let t = StudyTimer.shared
        guard t.phase != .idle, let endDate = t.endDate else { end(); return }
        let state = StudyActivityAttributes.ContentState(
            phase: t.phase.rawValue,
            endDate: t.isPaused ? Date().addingTimeInterval(t.remaining()) : endDate,
            pausedRemaining: t.pausedRemaining,
            startDate: t.startedAt ?? Date()
        )
        let content = ActivityContent(state: state, staleDate: endDate.addingTimeInterval(60))
        if let a = current, a.attributes.subject == t.subject {
            Task { await a.update(content) }
        } else {
            let old = Activity<StudyActivityAttributes>.activities
            Task { for a in old { await a.end(nil, dismissalPolicy: .immediate) } }
            let attrs = StudyActivityAttributes(subject: SubjectStyle.short(t.subject), colorHex: SubjectStyle.colorHex(t.subject))
            _ = try? Activity.request(attributes: attrs, content: content, pushType: nil)
        }
    }

    static func end() {
        let all = Activity<StudyActivityAttributes>.activities
        Task { for a in all { await a.end(nil, dismissalPolicy: .immediate) } }
    }
}
