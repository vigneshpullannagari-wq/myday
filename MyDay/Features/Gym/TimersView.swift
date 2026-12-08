import SwiftUI

struct TimersView: View {
    enum Mode: String, CaseIterable { case rest = "Rest", interval = "Interval", stopwatch = "Stopwatch" }
    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .rest

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Timer", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding()
                switch mode {
                case .rest: RestTimerPane()
                case .interval: IntervalPane()
                case .stopwatch: StopwatchPane()
                }
                Spacer(minLength: 0)
            }
            .navigationTitle("Timers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

// MARK: - Big dial

struct TimerDial: View {
    var progress: Double
    var text: String
    var caption: String
    var color: Color

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.15), lineWidth: 14)
            Circle().trim(from: 0, to: max(0.001, min(progress, 1)))
                .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 4) {
                Text(text)
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                Text(caption).font(.headline).foregroundStyle(.secondary)
            }
        }
        .frame(width: 270, height: 270)
        .padding(.vertical, 12)
    }
}

// MARK: - Rest

struct RestTimerPane: View {
    @State private var rest = RestTimer.shared
    @State private var custom = 90
    @State private var doneTick = 0
    private let presets = [30, 45, 60, 90, 120, 180]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let remaining = rest.remaining(at: ctx.date)
            let running = rest.endDate != nil
            VStack(spacing: 20) {
                TimerDial(progress: running ? remaining / max(rest.duration, 1) : 1,
                          text: Fmt.timer(Int((running ? remaining : Double(custom)).rounded(.up))),
                          caption: running ? (remaining > 0 ? "Resting" : "Done") : "Rest",
                          color: remaining <= 0 && running ? .green : .accentColor)
                if running {
                    HStack(spacing: 12) {
                        Button("−15s") { rest.add(-15) }.buttonStyle(.bordered)
                        Button("+15s") { rest.add(15) }.buttonStyle(.bordered)
                        Button("Stop") { rest.stop() }.buttonStyle(.borderedProminent).tint(.red)
                    }
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(presets, id: \.self) { p in
                            Button { rest.start(seconds: p) } label: {
                                Text(Fmt.timer(p)).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.roundedRectangle(radius: 14))
                        }
                    }
                    .padding(.horizontal)
                    HStack {
                        Stepper("Custom: \(Fmt.timer(custom))", value: $custom, in: 10...600, step: 5)
                        Button("Start") { rest.start(seconds: custom) }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    }
                    .padding(.horizontal)
                }
            }
            .onChange(of: running && remaining <= 0) { _, ended in if ended { doneTick += 1 } }
            .sensoryFeedback(.success, trigger: doneTick)
        }
    }
}

// MARK: - Interval

@MainActor
@Observable
final class IntervalTimer {
    static let shared = IntervalTimer()
    var work = 40
    var restSecs = 20
    var rounds = 8
    var startDate: Date?

    var total: Int { rounds * (work + restSecs) - restSecs }

    func state(at now: Date) -> (round: Int, isWork: Bool, remaining: Int, finished: Bool) {
        guard let s = startDate else { return (1, true, work, false) }
        let t = Int(now.timeIntervalSince(s))
        if t >= total { return (rounds, false, 0, true) }
        let cycle = work + restSecs
        let round = t / cycle + 1
        let inCycle = t % cycle
        if inCycle < work { return (round, true, work - inCycle, false) }
        return (round, false, cycle - inCycle, false)
    }

    func start() {
        startDate = Date()
        NotificationService.cancel((0..<60).map { "interval.\($0)" })
        var i = 0
        for r in 0..<rounds {
            let restAt = Double(r * (work + restSecs) + work)
            if r < rounds - 1 {
                NotificationService.scheduleIn(id: "interval.\(i)", title: "Rest", body: "Round \(r + 1) done", seconds: restAt); i += 1
                NotificationService.scheduleIn(id: "interval.\(i)", title: "Go", body: "Round \(r + 2) of \(rounds)", seconds: restAt + Double(restSecs)); i += 1
            } else {
                NotificationService.scheduleIn(id: "interval.\(i)", title: "Intervals complete", body: "\(rounds) rounds done", seconds: restAt); i += 1
            }
        }
    }

    func stop() {
        startDate = nil
        NotificationService.cancel((0..<60).map { "interval.\($0)" })
    }
}

struct IntervalPane: View {
    @State private var t = IntervalTimer.shared
    @State private var phaseTick = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let st = t.state(at: ctx.date)
            let running = t.startDate != nil
            VStack(spacing: 18) {
                TimerDial(progress: running ? Double(st.remaining) / Double(st.isWork ? t.work : t.restSecs) : 1,
                          text: Fmt.timer(running ? st.remaining : t.total),
                          caption: running ? (st.finished ? "Done" : "\(st.isWork ? "Work" : "Rest") · round \(st.round)/\(t.rounds)") : "Total",
                          color: st.finished ? .green : (st.isWork ? .orange : .teal))
                if running {
                    Button("Stop") { t.stop() }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(.red)
                } else {
                    Form {
                        Stepper("Work: \(Fmt.timer(t.work))", value: $t.work, in: 5...600, step: 5)
                        Stepper("Rest: \(Fmt.timer(t.restSecs))", value: $t.restSecs, in: 0...600, step: 5)
                        Stepper("Rounds: \(t.rounds)", value: $t.rounds, in: 1...30)
                    }
                    .frame(height: 170)
                    .scrollDisabled(true)
                    Button("Start") { t.start() }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
                }
            }
            .onChange(of: "\(st.round)-\(st.isWork)") { _, _ in if running { phaseTick += 1 } }
            .sensoryFeedback(.impact(weight: .heavy), trigger: phaseTick)
        }
    }
}

// MARK: - Stopwatch

struct StopwatchPane: View {
    @State private var start: Date?
    @State private var accumulated: TimeInterval = 0
    @State private var laps: [TimeInterval] = []

    private func elapsed(_ now: Date) -> TimeInterval { accumulated + (start.map { now.timeIntervalSince($0) } ?? 0) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
            let e = elapsed(ctx.date)
            VStack(spacing: 18) {
                Text(format(e))
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .padding(.vertical, 40)
                HStack(spacing: 40) {
                    Button(start == nil ? "Reset" : "Lap") {
                        if start == nil { accumulated = 0; laps = [] } else { laps.insert(e, at: 0) }
                    }
                    .buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.extraLarge)
                    .disabled(start == nil && accumulated == 0)
                    Button(start == nil ? "Start" : "Stop") {
                        if let s = start { accumulated += Date().timeIntervalSince(s); start = nil } else { start = Date() }
                    }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.circle).controlSize(.extraLarge)
                    .tint(start == nil ? .green : .red)
                }
                List {
                    ForEach(Array(laps.enumerated()), id: \.offset) { pair in
                        LabeledContent("Lap \(laps.count - pair.offset)", value: format(pair.element))
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private func format(_ t: TimeInterval) -> String {
        let cs = Int((t * 100).rounded(.down)) % 100
        let s = Int(t) % 60, m = Int(t) / 60
        return String(format: "%02d:%02d.%02d", m, s, cs)
    }
}
