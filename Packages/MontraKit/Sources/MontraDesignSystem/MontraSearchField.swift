import SwiftUI

// MARK: - MontraSearchField

/// Rounded search field with a leading magnifier, focus accent border and clear button when text is present.
/// At accessibility Dynamic Type sizes the field grows vertically and its glyphs scale with the text.
public struct MontraSearchField: View {
    @Binding private var text: String
    private let placeholder: String
    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(text: Binding<String>, placeholder: String) {
        self._text = text
        self.placeholder = placeholder
    }

    public var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                standardLayout
            }
        }
        .background(
            RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                .fill(MontraColor.fill)
        )
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                    .strokeBorder(MontraColor.accent, lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous))
    }

    // MARK: Layouts

    /// Default 36pt metadata layout.
    private var standardLayout: some View {
        HStack(spacing: MontraSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16))
                .frame(width: 16, height: 16)
                .foregroundColor(MontraColor.secondaryLabel)
                .accessibilityHidden(true)

            textField

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(MontraColor.onAccent, MontraColor.secondaryLabel)
                        .font(.system(size: 22))
                        // Centers the 22pt clear glyph 8pt from the trailing field edge; 44pt tall for the tap target.
                        .frame(width: 22 + MontraSpacing.sm * 2, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MontraPressableButtonStyle())
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, MontraSpacing.sm)
        .padding(.trailing, text.isEmpty ? MontraSpacing.sm : 0)
        .frame(height: 36)
    }

    /// Accessibility layout: the field grows with the scaled text and symbols; controls keep a 44pt target.
    private var accessibilityLayout: some View {
        HStack(spacing: MontraSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(MontraFont.body)
                .foregroundColor(MontraColor.secondaryLabel)
                .accessibilityHidden(true)

            textField

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(MontraColor.onAccent, MontraColor.secondaryLabel)
                        .font(MontraFont.body)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MontraPressableButtonStyle())
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, MontraSpacing.sm)
        .padding(.vertical, MontraSpacing.xs)
        .frame(minHeight: 44)
    }

    // MARK: Field

    private var textField: some View {
        TextField(
            "",
            text: $text,
            prompt: Text(placeholder).foregroundColor(MontraColor.secondaryLabel)
        )
        .font(MontraFont.body)
        .foregroundColor(MontraColor.label)
        .tint(MontraColor.accent)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .submitLabel(.search)
        .focused($isFocused)
        .accessibilityLabel(Text(placeholder))
    }
}

// MARK: - Previews

private struct MontraSearchFieldPreview: View {
    @State private var emptyQuery = ""
    @State private var query = "Coffee"

    var body: some View {
        MontraPreviewContainer {
            MontraSearchField(text: $emptyQuery, placeholder: "Search transactions")
            MontraSearchField(text: $query, placeholder: "Search profiles")
        }
    }
}

#Preview("Search Field") {
    MontraSearchFieldPreview()
}

#Preview("Search Field — Accessibility Large") {
    MontraSearchFieldPreview()
        .dynamicTypeSize(.accessibility2)
}
