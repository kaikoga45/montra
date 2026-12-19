import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - ProfileCreateAlert

/// Alerts presented by the Create Profile screen.
private enum ProfileCreateAlert: Identifiable {
    case discardChanges
    case error(String)

    var id: String {
        switch self {
        case .discardChanges:
            return "discardChanges"
        case .error(let message):
            return "error-\(message)"
        }
    }
}

// MARK: - ProfileCreateView

/// Pushed Create Profile screen: avatar preview with the next automatic palette tone, name and
/// opening balance fields, and a trailing `Create` action.
struct ProfileCreateView: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var openingText = ""
    @State private var nameTouched = false
    @State private var openingTouched = false
    @State private var skipNextOpeningNormalization = false
    @State private var formCurrency: Currency?
    @State private var activeAlert: ProfileCreateAlert?
    @FocusState private var focusedField: ProfileFormField?

    var body: some View {
        ScrollView {
            VStack(spacing: MontraSpacing.md) {
                ProfileAvatarPreview(name: name, tone: nextTone)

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
                    }
                }

                if hasValidationErrors {
                    validationErrors
                }
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.bottom, MontraSpacing.lg)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(MontraColor.background.ignoresSafeArea())
        .navigationTitle("New Profile")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isDirty)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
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
                Button("Create") {
                    create()
                }
                .font(MontraFont.body)
                .disabled(!canCreate)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    focusedField = nil
                }
            }
        }
        .onAppear {
            if formCurrency == nil {
                formCurrency = currency
            }
        }
        .onChange(of: name) { _ in
            nameTouched = true
        }
        .onChange(of: openingText) { newValue in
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

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var nextTone: PaletteTone {
        ProfileColorAssigner.nextTone(used: store.data.profiles.map(\.colorTone))
    }

    private var isOpeningValid: Bool {
        ProfileOpeningBalanceParser.isValid(openingText, currency: currency)
    }

    private var canCreate: Bool {
        !trimmedName.isEmpty && isOpeningValid
    }

    private var isDirty: Bool {
        !name.isEmpty || !openingText.isEmpty
    }

    private var showNameError: Bool {
        nameTouched && trimmedName.isEmpty
    }

    private var showOpeningError: Bool {
        openingTouched && !isOpeningValid
    }

    private var hasValidationErrors: Bool {
        showNameError || showOpeningError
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

    // MARK: Actions

    /// Replaces the opening balance text without live-normalizing it (finalize, currency switch).
    private func setOpeningTextProgrammatically(_ text: String) {
        guard text != openingText else { return }
        skipNextOpeningNormalization = true
        openingText = text
    }

    /// Normalizes the field to its final display format when editing ends.
    private func finalizeOpeningText() {
        guard let finalized = ProfileOpeningBalanceParser.finalizedText(from: openingText, currency: currency) else { return }
        setOpeningTextProgrammatically(finalized)
    }

    /// Re-labels the current opening balance when the app currency changes while the form is open.
    private func handleCurrencyChange(to newCurrency: Currency) {
        let oldCurrency = formCurrency ?? newCurrency
        formCurrency = newCurrency
        guard oldCurrency != newCurrency else { return }
        let converted = ProfileOpeningBalanceParser.convertedText(openingText, from: oldCurrency, to: newCurrency)
        setOpeningTextProgrammatically(converted)
    }

    private func create() {
        guard !trimmedName.isEmpty else {
            nameTouched = true
            focusedField = .name
            return
        }
        guard let balance = ProfileOpeningBalanceParser.balance(from: openingText, currency: currency),
              InputValidation.isValidOpeningBalance(balance) else {
            openingTouched = true
            focusedField = .opening
            return
        }
        finalizeOpeningText()

        do {
            try store.addProfile(name: trimmedName, openingBalance: balance)
            dismiss()
        } catch {
            activeAlert = .error(error.localizedDescription)
        }
    }

    private func alertContent(for alert: ProfileCreateAlert) -> Alert {
        switch alert {
        case .discardChanges:
            return Alert(
                title: Text("Discard Changes?"),
                message: Text("You have unsaved changes. If you discard now, this profile will not be created."),
                primaryButton: .destructive(Text("Discard")) {
                    dismiss()
                },
                secondaryButton: .cancel(Text("Keep Editing"))
            )
        case .error(let message):
            return Alert(
                title: Text("Couldn't Create Profile"),
                message: Text(message),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

// MARK: - Previews

#Preview("New Profile") {
    NavigationStack {
        ProfileCreateView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
    .tint(MontraColor.accent)
}
