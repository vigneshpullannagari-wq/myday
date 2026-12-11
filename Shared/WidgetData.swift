import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Small, privacy-safe summary the app writes for the widgets (no habits or money).
struct WidgetData: Codable {
    struct Item: Codable, Hashable {
        var title: String
        var subtitle: String
        var date: Date?
        var kind: String      // "task" | "school" | "study" | "event"
        var colorHex: String
    }
    var recovery: Double?
    var strain: Double?
    var sleepMinutes: Double?
    var workoutName: String?
    var workoutDone: Bool = false
    var items: [Item] = []
    var bedtime: Date? = nil
    var calories: Double = 0
    var caloriesTarget: Double = 2500
    var protein: Double = 0
    var proteinTarget: Double = 140
    var water: Double = 0
    var waterTarget: Double = 3000
    var allowance: Double? = nil
    var updatedAt: Date = Date()

    static let fileName = "widget-data.json"
    static let defaultGroup = "group.com.vignesh.myday"

    /// SideStore/AltStore rename app groups per Apple ID and record the real name in Info.plist (ALTAppGroups).
    static var groupID: String {
        if let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String], let g = groups.first { return g }
        // Inside the widget extension, also look at the containing app's Info.plist.
        let appInfo = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Info.plist")
        if let dict = NSDictionary(contentsOf: appInfo), let groups = dict["ALTAppGroups"] as? [String], let g = groups.first { return g }
        return defaultGroup
    }

    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?.appendingPathComponent(fileName)
    }

    static func load() -> WidgetData? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .secondsSince1970
        return try? dec.decode(WidgetData.self, from: data)
    }

    func save() {
        guard let url = Self.fileURL else { return }
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .secondsSince1970
        if let data = try? enc.encode(self) { try? data.write(to: url, options: .atomic) }
    }

    static let preview = WidgetData(recovery: 72, strain: 9.4, sleepMinutes: 452, workoutName: "Push", workoutDone: false, items: [
        Item(title: "Econ IA draft", subtitle: "Economics HL", date: Date().addingTimeInterval(86400), kind: "school", colorHex: "34C759"),
        Item(title: "Study · Physics", subtitle: "5:00 PM", date: Date().addingTimeInterval(3600 * 3), kind: "study", colorHex: "8C78FA"),
        Item(title: "Charge car", subtitle: "Today", date: Date(), kind: "task", colorHex: "FF8A3D")
    ], bedtime: Calendar.current.date(bySettingHour: 22, minute: 40, second: 0, of: Date()), calories: 1420, caloriesTarget: 2500, protein: 82, proteinTarget: 140, water: 1750, waterTarget: 3000, allowance: 420)
}

#if canImport(ActivityKit)
struct StudyActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var phase: String          // "focus" | "rest"
        var endDate: Date
        var pausedRemaining: Double?
        var startDate: Date
    }
    var subject: String
    var colorHex: String
}
#endif
