import SwiftUI
import UIKit

// MARK: - 10 Free, Commercially Legal SIL OFL Fonts (Turkish Supported)
enum AppFontChoice: String, CaseIterable, Identifiable, Codable {
    case inter = "Inter"
    case plusJakarta = "Plus Jakarta Sans"
    case dmSans = "DM Sans"
    case outfit = "Outfit"
    case nunito = "Nunito"
    case manrope = "Manrope"
    case spaceGrotesk = "Space Grotesk"
    case lora = "Lora"
    case rubik = "Rubik"
    case jetBrainsMono = "JetBrains Mono"

    var id: String { rawValue }

    var postScriptCandidates: [String] {
        switch self {
        case .inter: return ["Inter-Regular", "Inter"]
        case .plusJakarta: return ["PlusJakartaSans-Regular", "Plus Jakarta Sans"]
        case .dmSans: return ["DMSans-Regular", "DM Sans"]
        case .outfit: return ["Outfit-Regular", "Outfit"]
        case .nunito: return ["Nunito-Regular", "Nunito"]
        case .manrope: return ["Manrope-Regular", "Manrope"]
        case .spaceGrotesk: return ["SpaceGrotesk-Regular", "Space Grotesk"]
        case .lora: return ["Lora-Regular", "Lora"]
        case .rubik: return ["Rubik-Regular", "Rubik"]
        case .jetBrainsMono: return ["JetBrainsMono-Regular", "JetBrains Mono"]
        }
    }

    var fallbackDesign: Font.Design {
        switch self {
        case .outfit, .nunito, .rubik: return .rounded
        case .lora: return .serif
        case .jetBrainsMono: return .monospaced
        default: return .default
        }
    }

    var subtitle: String {
        switch self {
        case .inter: return "Modern UI · SIL OFL"
        case .plusJakarta: return "Sıcak Geometrik · SIL OFL"
        case .dmSans: return "Minimal Temiz · SIL OFL"
        case .outfit: return "Şık Yuvarlak · SIL OFL"
        case .nunito: return "Yumuşak Dostane · SIL OFL"
        case .manrope: return "Stüdyo Keskin · SIL OFL"
        case .spaceGrotesk: return "Karakterli Teknik · SIL OFL"
        case .lora: return "Sanatsal Editoryal · SIL OFL"
        case .rubik: return "Dengeli Köşeli · SIL OFL"
        case .jetBrainsMono: return "Teknik Monospace · SIL OFL"
        }
    }

    func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        for name in postScriptCandidates {
            if UIFont(name: name, size: size) != nil {
                return .custom(name, size: size)
            }
        }
        return .system(size: size, weight: weight, design: fallbackDesign)
    }
}

// MARK: - Device-Model Safe Guardrails
enum DeviceGuardrail: String, CaseIterable, Identifiable, Codable {
    case compact = "iPhone Mini / SE"
    case standard = "iPhone 6.1\""
    case proMax = "iPhone Pro Max"

    var id: String { rawValue }

    var radiusRange: ClosedRange<Double> {
        switch self {
        case .compact: return 12...24
        case .standard: return 12...28
        case .proMax: return 14...30
        }
    }
    var padRange: ClosedRange<Double> {
        switch self {
        case .compact: return 4...9
        case .standard: return 4...12
        case .proMax: return 5...14
        }
    }
    var gapRange: ClosedRange<Double> {
        switch self {
        case .compact: return 4...9
        case .standard: return 4...12
        case .proMax: return 5...14
        }
    }
    var titleRange: ClosedRange<Double> {
        switch self {
        case .compact: return 11...14
        case .standard: return 11...16
        case .proMax: return 12...17
        }
    }
    var iconRange: ClosedRange<Double> {
        switch self {
        case .compact: return 16...20
        case .standard: return 16...22
        case .proMax: return 17...24
        }
    }
    var artRadiusRange: ClosedRange<Double> {
        switch self {
        case .compact: return 16...42
        case .standard: return 16...48
        case .proMax: return 18...52
        }
    }

    static var detected: DeviceGuardrail {
        let width = UIScreen.main.bounds.width
        if width <= 375 { return .compact }
        if width >= 420 { return .proMax }
        return .standard
    }
}

// MARK: - Theme Presets
enum ThemePreset: String, CaseIterable, Identifiable, Codable {
    case obsidian = "Mat Obsidyen"
    case cream = "Sıcak Krem"
    case minimal = "Saf Minimal"
    case midnight = "Gece Mavisi"

    var id: String { rawValue }

    var isDark: Bool {
        self == .obsidian || self == .midnight
    }

    var bgColor: Color {
        switch self {
        case .obsidian: return Color(hex: "#0E1015")
        case .cream: return Color(hex: "#F6F3EC")
        case .minimal: return Color(hex: "#F3F4F7")
        case .midnight: return Color(hex: "#0B1220")
        }
    }

    var surfaceColor: Color {
        switch self {
        case .obsidian: return Color(hex: "#181B23")
        case .cream: return .white
        case .minimal: return .white
        case .midnight: return Color(hex: "#131D31")
        }
    }

    var elevatedColor: Color {
        switch self {
        case .obsidian: return Color(hex: "#232734")
        case .cream: return Color(hex: "#EDE7DB")
        case .minimal: return Color(hex: "#EAEDF2")
        case .midnight: return Color(hex: "#1C2A45")
        }
    }

    var accentColor: Color {
        switch self {
        case .obsidian: return Color(hex: "#F55C73")
        case .cream: return Color(hex: "#E04F66")
        case .minimal: return Color(hex: "#F55C73")
        case .midnight: return Color(hex: "#38BDF8")
        }
    }

    var studioColor: Color {
        switch self {
        case .obsidian: return Color(hex: "#FAAE3D")
        case .cream: return Color(hex: "#D98A16")
        case .minimal: return Color(hex: "#F59E0B")
        case .midnight: return Color(hex: "#FBBF24")
        }
    }

    var textPrimary: Color {
        isDark ? Color(hex: "#F8FAFC") : Color(hex: "#14161D")
    }

    var textSecondary: Color {
        isDark ? Color(hex: "#94A3B8") : Color(hex: "#646975")
    }

    var borderColor: Color {
        isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
    }
}

// MARK: - Card Pattern Styles for Playlists & Studio Notes
enum CardPatternStyle: String, CaseIterable, Identifiable, Codable {
    case solid = "Düz"
    case gradient = "Gradyan"
    case wave = "Dalga"
    case dots = "Noktalı"
    case stripes = "Çizgili"

    var id: String { rawValue }
}

// MARK: - Top Bar Utility Icon Keys (Reorderable; Wi-Fi next to Settings by default)
enum TopUtilIconKey: String, CaseIterable, Identifiable, Codable {
    case search = "Ara"
    case fav = "Favori"
    case sort = "Sırala"
    case add = "Ekle"
    case wifi = "Wi-Fi"
    case settings = "Ayarlar"

    var id: String { rawValue }

    var sfSymbol: String {
        switch self {
        case .search: return "magnifyingglass"
        case .fav: return "heart"
        case .sort: return "arrow.up.arrow.down"
        case .add: return "plus"
        case .wifi: return "wifi"
        case .settings: return "gearshape"
        }
    }
}

// MARK: - Central Design Store (User's Exact Standards)
struct DesignConfigData: Codable {
    var preset: ThemePreset = .obsidian
    var fontChoice: AppFontChoice = .inter
    var deviceGuardrail: DeviceGuardrail = .standard
    var liquidAquaEnabled: Bool = true

    // User's exact standard values
    var cardCornerRadius: Double = 24
    var rowPadding: Double = 6
    var rowSpacing: Double = 6
    var titleFontSize: Double = 13
    var iconSize: Double = 20
    var playerArtRadius: Double = 42

    // Visual details
    var showRowShare: Bool = true
    var showRowHeart: Bool = true
    var showRowMenu: Bool = true
    var dockedMiniPlayer: Bool = false
    var cardShadow: Bool = true
    var playerAmbientGlow: Bool = true

    // Reorderable top bar icons (Wi-Fi next to Settings)
    var topIconOrder: [TopUtilIconKey] = [.search, .fav, .sort, .add, .wifi, .settings]

    // Incoming storage folder display name
    var incomingFolderLabel: String = "iPhone'umda / ProStudyoMod / Şarkılar"
}

final class DesignStore: ObservableObject {
    @Published var config: DesignConfigData {
        didSet { persist() }
    }

    private let storageKey = "prostudyo_design_v2"

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(DesignConfigData.self, from: data) {
            self.config = decoded
        } else {
            var def = DesignConfigData()
            def.deviceGuardrail = DeviceGuardrail.detected
            self.config = def
        }
    }

    var preferredColorScheme: ColorScheme {
        config.preset.isDark ? .dark : .light
    }

    var bg: Color { config.preset.bgColor }
    var surface: Color { config.preset.surfaceColor }
    var elevated: Color { config.preset.elevatedColor }
    var accent: Color { config.preset.accentColor }
    var studio: Color { config.preset.studioColor }
    var cyan: Color { Color(hex: "#38CCEB") }
    var textPrimary: Color { config.preset.textPrimary }
    var textSecondary: Color { config.preset.textSecondary }
    var border: Color { config.preset.borderColor }

    func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        config.fontChoice.font(size: size, weight: weight)
    }

    func resetToUserStandards() {
        var def = DesignConfigData()
        def.deviceGuardrail = config.deviceGuardrail
        config = def
    }

    func clampToDeviceLimits() {
        let lim = config.deviceGuardrail
        config.cardCornerRadius = min(max(config.cardCornerRadius, lim.radiusRange.lowerBound), lim.radiusRange.upperBound)
        config.rowPadding = min(max(config.rowPadding, lim.padRange.lowerBound), lim.padRange.upperBound)
        config.rowSpacing = min(max(config.rowSpacing, lim.gapRange.lowerBound), lim.gapRange.upperBound)
        config.titleFontSize = min(max(config.titleFontSize, lim.titleRange.lowerBound), lim.titleRange.upperBound)
        config.iconSize = min(max(config.iconSize, lim.iconRange.lowerBound), lim.iconRange.upperBound)
        config.playerArtRadius = min(max(config.playerArtRadius, lim.artRadiusRange.lowerBound), lim.artRadiusRange.upperBound)
    }

    func moveTopIcon(at index: Int, direction: Int) {
        let target = index + direction
        guard target >= 0, target < config.topIconOrder.count else { return }
        config.topIconOrder.swapAt(index, target)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

// MARK: - Eliminates iOS Accessibility "Button Shapes" Gray Halos Completely
struct TactilePlainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Liquid Aqua (Likitaqua) Specular Glass Surface Modifier
struct LiquidAquaSurface: ViewModifier {
    let enabled: Bool
    let tint: Color
    let baseSurface: Color
    let cornerRadius: CGFloat
    let isActive: Bool

    func body(content: Content) -> some View {
        if enabled {
            content
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(isActive ? tint : baseSurface.opacity(0.86))
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(isActive ? 0.42 : 0.24),
                                        Color.white.opacity(0.05),
                                        Color.black.opacity(0.08)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(isActive ? 0.55 : 0.30), Color.white.opacity(0.06)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: isActive ? tint.opacity(0.35) : Color.black.opacity(0.18), radius: isActive ? 8 : 5, y: 3)
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(isActive ? tint : baseSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                )
        }
    }
}

extension View {
    func liquidAqua(enabled: Bool, tint: Color, baseSurface: Color, radius: CGFloat = 12, isActive: Bool = false) -> some View {
        modifier(LiquidAquaSurface(enabled: enabled, tint: tint, baseSurface: baseSurface, cornerRadius: radius, isActive: isActive))
    }
}

// MARK: - Custom Icon/Color/Pattern Badge for Playlists & Studio Notes
struct CustomBadgeArtView: View {
    let emoji: String
    let colorHex: String
    let pattern: CardPatternStyle
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        let base = Color(hex: colorHex)
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(base)

            switch pattern {
            case .solid:
                EmptyView()
            case .gradient:
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(LinearGradient(colors: [.white.opacity(0.32), .clear, .black.opacity(0.24)], startPoint: .topLeading, endPoint: .bottomTrailing))
            case .wave:
                ZStack {
                    Circle().fill(.white.opacity(0.26)).frame(width: size * 0.9).offset(x: -size * 0.3, y: -size * 0.3)
                    Circle().fill(.black.opacity(0.20)).frame(width: size * 0.8).offset(x: size * 0.32, y: size * 0.32)
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            case .dots:
                VStack(spacing: 5) {
                    ForEach(0..<4, id: \.self) { _ in
                        HStack(spacing: 5) {
                            ForEach(0..<4, id: \.self) { _ in
                                Circle().fill(.white.opacity(0.24)).frame(width: 2.5, height: 2.5)
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            case .stripes:
                HStack(spacing: 4) {
                    ForEach(0..<6, id: \.self) { _ in
                        Rectangle().fill(.white.opacity(0.18)).frame(width: 3)
                    }
                }
                .rotationEffect(.degrees(35))
                .frame(width: size * 1.6, height: size * 1.6)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }

            Text(emoji)
                .font(.system(size: size * 0.48))
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Color Hex Helper + AppIcon Loader
extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (245, 92, 115)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1
        )
    }
}

enum AppIconArtworkLoader {
    static var appIconImage: UIImage? {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String],
           let last = files.last,
           let img = UIImage(named: last) {
            return img
        }
        return UIImage(named: "AppIcon")
    }
}
