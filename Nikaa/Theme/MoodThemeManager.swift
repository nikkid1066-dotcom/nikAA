import SwiftUI

struct MoodPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let emoji: String
    let hex: String
    let accentHex: String

    var color: Color { Color(hex: hex) }
    var accentColor: Color { Color(hex: accentHex) }

    static let allPresets: [MoodPreset] = [
        MoodPreset(id: "amoled", name: "Midnight", emoji: "🌑", hex: "#09090D", accentHex: "#7C5CFF"),
        MoodPreset(id: "ocean", name: "Calm Ocean", emoji: "🌊", hex: "#071E2E", accentHex: "#38BDF8"),
        MoodPreset(id: "sunset", name: "Warm Sunset", emoji: "🌅", hex: "#2A0F14", accentHex: "#FB7185"),
        MoodPreset(id: "forest", name: "Forest Zen", emoji: "🌿", hex: "#0A1F16", accentHex: "#34D399"),
        MoodPreset(id: "lavender", name: "Lavender Haze", emoji: "💜", hex: "#1B112B", accentHex: "#C084FC"),
        MoodPreset(id: "cyber", name: "Neon Cyber", emoji: "⚡", hex: "#0D0B26", accentHex: "#22D3EE"),
        MoodPreset(id: "velvet", name: "Rose Velvet", emoji: "🌹", hex: "#280B1C", accentHex: "#F472B6"),
        MoodPreset(id: "amber", name: "Golden Hour", emoji: "✨", hex: "#241909", accentHex: "#FBBF24")
    ]
}

@MainActor
final class MoodThemeManager: ObservableObject {
    static let shared = MoodThemeManager()

    @Published var backgroundColor: Color {
        didSet { save() }
    }
    @Published var accentColor: Color {
        didSet { save() }
    }
    @Published var glowIntensity: Double {
        didSet { UserDefaults.standard.set(glowIntensity, forKey: "nikaa.glowIntensity") }
    }
    @Published var glassOpacity: Double {
        didSet { UserDefaults.standard.set(glassOpacity, forKey: "nikaa.glassOpacity") }
    }
    @Published var selectedPresetId: String? {
        didSet { UserDefaults.standard.set(selectedPresetId, forKey: "nikaa.selectedPresetId") }
    }

    private let bgKey = "nikaa.moodBackgroundHex"
    private let accentKey = "nikaa.moodAccentHex"

    private init() {
        let savedBg = UserDefaults.standard.string(forKey: bgKey) ?? "#09090D"
        let savedAccent = UserDefaults.standard.string(forKey: accentKey) ?? "#7C5CFF"
        self.backgroundColor = Color(hex: savedBg)
        self.accentColor = Color(hex: savedAccent)
        let savedGlow = UserDefaults.standard.object(forKey: "nikaa.glowIntensity") as? Double
        self.glowIntensity = savedGlow ?? 0.45
        let savedGlass = UserDefaults.standard.object(forKey: "nikaa.glassOpacity") as? Double
        self.glassOpacity = savedGlass ?? 0.16
        self.selectedPresetId = UserDefaults.standard.string(forKey: "nikaa.selectedPresetId") ?? "amoled"
    }

    func applyPreset(_ preset: MoodPreset) {
        withAnimation(.easeInOut(duration: 0.35)) {
            backgroundColor = preset.color
            accentColor = preset.accentColor
            selectedPresetId = preset.id
        }
    }

    func setCustomBackground(_ color: Color) {
        withAnimation(.easeInOut(duration: 0.2)) {
            backgroundColor = color
            selectedPresetId = nil
        }
    }

    var isLightBackground: Bool {
        backgroundColor.luminance > 0.58
    }

    var primaryText: Color {
        isLightBackground ? Color.black.opacity(0.92) : Color.white
    }

    var secondaryText: Color {
        isLightBackground ? Color.black.opacity(0.62) : Color.white.opacity(0.68)
    }

    var glassStroke: Color {
        isLightBackground ? Color.black.opacity(0.14) : Color.white.opacity(0.22)
    }

    var glassFill: Color {
        isLightBackground
            ? Color.white.opacity(max(0.25, glassOpacity + 0.2))
            : Color.white.opacity(glassOpacity)
    }

    var backgroundHex: String {
        backgroundColor.toHex()
    }

    private func save() {
        UserDefaults.standard.set(backgroundColor.toHex(), forKey: bgKey)
        UserDefaults.standard.set(accentColor.toHex(), forKey: accentKey)
    }
}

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
            (r, g, b) = (9, 9, 13)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }

    func toHex() -> String {
        let uiColor = UIColor(self)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(
            format: "#%02X%02X%02X",
            Int(round(r * 255)),
            Int(round(g * 255)),
            Int(round(b * 255))
        )
    }

    var luminance: Double {
        let uiColor = UIColor(self)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.299 * Double(r) + 0.587 * Double(g) + 0.114 * Double(b)
    }
}
