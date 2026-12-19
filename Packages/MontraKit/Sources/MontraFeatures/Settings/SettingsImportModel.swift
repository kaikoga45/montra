import Combine
import Foundation
import MontraDomain
import MontraLibrary

// MARK: - SettingsImportModel

/// Lightweight state machine for the CSV import flow [42 Loading → 43 Preview → 44 Success / 45 Error].
/// Reads the picked file off the main actor, animates the parsing steps, plans with `MontraStore`
/// and writes nothing until the user confirms.
@MainActor
final class SettingsImportModel: ObservableObject {

    // MARK: - Nested types

    enum Phase: Equatable {
        case reading(rowsFound: Int?)
        case parsing(rowsFound: Int, progress: Double)
        case validating(rowsFound: Int)
        case preview
        case success(Outcome)
        case failure(Failure)
    }

    struct Outcome: Equatable, Sendable {
        let addedCount: Int
        let duplicatesSkipped: Int
        let invalidCount: Int
        let invalidRowNumbers: [Int]
        let profileName: String

        /// Success copy [44], e.g. "88 transactions were added to Personal. 38 duplicate rows were
        /// skipped, plus 2 invalid rows (14 and 57)." Zero parts are omitted.
        var message: String {
            let addedClause: String
            if addedCount == 1 {
                addedClause = "1 transaction was added to \(profileName)."
            } else {
                addedClause = "\(addedCount) transactions were added to \(profileName)."
            }

            var extraParts: [String] = []
            if duplicatesSkipped > 0 {
                extraParts.append(
                    duplicatesSkipped == 1
                        ? "1 duplicate row was skipped"
                        : "\(duplicatesSkipped) duplicate rows were skipped"
                )
            }
            if invalidCount > 0 {
                let rowsText = invalidRowNumbers.isEmpty
                    ? ""
                    : " (\(SettingsFormatting.rowList(invalidRowNumbers)))"
                let invalidClause = invalidCount == 1
                    ? "1 invalid row\(rowsText)"
                    : "\(invalidCount) invalid rows\(rowsText)"
                if extraParts.isEmpty {
                    extraParts.append("\(invalidClause) \(invalidCount == 1 ? "was" : "were") skipped")
                } else {
                    extraParts.append("plus \(invalidClause)")
                }
            }

            guard !extraParts.isEmpty else { return addedClause }
            return addedClause + " " + extraParts.joined(separator: ", ") + "."
        }
    }

    struct Failure: Equatable, Sendable {
        let message: String
        let showsColumns: Bool
    }

    // MARK: - Identity & published state

    let id = UUID()
    let fileURL: URL
    let fileName: String

    @Published private(set) var phase: Phase = .reading(rowsFound: nil)
    @Published private(set) var plan: CSVImportPlan?
    @Published private(set) var targetProfileID: UUID?
    @Published private(set) var skipDuplicates = true

    // MARK: - Private state

    private var csvText: String?
    private var hasStarted = false
    private var loadTask: Task<Void, Never>?

    // MARK: - Init

    init(fileURL: URL, fileName: String? = nil) {
        self.fileURL = fileURL
        self.fileName = fileName ?? fileURL.lastPathComponent
    }

    deinit {
        loadTask?.cancel()
    }

    // MARK: - Derived values

    /// Transactions that will be written if the user confirms with the current duplicate choice.
    var importCount: Int {
        guard let plan else { return 0 }
        return skipDuplicates
            ? max(0, plan.newTransactions.count - plan.duplicateCount)
            : plan.newTransactions.count
    }

    // MARK: - Lifecycle

    /// Starts reading and planning once; repeated calls (e.g. view re-appearing) are ignored.
    func start(store: MontraStore) {
        guard !hasStarted else { return }
        hasStarted = true
        loadTask = Task { [weak self] in
            await self?.load(store: store)
        }
    }

    /// Cancels an in-flight read/animation when the sheet is dismissed.
    func cancel() {
        loadTask?.cancel()
        loadTask = nil
    }

    // MARK: - User choices

    /// Re-plans the import into a different fallback profile.
    func replan(targetProfileID: UUID, store: MontraStore) {
        guard let csvText else { return }
        self.targetProfileID = targetProfileID
        do {
            plan = try store.planImport(
                csvText: csvText,
                fileName: fileName,
                targetProfileID: targetProfileID,
                skipDuplicates: skipDuplicates
            )
            phase = .preview
        } catch {
            phase = .failure(makeFailure(for: error))
        }
    }

    /// Switches between skipping duplicates and importing every row, then re-plans.
    func setSkipDuplicates(_ value: Bool, store: MontraStore) {
        guard value != skipDuplicates else { return }
        skipDuplicates = value
        guard let csvText else { return }
        do {
            plan = try store.planImport(
                csvText: csvText,
                fileName: fileName,
                targetProfileID: targetProfileID,
                skipDuplicates: value
            )
            phase = .preview
        } catch {
            phase = .failure(makeFailure(for: error))
        }
    }

    /// Writes the planned transactions through the store and moves to the success state.
    func commit(store: MontraStore) {
        guard let plan else { return }
        let profileID = targetProfileID ?? plan.targetProfileID
        let profile = store.data.profiles.first(where: { $0.id == profileID }) ?? store.data.profiles.first
        let added = store.commitImport(plan, skipDuplicates: skipDuplicates)
        let outcome = Outcome(
            addedCount: added,
            duplicatesSkipped: skipDuplicates ? plan.duplicateCount : 0,
            invalidCount: plan.issues.count,
            invalidRowNumbers: plan.issues.map(\.rowNumber),
            profileName: profile?.name ?? "your profile"
        )
        phase = .success(outcome)
    }

    // MARK: - Loading pipeline

    private func load(store: MontraStore) async {
        let text: String
        do {
            text = try await Self.readText(from: fileURL)
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failure(
                Failure(
                    message: "\"\(fileName)\" couldn't be read. Check that it is a UTF-8 CSV file and try again.",
                    showsColumns: false
                )
            )
            return
        }
        guard !Task.isCancelled else { return }

        csvText = text
        let rowsFound = Self.estimatedRowCount(in: text)
        phase = .parsing(rowsFound: rowsFound, progress: 0)

        // Brief, cancellable progress so the parsing step reads as real work rather than a flash.
        let steps = 24
        for step in 1...steps {
            try? await Task.sleep(nanoseconds: 18_000_000)
            guard !Task.isCancelled else { return }
            phase = .parsing(rowsFound: rowsFound, progress: Double(step) / Double(steps))
        }

        phase = .validating(rowsFound: rowsFound)
        try? await Task.sleep(nanoseconds: 160_000_000)
        guard !Task.isCancelled else { return }

        let defaultTarget = store.data.profiles.first?.id
        do {
            let planned = try store.planImport(
                csvText: text,
                fileName: fileName,
                targetProfileID: defaultTarget,
                skipDuplicates: skipDuplicates
            )
            plan = planned
            targetProfileID = defaultTarget
            phase = .preview
        } catch {
            phase = .failure(makeFailure(for: error))
        }
    }

    private func makeFailure(for error: Error) -> Failure {
        if let importError = error as? CSVImportError, case .invalidFormat = importError {
            // The columns card below the message renders the column list.
            return Failure(
                message: "\"\(fileName)\" doesn't look like a Montra export, so nothing was imported. Montra CSV files have these columns:",
                showsColumns: true
            )
        }
        return Failure(
            message: error.localizedDescription.isEmpty
                ? "\"\(fileName)\" couldn't be imported."
                : error.localizedDescription,
            showsColumns: false
        )
    }

    // MARK: - File access

    /// Reads the file as UTF-8 (falling back to Latin-1) away from the main actor, honoring the
    /// security-scoped access granted by the document picker.
    nonisolated private static func readText(from url: URL) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let didStartAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess { url.stopAccessingSecurityScopedResource() }
            }
            if let utf8 = try? String(contentsOf: url, encoding: .utf8) {
                return utf8
            }
            if let latin1 = try? String(contentsOf: url, encoding: .isoLatin1) {
                return latin1
            }
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }.value
    }

    /// Non-blank lines minus the header row; used for the loading chip before the real plan exists.
    nonisolated private static func estimatedRowCount(in text: String) -> Int {
        var trimmed = text
        if trimmed.hasPrefix("\u{FEFF}") {
            trimmed.removeFirst()
        }
        let nonBlankLines = trimmed
            .split(whereSeparator: { $0.isNewline })
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return max(0, nonBlankLines.count - 1)
    }
}
