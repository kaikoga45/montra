import SwiftUI

// MARK: - MontraPrimaryButton

/// Full-width filled accent button with a 50pt height and disabled fill styling.
public struct MontraPrimaryButton: View {
    private let title: String
    private let isEnabled: Bool
    private let action: () -> Void

    public init(title: String, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(MontraFont.body)
                .foregroundColor(isEnabled ? MontraColor.onAccent : MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, MontraSpacing.md)
                .padding(.vertical, MontraSpacing.sm)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                        .fill(isEnabled ? MontraColor.accent : MontraColor.fill)
                )
                .contentShape(RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous))
        }
        .buttonStyle(MontraPressableButtonStyle())
        .fixedSize(horizontal: false, vertical: true)
        .disabled(!isEnabled)
    }
}

// MARK: - Previews

#Preview("Primary Button") {
    MontraPreviewContainer {
        MontraPrimaryButton(title: "+ New Profile") {}
        MontraPrimaryButton(title: "Save", isEnabled: false) {}
        MontraPrimaryButton(title: "Back Up Now") {}
    }
}

#Preview("Primary Button — Accessibility Large") {
    MontraPreviewContainer {
        MontraPrimaryButton(title: "+ New Profile") {}
        MontraPrimaryButton(title: "Save", isEnabled: false) {}
        MontraPrimaryButton(title: "Back Up Now") {}
    }
    .dynamicTypeSize(.accessibility2)
}
