import SwiftUI

struct UsageWindowView: View {
    let title: String
    let window: RateLimitWindow?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(window.map { "\($0.remainingPercent)%" } ?? "--")
                    .font(.system(size: 18, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(window.map { UsageColor.textTint(remainingPercent: $0.remainingPercent, colorScheme: colorScheme) } ?? .primary)
                    .accessibilityLabel(window.map { "\($0.remainingPercent) por ciento disponible" } ?? "Saldo no disponible")
            }
            if let window {
                ProgressBarView(remainingPercent: window.remainingPercent)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(window.clampedUsedPercent)% utilizado")
                    Spacer(minLength: 0)
                    Text(DateFormatting.reset(window.resetsAt))
                        .multilineTextAlignment(.trailing)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text("Uso no disponible")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
