import MontraDomain
import SwiftUI
import UIKit

// MARK: - MontraColor

/// Dynamic color tokens matching the Montra Light and Dark appearance palettes.
public enum MontraColor {
    public static let background = dynamic(light: 0xF2F2F7, dark: 0x000000)
    public static let surface = dynamic(light: 0xFFFFFF, dark: 0x1C1C1E)
    public static let label = dynamic(light: 0x000000, dark: 0xFFFFFF)
    public static let secondaryLabel = dynamic(light: 0x8E8E93, dark: 0x98989F)
    public static let tertiaryLabel = dynamic(light: 0xC7C7CC, dark: 0x48484A)
    public static let separator = dynamic(light: 0xE5E5EA, dark: 0x38383A)
    public static let accent = dynamic(light: 0x007AFF, dark: 0x0A84FF)
    public static let green = dynamic(light: 0x34C759, dark: 0x30D158)
    public static let red = dynamic(light: 0xFF3B30, dark: 0xFF453A)
    public static let orange = dynamic(light: 0xFF9500, dark: 0xFF9F0A)
    public static let purple = dynamic(light: 0xAF52DE, dark: 0xBF5AF2)
    public static let teal = dynamic(light: 0x64D2FF, dark: 0x64D2FF)
    public static let pink = dynamic(light: 0xFF2D55, dark: 0xFF375F)
    public static let segmentBackground = dynamic(light: 0xE3E3E8, dark: 0x2C2C2E)
    public static let fill = dynamic(light: 0xE9E9EE, dark: 0x2C2C2E)
    public static let onAccent = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF)

    // MARK: Mapping

    /// Maps a domain palette tone to its semantic color token.
    public static func color(for tone: PaletteTone) -> Color {
        switch tone {
        case .blue:
            return accent
        case .orange:
            return orange
        case .purple:
            return purple
        case .green:
            return green
        case .red:
            return red
        case .pink:
            return pink
        @unknown default:
            return accent
        }
    }

    // MARK: Dynamic provider

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

// MARK: - Hex helper

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

// MARK: - Previews

#Preview("Color Tokens") {
    MontraColorPreview()
}

#Preview("Color Tokens — Dark") {
    MontraColorPreview()
        .preferredColorScheme(.dark)
}

private struct ColorSwatch: Identifiable {
    let name: String
    let color: Color

    var id: String { name }
}

private struct MontraColorPreview: View {
    private let swatches: [ColorSwatch] = [
        ColorSwatch(name: "Background", color: MontraColor.background),
        ColorSwatch(name: "Surface", color: MontraColor.surface),
        ColorSwatch(name: "Label", color: MontraColor.label),
        ColorSwatch(name: "Secondary Label", color: MontraColor.secondaryLabel),
        ColorSwatch(name: "Tertiary Label", color: MontraColor.tertiaryLabel),
        ColorSwatch(name: "Separator", color: MontraColor.separator),
        ColorSwatch(name: "Accent", color: MontraColor.accent),
        ColorSwatch(name: "Green", color: MontraColor.green),
        ColorSwatch(name: "Red", color: MontraColor.red),
        ColorSwatch(name: "Orange", color: MontraColor.orange),
        ColorSwatch(name: "Purple", color: MontraColor.purple),
        ColorSwatch(name: "Teal", color: MontraColor.teal),
        ColorSwatch(name: "Pink", color: MontraColor.pink),
        ColorSwatch(name: "Segment Background", color: MontraColor.segmentBackground),
        ColorSwatch(name: "Fill", color: MontraColor.fill),
        ColorSwatch(name: "On Accent", color: MontraColor.onAccent),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                ForEach(swatches) { swatch in
                    HStack(spacing: MontraSpacing.md) {
                        RoundedRectangle(cornerRadius: MontraRadius.small, style: .continuous)
                            .fill(swatch.color)
                            .frame(width: 44, height: 32)
                            .overlay(
                                RoundedRectangle(cornerRadius: MontraRadius.small, style: .continuous)
                                    .strokeBorder(MontraColor.separator, lineWidth: 1)
                            )
                        Text(swatch.name)
                            .font(MontraFont.subhead)
                            .foregroundColor(MontraColor.label)
                    }
                }
            }
            .padding(MontraSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(MontraColor.background.ignoresSafeArea())
    }
}
