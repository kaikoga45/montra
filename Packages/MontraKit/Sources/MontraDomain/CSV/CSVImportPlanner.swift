import Foundation

/// Plans and applies imports of Montra CSV files.
///
/// Planning never mutates data. Each data row is validated independently; row problems are
/// collected as `CSVImportIssue`s with a 1-based data-row number. Only a missing/incorrect header
/// throws `CSVImportError.invalidFormat`.
///
/// Transfer rows (`type = transfer`) are exported as two signed legs (source negative, destination
/// positive). The planner pairs matching opposite legs (same day, amount and description on two
/// different profiles) back into a single transfer transaction. Unpaired legs are reported as
/// issues.
public enum CSVImportPlanner {

    /// Builds an import plan from CSV text. `targetProfileID` is used as the fallback profile for
    /// rows with a missing or unknown profile name.
    public static func plan(
        csvText: String,
        fileName: String,
        data: AppData,
        targetProfileID: UUID?,
        skipDuplicates: Bool
    ) throws -> CSVImportPlan {
        let expectedColumns = CSVFormatting.columns

        // Strip a UTF-8 BOM if present, then parse RFC 4180 records.
        var text = csvText
        if text.hasPrefix("\u{FEFF}") {
            text.removeFirst()
        }
        let records = CSVParser.parse(text)
        let headerIndex = records.firstIndex { !isBlankRecord($0) }
        guard let headerIndex else {
            throw CSVImportError.invalidFormat(expected: expectedColumns)
        }

        let header = records[headerIndex].map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        var columnIndex: [String: Int] = [:]
        for (index, name) in header.enumerated() where columnIndex[name] == nil {
            columnIndex[name] = index
        }
        for column in expectedColumns where columnIndex[column] == nil {
            throw CSVImportError.invalidFormat(expected: expectedColumns)
        }

        let dataRows = records[(headerIndex + 1)...].filter { !isBlankRecord($0) }
        let formatter = CSVFormatting.dateFormatter()
        let now = Date()

        let targetProfile = targetProfileID.flatMap { id in data.profiles.first(where: { $0.id == id }) }

        func field(_ name: String, in fields: [String]) -> String {
            guard let index = columnIndex[name], index < fields.count else { return "" }
            return fields[index]
        }

        func resolveProfile(named rawName: String) -> Profile? {
            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                if let exact = data.profiles.first(where: {
                    $0.name.trimmingCharacters(in: .whitespacesAndNewlines) == name
                }) {
                    return exact
                }
                if let insensitive = data.profiles.first(where: { SearchText.equals($0.name, name) }) {
                    return insensitive
                }
            }
            return targetProfile
        }

        func uncategorizedCategory(for kind: CategoryKind) -> Category? {
            if let systemNamed = data.categories.first(where: {
                $0.kind == kind && $0.isSystem && SearchText.equals($0.name, CSVFormatting.uncategorizedName)
            }) {
                return systemNamed
            }
            if let named = data.categories.first(where: {
                $0.kind == kind && SearchText.equals($0.name, CSVFormatting.uncategorizedName)
            }) {
                return named
            }
            return data.categories.first(where: { $0.kind == kind && $0.isSystem })
        }

        func resolveCategory(named rawName: String, kind: CategoryKind) -> Category? {
            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                if let exact = data.categories.first(where: { $0.kind == kind && $0.name == name }) {
                    return exact
                }
                if let insensitive = data.categories.first(where: {
                    $0.kind == kind && SearchText.equals($0.name, name)
                }) {
                    return insensitive
                }
            }
            return uncategorizedCategory(for: kind)
        }

        struct TransferLeg {
            let rowIndex: Int
            let rowNumber: Int
            let date: Date
            let description: String
            let profileID: UUID
            let amount: Decimal
        }

        var issues: [CSVImportIssue] = []
        var validRowFlags = [Bool](repeating: false, count: dataRows.count)
        var transactionSlots = [Transaction?](repeating: nil, count: dataRows.count)
        var transferLegs: [TransferLeg] = []

        for (offset, fields) in dataRows.enumerated() {
            let rowNumber = offset + 1

            func fail(_ reason: String) {
                issues.append(CSVImportIssue(rowNumber: rowNumber, reason: reason))
            }

            // Date
            let rawDate = field("date", in: fields).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawDate.isEmpty else {
                fail("Missing date. Use YYYY-MM-DD.")
                continue
            }
            guard let date = CSVFormatting.date(from: rawDate, formatter: formatter) else {
                fail("Invalid date \"\(rawDate)\". Use YYYY-MM-DD.")
                continue
            }

            // Type
            let rawType = field("type", in: fields).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !rawType.isEmpty else {
                fail("Missing type. Use income, expense, or transfer.")
                continue
            }
            guard let kind = TransactionKind(rawValue: rawType) else {
                fail("Unknown type \"\(rawType)\". Use income, expense, or transfer.")
                continue
            }

            // Amount
            let rawAmount = field("amount", in: fields).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawAmount.isEmpty else {
                fail("Missing amount.")
                continue
            }
            guard let parsedAmount = CSVFormatting.parseAmount(rawAmount) else {
                fail("Invalid amount \"\(rawAmount)\".")
                continue
            }
            guard parsedAmount != 0 else {
                fail("Amount must be greater than zero.")
                continue
            }

            // Profile
            let rawProfile = field("profile", in: fields)
            guard let profile = resolveProfile(named: rawProfile) else {
                let trimmedName = rawProfile.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmedName.isEmpty {
                    fail("Profile is missing.")
                } else {
                    fail("Unknown profile \"\(trimmedName)\".")
                }
                continue
            }

            let description = field("description", in: fields).trimmingCharacters(in: .whitespacesAndNewlines)

            switch kind {
            case .income, .expense:
                let categoryKind: CategoryKind = (kind == .income) ? .income : .expense
                let category = resolveCategory(named: field("category", in: fields), kind: categoryKind)
                let magnitude = parsedAmount < 0 ? -parsedAmount : parsedAmount
                transactionSlots[offset] = Transaction(
                    id: UUID(),
                    kind: kind,
                    amount: magnitude,
                    date: date,
                    title: category?.name ?? CSVFormatting.uncategorizedName,
                    details: description,
                    categoryID: category?.id,
                    profileID: profile.id,
                    transferToProfileID: nil,
                    createdAt: now
                )
                validRowFlags[offset] = true

            case .transfer:
                transferLegs.append(
                    TransferLeg(
                        rowIndex: offset,
                        rowNumber: rowNumber,
                        date: date,
                        description: description,
                        profileID: profile.id,
                        amount: parsedAmount
                    )
                )
            }
        }

        // Pair transfer legs: negative leg = source, positive leg = destination.
        var destinationUsed = [Bool](repeating: false, count: transferLegs.count)
        let negativeIndices = transferLegs.indices.filter { transferLegs[$0].amount < 0 }
        let positiveIndices = transferLegs.indices.filter { transferLegs[$0].amount > 0 }

        for negativeIndex in negativeIndices {
            let source = transferLegs[negativeIndex]
            let magnitude = -source.amount
            let sourceDescription = CSVFormatting.normalizedDescription(source.description)
            var matchedIndex: Int?

            for positiveIndex in positiveIndices where !destinationUsed[positiveIndex] {
                let destination = transferLegs[positiveIndex]
                guard destination.amount == magnitude else { continue }
                guard destination.date == source.date else { continue }
                guard destination.profileID != source.profileID else { continue }
                let destinationDescription = CSVFormatting.normalizedDescription(destination.description)
                guard destinationDescription == sourceDescription else { continue }
                matchedIndex = positiveIndex
                break
            }

            if let matchedIndex {
                destinationUsed[matchedIndex] = true
                let destination = transferLegs[matchedIndex]
                let details = sourceDescription == CSVFormatting.transferTitle ? "" : source.description
                let transaction = Transaction(
                    id: UUID(),
                    kind: .transfer,
                    amount: magnitude,
                    date: source.date,
                    title: CSVFormatting.transferTitle,
                    details: details,
                    categoryID: nil,
                    profileID: source.profileID,
                    transferToProfileID: destination.profileID,
                    createdAt: now
                )
                let slot = min(source.rowIndex, destination.rowIndex)
                transactionSlots[slot] = transaction
                validRowFlags[source.rowIndex] = true
                validRowFlags[destination.rowIndex] = true
            } else {
                issues.append(
                    CSVImportIssue(
                        rowNumber: source.rowNumber,
                        reason: "Transfer row has no matching destination row in this file."
                    )
                )
            }
        }

        for positiveIndex in positiveIndices where !destinationUsed[positiveIndex] {
            let leg = transferLegs[positiveIndex]
            issues.append(
                CSVImportIssue(
                    rowNumber: leg.rowNumber,
                    reason: "Transfer row has no matching source row in this file."
                )
            )
        }

        issues.sort { $0.rowNumber < $1.rowNumber }
        let newTransactions = transactionSlots.compactMap { $0 }
        let validCount = validRowFlags.filter { $0 }.count
        let duplicateCount = newTransactions.filter { isDuplicate($0, in: data) }.count
        let importCount = skipDuplicates ? newTransactions.count - duplicateCount : newTransactions.count

        return CSVImportPlan(
            fileName: fileName,
            rowsFound: dataRows.count,
            validCount: validCount,
            duplicateCount: duplicateCount,
            issues: issues,
            targetProfileID: targetProfile?.id,
            newTransactions: newTransactions,
            importCount: importCount
        )
    }

    /// Returns the transactions from `plan` that should be appended to `data`.
    /// When `skipDuplicates` is true, transactions that already exist in `data` are filtered out.
    public static func apply(_ plan: CSVImportPlan, skipDuplicates: Bool, to data: AppData) -> [Transaction] {
        guard skipDuplicates else { return plan.newTransactions }
        return plan.newTransactions.filter { !isDuplicate($0, in: data) }
    }

    // MARK: - Duplicate detection

    /// Duplicate rule: same calendar day, same amount magnitude, same description, same kind and
    /// same profile (both source and destination profiles for transfers).
    static func isDuplicate(_ transaction: Transaction, in data: AppData) -> Bool {
        let calendar = CSVFormatting.dayCalendar
        let day = calendar.startOfDay(for: transaction.date)
        let description = CSVFormatting.normalizedDescription(CSVFormatting.exportDescription(for: transaction))
        let amount = transaction.amount < 0 ? -transaction.amount : transaction.amount

        for existing in data.transactions {
            guard existing.kind == transaction.kind else { continue }
            guard existing.profileID == transaction.profileID else { continue }
            if transaction.kind == .transfer {
                guard existing.transferToProfileID == transaction.transferToProfileID else { continue }
            }
            let existingAmount = existing.amount < 0 ? -existing.amount : existing.amount
            guard existingAmount == amount else { continue }
            guard calendar.startOfDay(for: existing.date) == day else { continue }
            let existingDescription = CSVFormatting.normalizedDescription(CSVFormatting.exportDescription(for: existing))
            if existingDescription == description { return true }
        }
        return false
    }

    // MARK: - Private

    private static func isBlankRecord(_ record: [String]) -> Bool {
        record.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}
