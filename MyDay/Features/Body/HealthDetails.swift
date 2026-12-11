import SwiftUI
import SwiftData
import Charts

// MARK: - Metric definitions

enum HealthMetric: String, Identifiable, CaseIterable, Hashable {
    case recovery, sleep, strain, hrv, rhr, spo2, skinTemp, respiratory, sleepDebt, calories, steps, screen
    var id: String { rawValue }

    var title: String {
        switch self {
        case .recovery: "Recovery"
        case .sleep: "Sleep"
        case .strain: "Strain"
        case .hrv: "Heart Rate Variability"
        case .rhr: "Resting Heart Rate"
        case .spo2: "Blood Oxygen"
        case .skinTemp: "Skin Temperature"
        case .respiratory: "Respiratory Rate"
        case .sleepDebt: "Sleep Debt"
        case .calories: "Calories Burned"
        case .steps: "Steps"
        case .screen: "Screen Time"
        }
    }

    var icon: String {
        switch self {
        case .recovery: "heart.fill"
        case .sleep: "moon.fill"
        case .strain: "flame.fill"
        case .hrv: "waveform.path.ecg"
        case .rhr: "heart.text.square.fill"
        case .spo2: "lungs.fill"
        case .skinTemp: "thermometer.medium"
        case .respiratory: "wind"
        case .sleepDebt: "bed.double.fill"
        case .calories: "bolt.heart.fill"
        case .steps: "figure.walk"
        case .screen: "iphone"
        }
    }

    var color: Color {
        switch self {
        case .recovery: Color(red: 0.13, green: 0.75, blue: 0.45)
        case .sleep, .sleepDebt: Theme.sleep
        case .strain: Theme.strain
        case .hrv: Theme.mint
        case .rhr: Color(red: 0.93, green: 0.36, blue: 0.40)
        case .spo2: Color(red: 0.20, green: 0.60, blue: 0.95)
        case .skinTemp: .orange
        case .respiratory: .teal
        case .calories: Color(red: 0.98, green: 0.55, blue: 0.24)
        case .steps: .green
        case .screen: .indigo
        }
    }

    /// Bars for totals, lines for vitals.
    var usesBars: Bool { [.sleep, .strain, .calories, .steps, .screen, .sleepDebt, .recovery].contains(self) }
    var higherIsBetter: Bool? {
        switch self {
        case .recovery, .sleep, .hrv, .spo2, .steps: true
        case .rhr, .sleepDebt, .screen: false
        default: nil
        }
    }

    func format(_ v: Double) -> String {
        switch self {
        case .recovery: "\(Int(v.rounded()))%"
        case .sleep, .sleepDebt: Fmt.duration(seconds: v * 3600)
        case .strain: String(format: "%.1f", v)
        case .hrv: "\(Int(v.rounded())) ms"
        case .rhr: "\(Int(v.rounded())) bpm"
        case .spo2: String(format: "%.1f%%", v)
        case .skinTemp: String(format: "%.1f°C", v)
        case .respiratory: String(format: "%.1f rpm", v)
        case .calories: "\(Fmt.number(v)) kcal"
        case .steps: Fmt.number(v)
        case .screen: Fmt.duration(seconds: v * 60)
        }
    }

    var about: String {
        switch self {
        case .recovery: "How ready your body is to take on strain, from HRV, resting heart rate, sleep and respiratory rate. Green (67–100%) is a good day to push, yellow (34–66%) means train as planned, red (0–33%) means go easy."
        case .sleep: "Time actually asleep (light, deep and REM), not time in bed. Your sleep need goes up after hard days, short nights and late naps."
        case .strain: "Cardiovascular load for the day on a 0–21 scale. The suggested range is based on this morning's recovery."
        case .hrv: "The variation in time between heartbeats while you sleep. Higher than your normal usually means you're well recovered; a sharp drop can mean stress, illness, alcohol or poor sleep."
        case .rhr: "Your heart rate during deep sleep. Lower than your normal is a good sign; a rise of a few beats often comes before illness or after a hard day."
        case .spo2: "Oxygen saturation during sleep. 95–100% is normal. A drop below your usual range is worth watching, especially with a raised resting heart rate."
        case .skinTemp: "Skin temperature during sleep. What matters is the change from your normal: a rise of 0.5°C or more can mean you're getting sick."
        case .respiratory: "Breaths per minute during sleep. It stays very stable, so a jump of 1+ rpm above your normal is an early sign of illness."
        case .sleepDebt: "How far each night fell short of what WHOOP said you needed. Debt carries into the next night's need."
        case .calories: "Total energy WHOOP estimates you burned each day, including your resting metabolism."
        case .steps: "Steps counted by your iPhone and any connected devices through Apple Health."
        case .screen: "Daily screen time you've logged from Settings → Screen Time on your iPhone."
        }
    }
}

struct MetricPoint: Identifiable {
    var id: Date { date }
    let date: Date
    let value: Double
}

@MainActor
enum MetricData {
    static func series(_ m: HealthMetric, days: Int, screenLogs: [ScreenTimeLog] = []) -> [MetricPoint] {
        let w = WhoopService.shared
        let cutoff = Date().adding(days: -days).startOfDay
        let pts: [(date: Date, value: Double)]
        switch m {
        case .recovery: pts = w.recoveries(days: days)
        case .sleep: pts = w.sleepHours(days: days)
        case .strain: pts = w.strain(days: days)
        case .hrv: pts = w.hrv(days: days)
        case .rhr: pts = w.rhr(days: days)
        case .spo2:
            pts = w.snapshot.recoveries.compactMap { r in
                guard let d = r.createdAt, d >= cutoff, let v = r.score?.spo2Percentage else { return nil }
                return (date: d.startOfDay, value: v)
            }
        case .skinTemp:
            pts = w.snapshot.recoveries.compactMap { r in
                guard let d = r.createdAt, d >= cutoff, let v = r.score?.skinTempCelsius else { return nil }
                return (date: d.startOfDay, value: v)
            }
        case .respiratory:
            pts = w.snapshot.sleeps.compactMap { s in
                guard !s.isNap, s.end >= cutoff, let v = s.score?.respiratoryRate else { return nil }
                return (date: s.end.startOfDay, value: v)
            }
        case .sleepDebt:
            pts = w.snapshot.sleeps.compactMap { s in
                guard !s.isNap, s.end >= cutoff, let need = s.neededMilli else { return nil }
                return (date: s.end.startOfDay, value: max(0, need - s.asleepMilli) / 3_600_000)
            }
        case .calories:
            pts = w.snapshot.cycles.compactMap { c in
                guard c.start >= cutoff, let kj = c.score?.kilojoule else { return nil }
                return (date: c.start.startOfDay, value: kj / 4.184)
            }
        case .steps: pts = []
        case .screen:
            pts = (0..<days).reversed().compactMap { i in
                let d = Date().startOfDay.adding(days: -i)
                return ScreenTime.minutes(on: d, screenLogs).map { (date: d, value: Double($0)) }
            }
        }
        // One value per day (keep the latest).
        var byDay: [Date: Double] = [:]
        for p in pts { byDay[p.date] = p.value }
        return byDay.map { MetricPoint(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date }
    }
}

// MARK: - Shared pieces

struct StatTile: View {
    let title: String
    let value: String
    var tint: Color = .primary
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.headline, design: .rounded)).foregroundStyle(tint).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct DetailLinkCard<Content: View, Destination: View>: View {
    @ViewBuilder var destination: () -> Destination
    @ViewBuilder var content: () -> Content
    var body: some View {
        NavigationLink(destination: destination) {
            content()
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "chevron.right.circle.fill").font(.title3).symbolRenderingMode(.hierarchical).foregroundStyle(.secondary)
                        .padding(12)
                }
        }
        .buttonStyle(.plain)
    }
}

enum RangeOption: Int, CaseIterable, Identifiable {
    case week = 7, month = 30
    var id: Int { rawValue }
    var label: String { self == .week ? "7 Days" : "30 Days" }
}

// MARK: - Metric detail

struct MetricDetailView: View {
    let metric: HealthMetric
    @Query(sort: \ScreenTimeLog.day, order: .reverse) private var screenLogs: [ScreenTimeLog]
    @State private var whoop = WhoopService.shared
    @State private var range: RangeOption = .week
    @State private var selected: Date?
    @State private var stepPoints: [MetricPoint] = []
    @State private var energyPoints: [MetricPoint] = []
    @State private var showScreenLog = false
    @AppStorage(Prefs.screenGoal) private var screenGoal = 180

    private var points: [MetricPoint] {
        if metric == .steps { return Array(stepPoints.suffix(range.rawValue)) }
        return MetricData.series(metric, days: range.rawValue, screenLogs: screenLogs)
    }

    private var goal: Double? {
        switch metric {
        case .steps: 10_000
        case .screen: Double(screenGoal)
        case .sleep: whoop.lastSleep?.neededMilli.map { $0 / 3_600_000 }
        default: nil
        }
    }

    var body: some View {
        let pts = points
        ScrollView {
            VStack(spacing: 16) {
                Picker("Range", selection: $range) {
                    ForEach(RangeOption.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                heroCard(pts)
                chartCard(pts)
                statsCard(pts)
                extras(pts)
                aboutCard
                if !pts.isEmpty { historyCard(pts) }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(metric.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if metric == .screen {
                ToolbarItem(placement: .topBarTrailing) { Button("Log") { showScreenLog = true } }
            }
        }
        .sheet(isPresented: $showScreenLog) { ScreenTimeSheet() }
        .task {
            guard metric == .steps else { return }
            stepPoints = await HealthService.shared.series(days: 30).map { MetricPoint(date: $0.date, value: $0.value) }
            energyPoints = await HealthService.shared.series(days: 30, energy: true).map { MetricPoint(date: $0.date, value: $0.value) }
        }
    }

    // MARK: Hero

    private func heroCard(_ pts: [MetricPoint]) -> some View {
        let latest = pts.last
        let prior = pts.dropLast().map(\.value)
        let avg = prior.isEmpty ? nil : prior.reduce(0, +) / Double(prior.count)
        return TintCard(tint: metric.color) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(latest.map { $0.date.isSameDay(as: Date()) ? "Today" : $0.date.formatted(.dateTime.weekday(.wide).day().month()) } ?? "No data yet",
                          systemImage: metric.icon)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(metric.color)
                    Text(latest.map { metric.format($0.value) } ?? "–")
                        .font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if let latest, let avg, avg > 0 {
                        let pct = (latest.value - avg) / avg * 100
                        HStack(spacing: 6) {
                            if abs(pct) >= 1 {
                                let good = metric.higherIsBetter.map { (pct > 0) == $0 }
                                Label("\(Int(abs(pct).rounded()))% \(pct > 0 ? "above" : "below")", systemImage: pct > 0 ? "arrow.up.right" : "arrow.down.right")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(good == nil ? Color.secondary : (good! ? Color.green : Color.orange))
                            } else {
                                Text("Right on").font(.subheadline.weight(.semibold))
                            }
                            Text("your \(range.rawValue)-day average of \(metric.format(avg))").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if metric == .recovery, let v = latest?.value {
                    ScoreRing(value: v, color: Theme.recoveryColor(v), label: "", lineWidth: 9).frame(width: 74, height: 74)
                }
            }
        }
    }

    // MARK: Chart

    private func barColor(_ v: Double) -> Color {
        switch metric {
        case .recovery: Theme.recoveryColor(v)
        case .screen: v > Double(screenGoal) ? .red.opacity(0.8) : metric.color
        case .steps: v >= 10_000 ? metric.color : metric.color.opacity(0.5)
        default: metric.color
        }
    }

    private func chartCard(_ pts: [MetricPoint]) -> some View {
        let avg = pts.isEmpty ? 0 : pts.map(\.value).reduce(0, +) / Double(pts.count)
        let sel = selected.flatMap { s in pts.first { $0.date.isSameDay(as: s) } }
        return TintCard {
            HStack {
                Text(sel.map { $0.date.formatted(.dateTime.weekday(.abbreviated).day().month()) } ?? "Trend").font(.headline)
                Spacer()
                Text(sel.map { metric.format($0.value) } ?? "Avg \(pts.isEmpty ? "–" : metric.format(avg))")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(sel == nil ? Color.secondary : metric.color).monospacedDigit()
            }
            if pts.count < 2 {
                Text(metric == .steps && !HealthService.shared.isAuthorized ? "Connect Apple Health to see steps." : "Not enough data yet.")
                    .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart {
                    ForEach(pts) { p in
                        if metric.usesBars {
                            BarMark(x: .value("Day", p.date, unit: .day), y: .value(metric.title, p.value))
                                .foregroundStyle(barColor(p.value).gradient)
                                .cornerRadius(range == .week ? 6 : 3)
                                .opacity(sel == nil || sel!.date == p.date ? 1 : 0.35)
                        } else {
                            AreaMark(x: .value("Day", p.date, unit: .day), y: .value(metric.title, p.value))
                                .foregroundStyle(LinearGradient(colors: [metric.color.opacity(0.25), metric.color.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                                .interpolationMethod(.catmullRom)
                            LineMark(x: .value("Day", p.date, unit: .day), y: .value(metric.title, p.value))
                                .foregroundStyle(metric.color).interpolationMethod(.catmullRom).lineStyle(StrokeStyle(lineWidth: 2.5))
                            PointMark(x: .value("Day", p.date, unit: .day), y: .value(metric.title, p.value))
                                .foregroundStyle(metric.color).symbolSize(sel?.date == p.date ? 90 : 24)
                        }
                    }
                    if let g = goal {
                        RuleMark(y: .value("Goal", g)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .annotation(position: .top, alignment: .leading) { Text(metric == .sleep ? "need" : "goal").font(.caption2).foregroundStyle(.secondary) }
                    } else if !metric.usesBars {
                        RuleMark(y: .value("Average", avg)).foregroundStyle(metric.color.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    if let s = sel {
                        RuleMark(x: .value("Selected", s.date, unit: .day)).foregroundStyle(Color.secondary.opacity(0.3))
                    }
                }
                .chartXSelection(value: $selected)
                .chartYScale(domain: yDomain(pts))
                .chartYAxis {
                    AxisMarks(position: .leading) { v in
                        AxisGridLine()
                        AxisValueLabel { if let d = v.as(Double.self) { Text(axisLabel(d)) } }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) { _ in
                        AxisValueLabel(format: range == .week ? .dateTime.weekday(.narrow) : .dateTime.day().month(.abbreviated))
                    }
                }
                .frame(height: 210)
                Text("Touch and hold the chart to see a day.").font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }

    private func yDomain(_ pts: [MetricPoint]) -> ClosedRange<Double> {
        let vals = pts.map(\.value) + (goal.map { [$0] } ?? [])
        let hi = vals.max() ?? 1, lo = vals.min() ?? 0
        switch metric {
        case .recovery: return 0...100
        case .strain: return 0...max(21, hi)
        case .spo2, .skinTemp, .respiratory, .hrv, .rhr:
            let pad = max((hi - lo) * 0.3, 1)
            return (lo - pad)...(hi + pad)
        default: return 0...max(hi * 1.1, 1)
        }
    }

    private func axisLabel(_ d: Double) -> String {
        switch metric {
        case .sleep, .sleepDebt: "\(Int(d))h"
        case .screen: "\(Int(d / 60))h"
        case .steps, .calories: d >= 1000 ? "\(Int(d / 1000))k" : "\(Int(d))"
        case .skinTemp, .respiratory, .spo2: String(format: "%.1f", d)
        default: "\(Int(d))"
        }
    }

    // MARK: Stats

    private func statsCard(_ pts: [MetricPoint]) -> some View {
        let vals = pts.map(\.value)
        let avg = vals.isEmpty ? nil : vals.reduce(0, +) / Double(vals.count)
        let lowDay = pts.min { $0.value < $1.value }
        let highDay = pts.max { $0.value < $1.value }
        return TintCard {
            CardHeader(title: "\(range.label) at a Glance", icon: "list.bullet.rectangle", tint: metric.color)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                StatTile(title: "Average", value: avg.map { metric.format($0) } ?? "–")
                StatTile(title: "Days with data", value: "\(pts.count) of \(range.rawValue)")
                StatTile(title: "Lowest", value: lowDay.map { "\(metric.format($0.value)) · \($0.date.formatted(.dateTime.weekday(.abbreviated)))" } ?? "–")
                StatTile(title: "Highest", value: highDay.map { "\(metric.format($0.value)) · \($0.date.formatted(.dateTime.weekday(.abbreviated)))" } ?? "–")
                if let g = goal, metric != .sleep {
                    let hit = metric == .screen ? vals.filter { $0 <= g }.count : vals.filter { $0 >= g }.count
                    StatTile(title: metric == .screen ? "Days under goal" : "Days at goal", value: "\(hit)", tint: metric.color)
                    StatTile(title: "Goal", value: metric.format(g))
                }
                if metric == .sleep || metric == .sleepDebt {
                    let total = MetricData.series(.sleepDebt, days: range.rawValue).map(\.value).reduce(0, +)
                    StatTile(title: "Total shortfall", value: Fmt.duration(seconds: total * 3600), tint: .orange)
                    StatTile(title: "Debt tonight", value: Fmt.duration(ms: WhoopInsights.sleepDebtMilli))
                }
                if metric == .recovery {
                    StatTile(title: "Green days", value: "\(vals.filter { $0 >= 67 }.count)", tint: Theme.recoveryColor(80))
                    StatTile(title: "Red days", value: "\(vals.filter { $0 < 34 }.count)", tint: Theme.recoveryColor(10))
                }
            }
        }
    }

    // MARK: Metric-specific sections

    @ViewBuilder
    private func extras(_ pts: [MetricPoint]) -> some View {
        switch metric {
        case .recovery: recoveryExtras(pts)
        case .sleep: sleepExtras
        case .strain: strainExtras
        case .steps: stepsExtras
        default: EmptyView()
        }
    }

    private func recoveryExtras(_ pts: [MetricPoint]) -> some View {
        let s = whoop.todayRecovery?.score
        let hrvT = WhoopInsights.trend(whoop.hrv(days: range.rawValue + 1))
        let rhrT = WhoopInsights.trend(whoop.rhr(days: range.rawValue + 1))
        let green = pts.filter { $0.value >= 67 }.count, yellow = pts.filter { $0.value >= 34 && $0.value < 67 }.count, red = pts.filter { $0.value < 34 }.count
        return Group {
            TintCard {
                CardHeader(title: "What Drove Today", icon: "slider.horizontal.3", tint: metric.color)
                contributor("HRV", s?.hrvRmssdMilli.map { "\(Int($0)) ms" }, hrvT?.pct, higherIsBetter: true)
                Divider()
                contributor("Resting HR", s?.restingHeartRate.map { "\(Int($0)) bpm" }, rhrT?.pct, higherIsBetter: false)
                Divider()
                contributor("Sleep performance", whoop.lastSleep?.score?.sleepPerformancePercentage.map { "\(Int($0))%" }, nil, higherIsBetter: true)
                Divider()
                contributor("Respiratory rate", whoop.lastSleep?.score?.respiratoryRate.map { String(format: "%.1f rpm", $0) }, nil, higherIsBetter: true)
            }
            if !pts.isEmpty {
                TintCard {
                    CardHeader(title: "Recovery Zones", icon: "circle.lefthalf.filled", tint: metric.color)
                    GeometryReader { g in
                        let total = Double(max(pts.count, 1))
                        HStack(spacing: 3) {
                            if green > 0 { RoundedRectangle(cornerRadius: 5).fill(Theme.recoveryColor(80)).frame(width: g.size.width * Double(green) / total) }
                            if yellow > 0 { RoundedRectangle(cornerRadius: 5).fill(Theme.recoveryColor(50)).frame(width: g.size.width * Double(yellow) / total) }
                            if red > 0 { RoundedRectangle(cornerRadius: 5).fill(Theme.recoveryColor(10)).frame(width: g.size.width * Double(red) / total) }
                        }
                    }
                    .frame(height: 16)
                    HStack {
                        legend("Green", green, Theme.recoveryColor(80))
                        legend("Yellow", yellow, Theme.recoveryColor(50))
                        legend("Red", red, Theme.recoveryColor(10))
                    }
                }
            }
        }
    }

    private func contributor(_ t: String, _ v: String?, _ pct: Double?, higherIsBetter: Bool) -> some View {
        HStack {
            Text(t).font(.subheadline)
            Spacer()
            if let p = pct, abs(p) >= 1 {
                let good = (p > 0) == higherIsBetter
                Label("\(Int(abs(p)))%", systemImage: p > 0 ? "arrow.up.right" : "arrow.down.right").labelStyle(.titleAndIcon)
                    .font(.caption.weight(.semibold)).foregroundStyle(good ? .green : .orange)
            }
            Text(v ?? "–").font(.subheadline.weight(.semibold)).monospacedDigit()
        }
    }

    private func legend(_ t: String, _ n: Int, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text("\(t) \(n)").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var sleepExtras: some View {
        if let s = whoop.lastSleep {
            NavigationLink { SleepNightView(sleep: s) } label: {
                SleepStagesCard(sleep: s, title: "Last Night")
            }
            .buttonStyle(.plain)
        }
        SleepScheduleCard(days: range.rawValue)
        TintCard {
            CardHeader(title: "Tonight", icon: "bed.double.fill", tint: Theme.sleep)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                StatTile(title: "Ideal bedtime", value: Fmt.time.string(from: WhoopInsights.idealBedtime), tint: Theme.sleep)
                StatTile(title: "Wake at", value: Fmt.time.string(from: WhoopInsights.nextWake))
                StatTile(title: "Sleep need", value: Fmt.duration(ms: WhoopInsights.tonightNeedMilli))
                StatTile(title: "Debt to repay", value: Fmt.duration(ms: WhoopInsights.sleepDebtMilli))
            }
        }
    }

    @ViewBuilder
    private var strainExtras: some View {
        let c = whoop.currentCycle?.score
        let target = WhoopInsights.strainTarget(whoop.todayRecovery?.score?.recoveryScore)
        TintCard {
            CardHeader(title: "Today", icon: "flame.fill", tint: Theme.strain)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                StatTile(title: "Strain", value: c?.strain.map { String(format: "%.1f", $0) } ?? "–", tint: Theme.strain)
                StatTile(title: "Suggested", value: "\(Int(target.lowerBound))–\(Int(target.upperBound))")
                StatTile(title: "Calories", value: WhoopInsights.caloriesBurned.map { "\(Int($0)) kcal" } ?? "–")
                StatTile(title: "Average / max HR", value: "\(c?.averageHeartRate.map { "\(Int($0))" } ?? "–") / \(c?.maxHeartRate.map { "\(Int($0))" } ?? "–") bpm")
            }
        }
        let cutoff = Date().adding(days: -range.rawValue)
        let list = whoop.recentWorkouts.filter { $0.start >= cutoff }
        TintCard {
            CardHeader(title: "Workouts", icon: "figure.run", tint: Theme.strain, trailing: "\(list.count)")
            if list.isEmpty { Text("No WHOOP workouts in this period.").font(.subheadline).foregroundStyle(.secondary) }
            ForEach(list) { w in
                NavigationLink { WhoopWorkoutView(workout: w) } label: { WhoopWorkoutRow(workout: w) }
                    .buttonStyle(.plain)
                if w.id != list.last?.id { Divider() }
            }
        }
    }

    @ViewBuilder
    private var stepsExtras: some View {
        let pts = Array(energyPoints.suffix(range.rawValue))
        if pts.count > 1 {
            TintCard {
                CardHeader(title: "Active Energy", icon: "flame.fill", tint: .orange,
                           trailing: "avg \(Int(pts.map(\.value).reduce(0, +) / Double(pts.count))) kcal")
                Chart(pts) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("kcal", p.value))
                        .foregroundStyle(Color.orange.gradient).cornerRadius(range == .week ? 5 : 2)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) { _ in
                        AxisValueLabel(format: range == .week ? .dateTime.weekday(.narrow) : .dateTime.day().month(.abbreviated))
                    }
                }
                .frame(height: 130)
            }
        }
    }

    // MARK: About + history

    private var aboutCard: some View {
        TintCard {
            CardHeader(title: "About \(metric.title)", icon: "info.circle", tint: metric.color)
            Text(metric.about).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func historyCard(_ pts: [MetricPoint]) -> some View {
        TintCard {
            CardHeader(title: "Daily History", icon: "calendar", tint: metric.color)
            ForEach(pts.reversed()) { p in
                let row = HStack {
                    Text(p.date.formatted(.dateTime.weekday(.abbreviated).day().month())).font(.subheadline)
                    Spacer()
                    if metric == .recovery { Circle().fill(Theme.recoveryColor(p.value)).frame(width: 8, height: 8) }
                    Text(metric.format(p.value)).font(.subheadline.weight(.semibold)).monospacedDigit()
                    if metric == .sleep { Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary) }
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
                if metric == .sleep, let night = whoop.snapshot.sleeps.first(where: { !$0.isNap && $0.end.isSameDay(as: p.date) }) {
                    NavigationLink { SleepNightView(sleep: night) } label: { row }.buttonStyle(.plain)
                } else {
                    row
                }
                if p.date != pts.first?.date { Divider() }
            }
        }
    }
}

// MARK: - Sleep pieces

struct SleepStagesCard: View {
    let sleep: WhoopSleep
    var title: String
    struct Seg: Identifiable { var id: String { name }; let name: String; let ms: Double; let color: Color }

    var body: some View {
        let st = sleep.score?.stageSummary
        let awake = st?.totalAwakeTimeMilli ?? 0, light = st?.totalLightSleepTimeMilli ?? 0
        let deep = st?.totalSlowWaveSleepTimeMilli ?? 0, rem = st?.totalRemSleepTimeMilli ?? 0
        let total = max(awake + light + deep + rem, 1)
        let stages = [Seg(name: "Awake", ms: awake, color: Color.gray.opacity(0.6)), Seg(name: "Light", ms: light, color: Theme.sleep.opacity(0.5)),
                      Seg(name: "Deep (SWS)", ms: deep, color: Theme.sleep), Seg(name: "REM", ms: rem, color: Color(hex: "4C3FC2"))]
        TintCard(tint: Theme.sleep) {
            CardHeader(title: title, icon: "moon.zzz.fill", tint: Theme.sleep, trailing: "\(Fmt.time.string(from: sleep.start)) – \(Fmt.time.string(from: sleep.end))")
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.duration(ms: sleep.asleepMilli)).font(.system(size: 30, weight: .bold, design: .rounded))
                if let need = sleep.neededMilli { Text("of \(Fmt.duration(ms: need)) needed").foregroundStyle(.secondary) }
            }
            GeometryReader { g in
                HStack(spacing: 2) {
                    ForEach(stages) { s in
                        if s.ms > 0 { RoundedRectangle(cornerRadius: 4).fill(s.color).frame(width: max(2, g.size.width * s.ms / total - 2)) }
                    }
                }
            }
            .frame(height: 22)
            ForEach(stages) { s in
                HStack {
                    Circle().fill(s.color).frame(width: 9, height: 9)
                    Text(s.name).font(.subheadline)
                    Spacer()
                    Text("\(Int((s.ms / total * 100).rounded()))%").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    Text(Fmt.duration(ms: s.ms)).font(.subheadline.weight(.semibold)).monospacedDigit().frame(width: 72, alignment: .trailing)
                }
            }
        }
    }
}

/// Bed and wake times as floating bars, so you can see how regular your schedule is.
struct SleepScheduleCard: View {
    let days: Int
    @State private var whoop = WhoopService.shared

    private struct Night: Identifiable { var id: Date { day }; let day: Date; let bed: Double; let wake: Double }

    /// Hours after 6 pm of the evening before, so 10:30 pm = 4.5 and 7 am = 13.
    private static func offset(_ d: Date, nightOf day: Date) -> Double {
        let anchor = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: day.adding(days: -1)) ?? day
        return d.timeIntervalSince(anchor) / 3600
    }

    var body: some View {
        let cutoff = Date().adding(days: -days).startOfDay
        let nights = whoop.snapshot.sleeps.filter { !$0.isNap && $0.end >= cutoff }.map {
            Night(day: $0.end.startOfDay, bed: Self.offset($0.start, nightOf: $0.end.startOfDay), wake: Self.offset($0.end, nightOf: $0.end.startOfDay))
        }.sorted { $0.day < $1.day }
        let beds = nights.map(\.bed), wakes = nights.map(\.wake)
        let spread = (beds.max() ?? 0) - (beds.min() ?? 0)
        TintCard {
            CardHeader(title: "Sleep Schedule", icon: "clock.fill", tint: Theme.sleep,
                       trailing: nights.isEmpty ? nil : "bedtimes vary by \(Fmt.duration(seconds: spread * 3600))")
            if nights.count < 2 {
                Text("Not enough nights yet.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Chart(nights) { n in
                    BarMark(x: .value("Night", n.day, unit: .day), yStart: .value("Bed", n.bed), yEnd: .value("Wake", n.wake), width: .ratio(0.55))
                        .foregroundStyle(Theme.sleep.gradient).cornerRadius(6)
                }
                .chartYScale(domain: max(0, (beds.min() ?? 4) - 1)...((wakes.max() ?? 14) + 1))
                .chartYAxis {
                    AxisMarks(position: .leading, values: .stride(by: 2)) { v in
                        AxisGridLine()
                        AxisValueLabel { if let h = v.as(Double.self) { Text(Self.clock(h)) } }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: days <= 7 ? 1 : 7)) { _ in
                        AxisValueLabel(format: days <= 7 ? .dateTime.weekday(.narrow) : .dateTime.day().month(.abbreviated))
                    }
                }
                .frame(height: 200)
                HStack {
                    StatTile(title: "Average bedtime", value: Self.clock(beds.reduce(0, +) / Double(beds.count)))
                    StatTile(title: "Average wake", value: Self.clock(wakes.reduce(0, +) / Double(wakes.count)))
                }
            }
        }
    }

    static func clock(_ h: Double) -> String {
        let total = Int(((h + 18).truncatingRemainder(dividingBy: 24)) * 60)
        let hh = total / 60, mm = total % 60
        let h12 = hh % 12 == 0 ? 12 : hh % 12
        return mm == 0 ? "\(h12) \(hh < 12 ? "am" : "pm")" : String(format: "%d:%02d %@", h12, mm, hh < 12 ? "am" : "pm")
    }
}

struct SleepNightView: View {
    let sleep: WhoopSleep
    @State private var whoop = WhoopService.shared

    var body: some View {
        let sc = sleep.score
        let st = sc?.stageSummary
        let need = sc?.sleepNeeded
        let rec = whoop.snapshot.recoveries.first { $0.sleepId?.raw == sleep.id }
        ScrollView {
            VStack(spacing: 16) {
                SleepStagesCard(sleep: sleep, title: sleep.end.formatted(.dateTime.weekday(.wide).day().month()))
                TintCard {
                    CardHeader(title: "Quality", icon: "sparkles", tint: Theme.sleep)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                        StatTile(title: "Performance", value: sc?.sleepPerformancePercentage.map { "\(Int($0))%" } ?? "–", tint: Theme.sleep)
                        StatTile(title: "Efficiency", value: sc?.sleepEfficiencyPercentage.map { "\(Int($0))%" } ?? "–")
                        StatTile(title: "Consistency", value: sc?.sleepConsistencyPercentage.map { "\(Int($0))%" } ?? "–")
                        StatTile(title: "Respiratory rate", value: sc?.respiratoryRate.map { String(format: "%.1f rpm", $0) } ?? "–")
                        StatTile(title: "Time in bed", value: st?.totalInBedTimeMilli.map { Fmt.duration(ms: $0) } ?? "–")
                        StatTile(title: "Awake", value: st?.totalAwakeTimeMilli.map { Fmt.duration(ms: $0) } ?? "–")
                        StatTile(title: "Sleep cycles", value: st?.sleepCycleCount.map { "\($0)" } ?? "–")
                        StatTile(title: "Disturbances", value: st?.disturbanceCount.map { "\($0)" } ?? "–")
                    }
                }
                if let need {
                    let parts = [SleepStagesCard.Seg(name: "Baseline", ms: need.baselineMilli ?? 0, color: .clear),
                                 SleepStagesCard.Seg(name: "From sleep debt", ms: need.needFromSleepDebtMilli ?? 0, color: .clear),
                                 SleepStagesCard.Seg(name: "From strain", ms: need.needFromRecentStrainMilli ?? 0, color: .clear),
                                 SleepStagesCard.Seg(name: "Naps (subtracted)", ms: need.needFromRecentNapMilli ?? 0, color: .clear)]
                    TintCard {
                        CardHeader(title: "Why You Needed \(Fmt.duration(ms: sleep.neededMilli ?? 0))", icon: "plus.forwardslash.minus", tint: Theme.sleep)
                        ForEach(parts) { p in
                            HStack {
                                Text(p.name).font(.subheadline)
                                Spacer()
                                Text((p.ms < 0 ? "−" : "") + Fmt.duration(ms: abs(p.ms))).font(.subheadline.weight(.semibold)).monospacedDigit()
                            }
                        }
                    }
                }
                if let r = rec?.score {
                    TintCard(tint: Theme.recoveryColor(r.recoveryScore)) {
                        CardHeader(title: "Recovery the Next Morning", icon: "heart.fill", tint: Theme.recoveryColor(r.recoveryScore))
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                            StatTile(title: "Recovery", value: r.recoveryScore.map { "\(Int($0))%" } ?? "–", tint: Theme.recoveryColor(r.recoveryScore))
                            StatTile(title: "HRV", value: r.hrvRmssdMilli.map { "\(Int($0)) ms" } ?? "–")
                            StatTile(title: "Resting HR", value: r.restingHeartRate.map { "\(Int($0)) bpm" } ?? "–")
                            StatTile(title: "Blood oxygen", value: r.spo2Percentage.map { String(format: "%.1f%%", $0) } ?? "–")
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Night")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - WHOOP workouts

struct WhoopWorkoutRow: View {
    let workout: WhoopWorkout
    var body: some View {
        HStack {
            Image(systemName: "figure.run").foregroundStyle(Theme.strain)
                .frame(width: 34, height: 34).background(Theme.strain.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(workout.displayName).font(.subheadline.weight(.medium))
                Text("\(workout.start.formatted(.dateTime.weekday(.abbreviated).day())) · \(Fmt.time.string(from: workout.start)) · \(Fmt.duration(seconds: workout.end.timeIntervalSince(workout.start)))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let s = workout.score?.strain { Text(String(format: "%.1f", s)).font(.system(.headline, design: .rounded)).foregroundStyle(Theme.strain) }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

struct WhoopWorkoutView: View {
    let workout: WhoopWorkout

    private struct Zone: Identifiable { var id: String { name }; let name: String; let ms: Double; let color: Color }

    var body: some View {
        let s = workout.score
        let z = s?.zoneDurations
        let zones = [Zone(name: "Zone 0", ms: z?.zoneZeroMilli ?? 0, color: .gray.opacity(0.5)),
                     Zone(name: "Zone 1", ms: z?.zoneOneMilli ?? 0, color: Color(red: 0.55, green: 0.75, blue: 0.95)),
                     Zone(name: "Zone 2", ms: z?.zoneTwoMilli ?? 0, color: Color(red: 0.30, green: 0.70, blue: 0.55)),
                     Zone(name: "Zone 3", ms: z?.zoneThreeMilli ?? 0, color: Color(red: 0.98, green: 0.75, blue: 0.25)),
                     Zone(name: "Zone 4", ms: z?.zoneFourMilli ?? 0, color: Color(red: 0.98, green: 0.50, blue: 0.20)),
                     Zone(name: "Zone 5", ms: z?.zoneFiveMilli ?? 0, color: Color(red: 0.92, green: 0.25, blue: 0.30))]
        ScrollView {
            VStack(spacing: 16) {
                TintCard(tint: Theme.strain) {
                    CardHeader(title: workout.start.formatted(.dateTime.weekday(.wide).day().month()), icon: "figure.run", tint: Theme.strain,
                               trailing: "\(Fmt.time.string(from: workout.start)) – \(Fmt.time.string(from: workout.end))")
                    HStack(alignment: .firstTextBaseline) {
                        Text(s?.strain.map { String(format: "%.1f", $0) } ?? "–").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(Theme.strain)
                        Text("strain").foregroundStyle(.secondary)
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
                        StatTile(title: "Duration", value: Fmt.duration(seconds: workout.end.timeIntervalSince(workout.start)))
                        StatTile(title: "Calories", value: workout.calories.map { "\(Int($0)) kcal" } ?? "–")
                        StatTile(title: "Average HR", value: s?.averageHeartRate.map { "\(Int($0)) bpm" } ?? "–")
                        StatTile(title: "Max HR", value: s?.maxHeartRate.map { "\(Int($0)) bpm" } ?? "–")
                        if let d = s?.distanceMeter, d > 0 { StatTile(title: "Distance", value: String(format: "%.2f km", d / 1000)) }
                    }
                }
                if zones.contains(where: { $0.ms > 0 }) {
                    let total = max(zones.map(\.ms).reduce(0, +), 1)
                    TintCard {
                        CardHeader(title: "Heart Rate Zones", icon: "heart.circle.fill", tint: .red)
                        Chart(zones) { zn in
                            BarMark(x: .value("Minutes", zn.ms / 60_000), y: .value("Zone", zn.name))
                                .foregroundStyle(zn.color.gradient).cornerRadius(4)
                                .annotation(position: .trailing) {
                                    Text("\(Fmt.duration(ms: zn.ms)) · \(Int((zn.ms / total * 100).rounded()))%").font(.caption2).foregroundStyle(.secondary)
                                }
                        }
                        .chartXAxis(.hidden)
                        .chartXScale(domain: 0...((zones.map(\.ms).max() ?? 1) / 60_000 * 1.45))
                        .frame(height: 220)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(workout.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
