import Foundation
import SwiftData

/// Understands short typed commands from the Today bar:
///   "250 swiggy"            → expense
///   "got 2000 pocket money" → income
///   "water 500" / "water"   → water
///   "protein 30"            → protein
///   "screen 3h20"           → screen time
///   "note buy chalk"        → note
///   "study physics"         → starts focus timer
///   "econ IA due fri"       → school to-do
///   "gym 6pm" / "call dad"  → day planner item (with or without time)
@MainActor
enum CommandParser {
    struct Outcome {
        var icon: String
        var message: String
        var undo: (() -> Void)?
    }

    static func run(_ raw: String, context: ModelContext, day: Date = Date()) -> Outcome? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let lower = text.lowercased()
        let words = lower.split(separator: " ").map(String.init)
        let first = words.first ?? ""

        // Water
        if first == "water" {
            let ml = amountML(words.dropFirst().joined(separator: " ")) ?? 250
            guard let h = HabitEngine.habit("water", context: context) else { return nil }
            HabitEngine.add(h, ml, context: context)
            return Outcome(icon: "drop.fill", message: "Water +\(Int(ml)) ml · \(String(format: "%.1f", h.value(on: Date()) / 1000)) L today") {
                HabitEngine.add(h, -ml, context: context)
            }
        }
        // Protein
        if first == "protein", let g = words.dropFirst().compactMap({ Double($0.filter { $0.isNumber || $0 == "." }) }).first {
            let e = FoodEntry(name: "Protein", meal: Meal.now.rawValue, servings: 1, calories: g * 4, protein: g, carbs: 0, fat: 0)
            context.insert(e); try? context.save()
            let total = DayNutrition.of((try? context.fetch(FetchDescriptor<FoodEntry>())) ?? [], on: Date()).protein
            return Outcome(icon: "fork.knife", message: "Protein +\(Int(g)) g · \(Int(total)) g today") { context.delete(e); try? context.save() }
        }
        // Food: "ate 2 roti", "had chicken biryani", "food dal"
        if ["ate", "had", "food", "eat"].contains(first) {
            var rest = words.dropFirst().joined(separator: " ")
            var qty = 1.0
            if let n = Double(rest.split(separator: " ").first.map(String.init) ?? "") { qty = n; rest = rest.split(separator: " ").dropFirst().joined(separator: " ") }
            let q = rest.trimmingCharacters(in: .whitespaces)
            guard !q.isEmpty else { return nil }
            let match = FoodDatabase.items.first { $0.name.lowercased().hasPrefix(q) } ?? FoodDatabase.items.first { $0.name.lowercased().contains(q) || q.contains($0.name.lowercased().components(separatedBy: " ").first ?? "~") }
            guard let f = match else { return Outcome(icon: "questionmark.circle", message: "Couldn't find \"\(q)\". Add it in Health → Nutrition.", undo: nil) }
            let e = FoodEntry(name: f.name, meal: Meal.now.rawValue, servings: qty, calories: f.calories, protein: f.protein, carbs: f.carbs, fat: f.fat)
            context.insert(e); try? context.save()
            return Outcome(icon: "fork.knife", message: "\(f.name) ×\(Fmt.weight(qty)) · \(Int(e.totalCalories)) kcal, \(Int(e.totalProtein)) g protein") { context.delete(e); try? context.save() }
        }
        // Screen time
        if first == "screen" || first == "screentime" || lower.hasPrefix("screen time") {
            let rest = lower.replacingOccurrences(of: "screen time", with: "").replacingOccurrences(of: "screentime", with: "").replacingOccurrences(of: "screen", with: "")
            guard let mins = minutes(rest) else { return nil }
            let log = ScreenTime.set(mins, on: day, context: context)
            return Outcome(icon: "iphone", message: "Screen time \(Fmt.duration(seconds: Double(mins * 60))) logged") {
                if let log { context.delete(log); try? context.save() }
            }
        }
        // Note
        if first == "note" || first == "notes" {
            let body = String(text.dropFirst(first.count)).trimmingCharacters(in: .whitespaces)
            guard !body.isEmpty else { return nil }
            let n = Note(text: body)
            context.insert(n); try? context.save()
            return Outcome(icon: "note.text", message: "Note saved") { context.delete(n); try? context.save() }
        }
        // Study / focus
        if first == "study" || first == "focus" {
            let subj = subject(in: lower) ?? Prefs.subjectList.first ?? "Study"
            StudyTimer.shared.start(subject: subj)
            AppRouter.shared.showStudyTimer = true
            return Outcome(icon: "timer", message: "Focus started · \(SubjectStyle.short(subj))", undo: { StudyTimer.shared.stop(logPartial: false) })
        }
        // Money
        if let money = parseMoney(lower, original: text) {
            MoneyEngine.ensureAccounts(context)
            let accounts = MoneyEngine.accounts(context)
            let accountID = money.cash ? accounts.first(where: { $0.type == "cash" })?.id : MoneyEngine.defaultAccountID(accounts)
            let category = money.income ? "Income" : SMSParser.guessCategory(money.note)
            let e = Expense(amount: money.amount, category: category, method: money.cash ? "Cash" : "UPI", note: money.note.capitalizedFirst,
                            isIncome: money.income, accountID: accountID)
            context.insert(e); try? context.save()
            let msg = money.income ? "+\(Fmt.money(money.amount)) received" : "\(Fmt.money(money.amount)) · \(category)\(money.note.isEmpty ? "" : " · \(money.note.capitalizedFirst)")"
            return Outcome(icon: money.income ? "arrow.down.left" : "indianrupeesign", message: msg) { context.delete(e); try? context.save() }
        }
        // To-do / planner item
        let item = parseItem(text, baseDay: day)
        let t = TaskItem(title: item.title, due: item.due, hasTime: item.hasTime, subject: item.subject)
        t.endDue = item.end
        context.insert(t); try? context.save()
        NotificationService.rescheduleAll(context: context)
        var msg = item.subject != nil ? "\(SubjectStyle.short(item.subject!)) · \(item.title)" : item.title
        if let d = item.due {
            msg += item.hasTime ? " · \(Fmt.relativeDay(d)) \(Fmt.time.string(from: d))" : " · \(Fmt.relativeDay(d))"
        }
        return Outcome(icon: item.subject != nil ? "graduationcap.fill" : "checklist", message: msg) { context.delete(t); try? context.save() }
    }

    // MARK: Money

    private static func parseMoney(_ lower: String, original: String) -> (amount: Double, note: String, income: Bool, cash: Bool)? {
        var s = lower
        var income = false
        for p in ["got ", "received ", "receive ", "earned ", "income ", "+"] where s.hasPrefix(p) {
            income = true; s = String(s.dropFirst(p.count))
        }
        for p in ["spent ", "paid ", "spend ", "pay "] where s.hasPrefix(p) { s = String(s.dropFirst(p.count)) }
        // amount must be the first token: "250 swiggy", "₹250 swiggy", "rs 250 swiggy", "250rs swiggy"
        guard let re = try? NSRegularExpression(pattern: #"^(?:₹|rs\.?\s*|inr\s*)?(\d+(?:\.\d{1,2})?)\s*(?:rs|₹|rupees|inr)?\b\s*(.*)$"#),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              let r1 = Range(m.range(at: 1), in: s), let amount = Double(s[r1]), amount > 0 else { return nil }
        var note = Range(m.range(at: 2), in: s).map { String(s[$0]) } ?? ""
        // "250" alone or "3 pages" shouldn't be money: require a word after or explicit currency/verb
        let explicit = lower.hasPrefix("₹") || lower.hasPrefix("rs") || income || lower.hasPrefix("spent") || lower.hasPrefix("paid")
        guard !note.isEmpty || explicit else { return nil }
        // "2 eggs", "5 pushups": small bare numbers are counts, not rupees
        if !explicit && amount < 10 { return nil }
        let cash = note.contains("cash")
        for w in ["on ", "for ", "at ", "to ", "from "] where note.hasPrefix(w) { note = String(note.dropFirst(w.count)) }
        note = note.replacingOccurrences(of: "in cash", with: "").replacingOccurrences(of: "cash", with: "").trimmingCharacters(in: .whitespaces)
        // Don't treat "6pm gym" or "2 hours study" as money
        if note.hasPrefix("pm") || note.hasPrefix("am") || note.hasPrefix(":") || note.hasPrefix("h ") || note.hasPrefix("hour") || note.hasPrefix("min") { return nil }
        return (amount, note, income, cash)
    }

    // MARK: Items

    struct Item { var title: String; var due: Date?; var hasTime: Bool; var end: Date?; var subject: String? }

    static func parseItem(_ text: String, baseDay: Date) -> Item {
        var tokens = text.split(separator: " ").map(String.init)
        var day: Date? = nil
        var startComps: (Int, Int)? = nil
        var endComps: (Int, Int)? = nil
        let cal = Calendar.current
        let weekdays = ["sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7]

        var keep: [String] = []
        var i = 0
        while i < tokens.count {
            let w = tokens[i].lowercased().trimmingCharacters(in: .punctuationCharacters)
            if w == "today" || w == "tonight" { day = baseDay; i += 1; continue }
            if w == "tomorrow" || w == "tmr" || w == "tmrw" { day = baseDay.adding(days: 1); i += 1; continue }
            if let wd = weekdays.first(where: { w.hasPrefix($0.key) && w.count <= 9 && (w.count == 3 || w.hasSuffix("day") || ["tues", "thur", "thurs", "weds"].contains(w)) })?.value {
                var d = baseDay.adding(days: 1)
                while d.weekday != wd { d = d.adding(days: 1) }
                day = d; i += 1; continue
            }
            if ["due", "by", "at", "on", "from"].contains(w), i + 1 < tokens.count { i += 1; continue }
            if let range = timeRange(w) {
                startComps = range.0; endComps = range.1; i += 1; continue
            }
            if let t = time(w) {
                if startComps == nil { startComps = t } else { endComps = t }
                i += 1; continue
            }
            if (w == "-" || w == "to"), startComps != nil, i + 1 < tokens.count, let t = time(tokens[i + 1].lowercased()) {
                endComps = t; i += 2; continue
            }
            keep.append(tokens[i]); i += 1
        }
        tokens = keep
        var title = tokens.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty { title = text }
        let subj = subject(in: text.lowercased())
        let isSchoolish = subj != nil && (text.lowercased().contains("due") || text.lowercased().contains("hw") || text.lowercased().contains("ia") || text.lowercased().contains("homework") || text.lowercased().contains("test") || text.lowercased().contains("essay") || text.lowercased().contains("assignment") || text.lowercased().contains("revision") || text.lowercased().contains("study") || text.lowercased().contains("past paper"))

        var due: Date? = nil
        var end: Date? = nil
        let baseForTime = day ?? baseDay
        if let (h, m) = startComps {
            var start = cal.date(bySettingHour: h, minute: m, second: 0, of: baseForTime) ?? baseForTime
            if day == nil, start < Date().addingTimeInterval(-3600), baseDay.isSameDay(as: Date()) {
                // "gym 6" typed at 7pm probably means 6pm; if still past, it's for tomorrow
                if h < 12, let pm = cal.date(bySettingHour: h + 12, minute: m, second: 0, of: baseForTime), pm > Date() { start = pm }
            }
            due = start
            if let (eh, em) = endComps {
                var e = cal.date(bySettingHour: eh, minute: em, second: 0, of: baseForTime) ?? start
                if e <= start, eh < 12 { e = cal.date(bySettingHour: eh + 12, minute: em, second: 0, of: baseForTime) ?? e }
                if e > start { end = e }
            }
        } else {
            due = (day ?? baseDay).startOfDay.addingTimeInterval(12 * 3600)
        }
        return Item(title: title.capitalizedFirst, due: due, hasTime: startComps != nil, end: end, subject: isSchoolish ? subj : nil)
    }

    /// "6pm", "6:30pm", "18:00", "6:30", "6am"
    static func time(_ w: String) -> (Int, Int)? {
        let s = w.replacingOccurrences(of: ".", with: ":")
        guard let re = try? NSRegularExpression(pattern: #"^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?$"#),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        let hasColon = m.range(at: 2).location != NSNotFound
        let hasAmPm = m.range(at: 3).location != NSNotFound
        guard hasColon || hasAmPm else { return nil }   // bare numbers aren't times
        var h = Int(s[Range(m.range(at: 1), in: s)!]) ?? 0
        let min = hasColon ? Int(s[Range(m.range(at: 2), in: s)!]) ?? 0 : 0
        if hasAmPm {
            let ap = String(s[Range(m.range(at: 3), in: s)!])
            if ap == "pm" && h < 12 { h += 12 }
            if ap == "am" && h == 12 { h = 0 }
        }
        guard h < 24, min < 60 else { return nil }
        return (h, min)
    }

    /// "4-5:30", "4pm-6pm", "16:00-17:30"
    static func timeRange(_ w: String) -> ((Int, Int), (Int, Int))? {
        let parts = w.split(separator: "-").map(String.init)
        guard parts.count == 2 else { return nil }
        var endPart = parts[1]
        var startPart = parts[0]
        let endAmPm = endPart.hasSuffix("pm") ? "pm" : (endPart.hasSuffix("am") ? "am" : "")
        if !startPart.hasSuffix("am") && !startPart.hasSuffix("pm") && !startPart.contains(":") { startPart += endAmPm.isEmpty ? ":00" : endAmPm }
        if !endPart.hasSuffix("am") && !endPart.hasSuffix("pm") && !endPart.contains(":") { endPart += ":00" }
        guard var a = time(startPart), var b = time(endPart) else { return nil }
        // "4-5:30" with no am/pm during the day → assume afternoon
        if endAmPm.isEmpty && !parts[0].contains("am") && !parts[0].contains("pm") && a.0 < 8 { a.0 += 12; if b.0 < 12 { b.0 += 12 } }
        return (a, b)
    }

    static func subject(in lower: String) -> String? {
        let list = Prefs.subjectList
        func find(_ key: String) -> String? { list.first { $0.lowercased().contains(key) } }
        let map: [(String, String)] = [("econ", "econ"), ("physics", "phys"), ("phy ", "phys"), ("math", "math"), ("maths", "math"), ("bm ", "bus"), ("business", "bus"),
                                       ("english", "eng"), ("eng ", "eng"), ("french", "fren"), ("tok", "tok"), ("cas", "cas")]
        let padded = " " + lower + " "
        for (k, v) in map where padded.contains(" " + k) || padded.contains(k + " ") {
            if let s = find(v) { return s }
        }
        return nil
    }

    // MARK: Helpers

    static func amountML(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return nil }
        let num = Double(t.filter { $0.isNumber || $0 == "." }) ?? 0
        if t.contains("l") && !t.contains("ml") { return num * 1000 }
        if t.contains("glass") { return max(1, num) * 250 }
        if num > 0 && num <= 10 { return num * 1000 }   // "water 2" → 2 L
        return num > 0 ? num : nil
    }

    /// "3h20", "3h 20m", "200", "2.5h", "45m"
    static func minutes(_ s: String) -> Int? {
        let t = s.replacingOccurrences(of: " ", with: "").lowercased()
        guard !t.isEmpty else { return nil }
        if let re = try? NSRegularExpression(pattern: #"^(\d+(?:\.\d+)?)h(?:rs?|ours?)?(\d+)?m?(?:in|ins)?$"#),
           let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) {
            let h = Double(t[Range(m.range(at: 1), in: t)!]) ?? 0
            let mm = m.range(at: 2).location != NSNotFound ? Int(t[Range(m.range(at: 2), in: t)!]) ?? 0 : 0
            return Int(h * 60) + mm
        }
        if let re = try? NSRegularExpression(pattern: #"^(\d+)m(?:in|ins)?$"#), let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) {
            return Int(t[Range(m.range(at: 1), in: t)!])
        }
        if let n = Int(t) { return n }
        if let re = try? NSRegularExpression(pattern: #"^(\d+):(\d{2})$"#), let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) {
            return (Int(t[Range(m.range(at: 1), in: t)!]) ?? 0) * 60 + (Int(t[Range(m.range(at: 2), in: t)!]) ?? 0)
        }
        return nil
    }
}

@MainActor
enum ScreenTime {
    static var goal: Int { max(30, UserDefaults.standard.integer(forKey: Prefs.screenGoal)) }

    @discardableResult
    static func set(_ minutes: Int, on day: Date, context: ModelContext) -> ScreenTimeLog? {
        let d = day.startOfDay
        let all = (try? context.fetch(FetchDescriptor<ScreenTimeLog>())) ?? []
        all.filter { $0.day == d }.forEach { context.delete($0) }
        let log = ScreenTimeLog(day: d, minutes: minutes)
        context.insert(log)
        if let h = HabitEngine.habit("screen", context: context) {
            HabitEngine.setValue(h, minutes <= goal ? 1 : 0, on: d, context: context)
        }
        try? context.save()
        return log
    }

    static func minutes(on day: Date, _ logs: [ScreenTimeLog]) -> Int? {
        logs.first { $0.day == day.startOfDay }?.minutes
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
