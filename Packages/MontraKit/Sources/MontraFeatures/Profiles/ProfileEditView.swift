import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - ProfileEditAlert

/// Alerts presented by the Edit Profile screen.
private enum ProfileEditAlert: Identifiable {
    case discardChanges
    case confirmDelete
    case cannotDelete
    case saveError(String)
    case deleteError(String)

    var id: String {
        switch self {
        case .discardChanges:
            return "discardChanges"
        case .confirmDelete:
            return "confirmDelete"
        case .cannotDelete:
            return "cannotDelete"
        case .saveError(let message):
            return "saveError-\(message)"
        case .deleteError(let message):
            return "deleteError-\(message)"
        }
    }
}

// MARK: - ProfileEditView

/// Pushed Edit Profile screen: avatar preview, editable name and opening balance, read-only
/// creation date, and destructive delete with confirmation.
struct ProfileEditView: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dismiss) private var dismiss

    let profileID: UUID

    @State private var name = ""
    @State private var openingText = ""
    @State private var originalName = ""
    @State private var originalOpeningBalance: Decimal?
    @State private var nameTouched = false
    @State private var openingTouched = false
    @State private var didLoad = false
    @State private var skipNextOpeningNormalization = false
    @State private var formCurrency: Currency?
    @State private var activeAlert: ProfileEditAlert?
    @FocusState private var focusedField: ProfileFormField?

    init(profileID: UUID) {
        self.profileID = profileID
    }

    var body: some View {
        Group {
            if let profile = currentProfile {
                content(profile)
            } else {
                ScrollView {
                    MontraEmptyState(
                        icon: "questionmark.circle",
                        title: "Profile Not Found",
                        message: "This profile may have been deleted or replaced. Go back to see your remaining profiles."
                    )
                    .padding(.top, MontraSpacing.xl)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .navigationTitle("Edit Profile")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isDirty)
        .toolbar(.hidden, for: .tabBar)
        .toolbar { toolbarContent }
        .onAppear(perform: loadIfNeeded)
        .onChange(of: name) { _ in
            guard didLoad else { return }
            nameTouched = true
        }
        .onChange(of: openingText) { newValue in
            guard didLoad else { return }
            if skipNextOpeningNormalization {
                skipNextOpeningNormalization = false
                return
            }
            openingTouched = true
            let live = ProfileOpeningBalanceParser.liveText(newValue, currency: currency)
            if live != newValue {
                openingText = live
            }
        }
        .onChange(of: focusedField) { newValue in
            if newValue != .opening {
                finalizeOpeningText()
            }
        }
        .onChange(of: currency) { newCurrency in
            handleCurrencyChange(to: newCurrency)
        }
        .alert(item: $activeAlert) { alert in
            alertContent(for: alert)
        }
    }

    // MARK: Derived state

    private var currency: Currency {
        store.data.settings.currency
    }

    private var currentProfile: Profile? {
        store.data.profiles.first(where: { $0.id == profileID })
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedOpeningBalance: Decimal? {
        ProfileOpeningBalanceParser.balance(from: openingText, currency: currency)
    }

    private var isOpeningValid: Bool {
        ProfileOpeningBalanceParser.isValid(openingText, currency: currency)
    }

    private var isValid: Bool {
        !trimmedName.isEmpty && isOpeningValid
    }

    private var isDirty: Bool {
        guard didLoad else { return false }
        if trimmedName != originalName { return true }
        return parsedOpeningBalance != originalOpeningBalance
    }

    private var showNameError: Bool {
        nameTouched && trimmedName.isEmpty
    }

    private var showOpeningError: Bool {
        openingTouched && !isOpeningValid
    }

    private var involvedTransactionCount: Int {
        store.data.transactions.reduce(0) { count, transaction in
            count + (ProfileSummaryBuilder.involves(transaction, profileID: profileID) ? 1 : 0)
        }
    }

    private var deleteName: String {
        trimmedName.isEmpty ? (currentProfile?.name ?? originalName) : trimmedName
    }

    // MARK: Content

    private var hasValidationErrors: Bool {
        showNameError || showOpeningError
    }

    private func content(_ profile: Profile) -> some View {
        ScrollView {
            VStack(spacing: MontraSpacing.md) {
                ProfileAvatarPreview(name: name, tone: profile.colorTone)

                MontraCard(padding: 0) {
                    VStack(spacing: 0) {
                        ProfileNameRow(
                            title: "Name",
                            placeholder: "Profile name",
                            text: $name,
                            isFocused: focusedField == .name,
                            focusedField: $focusedField
                        )
                        ProfileFormDivider()
                        ProfileOpeningBalanceRow(
                            currency: currency,
                            text: $openingText,
                            isFocused: focusedField == .opening,
                            focusedField: $focusedField
                        )
                        ProfileFormDivider()
                        ProfileReadOnlyRow(
                            title: "Created",
                            value: profile.createdAt.formatted(date: .abbreviated, time: .omitted)
                        )
                    }
                }

                // Reference 25 moves validation messages and the delete actions into the top flow;
                // in the default state they sit under the message with the delete actions pinned.
                if hasValidationErrors {
                    validationErrors
                    deleteSection
                }
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.bottom, MontraSpacing.lg)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !hasValidationErrors {
                deleteSection
                    .padding(.horizontal, MontraSpacing.md)
                    .padding(.bottom, MontraSpacing.lg)
                    .background(MontraColor.background)
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
    }

    /// Red inline validation rows shown directly beneath the form card.
    private var validationErrors: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.xs) {
            if showNameError {
                ProfileInlineErrorRow(message: "Name can't be empty.")
            }
            if showOpeningError {
                ProfileInlineErrorRow(message: "Enter a valid opening balance.")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Destructive text button card and its explanatory footnote.
    private var deleteSection: some View {
        VStack(spacing: MontraSpacing.md) {
            MontraCard(padding: 0) {
                MontraTextButton(title: "Delete Profile", color: MontraColor.red) {
                    requestDelete()
                }
                .frame(maxWidth: .infinity, minHeight: 50)
            }

            Text("Deletes this profile and all of its transactions. Transfers involving it are removed as a pair.")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if isDirty {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    activeAlert = .discardChanges
                } label: {
                    // Design header Leading: chevron-left 18×18 + 2pt gap + "Profiles" Body 17/400.
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                        Text("Profiles")
                            .font(MontraFont.body)
                    }
                }
                .accessibilityLabel(Text("Back to Profiles"))
            }
        }

        ToolbarItem(placement: .navigationBarTrailing) {
            Button("Done") {
                save()
            }
            .font(MontraFont.body)
            .disabled(!isValid)
        }

        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") {
                focusedField = nil
            }
        }
    }

    // MARK: Actions

    private func loadIfNeeded() {
        guard !didLoad, let profile = currentProfile else { return }
        name = profile.name
        originalName = profile.name
        formCurrency = currency
        openingText = CurrencyFormatter.format(profile.openingBalance, currency: currency)
        originalOpeningBalance = profile.openingBalance
        didLoad = true
    }

    /// Replaces the opening balance text without live-normalizing it (prefill, finalize, currency switch).
    private func setOpeningTextProgrammatically(_ text: String) {
        guard text != openingText else { return }
        skipNextOpeningNormalization = true
        openingText = text
    }

    /// Normalizes the field to its final display format when editing ends.
    private func finalizeOpeningText() {
        guard didLoad,
              let finalized = ProfileOpeningBalanceParser.finalizedText(from: openingText, currency: currency) else { return }
        setOpeningTextProgrammatically(finalized)
    }

    /// Re-labels the current opening balance when the app currency changes while the form is open.
    private func handleCurrencyChange(to newCurrency: Currency) {
        let oldCurrency = formCurrency ?? newCurrency
        formCurrency = newCurrency
        guard didLoad, oldCurrency != newCurrency else { return }
        let converted = ProfileOpeningBalanceParser.convertedText(openingText, from: oldCurrency, to: newCurrency)
        setOpeningTextProgrammatically(converted)
    }

    private func save() {
        guard let existing = currentProfile else { return }
        guard !trimmedName.isEmpty else {
            nameTouched = true
            return
        }
        guard let balance = parsedOpeningBalance, InputValidation.isValidOpeningBalance(balance) else {
            openingTouched = true
            return
        }
        finalizeOpeningText()

        var updated = existing
        updated.name = trimmedName
        updated.openingBalance = balance
        do {
            try store.updateProfile(updated)
            dismiss()
        } catch {
            activeAlert = .saveError(error.localizedDescription)
        }
    }

    private func requestDelete() {
        guard store.canDeleteProfile(id: profileID) else {
            activeAlert = .cannotDelete
            return
        }
        focusedField = nil
        activeAlert = .confirmDelete
    }

    private func confirmDelete() {
        do {
            try store.deleteProfile(id: profileID)
            dismiss()
        } catch MontraStoreError.lastProfile {
            activeAlert = .cannotDelete
        } catch {
            activeAlert = .deleteError(error.localizedDescription)
        }
    }

    private func alertContent(for alert: ProfileEditAlert) -> Alert {
        switch alert {
        case .discardChanges:
            return Alert(
                title: Text("Discard Changes?"),
                message: Text("You have unsaved changes. If you discard now, this profile will not be saved."),
                primaryButton: .destructive(Text("Discard")) {
                    dismiss()
                },
                secondaryButton: .cancel(Text("Keep Editing"))
            )
        case .confirmDelete:
            return Alert(
                title: Text("Delete \(deleteName)?"),
                message: Text("This deletes the profile and all \(involvedTransactionCount) of its transactions. Transfers involving it are removed as a pair. This cannot be undone."),
                primaryButton: .destructive(Text("Delete Profile")) {
                    confirmDelete()
                },
                secondaryButton: .cancel(Text("Cancel"))
            )
        case .cannotDelete:
            return Alert(
                title: Text("Can't Delete Profile"),
                message: Text("At least one profile is required. Add another profile before deleting this one."),
                dismissButton: .default(Text("OK"))
            )
        case .saveError(let message):
            return Alert(
                title: Text("Couldn't Save Profile"),
                message: Text(message),
                dismissButton: .default(Text("OK"))
            )
        case .deleteError(let message):
            return Alert(
                title: Text("Couldn't Delete Profile"),
                message: Text(message),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

// MARK: - Previews

#Preview("Edit Profile") {
    ProfileEditPreview()
}

@MainActor
private struct ProfileEditPreview: View {
    @StateObject private var store = MontraStore.preview()
    @StateObject private var router = AppRouter()

    var body: some View {
        NavigationStack {
            if let profile = store.data.profiles.first {
                ProfileEditView(profileID: profile.id)
            } else {
                Text("No profile")
                    .foregroundColor(MontraColor.secondaryLabel)
            }
        }
        .environmentObject(store)
        .environmentObject(router)
        .tint(MontraColor.accent)
    }
}
