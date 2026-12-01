import SwiftUI

/// Zusammen's approved palette (docs/design-system/README.md).
enum Theme {
    static let pine = Color(red: 0x23 / 255, green: 0x40 / 255, blue: 0x2F / 255)
    static let cream = Color(red: 0xF5 / 255, green: 0xEF / 255, blue: 0xE4 / 255)
    static let gold = Color(red: 0xD9 / 255, green: 0xA4 / 255, blue: 0x41 / 255)
    static let ember = Color(red: 0xE0 / 255, green: 0x66 / 255, blue: 0x4F / 255)
    static let hearth = Color(red: 0xA3 / 255, green: 0x32 / 255, blue: 0x2A / 255)
    static let ink = Color(red: 0x1D / 255, green: 0x1A / 255, blue: 0x16 / 255)
    static let muted = Color(red: 0x5E / 255, green: 0x58 / 255, blue: 0x4F / 255)
}

/// The main action on a screen: a full-width word button, at least 52 points tall.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.hearth
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(.white)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(Theme.pine)
            .background(RoundedRectangle(cornerRadius: 14).stroke(Theme.pine.opacity(0.35), lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
