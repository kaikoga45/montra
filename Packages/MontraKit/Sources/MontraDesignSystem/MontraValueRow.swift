import SwiftUI

// MARK: - MontraValueRow

/// Label/value row for surface cards: body title, trailing value and optional chevron.
/// At accessibility Dynamic Type sizes, the label stacks above the wrapping value.
public struct MontraValueRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let title: String
    private let value: String
    private let showsChevron: Bool
    private let valueColor: Color
    private let chevronColor: Color
    private let titleColor: Color
    private let minHeight: CGFloat

    public init(
        title: String,
        value: String,
        showsChevron: Bool = false,
        valueColor: Color = MontraColor.secondaryLabel,
        chevronColor: Color = MontraColor.tertiaryLabel,
        titleColor: Color = MontraColor.label,
        minHeight: CGFloat = 49
    ) {
        self.title = title
        self.value = value
        self.showsChevron = showsChevron
        self.valueColor = valueColor
        self.chevronColor = chevronColor
        self.titleColor = titleColor
        self.minHeight = minHeight
    }

    public var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                standardLayout
            }
        }
        .background(MontraColor.surface)
        .contentShape(Rectangle())
    }

    // MARK: Layouts

    /// Default metadata layout: 14pt horizontal padding, 49pt minimum height, trailing value group.
    private var standardLayout: some View {
        HStack(spacing: MontraSpacing.sm) {
            Text(title)
                .font(MontraFont.body)
                .foregroundColor(titleColor)
                .lineLimit(1)

            Spacer(minLength: 0)

            HStack(spacing: MontraSpacing.xs) {
                Text(value)
                    .font(MontraFont.body)
                    .foregroundColor(valueColor)
                    .lineLimit(1)
                    .layoutPriority(1)

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(MontraFont.footnote(.semibold))
                        .foregroundColor(chevronColor)
                        .frame(width: 16, height: 16)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: minHeight)
    }

    /// Accessibility layout: title above a wrapping value with the chevron trailing.
    private var accessibilityLayout: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.xs) {
            Text(title)
                .font(MontraFont.body)
                .foregroundColor(titleColor)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(alignment: .center, spacing: MontraSpacing.xs) {
                Text(value)
                    .font(MontraFont.body)
                    .foregroundColor(valueColor)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(MontraFont.footnote)
                        .foregroundColor(chevronColor)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, MontraSpacing.sm)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
    }
}

// MARK: - Previews

#Preview("Value Row") {
    MontraPreviewContainer {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                MontraValueRow(title: "Type", value: "Expense")
                Divider()
                    .overlay(MontraColor.separator)
                MontraValueRow(title: "Category", value: "Food", showsChevron: true)
                Divider()
                    .overlay(MontraColor.separator)
                MontraValueRow(title: "Net", value: "+Rp6.800.000", valueColor: MontraColor.green)
            }
        }
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                MontraValueRow(title: "Category", value: "Food", showsChevron: true)
                Divider()
                    .overlay(MontraColor.separator)
                MontraValueRow(title: "Profile", value: "Personal", showsChevron: true)
            }
        }
    }
}

#Preview("Value Row — Accessibility Large") {
    MontraPreviewContainer {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                MontraValueRow(title: "Type", value: "Expense")
                Divider()
                    .overlay(MontraColor.separator)
                MontraValueRow(title: "Category", value: "Food", showsChevron: true)
                Divider()
                    .overlay(MontraColor.separator)
                MontraValueRow(title: "Description", value: "Rp1.450.000 · Dec 10, 2026", showsChevron: true)
            }
        }
    }
    .dynamicTypeSize(.accessibility2)
}
