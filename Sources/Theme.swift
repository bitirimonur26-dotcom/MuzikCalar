import SwiftUI

enum AppThemeMode: String, CaseIterable, Identifiable {
    case system = "Otomatik"
    case dark = "Koyu"
    case light = "Açık"
    var id: String { rawValue }
}

struct AppColors {
    static let accent = Color(red: 0.96, green: 0.36, blue: 0.45)        // #F55C73 Mercan-Pembe
    static let studioAccent = Color(red: 0.98, green: 0.68, blue: 0.24)  // #FAAE3D Stüdyo Kehribar
    static let cyanGlow = Color(red: 0.22, green: 0.80, blue: 0.92)      // #38CCEB Buz Mavisi

    static func background(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.06, green: 0.06, blue: 0.08)
            : Color(red: 0.95, green: 0.96, blue: 0.97)
    }

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.11, green: 0.12, blue: 0.15)
            : Color.white
    }

    static func surfaceElevated(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.16, green: 0.17, blue: 0.21)
            : Color(red: 0.92, green: 0.93, blue: 0.95)
    }

    static func textPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white : Color(red: 0.10, green: 0.11, blue: 0.14)
    }

    static func textSecondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.62)
            : Color(red: 0.38, green: 0.40, blue: 0.46)
    }

    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.07)
    }
}
