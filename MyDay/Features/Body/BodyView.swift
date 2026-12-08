import SwiftUI
import Charts

struct BodyTrendsView: View {
    @State private var whoop = WhoopService.shared
    @State private var health = HealthService.shared
    @State private var range = 7

    var body: some View {
        List {
            if !whoop.isConnected {
                Section {
                    ContentUnavailableView {
                        Label("Connect WHOOP", systemImage: "waveform.path.ecg")
                    } description: {
                        Text("Recovery, sleep, HRV and strain trends show up here.")
                    } actions: {
                        NavigationLink("Set Up WHOOP") { WhoopSetupView() }.buttonStyle(.borderedProminent)
                    }
                }
            } else {
                Section {
                    let score = whoop.todayRecovery?.score
                    let rec = score?.recoveryScore
                    HStack(spacing: 18) {
                        ScoreRing(value: rec, color: Theme.recoveryColor(rec), label: "Recovery", lineWidth: 11)
                            .frame(width: 116, height: 116)
                        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 14) {
                            GridRow {
                                GlassMetric(icon: "flame.fill", color: Theme.accent, value: whoop.currentCycle?.score?.strain.map { String(format: "%.1f", $0) } ?? "–", label: "Strain")
                                GlassMetric(icon: "moon.fill", color: Theme.accent, value: whoop.lastSleep.map { Fmt.duration(ms: $0.asleepMilli) } ?? "–", label: "Sleep")
                            }
                            GridRow {
                                GlassMetric(icon: "waveform.path.ecg", color: Theme.accent, value: score?.hrvRmssdMilli.map { "\(Int($0))" } ?? "–", label: "HRV")
                                GlassMetric(icon: "heart.fill", color: Theme.accent, value: score?.restingHeartRate.map { "\(Int($0))" } ?? "–", label: "RHR")
                            }
                        }
                    }
                    .padding(.vertical, 10)
                } footer: {
                    if let r = whoop.todayRecovery?.score?.recoveryScore {
                        Text(r >= 67 ? "Well recovered. A good day for a hard session." : r >= 34 ? "Moderately recovered. Train as planned." : "Low recovery. Keep it light and sleep early.")
                    }
                }
                Picker("Range", selection: $range.animation(.snappy)) {
                    Text("7 Days").tag(7)
                    Text("30 Days").tag(30)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                recoverySection
                sleepSection
                trend("HRV", unit: "ms", color: Theme.mint, data: whoop.hrv(days: range))
                trend("Resting Heart Rate", unit: "bpm", color: .red, data: whoop.rhr(days: range))
                strainSection
                workoutsSection
            }
            if HealthService.isAvailable { healthSection }
        }
        .listSectionSpacing(24)
        .navigationTitle("Trends")
        .refreshable { await whoop.refresh(force: true); await health.refresh() }
    }

    private func top(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(c).monospacedDigit()
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var recoverySection: some View {
        let data = whoop.recoveries(days: range)
        let avg = data.isEmpty ? 0 : data.map(\.value).reduce(0, +) / Double(data.count)
        return Section {
            if data.isEmpty { Text("No data yet").foregroundStyle(.secondary) } else {
                Chart(data, id: \.date) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("Recovery", p.value))
                        .foregroundStyle(Theme.recoveryColor(p.value).gradient)
                        .cornerRadius(4)
                }
                .chartYScale(domain: 0...100)
                .frame(height: 160)
                .padding(.vertical, 6)
            }
        } header: { Text("Recovery") } footer: { if !data.isEmpty { Text("Average \(Int(avg))%") } }
    }

    private var sleepSection: some View {
        Section("Sleep") {
            if let s = whoop.lastSleep, let st = s.score?.stageSummary {
                let awake = st.totalAwakeTimeMilli ?? 0, light = st.totalLightSleepTimeMilli ?? 0
                let deep = st.totalSlowWaveSleepTimeMilli ?? 0, rem = st.totalRemSleepTimeMilli ?? 0
                let total = max(awake + light + deep + rem, 1)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fmt.duration(ms: s.asleepMilli)).font(.system(.title, design: .rounded).weight(.semibold))
                        if let need = s.neededMilli { Text("of \(Fmt.duration(ms: need)) needed").foregroundStyle(.secondary) }
                        Spacer()
                    }
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            Rectangle().fill(Color.gray.opacity(0.5)).frame(width: max(0, geo.size.width * awake / total - 2))
                            Rectangle().fill(Theme.sleep.opacity(0.45)).frame(width: max(0, geo.size.width * light / total - 2))
                            Rectangle().fill(Theme.sleep).frame(width: max(0, geo.size.width * deep / total - 2))
                            Rectangle().fill(Color(hex: "4C3FC2")).frame(width: max(0, geo.size.width * rem / total - 2))
                        }
                    }
                    .frame(height: 12)
                    .clipShape(Capsule())
                    HStack {
                        legend("Awake", awake, Color.gray.opacity(0.5))
                        legend("Light", light, Theme.sleep.opacity(0.45))
                        legend("Deep", deep, Theme.sleep)
                        legend("REM", rem, Color(hex: "4C3FC2"))
                    }
                }
                .padding(.vertical, 6)
                LabeledContent("Bedtime", value: "\(Fmt.time.string(from: s.start)) – \(Fmt.time.string(from: s.end))")
                if let e = s.score?.sleepEfficiencyPercentage { LabeledContent("Efficiency", value: "\(Int(e))%") }
                if let rr = s.score?.respiratoryRate { LabeledContent("Respiratory rate", value: String(format: "%.1f rpm", rr)) }
                if let sp = whoop.todayRecovery?.score?.spo2Percentage { LabeledContent("Blood oxygen", value: "\(Int(sp))%") }
            } else {
                Text("No scored sleep yet").foregroundStyle(.secondary)
            }
            let hours = whoop.sleepHours(days: range)
            if hours.count > 1 {
                Chart(hours, id: \.date) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("Hours", p.value))
                        .foregroundStyle(Theme.sleep.gradient).cornerRadius(4)
                }
                .frame(height: 120)
                .padding(.vertical, 6)
            }
        }
    }

    private func legend(_ t: String, _ ms: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption2).foregroundStyle(.secondary) }
            Text(Fmt.duration(ms: ms)).font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func trend(_ title: String, unit: String, color: Color, data: [(date: Date, value: Double)]) -> some View {
        let avg = data.isEmpty ? 0 : data.map(\.value).reduce(0, +) / Double(data.count)
        return Section {
            if data.count < 2 { Text("Not enough data yet").foregroundStyle(.secondary) } else {
                Chart(data, id: \.date) { p in
                    AreaMark(x: .value("Day", p.date), y: .value(title, p.value))
                        .foregroundStyle(LinearGradient(colors: [color.opacity(0.3), color.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Day", p.date), y: .value(title, p.value))
                        .foregroundStyle(color)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                    RuleMark(y: .value("Average", avg)).foregroundStyle(.secondary.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 140)
                .padding(.vertical, 6)
            }
        } header: { Text(title) } footer: { if data.count >= 2 { Text("Average \(Int(avg)) \(unit)") } }
    }

    private var strainSection: some View {
        let data = whoop.strain(days: range)
        return Section("Strain") {
            if data.isEmpty { Text("No data yet").foregroundStyle(.secondary) } else {
                Chart(data, id: \.date) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("Strain", p.value))
                        .foregroundStyle(Theme.strain.gradient).cornerRadius(4)
                }
                .chartYScale(domain: 0...21)
                .frame(height: 130)
                .padding(.vertical, 6)
            }
        }
    }

    private var workoutsSection: some View {
        let list = Array(whoop.recentWorkouts.prefix(8))
        return Section("WHOOP Workouts") {
            if list.isEmpty { Text("None recently").foregroundStyle(.secondary) }
            ForEach(list) { w in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.displayName)
                        Text("\(Fmt.relativeDay(w.start)) · \(Fmt.duration(seconds: w.end.timeIntervalSince(w.start)))").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let s = w.score?.strain {
                        Text(String(format: "%.1f", s)).font(.system(.headline, design: .rounded)).monospacedDigit().foregroundStyle(Theme.strain)
                    }
                }
            }
        }
    }

    private var healthSection: some View {
        Section("Apple Health") {
            if health.isAuthorized {
                LabeledContent("Steps today", value: health.stepsToday.map { Fmt.number($0) } ?? "–")
                LabeledContent("Active energy", value: health.activeEnergyToday.map { "\(Int($0)) kcal" } ?? "–")
                if health.steps7.count > 1 {
                    Chart(health.steps7, id: \.date) { p in
                        BarMark(x: .value("Day", p.date, unit: .day), y: .value("Steps", p.value)).foregroundStyle(Theme.mint.gradient).cornerRadius(4)
                    }
                    .frame(height: 110)
                    .padding(.vertical, 6)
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
