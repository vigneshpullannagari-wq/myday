import Foundation

/// The small summary the planner page writes for widgets.
struct Brief: Codable {
    struct Exam: Codable { var n: String; var d: String }
    struct Item: Codable, Hashable { var t: String; var d: String; var h: String; var dl: Int }
    var d: String = ""
    var rec: Double?
    var strain: Double?
    var sleep: Double?
    var bed: String?
    var work: String?
    var safe: Double?
    var exam: Exam?
    var next: [Item] = []

    static let group = "group.com.vignesh.planner"
    /// SideStore renames app groups for each Apple ID and records the real name in Info.plist.
    static var groupID: String {
        if let g = (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String])?.first { return g }
        let host = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Info.plist")
        if let g = (NSDictionary(contentsOf: host)?["ALTAppGroups"] as? [String])?.first { return g }
        return group
    }
    static var file: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?.appendingPathComponent("brief.json") }
    static func load() -> Brief? { file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Brief.self, from: $0) } }
    func save() { if let f = Self.file, let j = try? JSONEncoder().encode(self) { try? j.write(to: f, options: .atomic) } }

    static let dayFormat: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f }()
    static func daysTo(_ d: String, from now: Date = Date()) -> Int? {
        guard let t = dayFormat.date(from: d) else { return nil }
        return Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: now), to: t).day
    }
    static func dayName(_ d: String, from now: Date = Date()) -> String {
        guard let n = daysTo(d, from: now), let t = dayFormat.date(from: d) else { return d }
        if n == 0 { return "Today" }; if n == 1 { return "Tomorrow" }
        return n < 7 ? t.formatted(.dateTime.weekday(.wide)) : t.formatted(.dateTime.day().month(.abbreviated))
    }
    static let sample = Brief(d: "2027-01-04", rec: 72, strain: 9.4, sleep: 448, bed: "22:30", work: "Push", safe: 620, exam: Exam(n: "Physics HL", d: "2027-02-15"), next: [Item(t: "SAT reading, 2 passages", d: "2027-01-04", h: "16:30", dl: 0), Item(t: "Physics problem set", d: "2027-01-04", h: "20:30", dl: 0), Item(t: "Econ IA draft", d: "2027-01-06", h: "", dl: 1)])
}
