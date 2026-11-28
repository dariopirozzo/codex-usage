import SwiftUI

enum UsageColor {
    // El color representa el porcentaje disponible: rojo al agotarse,
    // amarillo en la mitad y verde cuando queda casi todo.
    static func tint(remainingPercent: Int) -> Color {
        interpolatedColor(remainingPercent: remainingPercent,
                          red: (0.96, 0.29, 0.30),
                          yellow: (0.99, 0.76, 0.24),
                          green: (0.24, 0.78, 0.48))
    }

    static func textTint(remainingPercent: Int, colorScheme: ColorScheme) -> Color {
        guard colorScheme == .light else { return tint(remainingPercent: remainingPercent) }
        // Darker text preserves contrast against the light panel background.
        return interpolatedColor(remainingPercent: remainingPercent,
                                 red: (0.70, 0.15, 0.17),
                                 yellow: (0.57, 0.36, 0.03),
                                 green: (0.08, 0.45, 0.23))
    }

    private static func interpolatedColor(remainingPercent: Int,
                                          red: (Double, Double, Double),
                                          yellow: (Double, Double, Double),
                                          green: (Double, Double, Double)) -> Color {
        let remaining = Double(min(100, max(0, remainingPercent)))
        let start = remaining < 50 ? red : yellow
        let end = remaining < 50 ? yellow : green
        let fraction = remaining < 50 ? remaining / 50 : (remaining - 50) / 50
        return Color(
            .sRGB,
            red: start.0 + (end.0 - start.0) * fraction,
            green: start.1 + (end.1 - start.1) * fraction,
            blue: start.2 + (end.2 - start.2) * fraction,
            opacity: 1
        )
    }
}
