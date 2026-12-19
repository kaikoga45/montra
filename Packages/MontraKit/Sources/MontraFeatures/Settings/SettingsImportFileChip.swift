import SwiftUI
import MontraDesignSystem

// MARK: - SettingsImportFileChip

/// File summary chip shown at the top of the import loading state [42]: 67pt white card with a
/// plain accent document glyph, filename and row-count subtitle.
struct SettingsImportFileChip: View {
    let fileName: String
    let rowsText: String

    init(fileName: String, rowsFound: Int) {
        self.fileName = fileName
        self.rowsText = SettingsFormatting.rowsFoundLabel(rowsFound)
    }

    init(fileName: String, rowsText: String) {
        self.fileName = fileName
        self.rowsText = rowsText
    }

    var body: some View {
        MontraCard(padding: SettingsSheetMetrics.rowHorizontalPadding) {
            HStack(spacing: MontraSpacing.sm) {
                Image(systemName: "doc.text")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundColor(MontraColor.accent)
                    .frame(width: 22, height: 22)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(fileName)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(rowsText)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
