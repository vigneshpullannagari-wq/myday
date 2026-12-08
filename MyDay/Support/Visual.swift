import SwiftUI

/// Domain colours, used softly (tints), so the app stays light but not plain.
enum Tint {
    static let recovery = Color(red: 0.20, green: 0.72, blue: 0.50)
    static let food = Color(red: 0.98, green: 0.55, blue: 0.24)
    static let water = Color(red: 0.20, green: 0.60, blue: 0.95)
    static let money = Color(red: 0.31, green: 0.42, blue: 0.93)
    static let focus = Color(red: 0.55, green: 0.40, blue: 0.92)
    static let protein = Color(red: 0.93, green: 0.36, blue: 0.40)
    static let carbs = Color(red: 0.27, green: 0.60, blue: 0.96)
    static let fat = Color(red: 0.96, green: 0.72, blue: 0.20)
}

/// Soft card with an optional colour tint.
struct TintCard<Content: View>: View {
    var tint: Color? = nil
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .overlay {
                        if let tint {
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(LinearGradient(colors: [tint.opacity(0.16), tint.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        }
                    }
            }
            .shadow(color: .black.opacity(0.04), radius: 12, y: 4)
    }
}

struct CardHeader: View {
    var title: String
    var icon: String
    var tint: Color
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(tint.gradient, in: Circle())
            Text(title).font(.headline)
            Spacer()
            if let trailing { Text(trailing).font(.subheadline).foregroundStyle(.secondary) }
        }
    }
}

/// Ring with a gradient stroke and a centred label.
struct GradientRing: View {
    var progress: Double
    var tint: Color
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(progress, 1)))
                .stroke(AngularGradient(colors: [tint.opacity(0.55), tint], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(0.01, min(progress, 1)))),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.7), value: progress)
            if progress > 1 {
                Circle()
                    .trim(from: 0, to: min(progress - 1, 1))
                    .stroke(tint.opacity(0.5), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
    }
}

/// Small tile with a ring, used on Today.
struct RingTile: View {
    var title: String
    var value: String
    var detail: String
    var progress: Double
    var tint: Color
    var icon: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                GradientRing(progress: progress, tint: tint, lineWidth: 7)
                Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(tint)
            }
            .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Text(value).font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(tint.opacity(0.07)))
        }
        .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
    }
}

/// Horizontal macro bar: label, amount / target, filled capsule.
struct MacroBar: View {
    var name: String
    var value: Double
    var target: Double
    var tint: Color
    var unit = "g"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name).font(.subheadline.weight(.medium))
                Spacer()
                Text("\(Int(value)) / \(Int(target)) \(unit)").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(tint.opacity(0.15))
                    Capsule().fill(tint.gradient)
                        .frame(width: max(8, geo.size.width * min(1, value / max(target, 1))))
                        .animation(.spring(duration: 0.6), value: value)
                }
            }
            .frame(height: 10)
        }
    }
}

/// A glass that fills with water.
struct WaterGlass: View {
    var progress: Double

    var body: some View {
        ZStack(alignment: .bottom) {
            GlassShape().fill(Tint.water.opacity(0.10))
            GlassShape()
                .fill(LinearGradient(colors: [Tint.water.opacity(0.65), Tint.water], startPoint: .top, endPoint: .bottom))
                .mask(alignment: .bottom) {
                    GeometryReader { geo in
                        Rectangle().frame(height: geo.size.height * min(1, max(0, progress)))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                }
                .animation(.spring(duration: 0.8), value: progress)
            GlassShape().stroke(Tint.water.opacity(0.5), lineWidth: 2)
        }
    }
}

struct GlassShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let inset = r.width * 0.14
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - inset, y: r.maxY - 8))
        p.addQuadCurve(to: CGPoint(x: r.maxX - inset - 8, y: r.maxY), control: CGPoint(x: r.maxX - inset, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + inset + 8, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX + inset, y: r.maxY - 8), control: CGPoint(x: r.minX + inset, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
