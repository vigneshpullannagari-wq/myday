import SwiftUI

// MARK: - Settings-style icon tile

struct IconTile: View {
    var systemName: String
    var color: Color
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(Theme.accent)
            .frame(width: size, height: size)
            .background(Theme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

// MARK: - Live gradient background tinted by a colour (Today / hero screens)

struct AmbientBackground: View {
    var tint: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let base = Color(.systemGroupedBackground)
        TimelineView(.animation(minimumInterval: 1 / 15)) { ctx in
            let t = Float(ctx.date.timeIntervalSinceReferenceDate)
            let s = sin(t * 0.35) * 0.08
            let c = cos(t * 0.27) * 0.08
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5 + s, 0], [1, 0],
                    [0, 0.45 + c], [0.5 - c, 0.4 + s], [1, 0.5 - s],
                    [0, 1], [0.5, 1], [1, 1]
                ],
                colors: [
                    tint.opacity(scheme == .dark ? 0.55 : 0.45), tint.opacity(scheme == .dark ? 0.35 : 0.30), Theme.accent.opacity(scheme == .dark ? 0.30 : 0.22),
                    tint.opacity(0.18), base.opacity(0.6), tint.opacity(0.12),
                    base, base, base
                ]
            )
        }
        .ignoresSafeArea()
        .background(base)
    }
}

// MARK: - Ring with rolling number

struct ScoreRing: View {
    var value: Double?          // 0...100
    var color: Color
    var label: String
    var lineWidth: CGFloat = 14

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min((value ?? 0) / 100, 1)))
                .stroke(AngularGradient(colors: [color.opacity(0.7), color], center: .center), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.8), value: value)
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(value.map { "\(Int($0.rounded()))" } ?? "–")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                    if value != nil {
                        Text("%").font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
                    }
                }
                Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Small metric used inside glass panels

struct GlassMetric: View {
    var icon: String
    var color: Color
    var value: String
    var label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2.weight(.semibold)).foregroundStyle(color)
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// Rounded Liquid Glass panel.
    func glassPanel(cornerRadius: CGFloat = 26, tint: Color? = nil, interactive: Bool = false) -> some View {
        var g: Glass = .regular
        if let tint { g = g.tint(tint.opacity(0.25)) }
        if interactive { g = g.interactive() }
        return self
            .padding(18)
            .glassEffect(g, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    /// Clear row background for content that sits on the ambient gradient inside a List.
    func clearRow() -> some View {
        self.listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .listRowSeparator(.hidden)
    }
}
