import SwiftUI

struct PlateCalculatorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var target: Double
    @AppStorage("gym.barWeight") private var bar = 20.0
    private let plates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    private var perSide: [Double] {
        var left = max(0, (target - bar) / 2)
        var out: [Double] = []
        for p in plates {
            while left + 0.0001 >= p { out.append(p); left -= p }
        }
        return out
    }
    private var loaded: Double { bar + perSide.reduce(0, +) * 2 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                HStack(spacing: 24) {
                    Button { target = max(bar, target - 2.5) } label: { Image(systemName: "minus") }
                        .buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.large)
                    VStack(spacing: 0) {
                        Text(Fmt.weight(target)).font(.system(size: 48, weight: .bold, design: .rounded)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text("kg total").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(width: 140)
                    Button { target += 2.5 } label: { Image(systemName: "plus") }
                        .buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.large)
                }
                // Bar drawing
                HStack(spacing: 2) {
                    ForEach(Array(perSide.reversed().enumerated()), id: \.offset) { pair in plate(pair.element) }
                    Rectangle().fill(Color.gray.opacity(0.5)).frame(width: 110, height: 10)
                    ForEach(Array(perSide.enumerated()), id: \.offset) { pair in plate(pair.element) }
                }
                .frame(height: 120)
                Text(perSide.isEmpty ? "Just the bar" : "Each side: " + perSide.map { Fmt.weight($0) }.joined(separator: " + ") + " kg")
                    .font(.headline)
                if abs(loaded - target) > 0.01 {
                    Text("Closest you can load: \(Fmt.weight(loaded)) kg").font(.subheadline).foregroundStyle(.orange)
                }
                Picker("Bar", selection: $bar) {
                    Text("20 kg bar").tag(20.0); Text("15 kg bar").tag(15.0); Text("10 kg bar").tag(10.0)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                Spacer()
            }
            .padding(.top)
            .navigationTitle("Plate Calculator")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }

    private func plate(_ w: Double) -> some View {
        let color: Color = w >= 25 ? .red : w >= 20 ? .blue : w >= 15 ? .yellow : w >= 10 ? .green : w >= 5 ? .white : .gray
        let h: CGFloat = 50 + CGFloat(min(w, 25)) * 2.6
        return RoundedRectangle(cornerRadius: 3)
            .fill(color.gradient)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.black.opacity(0.2)))
            .frame(width: w >= 10 ? 12 : 8, height: h)
    }
}
