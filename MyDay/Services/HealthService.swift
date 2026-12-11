import Foundation
import Observation
#if HEALTHKIT
import HealthKit
#endif

/// Reads steps + active energy from Apple Health. Compiled in only for the HealthKit build.
@MainActor
@Observable
final class HealthService {
    static let shared = HealthService()

    var stepsToday: Double?
    var activeEnergyToday: Double?
    var steps7: [(date: Date, value: Double)] = []
    var isAuthorized = false

    static var isAvailable: Bool {
        #if HEALTHKIT
        return HKHealthStore.isHealthDataAvailable()
        #else
        return false
        #endif
    }

    #if HEALTHKIT
    private let store = HKHealthStore()
    #endif

    private init() {
        isAuthorized = UserDefaults.standard.bool(forKey: "health.requested")
    }

    func requestAccess() async {
        #if HEALTHKIT
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let types: Set<HKObjectType> = [
            HKQuantityType(.stepCount),
            HKQuantityType(.activeEnergyBurned)
        ]
        do {
            try await store.requestAuthorization(toShare: [], read: types)
            UserDefaults.standard.set(true, forKey: "health.requested")
            isAuthorized = true
            await refresh()
        } catch {
            isAuthorized = false
        }
        #endif
    }

    func refresh() async {
        #if HEALTHKIT
        guard isAuthorized, HKHealthStore.isHealthDataAvailable() else { return }
        stepsToday = await sum(.stepCount, unit: .count(), from: Date().startOfDay, to: Date())
        activeEnergyToday = await sum(.activeEnergyBurned, unit: .kilocalorie(), from: Date().startOfDay, to: Date())
        var out: [(Date, Double)] = []
        for i in (0..<7).reversed() {
            let d = Date().startOfDay.adding(days: -i)
            let v = await sum(.stepCount, unit: .count(), from: d, to: d.adding(days: 1)) ?? 0
            out.append((d, v))
        }
        steps7 = out.map { (date: $0.0, value: $0.1) }
        #endif
    }

    /// Daily totals for the last `days` days (steps or active kcal).
    func series(days: Int, energy: Bool = false) async -> [(date: Date, value: Double)] {
        #if HEALTHKIT
        guard isAuthorized else { return [] }
        var out: [(date: Date, value: Double)] = []
        for i in (0..<days).reversed() {
            let d = Date().startOfDay.adding(days: -i)
            let v = energy
                ? await sum(.activeEnergyBurned, unit: .kilocalorie(), from: d, to: d.adding(days: 1))
                : await sum(.stepCount, unit: .count(), from: d, to: d.adding(days: 1))
            out.append((date: d, value: v ?? 0))
        }
        return out
        #else
        return []
        #endif
    }

    #if HEALTHKIT
    private func sum(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date) async -> Double? {
        let type = HKQuantityType(id)
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit))
            }
            store.execute(q)
        }
    }
    #endif
}
