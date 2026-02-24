import SwiftUI

// MARK: - Color Extensions

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.hasPrefix("#") ? String(hexSanitized.dropFirst()) : hexSanitized

        var rgb: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else { return nil }

        let length = hexSanitized.count
        switch length {
        case 6:
            self.init(
                red: Double((rgb >> 16) & 0xFF) / 255.0,
                green: Double((rgb >> 8) & 0xFF) / 255.0,
                blue: Double(rgb & 0xFF) / 255.0
            )
        case 8:
            self.init(
                red: Double((rgb >> 24) & 0xFF) / 255.0,
                green: Double((rgb >> 16) & 0xFF) / 255.0,
                blue: Double((rgb >> 8) & 0xFF) / 255.0,
                opacity: Double(rgb & 0xFF) / 255.0
            )
        default:
            return nil
        }
    }

    func toHex() -> String? {
        let uiColor = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

extension CGColor {
    func toSwiftUIColor() -> Color? {
        Color(self)
    }
}

extension Color {
    func toSwiftUIColor() -> Color { self }
}

// MARK: - App Color Palette

extension Color {
    static let appPrimary = Color(hex: "#4A90E2") ?? .blue
    static let appAccent = Color(hex: "#7B68EE") ?? .purple
    static let appSuccess = Color(hex: "#4CAF50") ?? .green
    static let appWarning = Color(hex: "#FF9800") ?? .orange
    static let appDanger = Color(hex: "#F44336") ?? .red
    static let appBackground = Color(.systemBackground)
    static let appSecondaryBackground = Color(.secondarySystemBackground)
    static let appGroupedBackground = Color(.systemGroupedBackground)
}

// MARK: - Event Color Presets

struct EventColorPreset: Identifiable {
    let id = UUID()
    let name: String
    let hex: String
    var color: Color { Color(hex: hex) ?? .blue }

    static let presets: [EventColorPreset] = [
        EventColorPreset(name: "Tomato", hex: "#D50000"),
        EventColorPreset(name: "Flamingo", hex: "#E67C73"),
        EventColorPreset(name: "Tangerine", hex: "#F4511E"),
        EventColorPreset(name: "Banana", hex: "#F6BF26"),
        EventColorPreset(name: "Sage", hex: "#33B679"),
        EventColorPreset(name: "Basil", hex: "#0B8043"),
        EventColorPreset(name: "Peacock", hex: "#039BE5"),
        EventColorPreset(name: "Blueberry", hex: "#3F51B5"),
        EventColorPreset(name: "Lavender", hex: "#7986CB"),
        EventColorPreset(name: "Grape", hex: "#8E24AA"),
        EventColorPreset(name: "Graphite", hex: "#616161")
    ]
}

// MARK: - Gradient Helpers

extension LinearGradient {
    static func appGradient(from: Color, to: Color) -> LinearGradient {
        LinearGradient(
            colors: [from, to],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var primaryGradient: LinearGradient {
        .appGradient(from: .appPrimary, to: .appAccent)
    }
}
