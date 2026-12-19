import SwiftUI

// MARK: - MontraSheetHeader

/// Sheet header row with leading and trailing text actions and the title centered between them.
/// At accessibility Dynamic Type sizes, the actions keep a 44pt row and the title wraps below them.
public struct MontraSheetHeader: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let title: String
    private let leadingTitle: String
    private let trailingTitle: String
    private let trailingEnabled: Bool
    private let onLeading: () -> Void
    private let onTrailing: () -> Void

    public init(
        title: String,
        leadingTitle: String = "Cancel",
        trailingTitle: String = "Done",
        trailingEnabled: Bool = true,
        onLeading: @escaping () -> Void,
        onTrailing: @escaping () -> Void
    ) {
        self.title = title
        self.leadingTitle = leadingTitle
        self.trailingTitle = trailingTitle
        self.trailingEnabled = trailingEnabled
        self.onLeading = onLeading
        self.onTrailing = onTrailing
    }

    /// Convenience header with only a leading action, for sheets without a trailing confirmation.
    public init(
        title: String,
        leadingTitle: String = "Cancel",
        onLeading: @escaping () -> Void
    ) {
        self.init(
            title: title,
            leadingTitle: leadingTitle,
            trailingTitle: "",
            trailingEnabled: false,
            onLeading: onLeading,
            onTrailing: {}
        )
    }

    public var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                standardLayout
            }
        }
        .padding(.horizontal, MontraSpacing.md)
    }

    // MARK: Layouts

    /// Default 44pt row: leading action, centered title, trailing action.
    private var standardLayout: some View {
        HStack(spacing: 0) {
            leadingButton

            Spacer(minLength: MontraSpacing.sm)

            titleText
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityLabel(Text(title))
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: MontraSpacing.sm)

            trailingControl
        }
        .frame(height: 44)
    }

    /// Accessibility layout: actions stay on a 44pt row and the title wraps on its own centered line.
    private var accessibilityLayout: some View {
        VStack(spacing: MontraSpacing.xs) {
            HStack(spacing: MontraSpacing.sm) {
                leadingButton
                Spacer(minLength: MontraSpacing.sm)
                trailingControl
            }
            .frame(minHeight: 44)

            titleText
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text(title))
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(1)
        }
        .padding(.bottom, MontraSpacing.xs)
    }

    // MARK: Subviews

    private var leadingButton: some View {
        Button(action: onLeading) {
            Text(leadingTitle)
                .font(MontraFont.body)
                .foregroundColor(MontraColor.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(MontraPressableButtonStyle())
    }

    @ViewBuilder
    private var trailingControl: some View {
        if trailingTitle.isEmpty {
            Color.clear
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
        } else {
            Button(action: onTrailing) {
                Text(trailingTitle)
                    .font(MontraFont.body)
                    .foregroundColor(trailingEnabled ? MontraColor.accent : MontraColor.tertiaryLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(MontraPressableButtonStyle())
            .disabled(!trailingEnabled)
        }
    }

    private var titleText: some View {
        Text(title)
            .font(MontraFont.headline)
            .foregroundColor(MontraColor.label)
    }
}

// MARK: - Previews

#Preview("Sheet Header") {
    MontraPreviewContainer(background: MontraColor.surface) {
        MontraSheetHeader(title: "New Transaction", onLeading: {}, onTrailing: {})
        Divider().overlay(MontraColor.separator)
        MontraSheetHeader(title: "Filter", trailingTitle: "Apply", trailingEnabled: false, onLeading: {}, onTrailing: {})
        Divider().overlay(MontraColor.separator)
        MontraSheetHeader(title: "Currency", onLeading: {})
    }
}

#Preview("Sheet Header — Accessibility Large") {
    MontraPreviewContainer(background: MontraColor.surface) {
        MontraSheetHeader(title: "New Transaction", onLeading: {}, onTrailing: {})
        Divider().overlay(MontraColor.separator)
        MontraSheetHeader(title: "Filter", trailingTitle: "Apply", trailingEnabled: false, onLeading: {}, onTrailing: {})
        Divider().overlay(MontraColor.separator)
        MontraSheetHeader(title: "Currency", onLeading: {})
    }
    .dynamicTypeSize(.accessibility2)
}

#Preview("Sheet Header — Accessibility XXXL") {
    MontraPreviewContainer(background: MontraColor.surface) {
        MontraSheetHeader(title: "New Transaction", onLeading: {}, onTrailing: {})
    }
    .dynamicTypeSize(.accessibility5)
}
