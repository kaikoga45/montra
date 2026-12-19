import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - TxTransactionRow

/// One transaction row: 36pt colored category avatar at leading 14, title, `Profile · Category`
/// subtitle, optional truncated description (up to two lines) and a trailing signed amount.
/// Two-line rows are 68pt tall; description rows grow to fit. The amount is always Label color;
/// the sign carries the direction.
struct TxTransactionRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let transaction: MontraDomain.Transaction
    let category: MontraDomain.Category?
    let sourceProfile: Profile?
    let destinationProfile: Profile?
    let categories: [MontraDomain.Category]
    let currency: Currency

    private var showsDetails: Bool {
        TxFormat.showsDetails(transaction)
    }

    private var formattedAmount: String {
        TxFormat.signedAmount(for: transaction, currency: currency)
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                standardLayout
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(minHeight: 68, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// Default-size layout matching metadata (68pt two-line rows, growing for descriptions).
    private var standardLayout: some View {
        HStack(alignment: showsDetails ? .top : .center, spacing: MontraSpacing.sm) {
            ProfileAvatar(initial: avatarInitial, tone: avatarTone, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(displayTitle)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)

                Text(subtitle)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .lineLimit(1)

                if showsDetails {
                    Text(TxFormat.trimmed(transaction.details))
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: MontraSpacing.sm)

            amountText(asLabel: false)
        }
    }

    /// Accessibility text sizes: labels wrap freely and the amount moves to its own full-width
    /// trailing line so nothing truncates or collides; the row grows with its content.
    private var accessibilityLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: MontraSpacing.sm) {
                ProfileAvatar(initial: avatarInitial, tone: avatarTone, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(displayTitle)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(subtitle)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)

                    if showsDetails {
                        Text(TxFormat.trimmed(transaction.details))
                            .font(MontraFont.footnote)
                            .foregroundColor(MontraColor.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 0)
            }

            amountText(asLabel: true)
        }
    }

    private func amountText(asLabel: Bool) -> some View {
        Text(formattedAmount)
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
            .lineLimit(1)
            .minimumScaleFactor(asLabel ? 0.55 : 0.7)
            .layoutPriority(asLabel ? 0 : 1)
            .frame(maxWidth: asLabel ? .infinity : nil, alignment: asLabel ? .trailing : .leading)
    }

    // MARK: - Presentation

    private var displayTitle: String {
        let title = TxFormat.trimmed(transaction.title)
        if !title.isEmpty { return title }
        if let category { return category.name }
        return transaction.kind.displayName
    }

    private var subtitle: String {
        switch transaction.kind {
        case .transfer:
            let from = sourceProfile?.name ?? "Unknown Profile"
            let to = destinationProfile?.name ?? "Unknown Profile"
            return "\(from) → \(to)"
        case .income, .expense:
            let profileName = sourceProfile?.name ?? "Unknown Profile"
            let categoryName = category?.name ?? "Uncategorized"
            return "\(profileName) · \(categoryName)"
        }
    }

    private var avatarInitial: String {
        switch transaction.kind {
        case .transfer:
            return displayTitle
        case .income, .expense:
            return category?.name ?? displayTitle
        }
    }

    private var avatarTone: PaletteTone {
        switch transaction.kind {
        case .transfer:
            return sourceProfile?.colorTone ?? .blue
        case .income, .expense:
            guard let category else { return .blue }
            return CategoryPalette.tone(for: category, in: categories)
        }
    }
}
