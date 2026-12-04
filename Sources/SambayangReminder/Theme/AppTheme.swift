import SwiftUI
import SambayangDomain

enum AppTheme {
    // Background colors matching `src/app/index.tsx`
    static func background(isDark: Bool) -> Color {
        Color(hex: isDark ? "#0B0F19" : "#F8FAFC")
    }

    static func cardBackground(isDark: Bool) -> Color {
        Color(hex: isDark ? "#131C2E" : "#FFFFFF")
    }

    static func cardBorder(isDark: Bool) -> Color {
        Color(hex: isDark ? "#1E293B" : "#E2E8F0")
    }

    static func primaryText(isDark: Bool) -> Color {
        Color(hex: isDark ? "#FFFFFF" : "#0F172A")
    }

    static func secondaryText(isDark: Bool) -> Color {
        Color(hex: isDark ? "#94A3B8" : "#64748B")
    }

    static func accent(isDark: Bool) -> Color {
        Color(hex: isDark ? "#38BDF8" : "#2563EB")
    }

    static let blue600 = Color(hex: "#2563EB")
    static let blue700 = Color(hex: "#1D4ED8")
    static let cyan500 = Color(hex: "#0EA5E9")
    static let cyan600 = Color(hex: "#0284C7")
    static let amber500 = Color(hex: "#F59E0B")
    static let amber600 = Color(hex: "#D97706")
    static let emerald500 = Color(hex: "#10B981")
    static let emerald600 = Color(hex: "#059669")
    static let red500 = Color(hex: "#EF4444")

    static func skyGradient(for prayer: PrayerName) -> LinearGradient {
        let hexes = prayer.skyGradientHexes
        return LinearGradient(
            colors: [Color(hex: hexes.0), Color(hex: hexes.1), Color(hex: hexes.2)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, (int >> 8) & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 37, 99, 235)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}
