import XCTest
@testable import MontraDomain

final class CSVTests: XCTestCase {
    private var categories: [MontraDomain.Category]!
    private var personal: Profile!
    private var family: Profile!
    private var salary: MontraDomain.Category!
    private var food: MontraDomain.Category!
    private var income: Transaction!
    private var expense: Transaction!
    private var transfer: Transaction!
    private var data: AppData!
    private var emptyData: AppData!

    private let expenseDetails = "Lunch, with \"friends\"\nSecond line"

    override func setUp() {
        super.setUp()
        categories = SeedData.defaultCategories
        salary = TestSupport.category(named: "Salary", kind: .income, in: categories)
        food = TestSupport.category(named: "Food", kind: .expense, in: categories)
        personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 25_000_000)
        family = Profile(name: "Family", colorTone: .orange, openingBalance: 8_000_000)
        let calendar = TestSupport.localCalendar

        let incomeDate = TestSupport.date(2026, 12, 17, 12, 0, calendar: calendar)
        let expenseDate = TestSupport.date(2026, 12, 16, 12, 0, calendar: calendar)
        let transferDate = TestSupport.date(2026, 12, 12, 12, 0, calendar: calendar)

        income = Transaction(
            kind: .income,
            amount: 6_800_000,
            date: incomeDate,
            title: "Salary",
            details: "Monthly salary",
            categoryID: salary.id,
            profileID: personal.id,
            createdAt: incomeDate
        )
        expense = Transaction(
            kind: .expense,
            amount: 420_000,
            date: expenseDate,
            title: "Food",
            details: expenseDetails,
            categoryID: food.id,
            profileID: personal.id,
            createdAt: expenseDate
        )
        transfer = Transaction(
            kind: .transfer,
            amount: 500_000,
            date: transferDate,
            title: "Transfer",
            details: "Monthly support",
            categoryID: nil,
            profileID: personal.id,
            transferToProfileID: family.id,
            createdAt: transferDate
        )
        data = AppData(
            profiles: [personal, family],
            categories: categories,
            transactions: [income, expense, transfer],
            settings: AppSettings()
        )
        emptyData = AppData(
            profiles: [personal, family],
            categories: categories,
            transactions: [],
            settings: AppSettings()
        )
    }

    // MARK: - Export

    func testExportAllWritesHeaderSignedRowsAndTransferLegs() {
        let result = CSVCodec.export(data)
        XCTAssertEqual(result.rowCount, 4)
        XCTAssertTrue(result.csv.hasPrefix("date,description,category,profile,type,amount\r\n"))
        XCTAssertEqual(CSVCodec.columns, ["date", "description", "category", "profile", "type", "amount"])

        let records = CSVParser.parse(result.csv)
        XCTAssertEqual(records.count, 5)
        XCTAssertEqual(records[0], ["date", "description", "category", "profile", "type", "amount"])

        // Sorted by date: transfer (Dec 12) legs first, then expense (Dec 16), income (Dec 17).
        XCTAssertEqual(records[1], ["2026-12-12", "Monthly support", "", "Personal", "transfer", "-500000"])
        XCTAssertEqual(records[2], ["2026-12-12", "Monthly support", "", "Family", "transfer", "500000"])
        XCTAssertEqual(records[3], ["2026-12-16", expenseDetails, "Food", "Personal", "expense", "-420000"])
        XCTAssertEqual(records[4], ["2026-12-17", "Monthly salary", "Salary", "Personal", "income", "6800000"])

        XCTAssertTrue(result.fileDisplayName.hasPrefix("montra-export-"))
        XCTAssertTrue(result.fileDisplayName.hasSuffix(".csv"))
    }

    func testExportFiltersProfilesAndTransferLegs() {
        let personalOnly = CSVCodec.export(data, profileIDs: [personal.id])
        XCTAssertEqual(personalOnly.rowCount, 3)
        let personalRecords = CSVParser.parse(personalOnly.csv)
        XCTAssertEqual(personalRecords.count, 4)
        XCTAssertTrue(personalRecords.dropFirst().allSatisfy { $0[3] == "Personal" })
        XCTAssertEqual(personalRecords[1][4], "transfer")
        XCTAssertEqual(personalRecords[1][5], "-500000")
        XCTAssertTrue(personalOnly.fileDisplayName.hasPrefix("montra-personal-"))
        XCTAssertTrue(personalOnly.fileDisplayName.hasSuffix(".csv"))

        let familyOnly = CSVCodec.export(data, profileIDs: [family.id])
        XCTAssertEqual(familyOnly.rowCount, 1)
        let familyRecords = CSVParser.parse(familyOnly.csv)
        XCTAssertEqual(familyRecords[1], ["2026-12-12", "Monthly support", "", "Family", "transfer", "500000"])
        XCTAssertTrue(familyOnly.fileDisplayName.hasPrefix("montra-family-"))

        let both = CSVCodec.export(data, profileIDs: [personal.id, family.id])
        XCTAssertEqual(both.rowCount, 4)
        XCTAssertEqual(both.fileDisplayName, CSVCodec.export(data).fileDisplayName)

        let nobody = CSVCodec.export(data, profileIDs: [])
        XCTAssertEqual(nobody.rowCount, 0)
        XCTAssertEqual(CSVParser.parse(nobody.csv).count, 1)
    }

    func testExportUsesTitleAsDescriptionWhenDetailsAreEmpty() {
        let noDetails = Transaction(
            kind: .expense,
            amount: 15_000,
            date: TestSupport.date(2026, 12, 10, 12, 0, calendar: TestSupport.localCalendar),
            title: "Coffee",
            details: "",
            categoryID: food.id,
            profileID: personal.id
        )
        var copy = data ?? AppData()
        copy.transactions = [noDetails]
        let result = CSVCodec.export(copy)
        let records = CSVParser.parse(result.csv)
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(records[1][1], "Coffee")
        XCTAssertEqual(records[1][2], "Food")
        XCTAssertEqual(records[1][4], "expense")
        XCTAssertEqual(records[1][5], "-15000")
    }

    // MARK: - Round trip

    func testExportImportRoundTripReconstructsTransactionsAndBalances() throws {
        let export = CSVCodec.export(data)
        let plan = try CSVImportPlanner.plan(
            csvText: export.csv,
            fileName: export.fileDisplayName,
            data: emptyData,
            targetProfileID: nil,
            skipDuplicates: true
        )

        XCTAssertEqual(plan.fileName, export.fileDisplayName)
        XCTAssertEqual(plan.rowsFound, 4)
        XCTAssertEqual(plan.validCount, 4)
        XCTAssertEqual(plan.duplicateCount, 0)
        XCTAssertTrue(plan.issues.isEmpty)
        XCTAssertEqual(plan.skippedCount, 0)
        XCTAssertNil(plan.targetProfileID)
        XCTAssertEqual(plan.newTransactions.count, 3)
        XCTAssertEqual(plan.importCount, 3)

        let applied = CSVImportPlanner.apply(plan, skipDuplicates: true, to: emptyData)
        XCTAssertEqual(applied.count, 3)

        var roundTripped = emptyData ?? AppData()
        roundTripped.transactions = applied
        XCTAssertEqual(roundTripped.transactions.count, 3)

        let calendar = TestSupport.localCalendar
        let roundTrippedIncome = try XCTUnwrap(roundTripped.transactions.first(where: { $0.kind == .income }))
        XCTAssertEqual(roundTrippedIncome.amount, 6_800_000)
        XCTAssertEqual(roundTrippedIncome.profileID, personal.id)
        XCTAssertEqual(roundTrippedIncome.categoryID, salary.id)
        XCTAssertEqual(roundTrippedIncome.details, "Monthly salary")
        XCTAssertEqual(roundTrippedIncome.title, "Salary")
        XCTAssertTrue(calendar.isDate(roundTrippedIncome.date, inSameDayAs: TestSupport.date(2026, 12, 17, 12, 0, calendar: calendar)))

        let roundTrippedExpense = try XCTUnwrap(roundTripped.transactions.first(where: { $0.kind == .expense }))
        XCTAssertEqual(roundTrippedExpense.amount, 420_000)
        XCTAssertEqual(roundTrippedExpense.profileID, personal.id)
        XCTAssertEqual(roundTrippedExpense.categoryID, food.id)
        XCTAssertEqual(roundTrippedExpense.details, expenseDetails)
        XCTAssertEqual(roundTrippedExpense.title, "Food")
        XCTAssertTrue(calendar.isDate(roundTrippedExpense.date, inSameDayAs: TestSupport.date(2026, 12, 16, 12, 0, calendar: calendar)))

        let roundTrippedTransfer = try XCTUnwrap(roundTripped.transactions.first(where: { $0.kind == .transfer }))
        XCTAssertEqual(roundTrippedTransfer.amount, 500_000)
        XCTAssertEqual(roundTrippedTransfer.profileID, personal.id)
        XCTAssertEqual(roundTrippedTransfer.transferToProfileID, family.id)
        XCTAssertNil(roundTrippedTransfer.categoryID)
        XCTAssertEqual(roundTrippedTransfer.details, "Monthly support")
        XCTAssertEqual(roundTrippedTransfer.title, "Transfer")
        XCTAssertTrue(calendar.isDate(roundTrippedTransfer.date, inSameDayAs: TestSupport.date(2026, 12, 12, 12, 0, calendar: calendar)))

        // Personal: 25,000,000 + 6,800,000 - 420,000 - 500,000; Family: 8,000,000 + 500,000.
        XCTAssertEqual(BalanceCalculator.balance(for: personal.id, in: roundTripped), 30_880_000)
        XCTAssertEqual(BalanceCalculator.balance(for: family.id, in: roundTripped), 8_500_000)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: roundTripped), 39_380_000)
        // Consolidated wealth is identical before and after the round trip.
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: data), 39_380_000)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: roundTripped), 39_380_000)
    }

    func testReimportingExportedFileDetectsDuplicatesAndRespectsSkipDuplicates() throws {
        let export = CSVCodec.export(data)
        let plan = try CSVImportPlanner.plan(
            csvText: export.csv,
            fileName: "existing.csv",
            data: data,
            targetProfileID: nil,
            skipDuplicates: true
        )
        XCTAssertEqual(plan.rowsFound, 4)
        XCTAssertEqual(plan.validCount, 4)
        XCTAssertEqual(plan.newTransactions.count, 3)
        XCTAssertEqual(plan.duplicateCount, 3)
        XCTAssertEqual(plan.importCount, 0)
        XCTAssertTrue(plan.issues.isEmpty)

        XCTAssertTrue(CSVImportPlanner.apply(plan, skipDuplicates: true, to: data).isEmpty)
        XCTAssertEqual(CSVImportPlanner.apply(plan, skipDuplicates: false, to: data).count, 3)

        let importAll = try CSVImportPlanner.plan(
            csvText: export.csv,
            fileName: "existing.csv",
            data: data,
            targetProfileID: nil,
            skipDuplicates: false
        )
        XCTAssertEqual(importAll.duplicateCount, 3)
        XCTAssertEqual(importAll.newTransactions.count, 3)
        XCTAssertEqual(importAll.importCount, 3)
    }

    // MARK: - Header validation

    func testInvalidHeaderThrowsInvalidFormatWithExpectedColumns() {
        let badCSV = "date,description,amount\n2026-12-17,Lunch,-1000\n"
        XCTAssertThrowsError(try CSVImportPlanner.plan(csvText: badCSV, fileName: "statement.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)) { error in
            XCTAssertEqual(error as? CSVImportError, .invalidFormat(expected: CSVCodec.columns))
            XCTAssertTrue(error.localizedDescription.contains("date, description, category, profile, type, amount"))
        }

        XCTAssertThrowsError(try CSVImportPlanner.plan(csvText: "", fileName: "empty.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)) { error in
            XCTAssertEqual(error as? CSVImportError, .invalidFormat(expected: CSVCodec.columns))
        }

        XCTAssertThrowsError(try CSVImportPlanner.plan(csvText: "\r\n\r\n", fileName: "blank.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)) { error in
            XCTAssertEqual(error as? CSVImportError, .invalidFormat(expected: CSVCodec.columns))
        }
    }

    func testHeaderOnlyFileProducesEmptyPlan() throws {
        let plan = try CSVImportPlanner.plan(
            csvText: "date,description,category,profile,type,amount\r\n",
            fileName: "empty-rows.csv",
            data: emptyData,
            targetProfileID: nil,
            skipDuplicates: true
        )
        XCTAssertEqual(plan.rowsFound, 0)
        XCTAssertEqual(plan.validCount, 0)
        XCTAssertEqual(plan.duplicateCount, 0)
        XCTAssertEqual(plan.importCount, 0)
        XCTAssertTrue(plan.newTransactions.isEmpty)
        XCTAssertTrue(plan.issues.isEmpty)
    }

    func testReorderedHeaderWithBOMAndExtraColumnsIsAccepted() throws {
        let csv = "\u{FEFF}amount,type,profile,category,description,date,notes\r\n-5000,expense,Personal,Food,Team lunch,2026-12-10,ignored\r\n"
        let plan = try CSVImportPlanner.plan(csvText: csv, fileName: "reordered.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)
        XCTAssertEqual(plan.rowsFound, 1)
        XCTAssertEqual(plan.validCount, 1)
        XCTAssertTrue(plan.issues.isEmpty)
        let transaction = try XCTUnwrap(plan.newTransactions.first)
        XCTAssertEqual(transaction.amount, 5_000)
        XCTAssertEqual(transaction.kind, .expense)
        XCTAssertEqual(transaction.profileID, personal.id)
        XCTAssertEqual(transaction.categoryID, food.id)
        XCTAssertEqual(transaction.details, "Team lunch")
        XCTAssertEqual(transaction.title, "Food")
    }

    // MARK: - Row issues

    func testRowIssuesAreCollectedWithOneBasedRowNumbers() throws {
        let csv = [
            "date,description,category,profile,type,amount",
            "2026-12-10,Lunch,Food,Personal,expense,-50000",
            "2026-13-40,Lunch,Food,Personal,expense,-1000",
            "2026-12-10,Lunch,Food,Personal,expense,",
            "2026-12-10,Lunch,Food,Personal,gift,-1000",
            "2026-12-10,Lunch,Food,Ghost,expense,-1000",
            "2026-12-10,Mystery,UnknownCat,Personal,expense,-2000",
            "2026-12-11,Bonus,Salary,Personal,income,1000",
        ].joined(separator: "\r\n")

        let plan = try CSVImportPlanner.plan(csvText: csv, fileName: "issues.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)

        XCTAssertEqual(plan.rowsFound, 7)
        XCTAssertEqual(plan.validCount, 3)
        XCTAssertEqual(plan.issues.count, 4)
        XCTAssertEqual(plan.issues.map(\.rowNumber), [2, 3, 4, 5])
        XCTAssertEqual(plan.issues.map(\.id), ["row-2", "row-3", "row-4", "row-5"])
        XCTAssertEqual(plan.skippedCount, 4)
        XCTAssertEqual(plan.validCount + plan.skippedCount, plan.rowsFound)

        XCTAssertTrue(plan.issues[0].reason.lowercased().contains("date"))
        XCTAssertTrue(plan.issues[1].reason.lowercased().contains("amount"))
        XCTAssertTrue(plan.issues[2].reason.lowercased().contains("type"))
        XCTAssertTrue(plan.issues[3].reason.contains("profile"))
        XCTAssertTrue(plan.issues[3].reason.contains("Ghost"))
        XCTAssertTrue(plan.issues.allSatisfy { !$0.reason.isEmpty })

        XCTAssertEqual(plan.newTransactions.count, 3)
        XCTAssertEqual(plan.duplicateCount, 0)
        XCTAssertEqual(plan.importCount, 3)

        let first = plan.newTransactions[0]
        XCTAssertEqual(first.kind, .expense)
        XCTAssertEqual(first.amount, 50_000)
        XCTAssertEqual(first.details, "Lunch")
        XCTAssertEqual(first.title, "Food")
        XCTAssertEqual(first.categoryID, food.id)
        XCTAssertEqual(first.profileID, personal.id)
        XCTAssertTrue(TestSupport.localCalendar.isDate(first.date, inSameDayAs: TestSupport.date(2026, 12, 10, 12, 0, calendar: TestSupport.localCalendar)))

        let unknownCategory = plan.newTransactions[1]
        let uncategorizedExpense = categories.first(where: { $0.kind == .expense && $0.name == "Uncategorized" && $0.isSystem })
        XCTAssertEqual(unknownCategory.title, "Uncategorized")
        XCTAssertEqual(unknownCategory.categoryID, uncategorizedExpense?.id)
        XCTAssertEqual(unknownCategory.amount, 2_000)
        XCTAssertEqual(unknownCategory.details, "Mystery")

        let income = plan.newTransactions[2]
        XCTAssertEqual(income.kind, .income)
        XCTAssertEqual(income.amount, 1_000)
        XCTAssertEqual(income.categoryID, salary.id)
        XCTAssertEqual(income.title, "Salary")
    }

    func testMoreAmountAndTypeValidationIssues() throws {
        let csv = [
            "date,description,category,profile,type,amount",
            "2026-02-30,Bad date,Food,Personal,expense,-100",
            "2026-12-10,Zero amount,Food,Personal,expense,0",
            "2026-12-10,Bad amount,Food,Personal,expense,12abc",
            "2026-12-10,Missing type,Food,Personal,,-100",
            "2026-12-10,Missing profile,Food,,expense,-100",
            "2026-12-10,Valid income with negative sign,Salary,Personal,income,-1500",
            "2026-12-10,Valid expense with positive sign,Food,Personal,expense,2500",
        ].joined(separator: "\r\n")

        let plan = try CSVImportPlanner.plan(csvText: csv, fileName: "more-issues.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)
        XCTAssertEqual(plan.rowsFound, 7)
        XCTAssertEqual(plan.validCount, 2)
        XCTAssertEqual(plan.issues.map(\.rowNumber), [1, 2, 3, 4, 5])
        XCTAssertTrue(plan.newTransactions.allSatisfy { $0.amount > 0 })
        XCTAssertEqual(plan.newTransactions.map(\.amount), [1_500, 2_500])
    }

    // MARK: - Target profile fallback

    func testMissingOrUnknownProfileFallsBackToTargetProfile() throws {
        let csv = [
            "date,description,category,profile,type,amount",
            "2026-12-10,Lunch,Food,Ghost,expense,-50000",
            "2026-12-11,Dinner,Food,,expense,-60000",
        ].joined(separator: "\r\n")

        let withTarget = try CSVImportPlanner.plan(csvText: csv, fileName: "fallback.csv", data: emptyData, targetProfileID: personal.id, skipDuplicates: true)
        XCTAssertTrue(withTarget.issues.isEmpty)
        XCTAssertEqual(withTarget.rowsFound, 2)
        XCTAssertEqual(withTarget.validCount, 2)
        XCTAssertEqual(withTarget.targetProfileID, personal.id)
        XCTAssertEqual(withTarget.newTransactions.map(\.profileID), [personal.id, personal.id])

        let withoutTarget = try CSVImportPlanner.plan(csvText: csv, fileName: "fallback.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)
        XCTAssertEqual(withoutTarget.issues.map(\.rowNumber), [1, 2])
        XCTAssertEqual(withoutTarget.validCount, 0)
        XCTAssertTrue(withoutTarget.newTransactions.isEmpty)
        XCTAssertNil(withoutTarget.targetProfileID)

        let unknownTarget = try CSVImportPlanner.plan(csvText: csv, fileName: "fallback.csv", data: emptyData, targetProfileID: UUID(), skipDuplicates: true)
        XCTAssertEqual(unknownTarget.issues.count, 2)
        XCTAssertNil(unknownTarget.targetProfileID)
    }

    // MARK: - Transfer legs

    func testTransferLegsPairIntoOneTransactionAndReportUnpairedLegs() throws {
        let csv = [
            "date,description,category,profile,type,amount",
            "2026-12-12,Support,,Personal,transfer,-500000",
            "2026-12-12,Support,,Family,transfer,500000",
            "2026-12-13,Support,,Personal,transfer,-500000",
            "2026-12-13,Support,,Family,transfer,400000",
        ].joined(separator: "\r\n")

        let plan = try CSVImportPlanner.plan(csvText: csv, fileName: "transfers.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)
        XCTAssertEqual(plan.rowsFound, 4)
        XCTAssertEqual(plan.validCount, 2)
        XCTAssertEqual(plan.issues.map(\.rowNumber), [3, 4])
        XCTAssertTrue(plan.issues[0].reason.lowercased().contains("destination"))
        XCTAssertTrue(plan.issues[1].reason.lowercased().contains("source"))
        XCTAssertEqual(plan.newTransactions.count, 1)

        let paired = try XCTUnwrap(plan.newTransactions.first)
        XCTAssertEqual(paired.kind, .transfer)
        XCTAssertEqual(paired.amount, 500_000)
        XCTAssertEqual(paired.profileID, personal.id)
        XCTAssertEqual(paired.transferToProfileID, family.id)
        XCTAssertNil(paired.categoryID)
        XCTAssertEqual(paired.details, "Support")
        XCTAssertEqual(paired.title, "Transfer")
        XCTAssertTrue(TestSupport.localCalendar.isDate(paired.date, inSameDayAs: TestSupport.date(2026, 12, 12, 12, 0, calendar: TestSupport.localCalendar)))
    }

    func testSingleProfileTransferLegIsReportedAsIssue() throws {
        // Exporting only Personal writes a single source leg for its transfer.
        let personalExport = CSVCodec.export(data, profileIDs: [personal.id])
        let plan = try CSVImportPlanner.plan(
            csvText: personalExport.csv,
            fileName: "personal.csv",
            data: emptyData,
            targetProfileID: nil,
            skipDuplicates: true
        )
        XCTAssertEqual(plan.rowsFound, 3)
        XCTAssertEqual(plan.validCount, 2)
        XCTAssertEqual(plan.issues.count, 1)
        XCTAssertEqual(plan.issues.first?.rowNumber, 1)
        XCTAssertTrue(plan.issues.first?.reason.lowercased().contains("transfer") ?? false)
        XCTAssertEqual(plan.newTransactions.count, 2)
        XCTAssertTrue(plan.newTransactions.allSatisfy { $0.kind != .transfer })
    }

    func testTransferLegsOnSameProfileDoNotPair() throws {
        let csv = [
            "date,description,category,profile,type,amount",
            "2026-12-12,Same,,Personal,transfer,-500000",
            "2026-12-12,Same,,Personal,transfer,500000",
        ].joined(separator: "\r\n")
        let plan = try CSVImportPlanner.plan(csvText: csv, fileName: "same.csv", data: emptyData, targetProfileID: nil, skipDuplicates: true)
        XCTAssertTrue(plan.newTransactions.isEmpty)
        XCTAssertEqual(plan.issues.map(\.rowNumber), [1, 2])
    }

    // MARK: - Duplicate rules

    func testDuplicateDetectionKeysOnDateAmountDescriptionProfileAndKind() throws {
        let quoted = "\"Lunch, with \"\"friends\"\"\nSecond line\""
        let csv = [
            "date,description,category,profile,type,amount",
            "2026-12-16,\(quoted),Food,Personal,expense,-420000",
            "2026-12-16,\(quoted),Food,Family,expense,-420000",
            "2026-12-15,\(quoted),Food,Personal,expense,-420000",
            "2026-12-16,\(quoted),Food,Personal,expense,-430000",
            "2026-12-16,Other,Food,Personal,expense,-420000",
            "2026-12-16,\(quoted),Food,Personal,income,420000",
        ].joined(separator: "\r\n")

        let plan = try CSVImportPlanner.plan(csvText: csv, fileName: "dupes.csv", data: data, targetProfileID: nil, skipDuplicates: true)
        XCTAssertEqual(plan.rowsFound, 6)
        XCTAssertEqual(plan.validCount, 6)
        XCTAssertTrue(plan.issues.isEmpty)
        XCTAssertEqual(plan.newTransactions.count, 6)
        XCTAssertEqual(plan.duplicateCount, 1)
        XCTAssertEqual(plan.importCount, 5)
        // Applying with skipDuplicates removes only the matching first row.
        let toAppend = CSVImportPlanner.apply(plan, skipDuplicates: true, to: data)
        XCTAssertEqual(toAppend.count, 5)
        XCTAssertEqual(toAppend.first?.details, expenseDetails)
    }

    func testDuplicateTransferDetectionRequiresBothProfiles() throws {
        let export = CSVCodec.export(data)
        let plan = try CSVImportPlanner.plan(csvText: export.csv, fileName: "dup.csv", data: data, targetProfileID: nil, skipDuplicates: true)
        // The three existing transactions (income, expense, transfer) are all detected.
        XCTAssertEqual(plan.newTransactions.count, 3)
        XCTAssertEqual(plan.duplicateCount, 3)
        XCTAssertEqual(plan.importCount, 0)
    }

    // MARK: - Parser

    func testParserHandlesQuotesNewlinesAndBlankLines() {
        let text = "a,b,c\r\n\"x,y\",\"he said \"\"hi\"\"\",\"line1\nline2\"\n\r\n1,2,3"
        let records = CSVParser.parse(text)
        XCTAssertEqual(records.count, 4)
        XCTAssertEqual(records[0], ["a", "b", "c"])
        XCTAssertEqual(records[1], ["x,y", "he said \"hi\"", "line1\nline2"])
        XCTAssertEqual(records[2], [""])
        XCTAssertEqual(records[3], ["1", "2", "3"])
    }
}
