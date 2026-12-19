import SwiftUI

// MARK: - MontraSectionLabel

/// Small uppercase secondary caption for section headers above grouped cards.
public struct MontraSectionLabel: View {
    private let text: String

    public init(text: String) {
        self.text = text
    }

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Previews

#Preview("Section Label") {
    MontraPreviewContainer {
        MontraSectionLabel(text: "General")
        MontraCard {
            Text("Currency")
                .font(MontraFont.body)
                .foregroundColor(MontraColor.label)
        }
    }
}
