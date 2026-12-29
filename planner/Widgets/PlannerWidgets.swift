import WidgetKit
import SwiftUI

@main
struct PlannerWidgets: WidgetBundle { var body: some Widget { TodayWidget(); RecoveryWidget(); SafeWidget(); ExamWidget() } }

struct Moment: TimelineEntry { let date: Date; let b: Brief }
struct Clock: TimelineProvider {
    func placeholder(in c: Context) -> Moment { Moment(date: .now, b: .sample) }
    func getSnapshot(in c: Context, completion: @escaping (Moment) -> Void) { completion(Moment(date: .now, b: c.isPreview ? .sample : Brief.load() ?? .sample)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        let b = Brief.load() ?? Brief(), now = Date(), night = Calendar.current.startOfDay(for: now.addingTimeInterval(86400))
        completion(Timeline(entries: [Moment(date: now, b: b), Moment(date: night, b: b)], policy: .after(night.addingTimeInterval(3600))))
    }
}
private let amber = Color(red: 1, green: 0.69, blue: 0.4), soft = Color.white.opacity(0.66)
private func score(_ r: Double) -> Color { r >= 67 ? Color(red: 0.5, green: 0.88, blue: 0.64) : r >= 34 ? Color(red: 0.96, green: 0.83, blue: 0.41) : Color(red: 1, green: 0.53, blue: 0.45) }
private extension View {
    func night(_ page: String) -> some View {
        self.foregroundStyle(.white).containerBackground(for: .widget) { LinearGradient(colors: [Color(red: 0.11, green: 0.13, blue: 0.21), Color(red: 0.035, green: 0.04, blue: 0.07)], startPoint: .topLeading, endPoint: .bottomTrailing) }.widgetURL(URL(string: "planner27://\(page)"))
    }
}
/// The planner's tick dial.
struct Dial: View {
    var f: Double; var c: Color
    var body: some View {
        Canvas { g, s in
            let r = min(s.width, s.height) / 2, on = Int((max(0, min(1, f)) * 48).rounded())
            for i in 0..<48 {
                let a = Double(i) / 48 * 2 * .pi - .pi / 2; var p = Path()
                p.move(to: CGPoint(x: s.width / 2 + cos(a) * r * 0.83, y: s.height / 2 + sin(a) * r * 0.83)); p.addLine(to: CGPoint(x: s.width / 2 + cos(a) * r * 0.97, y: s.height / 2 + sin(a) * r * 0.97))
                g.stroke(p, with: .color(i < on ? c : .white.opacity(0.2)), style: StrokeStyle(lineWidth: max(1.6, r / 26), lineCap: .round))
            }
        }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Clock()) { TodayView(m: $0).night("today") }
            .configurationDisplayName("What's next").description("Your next tasks and deadlines.").supportedFamilies([.systemMedium, .systemLarge, .systemExtraLarge])
    }
}
struct TodayView: View {
    @Environment(\.widgetFamily) var size
    let m: Moment
    var body: some View {
        let l = m.b.next.filter { (Brief.daysTo($0.d, from: m.date) ?? -1) >= 0 }, n = size == .systemMedium ? 3 : 7
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 9) {
                Text(m.date, format: .dateTime.weekday(.wide).day().month(.wide)).font(.subheadline.weight(.semibold)).foregroundStyle(amber)
                if l.isEmpty { Text("Nothing planned").foregroundStyle(soft) }
                ForEach(Array(l.prefix(n)), id: \.self) { t in
                    HStack(spacing: 9) {
                        Circle().strokeBorder(t.dl == 1 ? Color(red: 1, green: 0.48, blue: 0.39) : .white.opacity(0.8), lineWidth: 1.6).frame(width: 15, height: 15)
                        Text(t.t).lineLimit(1); Spacer(minLength: 4)
                        Text(Brief.dayName(t.d, from: m.date) == "Today" ? (t.h.isEmpty ? "Today" : t.h) : Brief.dayName(t.d, from: m.date)).font(.footnote).foregroundStyle(soft).layoutPriority(1)
                    }
                }
                Spacer(minLength: 0)
            }
            if size != .systemMedium {
                VStack(alignment: .leading, spacing: 12) {
                    fact(m.b.rec.map { "\(Int($0))%" } ?? "–", "recovery"); fact(m.b.work ?? "–", "workout"); fact(m.b.bed ?? "–", "in bed by"); Spacer(minLength: 0)
                }.frame(width: 96, alignment: .leading)
            }
        }
    }
    func fact(_ v: String, _ l: String) -> some View { VStack(alignment: .leading, spacing: 1) { Text(v).font(.title2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.6); Text(l).font(.footnote).foregroundStyle(soft) } }
}
struct RecoveryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "recovery", provider: Clock()) { m in
            let today = Brief.daysTo(m.b.d, from: m.date) == 0, r = today ? m.b.rec : nil
            ZStack { Dial(f: (r ?? 0) / 100, c: score(r ?? 0)); VStack(spacing: 0) { Text(r.map { "\(Int($0))%" } ?? "–").font(.system(size: 32, weight: .medium)).tracking(-1); Text(r == nil ? "open to update" : "recovery").font(.caption).foregroundStyle(soft) } }.night("body")
        }.configurationDisplayName("Recovery").description("Today's WHOOP recovery.").supportedFamilies([.systemSmall])
    }
}
struct SafeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "safe", provider: Clock()) { m in
            VStack(alignment: .leading, spacing: 3) { Text("Safe to spend").font(.subheadline.weight(.semibold)).foregroundStyle(amber); Spacer(); Text(m.b.safe.map { "₹" + Int($0).formatted() } ?? "–").font(.system(size: 36, weight: .medium)).tracking(-1.4).lineLimit(1).minimumScaleFactor(0.5); Text("today").font(.footnote).foregroundStyle(soft) }.frame(maxWidth: .infinity, alignment: .leading).privacySensitive().night("money")
        }.configurationDisplayName("Safe to spend").description("What you can spend today and stay on budget.").supportedFamilies([.systemSmall])
    }
}
struct ExamWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "exam", provider: Clock()) { m in
            let n = m.b.exam.flatMap { Brief.daysTo($0.d, from: m.date) }
            VStack(alignment: .leading, spacing: 3) { Text(m.b.exam?.n ?? "No exams").font(.subheadline.weight(.semibold)).foregroundStyle(amber).lineLimit(2); Spacer(); if let n, n >= 0 { Text(n == 0 ? "Today" : "\(n)").font(.system(size: n == 0 ? 36 : 54, weight: .medium)).tracking(-2.5); if n > 0 { Text(n == 1 ? "day to go" : "days to go").font(.footnote).foregroundStyle(soft) } } else { Text("Add one on the School page").font(.footnote).foregroundStyle(soft) } }.frame(maxWidth: .infinity, alignment: .leading).night("school")
        }.configurationDisplayName("Exam countdown").description("Days to your next exam.").supportedFamilies([.systemSmall])
    }
}
