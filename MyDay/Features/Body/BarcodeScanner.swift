import SwiftUI
import VisionKit

/// Scan a packaged food's barcode and look it up on Open Food Facts (free, no key).
struct BarcodeFoodSheet: View {
    @Environment(\.dismiss) private var dismiss
    let meal: Meal
    let day: Date
    @State private var code: String?
    @State private var loading = false
    @State private var found: FoodItem?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ZStack {
                if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                    ScannerView { c in
                        guard code == nil else { return }
                        code = c
                        Task { await lookup(c) }
                    }
                    .ignoresSafeArea()
                } else {
                    ContentUnavailableView("Camera unavailable", systemImage: "barcode.viewfinder", description: Text("Allow camera access for My Day in Settings."))
                }
                VStack {
                    Spacer()
                    Group {
                        if loading { ProgressView("Looking up \(code ?? "")…") }
                        else if let error {
                            VStack(spacing: 8) {
                                Text(error).multilineTextAlignment(.center)
                                Button("Scan Again") { self.error = nil; code = nil }.buttonStyle(.borderedProminent)
                            }
                        } else { Text("Point at the barcode on the pack").font(.headline) }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding()
                }
            }
            .navigationTitle("Scan Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .sheet(item: $found, onDismiss: { dismiss() }) { f in FoodAmountSheet(food: f, meal: meal, day: day).presentationDetents([.medium]) }
        }
    }

    private func lookup(_ c: String) async {
        loading = true
        defer { loading = false }
        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(c).json?fields=product_name,brands,nutriments,serving_size,serving_quantity") else { return }
        do {
            var req = URLRequest(url: url)
            req.setValue("MyDay iOS app", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  (obj["status"] as? Int) == 1, let p = obj["product"] as? [String: Any] else {
                error = "Not found in Open Food Facts. Use Quick Add instead."; return
            }
            let n = p["nutriments"] as? [String: Any] ?? [:]
            func num(_ k: String) -> Double? {
                if let d = n[k] as? Double { return d }
                if let i = n[k] as? Int { return Double(i) }
                if let s = n[k] as? String { return Double(s) }
                return nil
            }
            let servingQty = (p["serving_quantity"] as? Double) ?? Double(p["serving_quantity"] as? String ?? "")
            let useServing = num("energy-kcal_serving") != nil
            let factor = useServing ? 1.0 : ((servingQty ?? 100) / 100)
            func val(_ base: String) -> Double {
                (useServing ? num(base + "_serving") : num(base + "_100g")).map { $0 * (useServing ? 1 : factor) } ?? 0
            }
            let kcal = val("energy-kcal")
            let name = [p["brands"] as? String, p["product_name"] as? String].compactMap { $0?.split(separator: ",").first.map(String.init) }.filter { !$0.isEmpty }.joined(separator: " ")
            guard kcal > 0 || val("proteins") > 0 else { error = "This product has no nutrition info. Use Quick Add instead."; return }
            let serving = (p["serving_size"] as? String) ?? (servingQty.map { "\(Int($0)) g" } ?? "100 g")
            found = FoodItem(name: name.isEmpty ? "Scanned food" : name, serving: serving, calories: kcal.rounded(),
                             protein: (val("proteins") * 10).rounded() / 10, carbs: (val("carbohydrates") * 10).rounded() / 10, fat: (val("fat") * 10).rounded() / 10, category: "Scanned")
        } catch {
            self.error = "Couldn't reach Open Food Facts. Check your connection."
        }
    }
}

struct ScannerView: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])],
                                           qualityLevel: .balanced, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let b) = item, let v = b.payloadStringValue {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    onCode(v)
                    return
                }
            }
        }
    }
}
