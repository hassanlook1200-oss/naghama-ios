import SwiftUI

enum NaghamaTheme {
    static let background = Color(hex: "090B0E")
    static let surface = Color(hex: "12161C")
    static let elevated = Color(hex: "1A2029")
    static let cardHighlight = Color(hex: "222A36")
    static let border = Color.white.opacity(0.08)

    static let accent = Color(hex: "14C993")
    static let accentSecondary = Color(hex: "0EA5E9")
    static let accentWarm = Color(hex: "F59E0B")

    static let textPrimary = Color.white
    static let textSecondary = Color(hex: "9CA6B5")
    static let textMuted = Color(hex: "647082")

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentSecondary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: "0F2421"), background, background],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func cardGradient(for seed: String) -> LinearGradient {
        let palettes: [[String]] = [
            ["0F766E", "064E3B"],
            ["1D4ED8", "1E1B4B"],
            ["6D28D9", "3B0764"],
            ["BE185D", "4C0519"],
            ["B45309", "451A03"],
            ["0E7490", "082F49"]
        ]
        let hash = abs(seed.hashValue)
        let pair = palettes[hash % palettes.count]
        return LinearGradient(
            colors: [Color(hex: pair[0]), Color(hex: pair[1])],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension Color {
    init(hex: String) {
        let sanitized = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch sanitized.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 20, 201, 147)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
