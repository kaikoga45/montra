import MontraDesignSystem
import SwiftUI

// MARK: - OnboardingBackupMock

/// Miniature CSV and iCloud backup illustration shown on the final onboarding page.
struct OnboardingBackupMock: View {
    var body: some View {
        VStack(spacing: MontraSpacing.md) {
            ZStack {
                Circle()
                    .fill(MontraColor.accent)
                Image(systemName: "cloud")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundColor(MontraColor.onAccent)
            }
            .frame(width: 72, height: 72)
            .accessibilityHidden(true)

            row(
                symbol: "doc.text",
                symbolSize: 17,
                title: "Export & Import CSV",
                subtitle: "Spreadsheet-friendly CSV files"
            )

            row(
                symbol: "icloud.and.arrow.up",
                symbolSize: 14,
                title: "iCloud Drive Backup",
                subtitle: "Profiles, transactions and history"
            )
        }
        .padding(MontraSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func row(symbol: String, symbolSize: CGFloat, title: String, subtitle: String) -> some View {
        HStack(spacing: MontraSpacing.sm) {
            Image(systemName: symbol)
                .font(.system(size: symbolSize, weight: .regular))
                .foregroundColor(MontraColor.accent)
                .frame(width: 36, height: 36)
                .background(Circle().fill(MontraColor.fill))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .frame(height: 63)
        .background(
            RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                .fill(MontraColor.surface)
        )
    }
}
