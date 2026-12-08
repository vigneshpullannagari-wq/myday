import Foundation

/// AppStorage keys + defaults in one place.
enum Prefs {
    static let name = "pref.name"                         // "Vignesh"
    static let appLock = "pref.appLock"                   // Bool, default true
    static let subjects = "pref.subjects"                 // "|"-joined
    static let monthlyBudget = "pref.budget"              // Double
    static let wakeHour = "pref.wakeHour"                 // Int
    static let wakeMinute = "pref.wakeMinute"
    static let bedHour = "pref.bedHour"
    static let bedMinute = "pref.bedMinute"
    static let notifyMorning = "pref.notify.morning"
    static let notifyEvening = "pref.notify.evening"
    static let notifyDue = "pref.notify.due"
    static let notifyStudy = "pref.notify.study"
    static let focusMinutes = "pref.focusMinutes"
    static let breakMinutes = "pref.breakMinutes"
    static let restSeconds = "pref.restSeconds"
    static let weightStep = "pref.weightStep"
    static let screenGoal = "pref.screenGoal"             // minutes
    static let notifyScreen = "pref.notify.screen"
    static let kcalTarget = "pref.kcal"
    static let proteinTarget = "pref.protein"
    static let carbsTarget = "pref.carbs"
    static let fatTarget = "pref.fat"
    static let waterTarget = "pref.water"
    static let appearance = "pref.appearance"             // "light" | "system" | "dark"
    static let didSeed = "pref.didSeed.v1"
    static let onboarded = "pref.onboarded.v1"

    static let defaultSubjects = ["Math AI HL", "Economics HL", "Physics HL", "Business SL", "English SL", "French Ab Initio", "TOK", "CAS", "SAT", "Misc"]
    static let satDate = "pref.sat.date"        // timeIntervalSince1970, 0 = not set
    static let satTarget = "pref.sat.target"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            name: "Vignesh",
            appLock: false,
            subjects: defaultSubjects.joined(separator: "|"),
            monthlyBudget: 8000.0,
            wakeHour: 6, wakeMinute: 30,
            bedHour: 23, bedMinute: 0,
            notifyMorning: true, notifyEvening: true, notifyDue: true, notifyStudy: true,
            focusMinutes: 25, breakMinutes: 5,
            restSeconds: 120,
            weightStep: 2.5,
            screenGoal: 180,
            appearance: "light",
            satTarget: 1450,
            kcalTarget: 2500.0, proteinTarget: 140.0, carbsTarget: 300.0, fatTarget: 75.0, waterTarget: 3000.0,
            notifyScreen: true
        ])
    }

    static var subjectList: [String] {
        (UserDefaults.standard.string(forKey: subjects) ?? "").split(separator: "|").map(String.init).filter { !$0.isEmpty }
    }

    static func setSubjects(_ list: [String]) {
        UserDefaults.standard.set(list.joined(separator: "|"), forKey: subjects)
    }

    static var userName: String { UserDefaults.standard.string(forKey: name) ?? "Vignesh" }
}

enum SubjectStyle {
    /// Stable colour per subject name.
    static func colorHex(_ subject: String?) -> String {
        guard let s = subject?.lowercased() else { return "9AA0A6" }
        if s.contains("math") { return "4C8DFF" }
        if s.contains("econ") { return "34C759" }
        if s.contains("phys") { return "8C78FA" }
        if s.contains("bus") { return "FF8A3D" }
        if s.contains("eng") { return "F25C78" }
        if s.contains("fren") { return "3DD9B4" }
        if s.contains("tok") { return "F5C431" }
        if s == "sat" || s.hasPrefix("sat ") { return "E0457B" }
        if s.contains("misc") { return "8E8E93" }
        let palette = Theme.palette
        let idx = abs(s.unicodeScalars.reduce(0) { $0 &* 31 &+ Int($1.value) }) % palette.count
        return palette[idx]
    }

    static func icon(_ subject: String?) -> String {
        guard let s = subject?.lowercased() else { return "book" }
        if s.contains("math") { return "function" }
        if s.contains("econ") { return "chart.line.uptrend.xyaxis" }
        if s.contains("phys") { return "atom" }
        if s.contains("bus") { return "briefcase" }
        if s.contains("eng") { return "text.book.closed" }
        if s.contains("fren") { return "globe.europe.africa" }
        if s.contains("tok") { return "brain" }
        if s.contains("cas") { return "figure.run" }
        if s == "sat" || s.hasPrefix("sat ") { return "pencil.and.list.clipboard" }
        if s.contains("misc") { return "square.stack.3d.up" }
        return "book"
    }

    static func short(_ subject: String) -> String {
        let s = subject.lowercased()
        if s.contains("math") { return "Math" }
        if s.contains("econ") { return "Econ" }
        if s.contains("phys") { return "Physics" }
        if s.contains("bus") { return "BM" }
        if s.contains("eng") { return "English" }
        if s.contains("fren") { return "French" }
        return subject
    }
}
