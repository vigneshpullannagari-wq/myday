import Foundation

/// WHOOP IDs are integers for cycles and UUID strings for sleeps/workouts; accept both.
struct FlexID: Codable, Hashable {
    let raw: String
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let i = try? c.decode(Int64.self) { raw = String(i) }
        else if let s = try? c.decode(String.self) { raw = s }
        else { raw = UUID().uuidString }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(raw)
    }
}

struct WhoopPage<T: Codable>: Codable {
    let records: [T]
    let nextToken: String?
}

struct WhoopRecovery: Codable, Identifiable {
    var id: String { cycleId.raw }
    let cycleId: FlexID
    let sleepId: FlexID?
    let createdAt: Date?
    let scoreState: String?
    let score: Score?

    struct Score: Codable {
        let userCalibrating: Bool?
        let recoveryScore: Double?
        let restingHeartRate: Double?
        let hrvRmssdMilli: Double?
        let spo2Percentage: Double?
        let skinTempCelsius: Double?
    }
}

struct WhoopCycle: Codable, Identifiable {
    var id: String { cycleID.raw }
    private let idValue: FlexID
    var cycleID: FlexID { idValue }
    let start: Date
    let end: Date?
    let scoreState: String?
    let score: Score?

    enum CodingKeys: String, CodingKey { case idValue = "id", start, end, scoreState, score }

    struct Score: Codable {
        let strain: Double?
        let kilojoule: Double?
        let averageHeartRate: Double?
        let maxHeartRate: Double?
    }
}

struct WhoopSleep: Codable, Identifiable {
    var id: String { sleepID.raw }
    private let idValue: FlexID
    var sleepID: FlexID { idValue }
    let start: Date
    let end: Date
    let nap: Bool?
    let scoreState: String?
    let score: Score?

    enum CodingKeys: String, CodingKey { case idValue = "id", start, end, nap, scoreState, score }

    struct Score: Codable {
        let stageSummary: Stages?
        let sleepNeeded: Needed?
        let respiratoryRate: Double?
        let sleepPerformancePercentage: Double?
        let sleepConsistencyPercentage: Double?
        let sleepEfficiencyPercentage: Double?
    }
    struct Stages: Codable {
        let totalInBedTimeMilli: Double?
        let totalAwakeTimeMilli: Double?
        let totalNoDataTimeMilli: Double?
        let totalLightSleepTimeMilli: Double?
        let totalSlowWaveSleepTimeMilli: Double?
        let totalRemSleepTimeMilli: Double?
        let sleepCycleCount: Int?
        let disturbanceCount: Int?
    }
    struct Needed: Codable {
        let baselineMilli: Double?
        let needFromSleepDebtMilli: Double?
        let needFromRecentStrainMilli: Double?
        let needFromRecentNapMilli: Double?
    }

    var isNap: Bool { nap ?? false }

    /// Actual time asleep (light + deep + REM).
    var asleepMilli: Double {
        guard let s = score?.stageSummary else { return end.timeIntervalSince(start) * 1000 }
        let sum = (s.totalLightSleepTimeMilli ?? 0) + (s.totalSlowWaveSleepTimeMilli ?? 0) + (s.totalRemSleepTimeMilli ?? 0)
        return sum > 0 ? sum : end.timeIntervalSince(start) * 1000
    }
    var neededMilli: Double? {
        guard let n = score?.sleepNeeded else { return nil }
        let total = (n.baselineMilli ?? 0) + (n.needFromSleepDebtMilli ?? 0) + (n.needFromRecentStrainMilli ?? 0) + (n.needFromRecentNapMilli ?? 0)
        return total > 0 ? total : nil
    }
}

struct WhoopWorkout: Codable, Identifiable {
    var id: String { workoutID.raw }
    private let idValue: FlexID
    var workoutID: FlexID { idValue }
    let start: Date
    let end: Date
    let sportName: String?
    let scoreState: String?
    let score: Score?

    enum CodingKeys: String, CodingKey { case idValue = "id", start, end, sportName, scoreState, score }

    struct Score: Codable {
        let strain: Double?
        let averageHeartRate: Double?
        let maxHeartRate: Double?
        let kilojoule: Double?
        let distanceMeter: Double?
        let zoneDurations: Zones?
    }
    struct Zones: Codable {
        let zoneZeroMilli: Double?
        let zoneOneMilli: Double?
        let zoneTwoMilli: Double?
        let zoneThreeMilli: Double?
        let zoneFourMilli: Double?
        let zoneFiveMilli: Double?
    }

    var displayName: String {
        guard let n = sportName, !n.isEmpty else { return "Workout" }
        return n.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ").capitalized
    }
    var calories: Double? { score?.kilojoule.map { $0 / 4.184 } }
}

struct WhoopProfile: Codable {
    let userId: FlexID?
    let firstName: String?
    let lastName: String?
}

/// Everything cached on disk so the app opens instantly offline.
struct WhoopSnapshot: Codable {
    var recoveries: [WhoopRecovery] = []
    var cycles: [WhoopCycle] = []
    var sleeps: [WhoopSleep] = []
    var workouts: [WhoopWorkout] = []
    var profile: WhoopProfile? = nil
    var fetchedAt: Date? = nil
}
