import MontraDesignSystem
import SwiftUI

// MARK: - EditorFormRow

/// Tappable form row with a leading title, trailing secondary value and a disclosure chevron.
/// Used inside grouped surface cards in the editor and filter sheets (49pt, 14pt horizontal
/// inset).
struct EditorFormRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let title: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: MontraSpacing.sm) {
                            Text(title)
                                .font(MontraFont.body)
                                .foregroundColor(MontraColor.label)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: MontraSpacing.sm)
                            chevron
                        }
                        Text(value)
                            .font(MontraFont.body)
                            .foregroundColor(MontraColor.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 10)
                } else {
                    HStack(spacing: MontraSpacing.sm) {
                        Text(title)
                            .font(MontraFont.body)
                            .foregroundColor(MontraColor.label)
                            .lineLimit(1)

                        Spacer(minLength: MontraSpacing.sm)

                        Text(value)
                            .font(MontraFont.body)
                            .foregroundColor(MontraColor.secondaryLabel)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        chevron
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 49)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title), \(value)"))
        .accessibilityAddTraits(.isButton)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(MontraColor.tertiaryLabel)
            .accessibilityHidden(true)
    }
}
