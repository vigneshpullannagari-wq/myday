import Foundation

/// Derived, plain-language numbers from WHOOP data (sleep need, bedtime, trends).
@MainActor
enum WhoopInsights {
    static var whoop: WhoopService { WhoopService.shared }

    /// What last night's sleep should have been (WHOOP's own sleep need), in ms.
    static var lastNeedMilli: Double? { whoop.lastSleep?.neededMilli }

    static var sleepDebtMilli: Double {
        guard let s = whoop.lastSleep, let need = s.neededMilli else { return 0 }
        return max(0, need - s.asleepMilli)
    }

    /// Estimate of tonight's sleep need: baseline + carried debt + extra for a hard day.
    static var tonightNeedMilli: Double {
        let base = whoop.lastSleep?.score?.sleepNeeded?.baselineMilli ?? 7.75 * 3_600_000
        let strain = whoop.currentCycle?.score?.strain ?? 0
        let strainExtra: Double = strain >= 16 ? 30 : (strain >= 12 ? 15 : 0)
        return base + min(sleepDebtMilli, 90 * 60_000) + strainExtra * 60_000
    }

    /// Wake time tomorrow from Settings.
    static var nextWake: Date {
        let d = UserDefaults.standard
        let cal = Calendar.current
        let now = Date()
        var wake = cal.date(bySettingHour: d.integer(forKey: Prefs.wakeHour), minute: d.integer(forKey: Prefs.wakeMinute), second: 0, of: now) ?? now
        if wake <= now { wake = wake.adding(days: 1) }
        return wake
    }

    /// When to be in bed tonight (sleep need + ~15 min to fall asleep).
    static var idealBedtime: Date {
        nextWake.addingTimeInterval(-(tonightNeedMilli / 1000) - 15 * 60)
    }

    static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    /// Today vs previous 7 days.
    static func trend(_ series: [(date: Date, value: Double)]) -> (today: Double, avg: Double, pct: Double)? {
        guard let last = series.last else { return nil }
        let prior = series.dropLast().suffix(7).map(\.value)
        guard let avg = average(prior), avg > 0 else { return nil }
        return (last.value, avg, (last.value - avg) / avg * 100)
    }

    static func strainTarget(_ recovery: Double?) -> ClosedRange<Double> {
        guard let r = recovery else { return 10...14 }
        if r >= 67 { return 14...18 }
        if r >= 34 { return 10...14 }
        return 5...10
    }

    static var caloriesBurned: Double? { whoop.currentCycle?.score?.kilojoule.map { $0 / 4.184 } }
}
