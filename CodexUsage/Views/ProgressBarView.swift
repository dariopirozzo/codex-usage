import SwiftUI

struct ProgressBarView: View {
    let remainingPercent: Int
    @State private var displayedPercent: CGFloat = 100

    private var clampedPercent: Int { min(100, max(0, remainingPercent)) }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.18))
                Capsule()
                    .fill(LinearGradient(
                        colors: [UsageColor.tint(remainingPercent: clampedPercent).opacity(0.72),
                                 UsageColor.tint(remainingPercent: clampedPercent)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
                    .frame(width: geometry.size.width * displayedPercent / 100)
            }
        }
        .frame(height: 8)
        .onAppear {
            displayedPercent = CGFloat(clampedPercent)
        }
        .onChange(of: remainingPercent) { _, newValue in
            withAnimation(.easeInOut(duration: 0.7)) {
                displayedPercent = CGFloat(min(100, max(0, newValue)))
            }
        }
        .accessibilityLabel("\(clampedPercent) por ciento restante")
    }
}
