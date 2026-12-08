import SwiftUI

/// Health tab: Body (WHOOP) and Gym, switched at the top.
struct HealthTab: View {
    @State private var router = AppRouter.shared

    var body: some View {
        NavigationStack {
            Group {
                switch router.healthSegment {
                case .body: BodyView()
                case .nutrition: NutritionView()
                case .gym: GymView()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Section", selection: $router.healthSegment.animation(.snappy)) {
                        ForEach(HealthSegment.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 270)
                }
            }
        }
    }
}
