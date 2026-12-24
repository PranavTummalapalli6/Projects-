import SwiftUI

/// Names and messages, in one place.
enum BrandText {
    static let name = "Wearstill"
    static let wordmark = "wearstill."
    static let tagline = "Every fit tells a story."
    static let dailyEdit = "The Daily Edit"
    static let form = "The Form"
    static let wardrobe = "The Wardrobe"
}

/// Semantic colours over the approved Living Gallery palette. Views never use raw values.
enum Brand {
    static let background = dynamic(0xF2EFE8, 0x1B1E19)
    static let gallery = dynamic(0xE5E0D5, 0x242822)
    static let surface = dynamic(0xF6F3ED, 0x2B302A)
    static let text = dynamic(0x222620, 0xF2EFE8)
    static let secondaryText = dynamic(0x62665B, 0xB9B4A7)
    static let accent = dynamic(0x55614A, 0xA9B59B)
    static let onAccent = dynamic(0xF6F3ED, 0x1B1E19)
    static let divider = dynamic(0xD8CDBB, 0x3A4038)
    static let warning = dynamic(0x743C40, 0xD9A0A2)
    static let selection = dynamic(0x758168, 0xA9B59B)

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { t in
            let v = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }

    enum Space { static let s: CGFloat = 8, m: CGFloat = 16, l: CGFloat = 24 }
    static let radius: CGFloat = 6
    static let reveal = Animation.easeOut(duration: 0.45)
}

extension Font {
    static let wordmark = Font.system(.title, design: .serif)
    static let editorial = Font.system(.title2, design: .serif)
    static let numeral = Font.system(.largeTitle, design: .serif).monospacedDigit()
}

struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text.uppercased()).font(.caption.weight(.medium)).tracking(1.6).foregroundStyle(Brand.secondaryText).accessibilityLabel(text) }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(Brand.onAccent).background(Brand.accent, in: .rect(cornerRadius: Brand.radius))
            .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}
