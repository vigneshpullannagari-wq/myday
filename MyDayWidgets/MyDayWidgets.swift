import WidgetKit
import SwiftUI
import ActivityKit

@main
struct MyDayWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        FuelWidget()
        BedtimeWidget()
        RecoveryAccessoryWidget()
        NextUpAccessoryWidget()
        BedtimeAccessoryWidget()
        StudyLiveActivity()
    }
}

// MARK: - Timeline

struct Entry: TimelineEntry {
    let date: Date
    let data: WidgetData
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), data: .preview) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date(), data: context.isPreview ? .preview : (WidgetData.load() ?? .preview)))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let data = WidgetData.load() ?? WidgetData()
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [Entry(date: Date(), data: data)], policy: .after(next)))
    }
}

// MARK: - Helpers

private let orange = Color(red: 1.0, green: 0.54, blue: 0.24)

private func hex(_ s: String) -> Color {
    var v: UInt64 = 0
    Scanner(string: s).scanHexInt64(&v)
    return Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}

private func recoveryColor(_ r: Double?) -> Color {
    guard let r else { return .gray }
    if r >= 67 { return Color(red: 0.16, green: 0.80, blue: 0.45) }
    if r >= 34 { return Color(red: 0.98, green: 0.76, blue: 0.20) }
    return Color(red: 0.93, green: 0.30, blue: 0.33)
}

private func sleepText(_ m: Double?) -> String {
    guard let m else { return "–" }
    return "\(Int(m) / 60)h \(Int(m) % 60)m"
}

struct RingView: View {
    var progress: Double
    var color: Color
    var width: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.2), lineWidth: width)
            Circle().trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

// MARK: - Home screen widget

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayWidget", provider: Provider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
                .widgetURL(URL(string: "myday://today"))
        }
        .configurationDisplayName("My Day")
        .description("Recovery and what's next.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        switch family {
        case .systemSmall: small
        case .systemLarge: large
        default: medium
        }
    }

    private var ring: some View {
        let r = entry.data.recovery
        return ZStack {
            RingView(progress: (r ?? 0) / 100, color: recoveryColor(r), width: 8)
            VStack(spacing: 0) {
                Text(r.map { "\(Int($0))%" } ?? "–").font(.system(.headline, design: .rounded).bold())
                Text("Recovery").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
            }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ring.frame(width: 62, height: 62)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Label(entry.data.strain.map { String(format: "%.1f", $0) } ?? "–", systemImage: "flame.fill").font(.caption2.bold())
                    Label(sleepText(entry.data.sleepMinutes), systemImage: "moon.fill").font(.caption2.bold())
                }
                .labelStyle(.titleAndIcon)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let first = entry.data.items.first {
                Text(first.title).font(.caption.bold()).lineLimit(1)
                Text(first.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            } else {
                Text("All clear today").font(.caption.bold())
            }
        }
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(spacing: 8) {
                ring.frame(width: 72, height: 72)
                HStack(spacing: 8) {
                    Label(entry.data.strain.map { String(format: "%.1f", $0) } ?? "–", systemImage: "flame.fill")
                    Label(sleepText(entry.data.sleepMinutes), systemImage: "moon.fill")
                }
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                if let w = entry.data.workoutName {
                    Label(entry.data.workoutDone ? "\(w) done" : "\(w) day", systemImage: entry.data.workoutDone ? "checkmark.seal.fill" : "dumbbell.fill")
                        .font(.caption.bold()).foregroundStyle(orange)
                }
                ForEach(entry.data.items.prefix(3), id: \.self) { item in itemRow(item) }
                if entry.data.items.isEmpty { Text("Nothing due. Enjoy it.").font(.caption).foregroundStyle(.secondary) }
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 12) {
            medium.frame(height: 110)
            Divider()
            ForEach(entry.data.items.dropFirst(3).prefix(5), id: \.self) { item in itemRow(item) }
            Spacer(minLength: 0)
            Text("Updated \(entry.data.updatedAt, style: .relative) ago").font(.caption2).foregroundStyle(.tertiary)
        }
    }

    private func itemRow(_ item: WidgetData.Item) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(hex(item.colorHex)).frame(width: 3, height: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.title).font(.caption.bold()).lineLimit(1)
                Text(item.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
}

// MARK: - Fuel (calories, protein, water)

struct FuelWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FuelWidget", provider: Provider()) { entry in
            FuelView(d: entry.data)
                .containerBackground(.fill.tertiary, for: .widget)
                .widgetURL(URL(string: "myday://food"))
        }
        .configurationDisplayName("Food & Water")
        .description("Calories, protein and water today.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FuelView: View {
    @Environment(\.widgetFamily) private var family
    let d: WidgetData
    private let food = Color(red: 0.98, green: 0.55, blue: 0.24)
    private let protein = Color(red: 0.93, green: 0.36, blue: 0.40)
    private let water = Color(red: 0.20, green: 0.60, blue: 0.95)

    var body: some View {
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RingView(progress: d.calories / max(d.caloriesTarget, 1), color: food, width: 8)
                    VStack(spacing: 0) {
                        Text("\(Int(max(0, d.caloriesTarget - d.calories)))").font(.system(.headline, design: .rounded).bold())
                        Text("kcal left").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 66, height: 66)
                Label("\(Int(d.protein))/\(Int(d.proteinTarget)) g", systemImage: "fork.knife").font(.caption2.bold()).foregroundStyle(protein)
                Label(String(format: "%.1f/%.1f L", d.water / 1000, d.waterTarget / 1000), systemImage: "drop.fill").font(.caption2.bold()).foregroundStyle(water)
            }
        } else {
            HStack(spacing: 16) {
                ZStack {
                    RingView(progress: d.calories / max(d.caloriesTarget, 1), color: food, width: 10)
                    VStack(spacing: 0) {
                        Text("\(Int(d.calories))").font(.system(.title3, design: .rounded).bold())
                        Text("of \(Int(d.caloriesTarget))").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 90, height: 90)
                VStack(alignment: .leading, spacing: 10) {
                    bar("Protein", d.protein, d.proteinTarget, "g", protein)
                    bar("Water", d.water / 1000, d.waterTarget / 1000, "L", water)
                    Link(destination: URL(string: "myday://water")!) {
                        Label("+250 ml water", systemImage: "plus.circle.fill").font(.caption.bold()).foregroundStyle(water)
                    }
                }
            }
        }
    }

    private func bar(_ t: String, _ v: Double, _ target: Double, _ unit: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(t) \(unit == "L" ? String(format: "%.1f", v) : "\(Int(v))") / \(unit == "L" ? String(format: "%.1f", target) : "\(Int(target))") \(unit)").font(.caption2.bold())
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(c.opacity(0.2))
                    Capsule().fill(c).frame(width: g.size.width * min(1, v / max(target, 0.01)))
                }
            }
            .frame(height: 6)
        }
    }
}

// MARK: - Bedtime

struct BedtimeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BedtimeWidget", provider: Provider()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                Label("Bedtime", systemImage: "bed.double.fill").font(.caption.bold()).foregroundStyle(Color(red: 0.55, green: 0.47, blue: 0.98))
                if let b = entry.data.bedtime {
                    Text(b, style: .time).font(.system(.title, design: .rounded).bold()).minimumScaleFactor(0.6)
                    if b > Date() {
                        Text("in \(Text(b, style: .relative))").font(.caption2).foregroundStyle(.secondary)
                    } else {
                        Text("Time for bed").font(.caption2).foregroundStyle(.secondary)
                    }
                } else {
                    Text("Connect WHOOP").font(.headline)
                }
                Spacer(minLength: 0)
                if let a = entry.data.allowance {
                    Label("₹\(Int(a)) to spend today", systemImage: "indianrupeesign").font(.caption2.bold()).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.fill.tertiary, for: .widget)
            .widgetURL(URL(string: "myday://today"))
        }
        .configurationDisplayName("Bedtime")
        .description("Your ideal bedtime tonight from WHOOP.")
        .supportedFamilies([.systemSmall])
    }
}

struct BedtimeAccessoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BedtimeAccessory", provider: Provider()) { entry in
            Group {
                if let b = entry.data.bedtime {
                    Text("Bed by \(b, style: .time)")
                } else {
                    Text("My Day")
                }
            }
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Bedtime")
        .description("Ideal bedtime on your Lock Screen.")
        .supportedFamilies([.accessoryInline])
    }
}

// MARK: - Lock screen widgets

struct RecoveryAccessoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RecoveryAccessory", provider: Provider()) { entry in
            let r = entry.data.recovery
            Gauge(value: (r ?? 0) / 100) {
                Image(systemName: "heart.fill")
            } currentValueLabel: {
                Text(r.map { "\(Int($0))" } ?? "–")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .containerBackground(.clear, for: .widget)
            .widgetURL(URL(string: "myday://today"))
        }
        .configurationDisplayName("Recovery")
        .description("Your WHOOP recovery.")
        .supportedFamilies([.accessoryCircular, .accessoryInline])
    }
}

struct NextUpAccessoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextUpAccessory", provider: Provider()) { entry in
            VStack(alignment: .leading, spacing: 1) {
                if let r = entry.data.recovery {
                    Text("Recovery \(Int(r))%").font(.caption2.bold())
                }
                if let item = entry.data.items.first {
                    Text(item.title).font(.headline).lineLimit(1)
                    Text(item.subtitle).font(.caption).lineLimit(1)
                } else {
                    Text("All clear").font(.headline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
            .widgetURL(URL(string: "myday://today"))
        }
        .configurationDisplayName("Next up")
        .description("Your next task or study block.")
        .supportedFamilies([.accessoryRectangular])
    }
}

// MARK: - Live Activity (study timer)

struct StudyLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StudyActivityAttributes.self) { context in
            let color = context.state.phase == "rest" ? Color(red: 0.24, green: 0.85, blue: 0.71) : hex(context.attributes.colorHex)
            HStack(spacing: 14) {
                Image(systemName: context.state.phase == "rest" ? "cup.and.saucer.fill" : "brain.head.profile")
                    .font(.title2).foregroundStyle(color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.phase == "rest" ? "Break" : context.attributes.subject).font(.headline)
                    Text(context.state.pausedRemaining != nil ? "Paused" : (context.state.phase == "rest" ? "Back to it soon" : "Focus block")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                timerText(context.state).font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(color)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 120)
            }
            .padding(16)
            .activityBackgroundTint(Color.black.opacity(0.6))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let color = context.state.phase == "rest" ? Color(red: 0.24, green: 0.85, blue: 0.71) : hex(context.attributes.colorHex)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.phase == "rest" ? "Break" : context.attributes.subject, systemImage: "timer")
                        .font(.headline).foregroundStyle(color)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timerText(context.state).font(.title2.bold().monospacedDigit()).foregroundStyle(color).frame(maxWidth: 90)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.state.pausedRemaining == nil {
                        ProgressView(timerInterval: context.state.startDate...context.state.endDate, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                            .tint(color)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.phase == "rest" ? "cup.and.saucer.fill" : "brain.head.profile").foregroundStyle(color)
            } compactTrailing: {
                timerText(context.state).monospacedDigit().foregroundStyle(color).frame(maxWidth: 46)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(color)
            }
            .widgetURL(URL(string: "myday://study"))
        }
    }

    @ViewBuilder
    private func timerText(_ s: StudyActivityAttributes.ContentState) -> some View {
        if let p = s.pausedRemaining {
            Text(String(format: "%d:%02d", Int(p) / 60, Int(p) % 60))
        } else {
            Text(timerInterval: Date()...max(Date(), s.endDate), countsDown: true)
        }
    }
}
