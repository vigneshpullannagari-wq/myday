import SwiftUI
import SwiftData
import Charts

/// Health → Body: today's WHOOP overview.
struct BodyView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ScreenTimeLog.day, order: .reverse) private var screenLogs: [ScreenTimeLog]
    @State private var whoop = WhoopService.shared
    @State private var health = HealthService.shared
    @State private var showScreen = false
    @State private var demoMetric: HealthMetric?
    @AppStorage(Prefs.screenGoal) private var screenGoal = 180

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if !whoop.isConnected {
                    TintCard(tint: Tint.recovery) {
                        CardHeader(title: "Connect WHOOP", icon: "waveform.path.ecg", tint: Tint.recovery)
                        Text("See recovery, sleep, ideal bedtime, HRV and strain here every day.").foregroundStyle(.secondary)
                        NavigationLink { WhoopSetupView() } label: {
                            Text("Set Up WHOOP").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(Tint.recovery)
                    }
                } else {
                    DetailLinkCard { MetricDetailView(metric: .recovery) } content: { recoveryCard }
                    DetailLinkCard { MetricDetailView(metric: .sleep) } content: { sleepCard }
                    vitalsCard
                    DetailLinkCard { MetricDetailView(metric: .strain) } content: { activityCard }
                }
                if HealthService.isAvailable {
                    if health.isAuthorized {
                        DetailLinkCard { MetricDetailView(metric: .steps) } content: { stepsCard }
                    } else {
                        stepsCard
                    }
                }
                DetailLinkCard { MetricDetailView(metric: .screen) } content: { screenCard }
                if whoop.isConnected {
                    NavigationLink { BodyTrendsView() } label: {
                        HStack {
                            Label("7 and 30-day trends", systemImage: "chart.xyaxis.line").font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .padding(18)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    if let f = whoop.snapshot.fetchedAt {
                        Text("WHOOP updated \(f.formatted(.relative(presentation: .named)))").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .refreshable { await whoop.refresh(force: true); await health.refresh() }
        .task { await health.refresh() }
        .sheet(isPresented: $showScreen) { ScreenTimeSheet() }
        .navigationDestination(item: $demoMetric) { MetricDetailView(metric: $0) }
        .onAppear {
            #if DEBUG
            if let s = DemoData.requestedScreen, s.hasPrefix("metric-") { demoMetric = HealthMetric(rawValue: String(s.dropFirst(7))) }
            #endif
        }
    }

    // MARK: Recovery + strain

    private var recoveryCard: some View {
        let score = whoop.todayRecovery?.score
        let rec = score?.recoveryScore
        let strain = whoop.currentCycle?.score?.strain ?? 0
        let target = WhoopInsights.strainTarget(rec)
        let color = Theme.recoveryColor(rec)
        return TintCard(tint: color) {
            HStack(spacing: 18) {
                ScoreRing(value: rec, color: color, label: "Recovery", lineWidth: 12)
                    .frame(width: 124, height: 124)
                VStack(alignment: .leading, spacing: 6) {
                    Text(rec.map { $0 >= 67 ? "Ready to perform" : $0 >= 34 ? "Moderately recovered" : "Take it easy" } ?? "Recovery pending")
                        .font(.headline)
                    Text(rec.map { $0 >= 67 ? "Your body handled yesterday well. Good day for intensity." : $0 >= 34 ? "Train as planned and prioritise sleep tonight." : "Focus on light movement, hydration and an early night." } ?? "Recovery appears after WHOOP scores your sleep.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Strain").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(String(format: "%.1f", strain)) · aim \(Int(target.lowerBound))–\(Int(target.upperBound))").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                }
                GeometryReader { g in
                    let w = g.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.strain.opacity(0.12))
                        Capsule().fill(Theme.strain.opacity(0.25))
                            .frame(width: w * (target.upperBound - target.lowerBound) / 21)
                            .offset(x: w * target.lowerBound / 21)
                        Capsule().fill(Theme.strain.gradient).frame(width: max(8, w * min(strain, 21) / 21))
                    }
                }
                .frame(height: 12)
                HStack { Text("0"); Spacer(); Text("21") }.font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: Sleep

    private var sleepCard: some View {
        let s = whoop.lastSleep
        let got = s?.asleepMilli ?? 0
        let need = s?.neededMilli ?? WhoopInsights.tonightNeedMilli
        let st = s?.score?.stageSummary
        return TintCard(tint: Theme.sleep) {
            CardHeader(title: "Sleep", icon: "moon.fill", tint: Theme.sleep, trailing: s.map { "\(Fmt.time.string(from: $0.start)) – \(Fmt.time.string(from: $0.end))" })
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.duration(ms: got)).font(.system(size: 34, weight: .bold, design: .rounded))
                Text("of \(Fmt.duration(ms: need)) needed").foregroundStyle(.secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.sleep.opacity(0.15))
                    Capsule().fill(Theme.sleep.gradient).frame(width: g.size.width * min(1, got / max(need, 1)))
                }
            }
            .frame(height: 10)
            if let st {
                let awake = st.totalAwakeTimeMilli ?? 0, light = st.totalLightSleepTimeMilli ?? 0
                let deep = st.totalSlowWaveSleepTimeMilli ?? 0, rem = st.totalRemSleepTimeMilli ?? 0
                HStack(spacing: 0) {
                    stage("Awake", awake, Color.gray)
                    stage("Light", light, Theme.sleep.opacity(0.5))
                    stage("Deep", deep, Theme.sleep)
                    stage("REM", rem, Color(hex: "4C3FC2"))
                }
            }
            HStack(spacing: 0) {
                mini("Performance", s?.score?.sleepPerformancePercentage.map { "\(Int($0))%" } ?? "–")
                mini("Efficiency", s?.score?.sleepEfficiencyPercentage.map { "\(Int($0))%" } ?? "–")
                mini("Consistency", s?.score?.sleepConsistencyPercentage.map { "\(Int($0))%" } ?? "–")
            }
            Divider()
            HStack(spacing: 14) {
                Image(systemName: "bed.double.fill").font(.title2).foregroundStyle(Theme.sleep)
                    .frame(width: 48, height: 48).background(Theme.sleep.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ideal bedtime tonight").font(.subheadline).foregroundStyle(.secondary)
                    Text(Fmt.time.string(from: WhoopInsights.idealBedtime)).font(.system(.title2, design: .rounded).weight(.bold))
                    Text("For \(Fmt.duration(ms: WhoopInsights.tonightNeedMilli)) of sleep, waking at \(Fmt.time.string(from: WhoopInsights.nextWake))"
                         + (WhoopInsights.sleepDebtMilli > 10 * 60_000 ? " (includes \(Fmt.duration(ms: min(WhoopInsights.sleepDebtMilli, 90 * 60_000))) of debt)" : ""))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func stage(_ t: String, _ ms: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption2).foregroundStyle(.secondary) }
            Text(Fmt.duration(ms: ms)).font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func mini(_ t: String, _ v: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.headline, design: .rounded)).monospacedDigit()
            Text(t).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Vitals

    private var vitalsCard: some View {
        let score = whoop.todayRecovery?.score
        let hrv = WhoopInsights.trend(whoop.hrv(days: 8))
        let rhr = WhoopInsights.trend(whoop.rhr(days: 8))
        return TintCard(tint: Theme.mint) {
            CardHeader(title: "Vitals", icon: "waveform.path.ecg", tint: Theme.mint, trailing: "tap any for details")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                vital(.hrv, "HRV", score?.hrvRmssdMilli.map { "\(Int($0)) ms" }, delta: hrv?.pct, higherIsBetter: true)
                vital(.rhr, "Resting HR", score?.restingHeartRate.map { "\(Int($0)) bpm" }, delta: rhr?.pct, higherIsBetter: false)
                vital(.spo2, "Blood oxygen", score?.spo2Percentage.map { "\(Int($0))%" }, delta: nil, higherIsBetter: true)
                vital(.skinTemp, "Skin temp", score?.skinTempCelsius.map { String(format: "%.1f°C", $0) }, delta: nil, higherIsBetter: true)
                vital(.respiratory, "Respiratory", whoop.lastSleep?.score?.respiratoryRate.map { String(format: "%.1f rpm", $0) }, delta: nil, higherIsBetter: true)
                vital(.sleepDebt, "Sleep debt", Fmt.duration(ms: WhoopInsights.sleepDebtMilli), delta: nil, higherIsBetter: false)
            }
        }
    }

    private func vital(_ m: HealthMetric, _ t: String, _ v: String?, delta: Double?, higherIsBetter: Bool) -> some View {
        NavigationLink { MetricDetailView(metric: m) } label: {
            vitalTile(m, t, v, delta: delta, higherIsBetter: higherIsBetter)
        }
        .buttonStyle(.plain)
    }

    private func vitalTile(_ m: HealthMetric, _ t: String, _ v: String?, delta: Double?, higherIsBetter: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Label(t, systemImage: m.icon).font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(.tertiary)
            }
            Text(v ?? "–").font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
            if let d = delta, abs(d) >= 1 {
                let good = (d > 0) == higherIsBetter
                Label("\(Int(abs(d)))%", systemImage: d > 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(good ? Color.green : .orange)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .padding(12)
        .background(m.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
    }

    // MARK: Activity

    private var activityCard: some View {
        let today = whoop.workouts(on: Date())
        return TintCard(tint: Theme.strain) {
            CardHeader(title: "Activity", icon: "flame.fill", tint: Theme.strain)
            HStack(spacing: 0) {
                mini("Calories", WhoopInsights.caloriesBurned.map { "\(Int($0))" } ?? "–")
                mini("Avg HR", whoop.currentCycle?.score?.averageHeartRate.map { "\(Int($0))" } ?? "–")
                mini("Max HR", whoop.currentCycle?.score?.maxHeartRate.map { "\(Int($0))" } ?? "–")
            }
            if today.isEmpty {
                Text("No WHOOP workouts yet today").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(today) { w in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(w.displayName).font(.subheadline.weight(.medium))
                        Text("\(Fmt.time.string(from: w.start)) · \(Fmt.duration(seconds: w.end.timeIntervalSince(w.start)))").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let s = w.score?.strain { Text(String(format: "%.1f", s)).font(.system(.headline, design: .rounded)).foregroundStyle(Theme.strain) }
                }
            }
        }
    }

    // MARK: Steps (Apple Health)

    private var stepsCard: some View {
        let goal = 10_000.0
        let steps = health.stepsToday ?? 0
        return TintCard(tint: .green) {
            CardHeader(title: "Steps", icon: "figure.walk", tint: .green, trailing: "Apple Health")
            if health.isAuthorized {
                HStack(spacing: 18) {
                    ZStack {
                        GradientRing(progress: steps / goal, tint: .green, lineWidth: 10)
                        Image(systemName: "figure.walk").font(.title3).foregroundStyle(.green)
                    }
                    .frame(width: 76, height: 76)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Fmt.number(steps)).font(.system(size: 32, weight: .bold, design: .rounded)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text("of \(Fmt.number(goal)) steps").font(.subheadline).foregroundStyle(.secondary)
                        if let k = health.activeEnergyToday { Text("\(Int(k)) active kcal").font(.caption).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 0)
                }
                if health.steps7.count > 1 {
                    Chart(health.steps7, id: \.date) { p in
                        BarMark(x: .value("Day", p.date, unit: .day), y: .value("Steps", p.value))
                            .foregroundStyle((p.value >= goal ? Color.green : Color.green.opacity(0.45)).gradient).cornerRadius(4)
                    }
                    .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) } }
                    .frame(height: 100)
                }
            } else {
                Text("Allow Apple Health to see your steps and active calories (WHOOP doesn't share steps with apps).")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button { Task { await health.requestAccess() } } label: {
                    Text("Connect Apple Health").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(.green)
            }
        }
    }

    // MARK: Screen time

    private var screenCard: some View {
        let today = ScreenTime.minutes(on: Date(), screenLogs)
        let week = (0..<7).reversed().map { i -> (date: Date, value: Int) in
            let d = Date().startOfDay.adding(days: -i)
            return (d, ScreenTime.minutes(on: d, screenLogs) ?? 0)
        }
        return TintCard(tint: .indigo) {
            HStack {
                CardHeader(title: "Screen Time", icon: "iphone", tint: .indigo)
                Button(today == nil ? "Log" : "Edit") { showScreen = true }.buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.indigo)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(today.map { Fmt.duration(seconds: Double($0 * 60)) } ?? "Not logged").font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(today.map { $0 > screenGoal ? Color.red : .primary } ?? .secondary)
                Text("goal under \(Fmt.duration(seconds: Double(screenGoal * 60)))").font(.subheadline).foregroundStyle(.secondary)
            }
            if week.filter({ $0.value > 0 }).count > 1 {
                Chart {
                    ForEach(week, id: \.date) { p in
                        BarMark(x: .value("Day", p.date, unit: .day), y: .value("Minutes", p.value))
                            .foregroundStyle(p.value > screenGoal ? Color.red.opacity(0.8).gradient : Color.indigo.gradient).cornerRadius(4)
                    }
                    RuleMark(y: .value("Goal", screenGoal)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                .chartYAxis { AxisMarks { v in AxisValueLabel { if let m = v.as(Int.self) { Text("\(m / 60)h") } } } }
                .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) } }
                .frame(height: 110)
            }
        }
    }
}
