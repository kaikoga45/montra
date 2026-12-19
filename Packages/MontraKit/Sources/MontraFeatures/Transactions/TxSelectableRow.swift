import MontraDesignSystem
import SwiftUI

// MARK: - TxSelectableRow

/// Native single-line selectable / drill-down row for grouped filter and date-range cards.
/// Body title leading, body secondary detail trailing, and a blue checkmark when selected or a
/// disclosure chevron for drill-down rows. 49pt tall with 14pt horizontal inset.
struct TxSelectableRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let title: String
    let detail: String
    let isSelected: Bool
    var showsDisclosure: Bool = false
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
                            accessory
                        }
                        Text(detail)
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

                        Text(detail)
                            .font(MontraFont.body)
                            .foregroundColor(MontraColor.secondaryLabel)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        accessory
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 49)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title), \(detail)"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    @ViewBuilder
    private var accessory: some View {
        if isSelected {
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(MontraColor.accent)
                .accessibilityHidden(true)
        } else if showsDisclosure {
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(MontraColor.tertiaryLabel)
                .accessibilityHidden(true)
        }
    }
}
