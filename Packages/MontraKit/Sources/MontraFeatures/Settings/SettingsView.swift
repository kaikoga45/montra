import SwiftUI
import UniformTypeIdentifiers
import MontraDomain
import MontraLibrary
import MontraDesignSystem

// MARK: - SettingsView

/// Settings tab root: general preferences, CSV import/export and iCloud Drive backup controls.
/// The app root supplies the `NavigationStack`; this view sets the large "Settings" title.
public struct SettingsView: View {
    @EnvironmentObject private var store: MontraStore
    @EnvironmentObject private var router: AppRouter

    @State private var presentation: SettingsPresentation?
    @State private var isShowingFileImporter = false

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MontraSpacing.md) {
                generalSection
                importExportSection
                SettingsBackupSection()
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.sm)
            .padding(.bottom, MontraSpacing.xl)
        }
        .background(MontraColor.background.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $presentation) { item in
            sheetContent(for: item)
                .environmentObject(store)
                .environmentObject(router)
                .presentationDragIndicator(.visible)
        }
        .fileImporter(
            isPresented: $isShowingFileImporter,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: false,
            onCompletion: handleFileSelection
        )
    }

    // MARK: - General

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSectionLabel("General")

            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    Button {
                        presentation = .currency
                    } label: {
                        MontraValueRow(
                            title: "Currency",
                            value: SettingsFormatting.currencyRowValue(for: store.data.settings.currency),
                            showsChevron: true
                        )
                    }
                    .buttonStyle(.plain)

                    SettingsRowSeparator()

                    NavigationLink {
                        CategoriesView()
                    } label: {
                        MontraValueRow(
                            title: "Categories",
                            value: SettingsFormatting.categoriesLabel(store.data.categories.filter { !$0.isSystem }.count),
                            showsChevron: true
                        )
                    }
                    .buttonStyle(.plain)

                    SettingsRowSeparator()

                    Button {
                        presentation = .appearance
                    } label: {
                        MontraValueRow(
                            title: "Appearance",
                            value: store.data.settings.appearance.displayName,
                            showsChevron: true
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Import & export

    private var importExportSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSectionLabel("Import & Export")

            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    Button {
                        presentation = .export
                    } label: {
                        MontraValueRow(title: "Export CSV", value: "Choose profile…", showsChevron: true)
                    }
                    .buttonStyle(.plain)

                    SettingsRowSeparator()

                    Button {
                        isShowingFileImporter = true
                    } label: {
                        MontraValueRow(title: "Import CSV", value: "Select file…", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Sheets

    @ViewBuilder
    private func sheetContent(for item: SettingsPresentation) -> some View {
        switch item {
        case .currency:
            SettingsCurrencySheet()
        case .appearance:
            SettingsAppearanceSheet()
        case .export:
            SettingsExportSheet()
        case .importFlow(let model):
            SettingsImportSheet(
                model: model,
                onViewTransactions: { router.selectedTab = .transactions },
                onTryAnotherFile: { tryAnotherFile() }
            )
        }
    }

    // MARK: - File import

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let model = SettingsImportModel(fileURL: url)
        Task { @MainActor in
            // Let the document picker finish dismissing before presenting the import sheet.
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard presentation == nil else { return }
            presentation = .importFlow(model)
        }
    }

    private func tryAnotherFile() {
        presentation = nil
        Task { @MainActor in
            // Wait for the import sheet to dismiss before reopening the document picker.
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard presentation == nil, !isShowingFileImporter else { return }
            isShowingFileImporter = true
        }
    }
}

// MARK: - Presentation

private enum SettingsPresentation: Identifiable {
    case currency
    case appearance
    case export
    case importFlow(SettingsImportModel)

    var id: String {
        switch self {
        case .currency: return "currency"
        case .appearance: return "appearance"
        case .export: return "export"
        case .importFlow(let model): return "import-\(model.id.uuidString)"
        }
    }
}

// MARK: - Backup section

/// iCloud Drive backup card with toggle, last backup, status, progress and restore confirmation.
private struct SettingsBackupSection: View {
    @EnvironmentObject private var store: MontraStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isShowingRestoreConfirmation = false
    @State private var restoreErrorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSectionLabel("Backup — iCloud Drive")

            backupCard

            VStack(spacing: MontraSpacing.md) {
                MontraPrimaryButton(title: primaryButtonTitle, isEnabled: backupEnabled && !store.isBackingUp) {
                    Task { await store.performBackup() }
                }

                if hasFailure, !store.isBackingUp, let message = store.backupMessage {
                    errorRow(message)
                } else if !store.isBackingUp {
                    MontraSecondaryButton(
                        title: "Restore from Backup…",
                        isEnabled: backupEnabled
                    ) {
                        isShowingRestoreConfirmation = true
                    }
                    .alert("Restore Failed", isPresented: restoreErrorBinding) {
                        Button("OK", role: .cancel) { restoreErrorMessage = nil }
                    } message: {
                        Text(restoreErrorMessage ?? "")
                    }
                }
            }
        }
        .alert("Replace All Data?", isPresented: $isShowingRestoreConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Restore", role: .destructive) { restoreFromBackup() }
        } message: {
            Text(restoreConfirmationMessage)
        }
    }

    // MARK: - Card

    private var backupCard: some View {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                HStack(spacing: MontraSpacing.sm) {
                    Text("iCloud Drive Backup")
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: MontraSpacing.sm)
                    Toggle("iCloud Drive Backup", isOn: backupEnabledBinding)
                        .labelsHidden()
                        .tint(MontraColor.accent)
                }
                .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
                .padding(.vertical, 12)
                .frame(minHeight: backupEnabled ? 49 : 59)

                SettingsRowSeparator()

                if backupEnabled {
                    MontraValueRow(
                        title: "Last backup",
                        value: lastBackupValue,
                        valueColor: MontraColor.label,
                        titleColor: MontraColor.secondaryLabel
                    )

                    SettingsRowSeparator()
                }

                statusRow

                if store.isBackingUp {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(MontraColor.accent)
                        .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
                        .frame(height: 8)
                        .padding(.bottom, 12)
                        .accessibilityLabel("Backing up")
                }
            }
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                Text("Status")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                statusView
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: 49)
        } else {
            HStack(spacing: MontraSpacing.sm) {
                Text("Status")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.secondaryLabel)
                Spacer(minLength: MontraSpacing.sm)
                statusView
            }
            .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
            .frame(minHeight: 49)
        }
    }

    private func errorRow(_ message: String) -> some View {
        HStack(alignment: .top, spacing: MontraSpacing.xs) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .regular))
                .foregroundColor(MontraColor.red)
                .frame(width: 14, height: 14)
            Text(message)
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.red)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Backup failed. \(message)")
    }

    // MARK: - Status

    @ViewBuilder
    private var statusView: some View {
        if store.isBackingUp {
            HStack(spacing: MontraSpacing.xs) {
                Image(systemName: "arrow.2.circlepath")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(MontraColor.accent)
                    .frame(width: 16, height: 16)
                Text("Backing up…")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Backing up")
        } else if !backupEnabled {
            Text("Off")
                .font(MontraFont.body)
                .foregroundColor(MontraColor.secondaryLabel)
        } else if hasFailure {
            HStack(spacing: MontraSpacing.xs) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(MontraColor.red)
                    .frame(width: 16, height: 16)
                Text("Failed")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Failed")
        } else if store.data.settings.lastBackupAt != nil {
            HStack(spacing: MontraSpacing.xs) {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(MontraColor.green)
                    .frame(width: 16, height: 16)
                Text("Up to date")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.green)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Up to date")
        } else {
            Text("Not backed up yet")
                .font(MontraFont.body)
                .foregroundColor(MontraColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Derived values

    private var backupEnabled: Bool {
        store.data.settings.backupEnabled
    }

    private var hasFailure: Bool {
        backupEnabled && store.backupMessage != nil
    }

    /// Writes through to the store so the toggle always mirrors persisted settings.
    private var backupEnabledBinding: Binding<Bool> {
        Binding(
            get: { store.data.settings.backupEnabled },
            set: { newValue in
                if newValue != store.data.settings.backupEnabled {
                    store.setBackupEnabled(newValue)
                }
            }
        )
    }

    private var lastBackupValue: String {
        guard backupEnabled else { return "Off" }
        guard let date = store.data.settings.lastBackupAt else { return "Never" }
        return SettingsFormatting.backupTimestamp(date)
    }

    private var primaryButtonTitle: String {
        if store.isBackingUp { return "Backing up…" }
        return hasFailure ? "Retry Backup" : "Back Up Now"
    }

    private var restoreConfirmationMessage: String {
        if let date = store.data.settings.lastBackupAt {
            return "Restore the backup from \(SettingsFormatting.backupDate(date))? Your current profiles and transactions will be replaced. This cannot be undone."
        }
        return "Restore the latest backup? Your current profiles and transactions will be replaced. This cannot be undone."
    }

    private var restoreErrorBinding: Binding<Bool> {
        Binding(
            get: { restoreErrorMessage != nil },
            set: { if !$0 { restoreErrorMessage = nil } }
        )
    }

    // MARK: - Restore

    private func restoreFromBackup() {
        Task {
            do {
                try await store.restoreFromBackup()
                router.selectedTab = .overview
            } catch {
                // Let the confirmation alert finish dismissing before presenting the error alert.
                try? await Task.sleep(nanoseconds: 300_000_000)
                restoreErrorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Previews

#Preview("Settings") {
    NavigationStack {
        SettingsView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
}
