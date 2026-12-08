import SwiftUI

enum Theme {
    static let accent = Color(red: 0.31, green: 0.42, blue: 0.93)      // calm indigo-blue
    static let mint = Color(red: 0.24, green: 0.85, blue: 0.71)
    static let good = Color(red: 0.16, green: 0.80, blue: 0.45)
    static let warn = Color(red: 0.98, green: 0.76, blue: 0.20)
    static let bad = Color(red: 0.93, green: 0.30, blue: 0.33)
    static let strain = Color(red: 0.25, green: 0.55, blue: 1.00)
    static let sleep = Color(red: 0.55, green: 0.47, blue: 0.98)

    static let palette: [String] = ["FF8A3D", "3DD9B4", "4C8DFF", "8C78FA", "F25C78", "F5C431", "34C759", "9AA0A6"]

    /// WHOOP-style recovery colours.
    static func recoveryColor(_ score: Double?) -> Color {
        guard let s = score else { return .secondary }
        if s >= 67 { return good }
        if s >= 34 { return warn }
        return bad
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r, g, b: Double
        if s.count == 6 {
            r = Double((v >> 16) & 0xFF) / 255
            g = Double((v >> 8) & 0xFF) / 255
            b = Double(v & 0xFF) / 255
        } else {
            r = 0.6; g = 0.6; b = 0.6
        }
        self.init(red: r, green: g, blue: b)
    }
}

/// A rounded card used everywhere in the app.
struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct SectionTitle: View {
    let title: String
    var systemImage: String? = nil
    var trailing: AnyView? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage { Image(systemName: systemImage).foregroundStyle(.secondary) }
            Text(title).font(.headline)
            Spacer()
            if let trailing { trailing }
        }
    }
}

/// Circular progress ring.
struct Ring: View {
    var progress: Double          // 0...1
    var color: Color
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(progress, 1)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.5), value: progress)
        }
    }
}

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage).font(.system(size: 34)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

extension View {
    func haptic(_ trigger: some Equatable) -> some View {
        sensoryFeedback(.impact(weight: .light), trigger: trigger)
    }
}
