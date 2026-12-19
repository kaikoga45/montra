import SwiftUI

// MARK: - MontraFont

/// System text-style tokens for the Montra scale; sizes match the design at the default Dynamic Type size and scale with text settings.
public enum MontraFont {
    public static let largeTitle = Font.system(.largeTitle)   // 34pt regular at default size
    public static let title = Font.system(.title2)            // 22pt regular at default size
    public static let headline = Font.system(.body)           // 17pt regular at default size
    public static let body = Font.system(.body)               // 17pt regular at default size
    public static let subhead = Font.system(.subheadline)     // 15pt regular at default size
    public static let footnote = Font.system(.footnote)       // 13pt regular at default size
    public static let caption = Font.system(.caption2)        // 11pt regular at default size
    public static let tab = Font.system(size: 10)             // 10pt regular tab label

    // MARK: Weight helpers

    public static func largeTitle(_ weight: Font.Weight) -> Font {
        Font.system(.largeTitle).weight(weight)
    }

    public static func title(_ weight: Font.Weight) -> Font {
        Font.system(.title2).weight(weight)
    }

    public static func headline(_ weight: Font.Weight) -> Font {
        Font.system(.body).weight(weight)
    }

    public static func body(_ weight: Font.Weight) -> Font {
        Font.system(.body).weight(weight)
    }

    public static func subhead(_ weight: Font.Weight) -> Font {
        Font.system(.subheadline).weight(weight)
    }

    public static func footnote(_ weight: Font.Weight) -> Font {
        Font.system(.footnote).weight(weight)
    }

    public static func caption(_ weight: Font.Weight) -> Font {
        Font.system(.caption2).weight(weight)
    }

    public static func tab(_ weight: Font.Weight) -> Font {
        Font.system(size: 10, weight: weight)
    }
}

// MARK: - Previews

#Preview("Type Tokens") {
    MontraPreviewContainer {
        Text("Large Title 34")
            .font(MontraFont.largeTitle)
            .foregroundColor(MontraColor.label)
        Text("Title 22")
            .font(MontraFont.title)
            .foregroundColor(MontraColor.label)
        Text("Headline 17")
            .font(MontraFont.headline)
            .foregroundColor(MontraColor.label)
        Text("Body 17")
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
        Text("Subhead 15")
            .font(MontraFont.subhead)
            .foregroundColor(MontraColor.label)
        Text("Footnote 13")
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.label)
        Text("Caption 11")
            .font(MontraFont.caption)
            .foregroundColor(MontraColor.label)
        Text("Tab 10")
            .font(MontraFont.tab)
            .foregroundColor(MontraColor.label)
    }
}
