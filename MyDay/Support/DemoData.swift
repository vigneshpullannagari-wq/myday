import Foundation
import SwiftData

#if DEBUG
/// Sample data used only for automated screenshots (launch argument -screenshots). Debug builds only.
@MainActor
enum DemoData {
    static var isScreenshotMode: Bool { ProcessInfo.processInfo.arguments.contains("-screenshots") }

    static var requestedTab: AppTab? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count else { return nil }
        switch args[i + 1] {
        case "school": return .school
        case "gym": AppRouter.shared.healthSegment = .gym; return .health
        case "money": return .money
        case "health": return .health
        case "habits": return .habits
        case "nutrition": AppRouter.shared.healthSegment = .nutrition; return .health
        default: return .today
        }
    }

    static var requestedScreen: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screen"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static func prepare(context: ModelContext) {
        guard isScreenshotMode else { return }
        let d = UserDefaults.standard
        d.set(false, forKey: Prefs.appLock)
        d.set(true, forKey: Prefs.onboarded)
        AppLock.shared.isLocked = false
        WhoopService.shared.loadDemo()
        guard ((try? context.fetchCount(FetchDescriptor<TaskItem>())) ?? 0) == 0 else { return }
        Seeder.seedIfNeeded(context)
        let now = Date()
        let cal = Calendar.current
        func at(_ dayOffset: Int, _ h: Int, _ m: Int = 0) -> Date {
            cal.date(bySettingHour: h, minute: m, second: 0, of: now.adding(days: dayOffset)) ?? now
        }

        // Tasks
        let tasks: [TaskItem] = [
            TaskItem(title: "Econ IA commentary 2 draft", due: at(2, 12), subject: "Economics HL", isHigh: true),
            TaskItem(title: "Physics kinematics problem set", due: at(0, 12), subject: "Physics HL"),
            TaskItem(title: "TOK exhibition object research", due: at(5, 12), subject: "TOK"),
            TaskItem(title: "Math AI Paper 2 practice", due: at(3, 12), subject: "Math AI HL"),
            TaskItem(title: "French vocab unit 6", due: at(-1, 12), subject: "French Ab Initio"),
            TaskItem(title: "Charge the car", due: at(0, 18), hasTime: true),
            TaskItem(title: "Order new resistance bands"),
            TaskItem(title: "BM case study notes", due: at(9, 12), subject: "Business SL")
        ]
        tasks.forEach { context.insert($0) }
        let doneTask = TaskItem(title: "English Paper 1 outline", due: at(0, 12), subject: "English SL")
        doneTask.isDone = true; doneTask.doneAt = now
        context.insert(doneTask)

        // Events
        context.insert(PlanEvent(title: "Physics HL", start: at(0, 17), end: at(0, 18), kind: "study", subject: "Physics HL"))
        context.insert(PlanEvent(title: "Past paper", start: at(0, 19, 30), end: at(0, 20, 30), kind: "study", subject: "Math AI HL"))
        context.insert(PlanEvent(title: "Cricket nets", start: at(1, 16), end: at(1, 18), kind: "event"))
        context.insert(PlanEvent(title: "Economics HL", start: at(1, 18, 30), end: at(1, 19, 30), kind: "study", subject: "Economics HL"))
        context.insert(PlanEvent(title: "Economics HL", start: at(3, 17), end: at(3, 18, 30), kind: "study", subject: "Economics HL"))
        context.insert(PlanEvent(title: "Dinner with family", start: at(4, 20), end: at(4, 22), kind: "event"))

        // Study logs
        for (i, s) in ["Physics HL", "Economics HL", "Math AI HL", "Economics HL", "English SL", "Physics HL", "TOK"].enumerated() {
            context.insert(StudyLog(subject: s, start: at(-i % 4, 17), minutes: [50, 45, 25, 90, 25, 45, 30][i]))
        }

        // Expenses
        let exp: [(Double, String, String, String, Int)] = [
            (340, "Food", "UPI", "Swiggy", 0), (120, "Transport", "UPI", "Rapido", 0), (899, "Shopping", "UPI", "Decathlon", -1),
            (450, "Transport", "UPI", "EV charging", -2), (260, "Food", "UPI", "Starbucks", -3), (149, "Entertainment", "UPI", "Spotify", -5),
            (520, "Food", "Cash", "Biryani with friends", -6), (199, "Bills", "UPI", "Jio recharge", -8)
        ]
        for e in exp { context.insert(Expense(amount: e.0, category: e.1, method: e.2, note: e.3, date: at(e.4, 13))) }

        // Money
        d.set(true, forKey: "money.setupDone")
        let accs = MoneyEngine.ensureAccounts(context)
        accs.first { $0.type == "bank" }?.startingBalance = 14_250
        accs.first { $0.type == "cash" }?.startingBalance = 1_800
        context.insert(Budget(category: "Food", limit: 3000))
        context.insert(Budget(category: "Shopping", limit: 1500))
        context.insert(Budget(category: "Transport", limit: 1200))
        let r = RecurringItem(title: "Pocket money", amount: 5000, category: "Income", isIncome: true, accountID: accs.first?.id, dayOfMonth: 1)
        r.lastApplied = now
        context.insert(r)
        context.insert(Expense(amount: 5000, category: "Income", method: "UPI", note: "Pocket money", date: now.startOfMonth.addingTimeInterval(9 * 3600), isIncome: true, accountID: accs.first?.id))
        for i in 1..<7 { context.insert(ScreenTimeLog(day: now.adding(days: -i), minutes: [190, 150, 240, 175, 130, 205][i - 1])) }
        // Food
        let foods: [(String, String, Double)] = [("Oats (cooked with milk)", "breakfast", 1), ("Egg (boiled)", "breakfast", 2), ("Chicken curry", "lunch", 1), ("Roti / chapati", "lunch", 3), ("Dal (cooked)", "lunch", 1), ("Whey protein", "snacks", 1), ("Banana", "snacks", 1)]
        for (name, meal, qty) in foods {
            if let f = FoodDatabase.items.first(where: { $0.name == name }) {
                context.insert(FoodEntry(name: f.name, meal: meal, servings: qty, calories: f.calories, protein: f.protein, carbs: f.carbs, fat: f.fat, date: at(0, meal == "breakfast" ? 8 : (meal == "lunch" ? 13 : 16))))
            }
        }
        for i in 1..<7 {
            context.insert(FoodEntry(name: "Day total", meal: "lunch", servings: 1, calories: [2300, 2650, 2100, 2480, 2900, 2200][i - 1], protein: 120, carbs: 280, fat: 70, date: at(-i, 13)))
        }

        // Planner items for today
        let gymTask = TaskItem(title: "Gym", due: at(0, 18), hasTime: true); gymTask.endDue = at(0, 19, 15); context.insert(gymTask)
        context.insert(TaskItem(title: "Call dad", due: at(0, 12)))
        context.insert(TaskItem(title: "Revise econ diagrams", due: at(0, 21), hasTime: true, subject: "Economics HL"))

        // Gym split + history
        GymEngine.apply(template: SplitTemplate.all[0], context: context, existing: [])
        let colors = ["FF8A3D", "4C8DFF", "34C759"]
        for (i, w) in ((try? context.fetch(FetchDescriptor<SplitDay>())) ?? []).sorted(by: { $0.order < $1.order }).enumerated() {
            w.colorHex = colors[i % 3]
            for ex in w.sortedExercises { ex.restSeconds = ex.name.contains("Raise") || ex.name.contains("Curl") ? 60 : 120 }
        }
        let splitDays = (try? context.fetch(FetchDescriptor<SplitDay>())) ?? []
        for offset in [-14, -7, -5, -3, -2, -1] {
            let day = now.adding(days: offset)
            guard let split = splitDays.first(where: { $0.weekdays.contains(day.weekday) }) ?? splitDays.first else { continue }
            let s = WorkoutSession(dayName: split.name)
            s.start = at(offset, 7)
            s.end = at(offset, 8, 5)
            context.insert(s)
            for (i, ex) in split.sortedExercises.enumerated() {
                let base: Double = ex.name.contains("Bench") ? 60 : ex.name.contains("Squat") ? 80 : ex.name.contains("Deadlift") ? 100 : ex.name.contains("Press") ? 40 : 20
                let w = base + Double(14 + offset) * 0.5
                for n in 0..<ex.sets {
                    let set = SetEntry(exercise: ex.name, exerciseOrder: i, setIndex: n, weight: w, reps: ex.repHigh - (n == ex.sets - 1 ? 1 : 0), repLow: ex.repLow, repHigh: ex.repHigh)
                    set.isDone = true
                    context.insert(set)
                    set.session = s
                }
            }
        }

        // Habit history
        let habits = (try? context.fetch(FetchDescriptor<Habit>())) ?? []
        for h in habits {
            for i in 0..<84 {
                let day = now.adding(days: -i)
                let hit = (i * 7 + h.order * 3) % 10 < (i == 0 ? 5 : 8)
                if hit || i == 0 {
                    let v: Double = h.isCount ? (i == 0 ? h.target * 0.6 : h.target) : (i == 0 && h.order % 2 == 1 ? 0 : 1)
                    if v > 0 {
                        let log = HabitLog(day: day, value: v)
                        context.insert(log)
                        log.habit = h
                    }
                }
            }
        }
        try? context.save()
    }
}

extension WhoopService {
    /// Fake WHOOP data for screenshots only.
    func loadDemo() {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let now = Date()
        var recs: [String] = [], cycles: [String] = [], sleeps: [String] = [], workouts: [String] = []
        let recoveryValues: [Double] = [74, 58, 81, 33, 66, 88, 71, 62, 45, 79, 84, 69, 52, 77]
        for i in 0..<14 {
            let wake = Calendar.current.date(bySettingHour: 6, minute: 35, second: 0, of: now.adding(days: -i))!
            let bed = wake.addingTimeInterval(-7.6 * 3600 + Double(i % 3) * 1800)
            let r = recoveryValues[i]
            recs.append(#"{"cycle_id":\#(1000 + i),"sleep_id":"s\#(i)","created_at":"\#(iso.string(from: wake.addingTimeInterval(600)))","score_state":"SCORED","score":{"user_calibrating":false,"recovery_score":\#(r),"resting_heart_rate":\#(52 + i % 5),"hrv_rmssd_milli":\#(58 + Double(i % 6) * 4.5),"spo2_percentage":96.8,"skin_temp_celsius":33.6}}"#)
            cycles.append(#"{"id":\#(1000 + i),"start":"\#(iso.string(from: wake))","end":\#(i == 0 ? "null" : "\"" + iso.string(from: wake.addingTimeInterval(86000)) + "\""),"score_state":"SCORED","score":{"strain":\#(i == 0 ? 8.7 : 9 + Double(i % 7) * 1.4),"kilojoule":9000,"average_heart_rate":70,"max_heart_rate":168}}"#)
            let light = 3.9 * 3_600_000 + Double(i % 4) * 600_000, deep = 1.5 * 3_600_000, rem = 1.7 * 3_600_000, awake = 0.4 * 3_600_000
            sleeps.append(#"{"id":"s\#(i)","start":"\#(iso.string(from: bed))","end":"\#(iso.string(from: wake))","nap":false,"score_state":"SCORED","score":{"stage_summary":{"total_in_bed_time_milli":\#(light + deep + rem + awake),"total_awake_time_milli":\#(awake),"total_no_data_time_milli":0,"total_light_sleep_time_milli":\#(light),"total_slow_wave_sleep_time_milli":\#(deep),"total_rem_sleep_time_milli":\#(rem),"sleep_cycle_count":5,"disturbance_count":8},"sleep_needed":{"baseline_milli":27000000,"need_from_sleep_debt_milli":900000,"need_from_recent_strain_milli":300000,"need_from_recent_nap_milli":0},"respiratory_rate":15.2,"sleep_performance_percentage":\#(80 + i % 15),"sleep_consistency_percentage":78,"sleep_efficiency_percentage":92}}"#)
            if i % 2 == 1 {
                let st = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: now.adding(days: -i))!
                workouts.append(#"{"id":"w\#(i)","start":"\#(iso.string(from: st))","end":"\#(iso.string(from: st.addingTimeInterval(3900)))","sport_name":"weightlifting","score_state":"SCORED","score":{"strain":\#(8 + Double(i % 3)),"average_heart_rate":118,"max_heart_rate":162,"kilojoule":1500,"zone_durations":{"zone_zero_milli":0,"zone_one_milli":1200000,"zone_two_milli":1500000,"zone_three_milli":900000,"zone_four_milli":300000,"zone_five_milli":0}}}"#)
            }
        }
        func decode<T: Decodable>(_ arr: [String], as: T.Type) -> [T] {
            let json = "[" + arr.joined(separator: ",") + "]"
            return (try? WhoopDates.decoder.decode([T].self, from: Data(json.utf8))) ?? []
        }
        var snap = WhoopSnapshot()
        snap.recoveries = decode(recs, as: WhoopRecovery.self)
        snap.cycles = decode(cycles, as: WhoopCycle.self)
        snap.sleeps = decode(sleeps, as: WhoopSleep.self)
        snap.workouts = decode(workouts, as: WhoopWorkout.self)
        snap.fetchedAt = now
        snapshot = snap
        isConnected = true
    }
}
#else
/// Release builds never contain demo data.
@MainActor
enum DemoData {
    static var isScreenshotMode: Bool { false }
    static var requestedTab: AppTab? { nil }
    static var requestedScreen: String? { nil }
    static func prepare(context: ModelContext) {}
}
#endif
