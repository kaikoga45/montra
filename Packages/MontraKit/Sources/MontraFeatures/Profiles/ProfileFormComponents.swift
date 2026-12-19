import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - ProfileFormMetrics

/// Measured geometry for the pushed profile forms (screens 05, 24, 25): grouped rows use 14pt
/// horizontal padding and are 49pt tall at the default Dynamic Type size.
private enum ProfileFormMetrics {
    static let rowHorizontalPadding: CGFloat = 14
    static let rowMinHeight: CGFloat = 49
}

// MARK: - ProfileAvatarPreview

/// Centered 36pt avatar preview at the top of the profile create and edit forms. The initial
/// follows the typed name (first letter uppercased, `?` when empty).
struct ProfileAvatarPreview: View {
    let name: String
    let tone: PaletteTone

    var body: some View {
        ProfileAvatar(initial: name, tone: tone, size: 36)
            .frame(width: 36, height: 36)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

// MARK: - ProfileNameRow

/// Editable name row for a grouped surface form card. Keeps the 49pt inline label/value layout at
/// standard sizes and stacks label above field at accessibility Dynamic Type sizes.
struct ProfileNameRow: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let isFocused: Bool
    var focusedField: FocusState<ProfileFormField?>.Binding
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                    labelText
                    textField
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, ProfileFormMetrics.rowHorizontalPadding)
                .padding(.vertical, MontraSpacing.sm)
                .frame(minHeight: ProfileFormMetrics.rowMinHeight, alignment: .leading)
            } else {
                HStack(spacing: MontraSpacing.sm) {
                    labelText
                        .lineLimit(1)
                        .layoutPriority(1)

                    textField
                        .multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, ProfileFormMetrics.rowHorizontalPadding)
                .frame(minHeight: ProfileFormMetrics.rowMinHeight)
            }
        }
    }

    private var labelText: some View {
        Text(title)
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
    }

    private var textField: some View {
        TextField(
            "",
            text: $text,
            prompt: Text(placeholder).foregroundColor(MontraColor.secondaryLabel)
        )
        .font(MontraFont.body)
        .foregroundColor(isFocused ? MontraColor.label : MontraColor.secondaryLabel)
        .tint(MontraColor.accent)
        .textInputAutocapitalization(.words)
        .autocorrectionDisabled()
        .submitLabel(.next)
        .focused(focusedField, equals: .name)
        .onSubmit {
            focusedField.wrappedValue = .opening
        }
        .accessibilityLabel(Text(title))
    }
}

// MARK: - ProfileOpeningBalanceRow

/// Numeric opening balance row for a grouped surface form card. Typing is live-formatted with the
/// currency symbol via `CurrencyInputFormatter`; empty text shows the formatted zero placeholder.
/// Stacks label above field at accessibility Dynamic Type sizes so long values never truncate.
struct ProfileOpeningBalanceRow: View {
    let currency: Currency
    @Binding var text: String
    let isFocused: Bool
    var focusedField: FocusState<ProfileFormField?>.Binding
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                    labelText
                    textField
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, ProfileFormMetrics.rowHorizontalPadding)
                .padding(.vertical, MontraSpacing.sm)
                .frame(minHeight: ProfileFormMetrics.rowMinHeight, alignment: .leading)
            } else {
                HStack(spacing: MontraSpacing.sm) {
                    labelText
                        .lineLimit(1)
                        .layoutPriority(1)

                    textField
                        .multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, ProfileFormMetrics.rowHorizontalPadding)
                .frame(minHeight: ProfileFormMetrics.rowMinHeight)
            }
        }
    }

    private var labelText: some View {
        Text("Opening balance")
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
    }

    private var textField: some View {
        TextField(
            "",
            text: $text,
            prompt: Text(CurrencyFormatter.format(0, currency: currency))
                .foregroundColor(MontraColor.secondaryLabel)
        )
        .font(MontraFont.body)
        .foregroundColor(isFocused ? MontraColor.label : MontraColor.secondaryLabel)
        .tint(MontraColor.accent)
        .keyboardType(.decimalPad)
        .focused(focusedField, equals: .opening)
        .accessibilityLabel(Text("Opening balance"))
    }
}

// MARK: - ProfileReadOnlyRow

/// Read-only label/value row (Created) with the same 14pt inset and 49pt minimum height as the
/// editable rows; stacks label above the value at accessibility Dynamic Type sizes.
struct ProfileReadOnlyRow: View {
    let title: String
    let value: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                    labelText
                    valueText
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, ProfileFormMetrics.rowHorizontalPadding)
                .padding(.vertical, MontraSpacing.sm)
                .frame(minHeight: ProfileFormMetrics.rowMinHeight, alignment: .leading)
            } else {
                HStack(spacing: MontraSpacing.sm) {
                    labelText
                        .lineLimit(1)

                    Spacer(minLength: MontraSpacing.sm)

                    valueText
                        .lineLimit(1)
                        .layoutPriority(1)
                }
                .padding(.horizontal, ProfileFormMetrics.rowHorizontalPadding)
                .frame(minHeight: ProfileFormMetrics.rowMinHeight)
            }
        }
    }

    private var labelText: some View {
        Text(title)
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
    }

    private var valueText: some View {
        Text(value)
            .font(MontraFont.body)
            .foregroundColor(MontraColor.secondaryLabel)
    }
}

// MARK: - ProfileInlineErrorRow

/// Inline red validation message shown beneath the form card: red cross glyph plus footnote copy.
struct ProfileInlineErrorRow: View {
    let message: String

    var body: some View {
        // Design 25: 14×14 glyph frame + 4pt gap + 13pt red footnote, 16pt row height at default size.
        HStack(alignment: .top, spacing: MontraSpacing.xs) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(MontraColor.red)
                .frame(width: 14, height: 14)
                .padding(.top, 1)
                .accessibilityHidden(true)

            Text(message)
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.red)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - ProfileFormDivider

/// Full-bleed 1pt row separator between grouped form rows (design Separator 361×1, #E5E5EA).
struct ProfileFormDivider: View {
    var body: some View {
        Rectangle()
            .fill(MontraColor.separator)
            .frame(height: 1)
    }
}
