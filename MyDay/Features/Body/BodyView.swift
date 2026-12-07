import SwiftUI
import Charts

struct BodyView: View {
    @State private var whoop = WhoopService.shared
    @State private var health = HealthService.shared
    @State private var range = 7

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if !whoop.isConnected {
                    NavigationLink { WhoopSetupView() } label: {
                        Card { EmptyStateView(systemImage: "waveform.path.ecg", title: "Connect WHOOP", message: "Recovery, strain, sleep and HRV trends will show up here.") }
                    }
                    .buttonStyle(.plain)
                } else {
                    topStats
                    Picker("", selection: $range) {
                        Text("7 days").tag(7)
                        Text("30 days").tag(30)
                    }
                    .pickerStyle(.segmented)
                    recoveryChart
                    sleepCard
                    trendChart(title: "HRV", unit: "ms", icon: "waveform.path.ecg", color: Theme.mint, data: whoop.hrv(days: range))
                    trendChart(title: "Resting heart rate", unit: "bpm", icon: "heart.fill", color: Theme.bad, data: whoop.rhr(days: range))
                    strainChart
                    workoutsCard
                }
                if HealthService.isAvailable { healthCard }
                if let f = whoop.snapshot.fetchedAt {
                    Text("Updated \(f.formatted(.relative(presentation: .named)))").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Body")
        .refreshable { await whoop.refresh(force: true); await health.refresh() }
    }

    private var topStats: some View {
        let r = whoop.todayRecovery?.score
        let rec = r?.recoveryScore
        return HStack(spacing: 10) {
            tile("Recovery", rec.map { "\(Int($0))%" } ?? "–", Theme.recoveryColor(rec))
            tile("Strain", whoop.currentCycle?.score?.strain.map { String(format: "%.1f", $0) } ?? "–", Theme.strain)
            tile("Sleep", whoop.lastSleep?.score?.sleepPerformancePercentage.map { "\(Int($0))%" } ?? "–", Theme.sleep)
        }
    }

    private func tile(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(spacing: 4) {
            Text(t).font(.caption).foregroundStyle(.secondary)
            Text(v).font(.title2.bold().monospacedDigit()).foregroundStyle(c)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var recoveryChart: some View {
        let data = whoop.recoveries(days: range)
        let avg = data.isEmpty ? 0 : data.map(\.value).reduce(0, +) / Double(data.count)
        return Card {
            SectionTitle(title: "Recovery", systemImage: "heart.text.square", trailing: AnyView(Text("avg \(Int(avg))%").font(.subheadline).foregroundStyle(.secondary)))
            if data.isEmpty { Text("No data yet").foregroundStyle(.secondary) } else {
                Chart(data, id: \.date) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("Recovery", p.value))
                        .foregroundStyle(Theme.recoveryColor(p.value))
                        .cornerRadius(4)
                }
                .chartYScale(domain: 0...100)
                .frame(height: 150)
            }
        }
    }

    private var sleepCard: some View {
        Card {
            SectionTitle(title: "Last sleep", systemImage: "moon.zzz.fill")
            if let s = whoop.lastSleep, let st = s.score?.stageSummary {
                let awake = st.totalAwakeTimeMilli ?? 0, light = st.totalLightSleepTimeMilli ?? 0
                let deep = st.totalSlowWaveSleepTimeMilli ?? 0, rem = st.totalRemSleepTimeMilli ?? 0
                let total = max(awake + light + deep + rem, 1)
                HStack(alignment: .firstTextBaseline) {
                    Text(Fmt.duration(ms: s.asleepMilli)).font(.title.bold())
                    if let need = s.neededMilli { Text("of \(Fmt.duration(ms: need)) needed").foregroundStyle(.secondary) }
                    Spacer()
                    Text("\(Fmt.time.string(from: s.start)) – \(Fmt.time.string(from: s.end))").font(.caption).foregroundStyle(.secondary)
                }
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        stage(awake / total, Color.gray.opacity(0.5), geo.size.width)
                        stage(light / total, Theme.sleep.opacity(0.45), geo.size.width)
                        stage(deep / total, Theme.sleep, geo.size.width)
                        stage(rem / total, Color(hex: "4C3FC2"), geo.size.width)
                    }
                }
                .frame(height: 14)
                .clipShape(Capsule())
                HStack {
                    legend("Awake", awake, Color.gray.opacity(0.5))
                    legend("Light", light, Theme.sleep.opacity(0.45))
                    legend("Deep", deep, Theme.sleep)
                    legend("REM", rem, Color(hex: "4C3FC2"))
                }
                HStack(spacing: 16) {
                    if let e = s.score?.sleepEfficiencyPercentage { Label("Efficiency \(Int(e))%", systemImage: "gauge.medium") }
                    if let rr = s.score?.respiratoryRate { Label(String(format: "%.1f rpm", rr), systemImage: "lungs.fill") }
                    if let sp = whoop.todayRecovery?.score?.spo2Percentage { Label("SpO₂ \(Int(sp))%", systemImage: "drop.fill") }
                }
                .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("No scored sleep yet").foregroundStyle(.secondary)
            }
            let hours = whoop.sleepHours(days: range)
            if hours.count > 1 {
                Chart(hours, id: \.date) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("Hours", p.value))
                        .foregroundStyle(Theme.sleep.gradient).cornerRadius(4)
                }
                .frame(height: 110)
            }
        }
    }

    private func stage(_ frac: Double, _ c: Color, _ w: CGFloat) -> some View {
        Rectangle().fill(c).frame(width: max(0, w * frac - 2))
    }

    private func legend(_ t: String, _ ms: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption2).foregroundStyle(.secondary) }
            Text(Fmt.duration(ms: ms)).font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func trendChart(title: String, unit: String, icon: String, color: Color, data: [(date: Date, value: Double)]) -> some View {
        let avg = data.isEmpty ? 0 : data.map(\.value).reduce(0, +) / Double(data.count)
        return Card {
            SectionTitle(title: title, systemImage: icon, trailing: AnyView(Text("avg \(Int(avg)) \(unit)").font(.subheadline).foregroundStyle(.secondary)))
            if data.count < 2 { Text("Not enough data yet").foregroundStyle(.secondary) } else {
                Chart(data, id: \.date) { p in
                    AreaMark(x: .value("Day", p.date), y: .value(title, p.value))
                        .foregroundStyle(color.opacity(0.15).gradient)
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Day", p.date), y: .value(title, p.value))
                        .foregroundStyle(color)
                        .interpolationMethod(.catmullRom)
                    RuleMark(y: .value("Avg", avg)).foregroundStyle(.secondary.opacity(0.4)).lineStyle(StrokeStyle(dash: [4, 4]))
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 130)
            }
        }
    }

    private var strainChart: some View {
        let data = whoop.strain(days: range)
        return Card {
            SectionTitle(title: "Strain", systemImage: "flame.fill")
            if data.isEmpty { Text("No data yet").foregroundStyle(.secondary) } else {
                Chart(data, id: \.date) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("Strain", p.value))
                        .foregroundStyle(Theme.strain.gradient).cornerRadius(4)
                }
                .chartYScale(domain: 0...21)
                .frame(height: 120)
            }
        }
    }

    private var workoutsCard: some View {
        let list = whoop.recentWorkouts.prefix(8)
        return Card {
            SectionTitle(title: "WHOOP workouts", systemImage: "figure.run")
            if list.isEmpty { Text("None recently").foregroundStyle(.secondary) }
            ForEach(Array(list)) { w in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.displayName).font(.subheadline.weight(.semibold))
                        Text("\(Fmt.relativeDay(w.start)) · \(Fmt.duration(seconds: w.end.timeIntervalSince(w.start)))").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let s = w.score?.strain {
                        Text(String(format: "%.1f", s)).font(.headline.monospacedDigit()).foregroundStyle(Theme.strain)
                    }
                    if let c = w.calories { Text("\(Int(c)) cal").font(.caption).foregroundStyle(.secondary) }
                }
            }
        }
    }

    private var healthCard: some View {
        Card {
            SectionTitle(title: "Apple Health", systemImage: "heart.fill")
            if health.isAuthorized {
                HStack(spacing: 20) {
                    VStack(alignment: .leading) { Text("Steps").font(.caption).foregroundStyle(.secondary); Text(health.stepsToday.map { Fmt.number($0) } ?? "–").font(.title3.bold()) }
                    VStack(alignment: .leading) { Text("Active energy").font(.caption).foregroundStyle(.secondary); Text(health.activeEnergyToday.map { "\(Int($0)) kcal" } ?? "–").font(.title3.bold()) }
                }
                if health.steps7.count > 1 {
                    Chart(health.steps7, id: \.date) { p in
                        BarMark(x: .value("Day", p.date, unit: .day), y: .value("Steps", p.value)).foregroundStyle(Theme.mint.gradient).cornerRadius(4)
                    }
                    .frame(height: 100)
                }
            } else {
                Button("Connect Apple Health") { Task { await health.requestAccess() } }
            }
        }
    }
}

struct WhoopSetupView: View {
    @State private var whoop = WhoopService.shared
    @State private var clientID = ""
    @State private var secret = ""
    @State private var connecting = false

    var body: some View {
        Form {
            if whoop.isConnected {
                Section {
                    Label("Connected", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.good)
                    if let name = whoop.snapshot.profile?.firstName { LabeledContent("Account", value: name) }
                    Button("Refresh now") { Task { await whoop.refresh(force: true) } }
                    Button("Disconnect", role: .destructive) { whoop.disconnect() }
                }
            } else {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        step(1, "Open developer-dashboard.whoop.com and sign in with your WHOOP account.")
                        step(2, "Create a Team (any name), then Create App.")
                        step(3, "Scopes: tick everything (read:recovery, cycles, sleep, workout, profile, body_measurement).")
                        step(4, "Redirect URL: myday://whoop")
                        step(5, "Copy the Client ID and Client Secret into the boxes below.")
                    }
                    .padding(.vertical, 4)
                    Link(destination: URL(string: "https://developer-dashboard.whoop.com")!) {
                        Label("Open WHOOP developer dashboard", systemImage: "safari")
                    }
                    Button {
                        UIPasteboard.general.string = WhoopService.redirectURI
                    } label: { Label("Copy redirect URL", systemImage: "doc.on.doc") }
                } header: { Text("One-time setup · 5 min") }

                Section {
                    TextField("Client ID", text: $clientID).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Client Secret", text: $secret)
                } footer: {
                    Text("Stored in the iOS Keychain on this iPhone. My Day only talks to WHOOP's official API.")
                }
                Section {
                    Button {
                        whoop.saveCredentials(clientID: clientID, secret: secret)
                        connecting = true
                        Task { await whoop.connect(); connecting = false }
                    } label: {
                        HStack { Text("Connect WHOOP").bold(); Spacer(); if connecting { ProgressView() } }
                    }
                    .disabled(clientID.isEmpty || secret.isEmpty || connecting)
                }
            }
            if let err = whoop.lastError {
                Section { Text(err).font(.footnote).foregroundStyle(Theme.bad) }
            }
        }
        .navigationTitle("WHOOP")
        .onAppear { clientID = whoop.clientID }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.caption.bold()).foregroundStyle(.white).frame(width: 20, height: 20).background(Theme.good, in: Circle())
            Text(text).font(.subheadline)
        }
    }
}
