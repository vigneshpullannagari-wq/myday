import SwiftUI
import SwiftData
import Charts

// MARK: - Nutrition history

struct NutritionHistoryView: View {
    @Query(sort: \FoodEntry.date, order: .reverse) private var entries: [FoodEntry]
    @State private var range: RangeOption = .week
    @State private var selected: Date?
    @AppStorage(Prefs.kcalTarget) private var kcalT = 2500.0
    @AppStorage(Prefs.proteinTarget) private var proteinT = 140.0
    @AppStorage(Prefs.carbsTarget) private var carbsT = 300.0
    @AppStorage(Prefs.fatTarget) private var fatT = 75.0

    private struct DayRow: Identifiable { var id: Date { date }; let date: Date; let n: DayNutrition; let logged: Bool }
    private struct Slice: Identifiable { var id: String { name }; let name: String; let kcal: Double; let grams: Double; let color: Color }
    private struct FoodCount: Identifiable { var id: String { name }; let name: String; let count: Int; let kcal: Double; let protein: Double }

    var body: some View {
        let days = (0..<range.rawValue).reversed().map { Date().startOfDay.adding(days: -$0) }
        let rows = days.map { d in DayRow(date: d, n: DayNutrition.of(entries, on: d), logged: entries.contains { $0.date.isSameDay(as: d) }) }
        let logged = rows.filter(\.logged)
        let c = Double(max(logged.count, 1))
        let avg = DayNutrition(calories: logged.map(\.n.calories).reduce(0, +) / c, protein: logged.map(\.n.protein).reduce(0, +) / c,
                               carbs: logged.map(\.n.carbs).reduce(0, +) / c, fat: logged.map(\.n.fat).reduce(0, +) / c)
        let sel = selected.flatMap { s in rows.first { $0.date.isSameDay(as: s) } }
        ScrollView {
            VStack(spacing: 16) {
                Picker("Range", selection: $range) { ForEach(RangeOption.allCases) { Text($0.label).tag($0) } }.pickerStyle(.segmented)

                TintCard(tint: Tint.food) {
                    CardHeader(title: "Daily Average", icon: "fork.knife", tint: Tint.food, trailing: "\(logged.count) days logged")
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(Int(avg.calories))").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                        Text("kcal of \(Int(kcalT))").foregroundStyle(.secondary)
                    }
                    MacroBar(name: "Protein", value: avg.protein, target: proteinT, tint: Tint.protein)
                    MacroBar(name: "Carbs", value: avg.carbs, target: carbsT, tint: Tint.carbs)
                    MacroBar(name: "Fat", value: avg.fat, target: fatT, tint: Tint.fat)
                }

                TintCard {
                    HStack {
                        Text(sel.map { $0.date.formatted(.dateTime.weekday(.abbreviated).day().month()) } ?? "Calories").font(.headline)
                        Spacer()
                        Text(sel.map { "\(Int($0.n.calories)) kcal · \(Int($0.n.protein)) g protein" } ?? "target \(Int(kcalT))")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(sel == nil ? Color.secondary : Tint.food)
                    }
                    Chart {
                        ForEach(rows) { r in
                            BarMark(x: .value("Day", r.date, unit: .day), y: .value("kcal", r.n.calories))
                                .foregroundStyle((r.n.calories > kcalT * 1.1 ? Color.red.opacity(0.75) : Tint.food).gradient)
                                .cornerRadius(range == .week ? 6 : 3)
                                .opacity(sel == nil || sel!.date == r.date ? 1 : 0.35)
                        }
                        RuleMark(y: .value("Target", kcalT)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    .chartXSelection(value: $selected)
                    .chartXAxis { dayAxis }
                    .frame(height: 190)
                }

                TintCard {
                    CardHeader(title: "Protein", icon: "bolt.fill", tint: Tint.protein,
                               trailing: "hit target on \(rows.filter { $0.n.protein >= proteinT }.count) days")
                    Chart {
                        ForEach(rows) { r in
                            LineMark(x: .value("Day", r.date, unit: .day), y: .value("g", r.n.protein))
                                .foregroundStyle(Tint.protein).interpolationMethod(.catmullRom).lineStyle(StrokeStyle(lineWidth: 2.5))
                            PointMark(x: .value("Day", r.date, unit: .day), y: .value("g", r.n.protein))
                                .foregroundStyle(r.n.protein >= proteinT ? Tint.protein : Tint.protein.opacity(0.4)).symbolSize(26)
                        }
                        RuleMark(y: .value("Target", proteinT)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    .chartXAxis { dayAxis }
                    .frame(height: 150)
                }

                if avg.calories > 0 {
                    let slices = [Slice(name: "Protein", kcal: avg.protein * 4, grams: avg.protein, color: Tint.protein),
                                  Slice(name: "Carbs", kcal: avg.carbs * 4, grams: avg.carbs, color: Tint.carbs),
                                  Slice(name: "Fat", kcal: avg.fat * 9, grams: avg.fat, color: Tint.fat)]
                    let total = max(slices.map(\.kcal).reduce(0, +), 1)
                    TintCard {
                        CardHeader(title: "Where Calories Come From", icon: "chart.pie.fill", tint: Tint.food)
                        HStack(spacing: 20) {
                            Chart(slices) { s in
                                SectorMark(angle: .value("kcal", s.kcal), innerRadius: .ratio(0.62), angularInset: 2)
                                    .foregroundStyle(s.color).cornerRadius(4)
                            }
                            .frame(width: 120, height: 120)
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(slices) { s in
                                    HStack(spacing: 8) {
                                        Circle().fill(s.color).frame(width: 9, height: 9)
                                        Text(s.name).font(.subheadline)
                                        Spacer()
                                        Text("\(Int((s.kcal / total * 100).rounded()))%").font(.subheadline.weight(.semibold)).monospacedDigit()
                                    }
                                }
                            }
                        }
                    }
                }

                topFoods(days.first ?? Date())

                TintCard {
                    CardHeader(title: "Daily History", icon: "calendar", tint: Tint.food)
                    ForEach(rows.reversed()) { r in
                        HStack {
                            Text(r.date.formatted(.dateTime.weekday(.abbreviated).day().month())).font(.subheadline)
                            Spacer()
                            if r.logged {
                                Text("\(Int(r.n.protein)) g P").font(.caption).foregroundStyle(.secondary).monospacedDigit()
                                Text("\(Int(r.n.calories)) kcal").font(.subheadline.weight(.semibold)).monospacedDigit().frame(width: 86, alignment: .trailing)
                            } else {
                                Text("Not logged").font(.subheadline).foregroundStyle(.tertiary)
                            }
                        }
                        if r.date != rows.first?.date { Divider() }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Nutrition")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var dayAxis: some AxisContent {
        AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) { _ in
            AxisValueLabel(format: range == .week ? .dateTime.weekday(.narrow) : .dateTime.day().month(.abbreviated))
        }
    }

    private func topFoods(_ since: Date) -> some View {
        var map: [String: FoodCount] = [:]
        for e in entries where e.date >= since {
            let old = map[e.name]
            map[e.name] = FoodCount(name: e.name, count: (old?.count ?? 0) + 1,
                                    kcal: (old?.kcal ?? 0) + e.calories * e.servings, protein: (old?.protein ?? 0) + e.protein * e.servings)
        }
        let top = map.values.sorted { $0.count == $1.count ? $0.kcal > $1.kcal : $0.count > $1.count }.prefix(8)
        return TintCard {
            CardHeader(title: "Most Eaten", icon: "star.fill", tint: Tint.food)
            if top.isEmpty { Text("Nothing logged in this period.").font(.subheadline).foregroundStyle(.secondary) }
            ForEach(Array(top)) { f in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(f.name).font(.subheadline.weight(.medium))
                        Text("\(f.count)× · \(Int(f.protein)) g protein total").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(Int(f.kcal)) kcal").font(.subheadline.weight(.semibold)).monospacedDigit()
                }
            }
        }
    }
}

// MARK: - Water history

struct WaterHistoryView: View {
    @Query(sort: \Habit.order) private var habits: [Habit]
    @State private var range: RangeOption = .week
    @AppStorage(Prefs.waterTarget) private var target = 3000.0

    var body: some View {
        let water = habits.first { $0.autoKey == "water" }
        let pts = (0..<range.rawValue).reversed().map { i -> MetricPoint in
            let d = Date().startOfDay.adding(days: -i)
            return MetricPoint(date: d, value: water?.value(on: d) ?? 0)
        }
        let logged = pts.filter { $0.value > 0 }
        let avg = logged.isEmpty ? 0 : logged.map(\.value).reduce(0, +) / Double(logged.count)
        var streak = 0
        for p in pts.reversed() { if p.value >= target { streak += 1 } else if !p.date.isSameDay(as: Date()) { break } }
        return ScrollView {
            VStack(spacing: 16) {
                Picker("Range", selection: $range) { ForEach(RangeOption.allCases) { Text($0.label).tag($0) } }.pickerStyle(.segmented)
                TintCard(tint: Tint.water) {
                    HStack(spacing: 18) {
                        WaterGlass(progress: (pts.last?.value ?? 0) / max(target, 1)).frame(width: 64, height: 86)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Today").font(.subheadline).foregroundStyle(.secondary)
                            Text(String(format: "%.2f L", (pts.last?.value ?? 0) / 1000)).font(.system(size: 34, weight: .bold, design: .rounded))
                            Text("of \(String(format: "%.1f", target / 1000)) L").foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
                TintCard {
                    CardHeader(title: "Trend", icon: "drop.fill", tint: Tint.water)
                    Chart {
                        ForEach(pts) { p in
                            BarMark(x: .value("Day", p.date, unit: .day), y: .value("L", p.value / 1000))
                                .foregroundStyle((p.value >= target ? Tint.water : Tint.water.opacity(0.45)).gradient)
                                .cornerRadius(range == .week ? 6 : 3)
                        }
                        RuleMark(y: .value("Goal", target / 1000)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) { _ in
                            AxisValueLabel(format: range == .week ? .dateTime.weekday(.narrow) : .dateTime.day().month(.abbreviated))
                        }
                    }
                    .frame(height: 190)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                        StatTile(title: "Average", value: String(format: "%.1f L", avg / 1000))
                        StatTile(title: "Days at goal", value: "\(pts.filter { $0.value >= target }.count) of \(range.rawValue)", tint: Tint.water)
                        StatTile(title: "Current streak", value: "\(streak) day\(streak == 1 ? "" : "s")")
                        StatTile(title: "Best day", value: String(format: "%.1f L", (pts.map(\.value).max() ?? 0) / 1000))
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Water")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Focus history

struct FocusHistoryView: View {
    @Query(sort: \StudyLog.start, order: .reverse) private var logs: [StudyLog]
    @State private var range: RangeOption = .week
    private struct SubjectTotal: Identifiable { var id: String { name }; let name: String; let minutes: Int }
    private struct DaySubject: Identifiable { var id: String { "\(date)-\(subject)" }; let date: Date; let subject: String; let minutes: Int }

    var body: some View {
        let since = Date().startOfDay.adding(days: -(range.rawValue - 1))
        let inRange = logs.filter { $0.start >= since }
        let total = inRange.reduce(0) { $0 + $1.minutes }
        var bySubject: [String: Int] = [:]
        for l in inRange { bySubject[l.subject, default: 0] += l.minutes }
        let subjects = bySubject.map { pair in SubjectTotal(name: pair.key, minutes: pair.value) }.sorted { $0.minutes > $1.minutes }
        var grid: [String: Int] = [:]
        for l in inRange { grid["\(l.start.startOfDay.timeIntervalSince1970)|\(l.subject)", default: 0] += l.minutes }
        let stacked = grid.map { pair -> DaySubject in
            let parts = pair.key.split(separator: "|", maxSplits: 1)
            return DaySubject(date: Date(timeIntervalSince1970: Double(parts[0]) ?? 0), subject: String(parts.count > 1 ? parts[1] : ""), minutes: pair.value)
        }
        let activeDays = Set(inRange.map { $0.start.startOfDay }).count
        return ScrollView {
            VStack(spacing: 16) {
                Picker("Range", selection: $range) { ForEach(RangeOption.allCases) { Text($0.label).tag($0) } }.pickerStyle(.segmented)
                TintCard(tint: Tint.focus) {
                    CardHeader(title: "Focus Time", icon: "brain.head.profile", tint: Tint.focus)
                    Text(Fmt.duration(seconds: Double(total * 60))).font(.system(size: 40, weight: .bold, design: .rounded))
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                        StatTile(title: "Sessions", value: "\(inRange.count)")
                        StatTile(title: "Days studied", value: "\(activeDays) of \(range.rawValue)")
                        StatTile(title: "Daily average", value: Fmt.duration(seconds: Double(total * 60) / Double(range.rawValue)))
                        StatTile(title: "Average session", value: inRange.isEmpty ? "–" : "\(total / inRange.count) min")
                    }
                }
                TintCard {
                    CardHeader(title: "By Day", icon: "chart.bar.fill", tint: Tint.focus)
                    if stacked.isEmpty {
                        Text("No study sessions in this period.").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Chart(stacked) { s in
                            BarMark(x: .value("Day", s.date, unit: .day), y: .value("Minutes", s.minutes))
                                .foregroundStyle(by: .value("Subject", SubjectStyle.short(s.subject)))
                                .cornerRadius(3)
                        }
                        .chartXScale(domain: since...Date().startOfDay.adding(days: 1))
                        .chartXAxis {
                            AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) { _ in
                                AxisValueLabel(format: range == .week ? .dateTime.weekday(.narrow) : .dateTime.day().month(.abbreviated))
                            }
                        }
                        .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { if let m = v.as(Int.self) { Text("\(m)m") } } } }
                        .frame(height: 200)
                    }
                }
                if !subjects.isEmpty {
                    TintCard {
                        CardHeader(title: "By Subject", icon: "books.vertical.fill", tint: Tint.focus)
                        ForEach(subjects) { s in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(s.name).font(.subheadline.weight(.medium))
                                    Spacer()
                                    Text(Fmt.duration(seconds: Double(s.minutes * 60))).font(.subheadline.weight(.semibold)).monospacedDigit()
                                }
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Tint.focus.opacity(0.13))
                                        Capsule().fill(Tint.focus.gradient).frame(width: g.size.width * Double(s.minutes) / Double(max(subjects.first?.minutes ?? 1, 1)))
                                    }
                                }
                                .frame(height: 7)
                            }
                        }
                    }
                }
                TintCard {
                    CardHeader(title: "Sessions", icon: "list.bullet", tint: Tint.focus)
                    if inRange.isEmpty { Text("Nothing yet.").font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(inRange.prefix(40)) { l in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(l.subject).font(.subheadline.weight(.medium))
                                Text(l.start.formatted(.dateTime.weekday(.abbreviated).day().month().hour().minute())).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(l.minutes) min").font(.subheadline.weight(.semibold)).monospacedDigit()
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Focus")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { AppRouter.shared.showStudyTimer = true } label: { Label("Start", systemImage: "timer") }
            }
        }
    }
}

// MARK: - Weather

struct WeatherDetailView: View {
    @State private var weather = WeatherService.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TintCard(tint: .orange) {
                    HStack(spacing: 16) {
                        Image(systemName: weather.symbol).symbolRenderingMode(.multicolor).font(.system(size: 54))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(weather.temperature.map { "\(Int($0.rounded()))°" } ?? "–").font(.system(size: 48, weight: .bold, design: .rounded))
                            Text(weather.condition).font(.headline)
                            if let h = weather.high, let l = weather.low {
                                Text("High \(Int(h.rounded()))° · Low \(Int(l.rounded()))°").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                        StatTile(title: "Feels like", value: weather.feelsLike.map { "\(Int($0.rounded()))°" } ?? "–")
                        StatTile(title: "Humidity", value: weather.humidity.map { "\(Int($0))%" } ?? "–")
                        StatTile(title: "Wind", value: weather.wind.map { "\(Int($0.rounded())) km/h" } ?? "–")
                        StatTile(title: "Rain chance", value: weather.rainChance.map { "\(Int($0))%" } ?? "–")
                        if let d = weather.days.first {
                            StatTile(title: "UV index", value: String(format: "%.0f", d.uv), tint: d.uv >= 8 ? .red : d.uv >= 6 ? .orange : .primary)
                            StatTile(title: "Sunrise / sunset", value: "\(d.sunrise.map { Fmt.time.string(from: $0) } ?? "–") / \(d.sunset.map { Fmt.time.string(from: $0) } ?? "–")")
                        }
                    }
                }
                if !weather.hours.isEmpty {
                    TintCard {
                        CardHeader(title: "Next 24 Hours", icon: "clock.fill", tint: .orange)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 18) {
                                ForEach(weather.hours) { h in
                                    VStack(spacing: 6) {
                                        Text(h.time.formatted(.dateTime.hour())).font(.caption).foregroundStyle(.secondary)
                                        Image(systemName: WeatherService.symbol(h.code, isDay: h.isDay)).symbolRenderingMode(.multicolor).font(.title3).frame(height: 26)
                                        Text("\(Int(h.temp.rounded()))°").font(.subheadline.weight(.semibold))
                                        Text(h.rain >= 20 ? "\(Int(h.rain))%" : " ").font(.caption2).foregroundStyle(.blue)
                                    }
                                }
                            }
                        }
                        Chart(weather.hours) { h in
                            AreaMark(x: .value("Hour", h.time), y: .value("Rain", h.rain))
                                .foregroundStyle(Color.blue.opacity(0.25).gradient).interpolationMethod(.catmullRom)
                        }
                        .chartYScale(domain: 0...100)
                        .chartYAxis { AxisMarks(values: [0, 50, 100]) { v in AxisGridLine(); AxisValueLabel { if let p = v.as(Int.self) { Text("\(p)%") } } } }
                        .chartXAxis { AxisMarks(values: .stride(by: .hour, count: 6)) { _ in AxisValueLabel(format: .dateTime.hour()) } }
                        .frame(height: 90)
                        Text("Chance of rain").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                if !weather.days.isEmpty {
                    let lo = weather.days.map(\.low).min() ?? 0, hi = weather.days.map(\.high).max() ?? 1
                    TintCard {
                        CardHeader(title: "7-Day Forecast", icon: "calendar", tint: .orange)
                        ForEach(weather.days) { d in
                            HStack(spacing: 12) {
                                Text(d.date.isSameDay(as: Date()) ? "Today" : d.date.formatted(.dateTime.weekday(.abbreviated))).font(.subheadline).frame(width: 50, alignment: .leading)
                                Image(systemName: WeatherService.symbol(d.code)).symbolRenderingMode(.multicolor).frame(width: 26)
                                Text(d.rain >= 20 ? "\(Int(d.rain))%" : "").font(.caption).foregroundStyle(.blue).frame(width: 34, alignment: .leading)
                                Text("\(Int(d.low.rounded()))°").font(.subheadline).foregroundStyle(.secondary).frame(width: 32, alignment: .trailing)
                                GeometryReader { g in
                                    let span = max(hi - lo, 1)
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color(.tertiarySystemFill))
                                        Capsule().fill(LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing))
                                            .frame(width: max(6, g.size.width * (d.high - d.low) / span))
                                            .offset(x: g.size.width * (d.low - lo) / span)
                                    }
                                }
                                .frame(height: 6)
                                Text("\(Int(d.high.rounded()))°").font(.subheadline.weight(.semibold)).frame(width: 32, alignment: .trailing)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Weather")
        .navigationBarTitleDisplayMode(.inline)
        .task { await weather.refresh() }
    }
}
