import Foundation

/// Exports `AppData` in the Montra CSV format v1:
/// `date,description,category,profile,type,amount`
///
/// - Dates are ISO-8601 calendar dates (`yyyy-MM-dd`).
/// - `type` is `income`, `expense` or `transfer`.
/// - Amounts are signed: income positive, expense negative, transfers exported as two legs
///   (source leg negative, destination leg positive) so each profile's rows sum to its balance.
/// - `description` is the transaction details, or its title when details are empty.
/// - Each transfer is written as a source leg and a destination leg. With `profileIDs == nil`
///   both legs are always written; with a profile filter only legs belonging to selected profiles
///   are written.
public enum CSVCodec {

    /// Expected header columns, in export order.
    public static let columns: [String] = CSVFormatting.columns

    /// Export app data. `profileIDs == nil` exports all profiles; otherwise only transactions
    /// (and transfer legs) belonging to the selected profiles are included.
    public static func export(_ data: AppData, profileIDs: Set<UUID>? = nil) -> CSVExportResult {
        let formatter = CSVFormatting.dateFormatter()
        var profileNames: [UUID: String] = [:]
        for profile in data.profiles where profileNames[profile.id] == nil {
            profileNames[profile.id] = profile.name
        }
        var categoryNames: [UUID: String] = [:]
        for category in data.categories where categoryNames[category.id] == nil {
            categoryNames[category.id] = category.name
        }

        let sortedTransactions = data.transactions.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date < rhs.date }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }

        var lines: [String] = [columns.joined(separator: ",")]
        var rowCount = 0

        func appendRow(date: Date, description: String, category: String, profile: String, type: String, amount: String) {
            let fields = [
                CSVFormatting.dateString(from: date, formatter: formatter),
                description,
                category,
                profile,
                type,
                amount,
            ]
            lines.append(fields.map(CSVFormatting.escape).joined(separator: ","))
            rowCount += 1
        }

        for transaction in sortedTransactions {
            let description = CSVFormatting.exportDescription(for: transaction)
            let magnitudeString = CSVFormatting.plainAmountString(transaction.amount < 0 ? -transaction.amount : transaction.amount)

            switch transaction.kind {
            case .income, .expense:
                if let profileIDs, !profileIDs.contains(transaction.profileID) { continue }
                let profileName = profileNames[transaction.profileID] ?? ""
                let categoryName = transaction.categoryID.flatMap { categoryNames[$0] } ?? CSVFormatting.uncategorizedName
                let amount: String
                if transaction.kind == .expense && magnitudeString != "0" {
                    amount = "-" + magnitudeString
                } else {
                    amount = magnitudeString
                }
                appendRow(
                    date: transaction.date,
                    description: description,
                    category: categoryName,
                    profile: profileName,
                    type: transaction.kind.rawValue,
                    amount: amount
                )

            case .transfer:
                let sourceLegIncluded = profileIDs == nil || profileIDs?.contains(transaction.profileID) == true
                if sourceLegIncluded {
                    let profileName = profileNames[transaction.profileID] ?? ""
                    let amount = magnitudeString == "0" ? "0" : "-" + magnitudeString
                    appendRow(
                        date: transaction.date,
                        description: description,
                        category: "",
                        profile: profileName,
                        type: TransactionKind.transfer.rawValue,
                        amount: amount
                    )
                }
                if let destinationID = transaction.transferToProfileID {
                    let destinationIncluded = profileIDs == nil || profileIDs?.contains(destinationID) == true
                    if destinationIncluded {
                        let profileName = profileNames[destinationID] ?? ""
                        appendRow(
                            date: transaction.date,
                            description: description,
                            category: "",
                            profile: profileName,
                            type: TransactionKind.transfer.rawValue,
                            amount: magnitudeString
                        )
                    }
                }
            }
        }

        let csv = lines.joined(separator: "\r\n") + "\r\n"
        return CSVExportResult(
            csv: csv,
            rowCount: rowCount,
            fileDisplayName: displayName(for: profileIDs, profiles: data.profiles, date: Date(), formatter: formatter)
        )
    }

    // MARK: - Private

    private static func displayName(
        for profileIDs: Set<UUID>?,
        profiles: [Profile],
        date: Date,
        formatter: DateFormatter
    ) -> String {
        let datePart = CSVFormatting.dateString(from: date, formatter: formatter)
        if let profileIDs, profileIDs.count == 1, let id = profileIDs.first,
           let profile = profiles.first(where: { $0.id == id }) {
            let slug = CSVFormatting.slug(profile.name)
            if !slug.isEmpty {
                return "montra-\(slug)-\(datePart).csv"
            }
        }
        return "montra-export-\(datePart).csv"
    }
}
