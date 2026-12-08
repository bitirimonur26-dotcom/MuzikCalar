import SwiftUI

enum AppThemeMode: String, CaseIterable, Identifiable {
    case auto = "Otomatik"
    case light = "Aydınlık"
    case dark = "Karanlık"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct AppTheme {
    static let accent = Color(red: 0.96, green: 0.36, blue: 0.45)

    static func background(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.07, green: 0.07, blue: 0.08) : Color(red: 0.97, green: 0.97, blue: 0.98)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.13, green: 0.13, blue: 0.15) : Color.white
    }

    static func cardElevated(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.18, green: 0.18, blue: 0.21) : Color(red: 0.93, green: 0.93, blue: 0.95)
    }

    static func textPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white : Color(red: 0.10, green: 0.10, blue: 0.12)
    }

    static func textSecondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.65) : Color(white: 0.42)
    }
}