import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - OnboardingSetupView

/// First-run setup form: chooses the app currency, names the first profile and sets its opening balance.
struct OnboardingSetupView: View {
    private enum Field: Hashable {
        case name
        case balance
    }

    @EnvironmentObject private var store: MontraStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var currency: Currency = .idr
    @State private var name: String = ""
    @State private var amountText: String = ""
    @State private var nameTouched: Bool = false
    @State private var amountTouched: Bool = false
    @State private var errorMessage: String?
    @State private var previousFocus: Field?
    @FocusState private var focusedField: Field?

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(minHeight: proxy.size.height, alignment: .top)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(MontraColor.background.ignoresSafeArea())
        }
        .onAppear {
            currency = store.data.settings.currency
        }
        .onChange(of: focusedField) { newFocus in
            handleFocusChange(from: previousFocus, to: newFocus)
            previousFocus = newFocus
        }
        .onChange(of: name) { newName in
            if !newName.isEmpty {
                nameTouched = true
            }
        }
        .alert(
            "Couldn't Create Profile",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { isPresented in
                    if !isPresented { errorMessage = nil }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                errorMessage = nil
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Content

    private var content: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            Text("Set up your first profile")
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .fixedSize(horizontal: false, vertical: true)

            Text("Choose your main currency and an opening balance. You can add more profiles later in the Profiles tab.")
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)

            MontraSectionLabel("Currency")

            MontraSegmentedControl(
                options: [Currency.idr, Currency.usd],
                title: { "\($0.rawValue) \($0.symbol)" },
                selection: currencySelection
            )

            MontraSectionLabel("First Profile")

            firstProfileCard

            if showNameError {
                errorRow("Give your first profile a name.")
            }

            if showAmountError {
                errorRow(amountErrorMessage)
            }

            Spacer(minLength: 0)

            MontraPrimaryButton(title: "Create Profile", isEnabled: isFormValid) {
                createProfile()
            }

            if !hasVisibleError {
                footnote
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.lg)
        .padding(.bottom, MontraSpacing.lg)
    }

    private var currencySelection: Binding<Currency> {
        Binding(
            get: { currency },
            set: { newCurrency in
                switchCurrency(to: newCurrency)
            }
        )
    }

    // MARK: - First Profile Card

    private var firstProfileCard: some View {
        VStack(spacing: 0) {
            nameRow

            Rectangle()
                .fill(MontraColor.separator)
                .frame(height: 1)

            balanceRow
        }
        .background(
            RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous)
                .fill(MontraColor.surface)
        )
        .clipShape(RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous))
    }

    @ViewBuilder
    private var nameRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // Stack label above field at accessibility sizes so long values never truncate or collide.
            VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                nameLabel
                nameField
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, MontraSpacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: MontraSpacing.sm) {
                nameLabel
                nameField
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 14)
            .frame(height: 49)
        }
    }

    @ViewBuilder
    private var balanceRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // Stack label above field at accessibility sizes so long values never truncate or collide.
            VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                balanceLabel
                balanceField
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, MontraSpacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: MontraSpacing.sm) {
                balanceLabel
                balanceField
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 14)
            .frame(height: 49)
        }
    }

    private var nameLabel: some View {
        Text("Name")
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
            .lineLimit(1)
    }

    private var nameField: some View {
        TextField(
            "",
            text: $name,
            prompt: Text(namePlaceholder).foregroundColor(MontraColor.secondaryLabel)
        )
        .font(MontraFont.body)
        .foregroundColor(MontraColor.label)
        .textInputAutocapitalization(.words)
        .autocorrectionDisabled()
        .submitLabel(.next)
        .focused($focusedField, equals: .name)
        .onSubmit {
            focusedField = .balance
        }
        .accessibilityLabel("Profile name")
    }

    private var balanceLabel: some View {
        Text("Opening balance")
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
            .lineLimit(1)
            .layoutPriority(1)
    }

    private var balanceField: some View {
        TextField(
            "",
            text: balanceText,
            prompt: Text(balancePlaceholder).foregroundColor(MontraColor.secondaryLabel)
        )
        .font(MontraFont.body)
        .foregroundColor(showAmountError ? MontraColor.red : MontraColor.label)
        .keyboardType(.decimalPad)
        .focused($focusedField, equals: .balance)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityLabel("Opening balance")
    }

    private var namePlaceholder: String {
        showNameError ? "e.g. Personal" : "Personal"
    }

    private var balancePlaceholder: String {
        CurrencyFormatter.format(0, currency: currency)
    }

    /// Normalizes each edit to live grouped text with the currency symbol; empty stays empty so the placeholder shows.
    private var balanceText: Binding<String> {
        Binding(
            get: { amountText },
            set: { newValue in
                let live = CurrencyInputFormatter.liveWithSymbol(newValue, currency: currency)
                guard live != amountText else { return }
                amountText = live
            }
        )
    }

    // MARK: - Errors & Footnote

    private var hasVisibleError: Bool {
        showNameError || showAmountError
    }

    private func errorRow(_ message: String) -> some View {
        HStack(alignment: .center, spacing: MontraSpacing.xs) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 14, height: 14)
            Text(message)
                .font(MontraFont.footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(MontraColor.red)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var footnote: some View {
        Text("IDR is the main currency — USD is also supported. One currency for the whole app; you can change it later in Settings.")
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }

    // MARK: - Validation

    private var trimmedName: String {
        InputValidation.trimmed(name)
    }

    private var isNameValid: Bool {
        !trimmedName.isEmpty
    }

    /// Empty text means an opening balance of zero; unparseable text returns nil.
    private var amountValue: Decimal? {
        if InputValidation.trimmed(amountText).isEmpty { return 0 }
        return CurrencyInputFormatter.decimal(from: amountText, currency: currency)
    }

    private var isFormValid: Bool {
        guard isNameValid, let amount = amountValue else { return false }
        return amount >= 0
    }

    private var showNameError: Bool {
        nameTouched && !isNameValid
    }

    private var showAmountError: Bool {
        guard let amount = amountValue else { return amountTouched }
        return amount < 0
    }

    private var amountErrorMessage: String {
        if let amount = amountValue, amount < 0 {
            return InputValidation.validateOpeningBalance(amount) ?? "Opening balance can't be negative."
        }
        return "Enter a valid opening balance."
    }

    // MARK: - Live Formatting Helpers

    /// Live display with symbol for a parsed value, rounded to the destination currency's precision.
    private func liveText(for amount: Decimal, currency: Currency) -> String {
        var value = amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, currency == .idr ? 0 : 2, .plain)
        let plain = NSDecimalNumber(decimal: rounded).stringValue
        return CurrencyInputFormatter.liveWithSymbol(plain, currency: currency)
    }

    /// Finalizes the balance display through `CurrencyInputFormatter.formatted` when editing ends.
    private func finalizeBalanceText() {
        guard !InputValidation.trimmed(amountText).isEmpty else { return }
        guard let formatted = CurrencyInputFormatter.formatted(amountText, currency: currency) else { return }
        if formatted != amountText {
            amountText = formatted
        }
    }

    // MARK: - Focus & Currency Changes

    private func handleFocusChange(from oldFocus: Field?, to newFocus: Field?) {
        if newFocus == .balance, currency == .usd, amountText.hasSuffix(".00") {
            // Drop finalized ".00" cents while editing so continuing to type extends the whole part.
            amountText.removeLast(3)
        }

        if oldFocus == .balance, newFocus != .balance {
            amountTouched = true
            finalizeBalanceText()
        }

        if oldFocus == .name, newFocus != .name {
            nameTouched = true
        }
    }

    private func switchCurrency(to newCurrency: Currency) {
        guard newCurrency != currency else { return }
        let oldCurrency = currency
        let wasEditing = focusedField == .balance
        let parsed = CurrencyInputFormatter.decimal(from: amountText, currency: oldCurrency)
        currency = newCurrency

        guard !InputValidation.trimmed(amountText).isEmpty else { return }

        if let parsed {
            amountText = wasEditing
                ? liveText(for: parsed, currency: newCurrency)
                : CurrencyFormatter.format(parsed, currency: newCurrency)
        } else {
            amountText = CurrencyInputFormatter.liveWithSymbol(amountText, currency: newCurrency)
            amountTouched = true
        }
    }

    // MARK: - Create

    private func createProfile() {
        nameTouched = true
        amountTouched = true

        guard isFormValid, let openingBalance = amountValue else { return }

        do {
            store.setCurrency(currency)
            try store.addProfile(name: trimmedName, openingBalance: openingBalance)
            router.selectedTab = .overview
            focusedField = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Previews

#Preview("Onboarding Setup") {
    OnboardingSetupView()
        .environmentObject(MontraStore.previewEmpty())
        .environmentObject(AppRouter())
}
