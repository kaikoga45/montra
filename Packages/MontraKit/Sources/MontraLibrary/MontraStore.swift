import Combine
import Foundation
import MontraData
import MontraDomain

/// Single source of truth for Montra. Views read `data` and call intent methods; every mutation
/// validates first, updates `data`, and schedules an asynchronous persistence write.
@MainActor
public final class MontraStore: ObservableObject {

    // MARK: - Published state

    @Published public private(set) var data: AppData
    @Published public private(set) var isLoading: Bool = false
    @Published public var toast: ToastMessage?
    @Published public private(set) var isBackingUp: Bool = false
    /// Failure or last-action backup message. Cleared on a successful backup or restore.
    @Published public var backupMessage: String?
    /// Last deleted transaction, kept so the Undo toast can restore it.
    @Published public var lastDeletedTransaction: Transaction?

    // MARK: - Services

    private let persistence: AppDataPersisting
    private let backups: BackupServicing
    private var pendingSaveTask: Task<Void, Never>?

    /// Backup failure copy required by the Settings design.
    public static let backupFailureMessage = "iCloud Drive is unavailable. Your data is unchanged — the last good backup is intact."

    // MARK: - Init

    public init(
        data: AppData = .init(
            profiles: [],
            categories: SeedData.defaultCategories,
            transactions: [],
            settings: .init()
        ),
        persistence: AppDataPersisting,
        backups: BackupServicing
    ) {
        var initial = data
        if initial.categories.isEmpty {
            initial.categories = SeedData.defaultCategories
        }
        self.data = initial
        self.persistence = persistence
        self.backups = backups
    }

    /// Production store backed by `FileAppDataStore` and `LocalBackupService`.
    public static func live() -> MontraStore {
        MontraStore(
            data: AppData(
                profiles: [],
                categories: SeedData.defaultCategories,
                transactions: [],
                settings: AppSettings()
            ),
            persistence: FileAppDataStore(),
            backups: LocalBackupService()
        )
    }

    /// Convenience production initializer; equivalent to `MontraStore.live()`.
    public convenience init() {
        self.init(
            data: AppData(
                profiles: [],
                categories: SeedData.defaultCategories,
                transactions: [],
                settings: AppSettings()
            ),
            persistence: FileAppDataStore(),
            backups: LocalBackupService()
        )
    }

    /// Preview/test store using in-memory persistence and backup services. Calls never touch disk.
    public static func preview(data: AppData = SeedData.demo()) -> MontraStore {
        MontraStore(
            data: data,
            persistence: InMemoryAppDataStore(initialData: data),
            backups: PreviewBackupService()
        )
    }

    /// Preview/test store with no profiles (used for onboarding and empty-state previews).
    public static func previewEmpty() -> MontraStore {
        MontraStore(
            data: AppData(profiles: [], categories: SeedData.defaultCategories, transactions: [], settings: AppSettings()),
            persistence: InMemoryAppDataStore(),
            backups: PreviewBackupService()
        )
    }

    // MARK: - Loading

    /// Loads persisted data if present. Missing data leaves the current value untouched.
    public func load() async {
        isLoading = true
        defer { isLoading = false }
        if let loaded = try? await persistence.load() {
            var resolved = loaded
            if resolved.categories.isEmpty {
                resolved.categories = SeedData.defaultCategories
            }
            data = resolved
            lastDeletedTransaction = nil
        }
    }

    /// Loads the coordinated demo data set when no profiles exist yet, then persists it.
    /// Used for `-demo` launches and populated previews.
    public func loadDemoIfNeeded(now: Date = Date(), calendar: Calendar = .current) async {
        guard data.profiles.isEmpty else { return }
        data = SeedData.demo(now: now, calendar: calendar)
        lastDeletedTransaction = nil
        await saveNow()
    }

    /// Awaits all persistence writes scheduled so far. Not required by views; useful for tests and
    /// for flushing before the app is suspended.
    public func flushPendingWrites() async {
        await pendingSaveTask?.value
    }

    // MARK: - Profiles

    /// Validation message for a profile name, or `nil` when valid.
    public func validateProfileName(_ name: String) -> String? {
        InputValidation.validateProfileName(name)
    }

    /// Whether `id` refers to an existing profile that may be deleted (the last one is protected).
    public func canDeleteProfile(id: UUID) -> Bool {
        data.profiles.count > 1 && data.profiles.contains(where: { $0.id == id })
    }

    /// Adds a profile with the next automatically assigned palette tone.
    @discardableResult
    public func addProfile(name: String, openingBalance: Decimal) throws -> Profile {
        let trimmed = InputValidation.trimmed(name)
        guard !trimmed.isEmpty else { throw MontraStoreError.emptyName }
        guard InputValidation.isValidOpeningBalance(openingBalance) else { throw MontraStoreError.invalidAmount }

        let tone = ProfileColorAssigner.nextTone(for: data.profiles)
        let profile = Profile(
            id: UUID(),
            name: trimmed,
            colorTone: tone,
            openingBalance: openingBalance,
            createdAt: Date()
        )
        data.profiles.append(profile)
        schedulePersist()
        return profile
    }

    /// Updates a profile's editable fields (name and opening balance). Duplicate names are allowed.
    public func updateProfile(_ profile: Profile) throws {
        let trimmed = InputValidation.trimmed(profile.name)
        guard !trimmed.isEmpty else { throw MontraStoreError.emptyName }
        guard InputValidation.isValidOpeningBalance(profile.openingBalance) else { throw MontraStoreError.invalidAmount }
        guard let index = data.profiles.firstIndex(where: { $0.id == profile.id }) else {
            throw MontraStoreError.notFound
        }
        var updated = profile
        updated.name = trimmed
        data.profiles[index] = updated
        schedulePersist()
    }

    /// Deletes a profile, all of its transactions, and every transfer involving it (both sides are
    /// removed atomically because a transfer is a single record). Throws when it is the last profile.
    public func deleteProfile(id: UUID) throws {
        guard let index = data.profiles.firstIndex(where: { $0.id == id }) else {
            throw MontraStoreError.notFound
        }
        guard data.profiles.count > 1 else {
            throw MontraStoreError.lastProfile
        }
        data.profiles.remove(at: index)
        data.transactions.removeAll { transaction in
            transaction.profileID == id
                || (transaction.kind == .transfer && transaction.transferToProfileID == id)
        }
        if let deleted = lastDeletedTransaction,
           deleted.profileID == id || deleted.transferToProfileID == id {
            lastDeletedTransaction = nil
        }
        schedulePersist()
    }

    // MARK: - Categories

    /// Adds a custom category. Duplicate names are allowed; surrounding whitespace is trimmed.
    @discardableResult
    public func addCategory(name: String, kind: CategoryKind) throws -> MontraDomain.Category {
        let trimmed = InputValidation.trimmed(name)
        guard !trimmed.isEmpty else { throw MontraStoreError.emptyName }
        let category = MontraDomain.Category(id: UUID(), name: trimmed, kind: kind, isSystem: false)
        data.categories.append(category)
        schedulePersist()
        return category
    }

    /// Renames a custom category. System categories cannot be renamed.
    public func renameCategory(id: UUID, name: String) throws {
        guard let index = data.categories.firstIndex(where: { $0.id == id }) else {
            throw MontraStoreError.notFound
        }
        let trimmed = InputValidation.trimmed(name)
        guard !trimmed.isEmpty else { throw MontraStoreError.emptyName }
        guard !data.categories[index].isSystem else { throw MontraStoreError.duplicateNotAllowed }
        data.categories[index].name = trimmed
        schedulePersist()
    }

    /// Reorders user categories of the same kind (used by the Categories edit-mode grips).
    ///
    /// - `id` must be an existing user category (`isSystem == false`).
    /// - When `targetID` is non-nil it must be an existing user category of the same `kind`;
    ///   `id` is placed immediately before `targetID` within that kind's sequence.
    /// - When `targetID` is `nil`, `id` is placed at the end of the user categories of its kind,
    ///   before any system category of that kind.
    /// - System categories (Uncategorized) can never be moved or targeted and always remain at the
    ///   end of their kind's relative order. Other kinds and the global slots they occupy are left
    ///   untouched.
    ///
    /// No-op when `targetID == id` or when `id` is already in the requested position (no
    /// persistence write is scheduled). Invalid ids, cross-kind targets and system categories
    /// throw `MontraStoreError.notFound`. Persists asynchronously after a reorder.
    public func moveCategory(id: UUID, before targetID: UUID?) throws {
        guard let moving = data.categories.first(where: { $0.id == id }), !moving.isSystem else {
            throw MontraStoreError.notFound
        }
        if let targetID {
            guard let target = data.categories.first(where: { $0.id == targetID }),
                  !target.isSystem,
                  target.kind == moving.kind else {
                throw MontraStoreError.notFound
            }
            if targetID == id { return }
        }

        let kind = moving.kind
        // Global indices owned by this kind, in display order.
        let kindIndices = data.categories.indices.filter { data.categories[$0].kind == kind }
        let originalKindSequence = kindIndices.map { data.categories[$0] }
        let userCategories = originalKindSequence.filter { !$0.isSystem }
        let systemCategories = originalKindSequence.filter { $0.isSystem }

        var reorderedUsers = userCategories.filter { $0.id != id }
        if let targetID {
            if let targetIndex = reorderedUsers.firstIndex(where: { $0.id == targetID }) {
                reorderedUsers.insert(moving, at: targetIndex)
            } else {
                reorderedUsers.append(moving)
            }
        } else {
            reorderedUsers.append(moving)
        }

        let newKindSequence = reorderedUsers + systemCategories
        guard newKindSequence != originalKindSequence else { return }

        for (slot, category) in zip(kindIndices, newKindSequence) {
            data.categories[slot] = category
        }
        schedulePersist()
    }

    /// Deletes a category that has no transactions. Throws `.categoryInUse` otherwise, and rejects
    /// system categories. Use `reassignAndDeleteCategory(id:)` to move transactions first.
    public func deleteCategory(id: UUID) throws {
        guard let index = data.categories.firstIndex(where: { $0.id == id }) else {
            throw MontraStoreError.notFound
        }
        guard !data.categories[index].isSystem else { throw MontraStoreError.duplicateNotAllowed }
        let count = transactionCount(categoryID: id)
        guard count == 0 else { throw MontraStoreError.categoryInUse(transactionCount: count) }
        data.categories.remove(at: index)
        schedulePersist()
    }

    /// Moves every transaction in `id` to the Uncategorized category of the same kind, then deletes
    /// `id`. System categories are left untouched.
    public func reassignAndDeleteCategory(id: UUID) {
        guard let index = data.categories.firstIndex(where: { $0.id == id }) else { return }
        let category = data.categories[index]
        guard !category.isSystem else { return }
        guard let fallbackID = uncategorizedID(for: category.kind) else { return }

        for transactionIndex in data.transactions.indices where data.transactions[transactionIndex].categoryID == id {
            data.transactions[transactionIndex].categoryID = fallbackID
        }
        if let currentIndex = data.categories.firstIndex(where: { $0.id == id }) {
            data.categories.remove(at: currentIndex)
        }
        schedulePersist()
    }

    /// Number of transactions currently assigned to a category.
    public func transactionCount(categoryID: UUID) -> Int {
        data.transactions.reduce(0) { $0 + ($1.categoryID == categoryID ? 1 : 0) }
    }

    /// The system Uncategorized category id for a kind, if present.
    public func uncategorizedID(for kind: CategoryKind) -> UUID? {
        if let named = data.categories.first(where: {
            $0.kind == kind && $0.isSystem && InputValidation.trimmed($0.name).lowercased() == "uncategorized"
        }) {
            return named.id
        }
        if let named = data.categories.first(where: {
            $0.kind == kind && InputValidation.trimmed($0.name).lowercased() == "uncategorized"
        }) {
            return named.id
        }
        return data.categories.first(where: { $0.kind == kind && $0.isSystem })?.id
    }

    // MARK: - Transactions

    /// Creates or updates a transaction.
    ///
    /// Validation: `amount > 0` (`.invalidAmount`). Income/expense require an existing profile and a
    /// category of the matching kind (`.notFound`). Transfers require two different existing
    /// profiles: source, destination, and `source != destination` (`.duplicateNotAllowed` for the
    /// same profile, `.notFound` for missing ones).
    ///
    /// Titles are derived because the editor only captures details: income/expense use the category
    /// name and transfers use `Transfer`. When editing, an existing custom title is preserved while
    /// the kind and category stay unchanged.
    @discardableResult
    public func saveTransaction(
        id: UUID?,
        kind: TransactionKind,
        amount: Decimal,
        date: Date,
        categoryID: UUID?,
        profileID: UUID,
        transferToProfileID: UUID?,
        details: String
    ) throws -> Transaction {
        guard InputValidation.isValidAmount(amount) else { throw MontraStoreError.invalidAmount }

        let existingIndex: Int?
        let existing: Transaction?
        if let id {
            guard let index = data.transactions.firstIndex(where: { $0.id == id }) else {
                throw MontraStoreError.notFound
            }
            existingIndex = index
            existing = data.transactions[index]
        } else {
            existingIndex = nil
            existing = nil
        }

        let trimmedDetails = InputValidation.trimmed(details)
        let savedCategoryID: UUID?
        let savedDestinationID: UUID?
        let title: String

        switch kind {
        case .income, .expense:
            guard let categoryID, let category = data.categories.first(where: { $0.id == categoryID }) else {
                throw MontraStoreError.notFound
            }
            let expectedCategoryKind: CategoryKind = (kind == .income) ? .income : .expense
            guard category.kind == expectedCategoryKind else { throw MontraStoreError.notFound }
            guard data.profiles.contains(where: { $0.id == profileID }) else {
                throw MontraStoreError.notFound
            }
            savedCategoryID = category.id
            savedDestinationID = nil
            if let existing, existing.kind == kind, existing.categoryID == category.id, !existing.title.isEmpty {
                title = existing.title
            } else {
                title = category.name
            }

        case .transfer:
            guard let destination = transferToProfileID else { throw MontraStoreError.notFound }
            guard destination != profileID else { throw MontraStoreError.duplicateNotAllowed }
            guard data.profiles.contains(where: { $0.id == profileID }),
                  data.profiles.contains(where: { $0.id == destination }) else {
                throw MontraStoreError.notFound
            }
            savedCategoryID = nil
            savedDestinationID = destination
            if let existing, existing.kind == .transfer, !existing.title.isEmpty {
                title = existing.title
            } else {
                title = "Transfer"
            }
        }

        let transaction = Transaction(
            id: existing?.id ?? UUID(),
            kind: kind,
            amount: amount,
            date: date,
            title: title,
            details: trimmedDetails,
            categoryID: savedCategoryID,
            profileID: profileID,
            transferToProfileID: savedDestinationID,
            createdAt: existing?.createdAt ?? Date()
        )

        if let existingIndex {
            data.transactions[existingIndex] = transaction
        } else {
            data.transactions.append(transaction)
        }
        schedulePersist()
        return transaction
    }

    /// Deletes a transaction and remembers it in `lastDeletedTransaction` for Undo.
    /// For a transfer this removes the single record, which affects both source and destination.
    public func deleteTransaction(id: UUID) {
        guard let index = data.transactions.firstIndex(where: { $0.id == id }) else { return }
        let removed = data.transactions.remove(at: index)
        lastDeletedTransaction = removed
        schedulePersist()
    }

    /// Re-inserts `lastDeletedTransaction` if it is not already present, then clears it.
    public func undoDeleteLastTransaction() {
        guard let deleted = lastDeletedTransaction else { return }
        if !data.transactions.contains(where: { $0.id == deleted.id }) {
            data.transactions.append(deleted)
            schedulePersist()
        }
        lastDeletedTransaction = nil
    }

    // MARK: - Settings

    public func setCurrency(_ currency: Currency) {
        guard data.settings.currency != currency else { return }
        data.settings.currency = currency
        schedulePersist()
    }

    public func setAppearance(_ appearance: AppearancePreference) {
        guard data.settings.appearance != appearance else { return }
        data.settings.appearance = appearance
        schedulePersist()
    }

    public func setBackupEnabled(_ enabled: Bool) {
        guard data.settings.backupEnabled != enabled else { return }
        data.settings.backupEnabled = enabled
        schedulePersist()
    }

    // MARK: - Backup & restore

    /// Runs a backup through `BackupServicing`. On success updates `settings.lastBackupAt` and clears
    /// `backupMessage`. On failure leaves data untouched and sets the inline failure copy.
    public func performBackup() async {
        guard !isBackingUp else { return }
        isBackingUp = true
        defer { isBackingUp = false }

        let available = await backups.isAvailable()
        guard available else {
            backupMessage = MontraStore.backupFailureMessage
            return
        }

        do {
            let completedAt = try await backups.backup(data)
            data.settings.lastBackupAt = completedAt
            backupMessage = nil
            await saveNow()
        } catch {
            backupMessage = MontraStore.backupFailureMessage
        }
    }

    /// Replaces all data with the verified backup archive and persists it. Keeps the current
    /// `backupEnabled` toggle. Throws the typed `BackupError` when the archive is missing, corrupt or
    /// fails its checksum.
    public func restoreFromBackup() async throws {
        do {
            var restored = try await backups.restore()
            restored.settings.backupEnabled = data.settings.backupEnabled
            if let archiveDate = await backups.lastBackupDate {
                restored.settings.lastBackupAt = archiveDate
            }
            if restored.categories.isEmpty {
                restored.categories = SeedData.defaultCategories
            }
            data = restored
            lastDeletedTransaction = nil
            backupMessage = nil
            await saveNow()
        } catch {
            backupMessage = error.localizedDescription
            throw error
        }
    }

    // MARK: - CSV import & export

    public func exportCSV(profileIDs: Set<UUID>?) -> CSVExportResult {
        CSVCodec.export(data, profileIDs: profileIDs)
    }

    public func planImport(
        csvText: String,
        fileName: String,
        targetProfileID: UUID?,
        skipDuplicates: Bool
    ) throws -> CSVImportPlan {
        try CSVImportPlanner.plan(
            csvText: csvText,
            fileName: fileName,
            data: data,
            targetProfileID: targetProfileID,
            skipDuplicates: skipDuplicates
        )
    }

    /// Appends the planned transactions (respecting duplicate skipping), persists, and returns the
    /// number of transactions added.
    @discardableResult
    public func commitImport(_ plan: CSVImportPlan, skipDuplicates: Bool) -> Int {
        let toAppend = CSVImportPlanner.apply(plan, skipDuplicates: skipDuplicates, to: data)
        guard !toAppend.isEmpty else { return 0 }
        data.transactions.append(contentsOf: toAppend)
        schedulePersist()
        return toAppend.count
    }

    // MARK: - Persistence scheduling

    /// Schedules an ordered asynchronous save of the current snapshot. Chaining each save after the
    /// previously scheduled one guarantees the file always ends with the latest state.
    private func schedulePersist() {
        let snapshot = data
        let persistence = self.persistence
        let previous = pendingSaveTask
        pendingSaveTask = Task {
            await previous?.value
            try? await persistence.save(snapshot)
        }
    }

    /// Schedules a save and awaits its completion.
    private func saveNow() async {
        let snapshot = data
        let persistence = self.persistence
        let previous = pendingSaveTask
        let task = Task {
            await previous?.value
            try? await persistence.save(snapshot)
        }
        pendingSaveTask = task
        await task.value
    }
}
