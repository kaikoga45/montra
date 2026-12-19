import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI
import UIKit

// MARK: - TransactionEditorView

/// Sheet for adding or editing an income, expense or transfer transaction.
/// Owns its `NavigationStack`; commits through `MontraStore.saveTransaction`.
public struct TransactionEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var store: MontraStore
    @EnvironmentObject private var router: AppRouter

    private let editing: MontraDomain.Transaction?

    @State private var kind: TransactionKind
    @State private var amountText = ""
    @State private var date: Date
    @State private var categoryID: UUID?
    @State private var profileID: UUID?
    @State private var transferToProfileID: UUID?
    @State private var details: String
    @State private var lastExpenseCategoryID: UUID?
    @State private var lastIncomeCategoryID: UUID?

    @State private var baseline: EditorSnapshot?
    @State private var amountTouched = false
    @State private var saveError: String?
    @State private var showingDiscardAlert = false
    @State private var showingDeleteAlert = false
    @State private var activePicker: EditorPickerRoute?
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight
    @FocusState private var focusedField: EditorFocusField?

    private let topInset: CGFloat = 18

    public init(editing: MontraDomain.Transaction? = nil) {
        self.editing = editing
        self._kind = State(initialValue: editing?.kind ?? .expense)
        self._date = State(initialValue: editing?.date ?? Date())
        self._categoryID = State(initialValue: editing?.categoryID)
        self._profileID = State(initialValue: editing?.profileID)
        self._transferToProfileID = State(initialValue: editing?.transferToProfileID)
        self._details = State(initialValue: editing?.details ?? "")
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                    .padding(.top, topInset)

                ScrollView {
                    paddedContent
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .background(MontraColor.background.ignoresSafeArea())
            .txSheetNaturalHeight { paddedContent.id(isSingleProfileBlocked) }
            .onPreferenceChange(TxSheetHeightKey.self) { height in
                contentHeight = height
            }
            .onPreferenceChange(TxSheetHeaderHeightKey.self) { height in
                headerHeight = height
            }
            .background(TxSheetDetentController(height: sheetHeight).frame(width: 1, height: 1))
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        focusedField = nil
                    }
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.accent)
                }
            }
            .onAppear {
                loadDefaultsIfNeeded()
                let qaArgs = ProcessInfo.processInfo.arguments
                if qaArgs.contains("-qaBlocked") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { changeKind(to: .transfer) }
                }
                if qaArgs.contains("-qaOpenCategoryPicker") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { activePicker = .category }
                }
                if qaArgs.contains("-qaOpenProfilePicker") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { activePicker = .profile }
                }
                if qaArgs.contains("-qaOpenDatePicker") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { activePicker = .date }
                }
            }
            .onChange(of: amountText) { newValue in
                let formatted = CurrencyInputFormatter.liveFormat(newValue, currency: currency)
                if formatted != newValue {
                    amountText = formatted
                }
                if newValue != (baseline?.amountText ?? "") {
                    amountTouched = true
                }
                if saveError != nil {
                    saveError = nil
                }
            }
            .onChange(of: currency) { newCurrency in
                regroupAmount(for: newCurrency)
            }
            .sheet(item: $activePicker) { route in
                pickerSheet(route)
            }
            .alert("Discard Changes?", isPresented: $showingDiscardAlert) {
                Button("Discard", role: .destructive) {
                    dismiss()
                }
                Button("Keep Editing", role: .cancel) {}
            } message: {
                Text("You have unsaved changes. If you discard now, this transaction will not be saved.")
            }
        }
        .presentationDragIndicator(.visible)
        .presentationDetents([.height(sheetHeight)])
        .interactiveDismissDisabled(isDirty)
    }

    // MARK: - Derived state

    private var data: AppData { store.data }
    private var currency: Currency { data.settings.currency }
    private var isEditing: Bool { editing != nil }
    private var isStoredTransfer: Bool { editing?.kind == .transfer }
    private var isTransfer: Bool { kind == .transfer }
    private var isSingleProfileBlocked: Bool { isTransfer && data.profiles.count < 2 }

    private let editorKindOptions: [TransactionKind] = [.income, .expense, .transfer]

    private var parsedAmount: Decimal? {
        CurrencyInputFormatter.decimal(from: amountText, currency: currency)
    }

    private var amountValidationMessage: String? {
        InputValidation.validateAmount(parsedAmount ?? 0)
    }

    private var showsAmountError: Bool {
        amountTouched && amountValidationMessage != nil
    }

    private var currentSnapshot: EditorSnapshot {
        EditorSnapshot(
            kind: kind,
            amountText: amountText,
            date: date,
            categoryID: kind == .transfer ? nil : categoryID,
            profileID: profileID,
            transferToProfileID: kind == .transfer ? transferToProfileID : nil,
            details: details
        )
    }

    private var isDirty: Bool {
        guard !isSingleProfileBlocked, let baseline else { return false }
        return currentSnapshot != baseline
    }

    private var canSave: Bool {
        guard !isSingleProfileBlocked else { return false }
        guard let amount = parsedAmount, InputValidation.isValidAmount(amount) else { return false }
        switch kind {
        case .income, .expense:
            let targetKind: CategoryKind = kind == .income ? .income : .expense
            guard let categoryID,
                  data.categories.contains(where: { $0.id == categoryID && $0.kind == targetKind }) else {
                return false
            }
            guard let profileID,
                  data.profiles.contains(where: { $0.id == profileID }) else {
                return false
            }
            return true
        case .transfer:
            guard data.profiles.count >= 2,
                  let profileID,
                  let transferToProfileID,
                  profileID != transferToProfileID else {
                return false
            }
            return data.profiles.contains(where: { $0.id == profileID })
                && data.profiles.contains(where: { $0.id == transferToProfileID })
        }
    }

    private var selectedCategory: MontraDomain.Category? {
        guard let categoryID else { return nil }
        return data.categories.first(where: { $0.id == categoryID })
    }

    // MARK: - Header

    private var header: some View {
        MontraSheetHeader(
            title: isEditing ? "Edit Transaction" : "New Transaction",
            leadingTitle: "Cancel",
            trailingTitle: "Save",
            trailingEnabled: canSave,
            onLeading: { cancelTapped() },
            onTrailing: { saveTapped() }
        )
        .txSheetHeaderHeight()
    }

    // MARK: - Content

    private var paddedContent: some View {
        Group {
            if isSingleProfileBlocked {
                blockedContent
            } else {
                formContent
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.xs)
    }

    private var formContent: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSegmentedControl(
                options: editorKindOptions,
                title: { $0.displayName },
                selection: kindBinding
            )

            formCard
            descriptionSection

            let message = (showsAmountError ? amountValidationMessage : nil) ?? saveError
            if let message {
                errorRow(message)
            }

            if isTransfer {
                transferPreviewCard
            }

            if isEditing {
                deleteSection
            }
        }
    }

    private var blockedContent: some View {
        VStack(spacing: MontraSpacing.md) {
            MontraSegmentedControl(
                options: editorKindOptions,
                title: { $0.displayName },
                selection: kindBinding
            )
            singleProfileBlockedBody
            MontraPrimaryButton(title: "Add a Profile") {
                addProfileFromBlocked()
            }
        }
    }

    // MARK: - Form

    private var amountColor: Color {
        showsAmountError ? MontraColor.red : MontraColor.label
    }

    private var formCard: some View {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                amountRow
                rowDivider
                if isTransfer {
                    EditorFormRow(title: "From", value: profileName(profileID) ?? "Select Profile") {
                        activePicker = .from
                    }
                    rowDivider
                    EditorFormRow(title: "To", value: profileName(transferToProfileID) ?? "Select Profile") {
                        activePicker = .to
                    }
                } else {
                    EditorFormRow(title: "Category", value: selectedCategory?.name ?? "Select Category") {
                        activePicker = .category
                    }
                    rowDivider
                    EditorFormRow(title: "Profile", value: profileName(profileID) ?? "Select Profile") {
                        activePicker = .profile
                    }
                }
                rowDivider
                EditorFormRow(title: "Date", value: TxFormat.fullDate(date)) {
                    activePicker = .date
                }
            }
        }
    }

    /// Width of the live amount text so the separate currency symbol sits directly against the
    /// right-aligned value (e.g. `Rp500.000`, `Rp0`). Uses the scaled title2 font so it tracks
    /// Dynamic Type.
    private var amountFieldWidth: CGFloat {
        let display = amountText.isEmpty ? "0" : amountText
        let font = UIFont.preferredFont(forTextStyle: .title2)
        let textWidth = (display as NSString).size(withAttributes: [.font: font]).width
        let cap: CGFloat = dynamicTypeSize.isAccessibilitySize ? 250 : 200
        return min(max(ceil(textWidth) + 2, 14), cap)
    }

    @ViewBuilder
    private var amountRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                Text("Amount")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    amountSymbol
                    amountField
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 55)
        } else {
            HStack(spacing: 0) {
                Text("Amount")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)

                Spacer(minLength: MontraSpacing.sm)

                amountSymbol
                amountField
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 55)
        }
    }

    private var amountSymbol: some View {
        Text(TxFormat.currencySymbol(for: currency))
            .font(MontraFont.title)
            .foregroundColor(amountColor)
            .accessibilityHidden(true)
    }

    private var amountField: some View {
        TextField("0", text: $amountText)
            .font(MontraFont.title)
            .foregroundColor(amountColor)
            .tint(MontraColor.accent)
            .multilineTextAlignment(.trailing)
            .keyboardType(.decimalPad)
            .focused($focusedField, equals: .amount)
            .frame(width: amountFieldWidth, alignment: .trailing)
            .accessibilityLabel("Amount")
    }

    private var rowDivider: some View {
        TxRowSeparator()
    }

    private var descriptionSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            MontraSectionLabel("Description")

            ZStack(alignment: .topLeading) {
                if details.isEmpty {
                    Text("Optional — add detail for your records.")
                        .font(MontraFont.subhead)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .padding(.top, 12)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $details)
                    .font(MontraFont.subhead)
                    .foregroundColor(MontraColor.label)
                    .tint(MontraColor.accent)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                    .focused($focusedField, equals: .details)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .frame(height: dynamicTypeSize.isAccessibilitySize ? 150 : 92)
                    .accessibilityLabel("Description")
            }
            .background(
                RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                    .fill(MontraColor.surface)
            )
            .clipShape(RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous))

            Text("Optional — add detail for your records.")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func errorRow(_ message: String) -> some View {
        HStack(alignment: .top, spacing: MontraSpacing.xs) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(MontraColor.red)
                .frame(width: 14, height: 14)
            Text(message)
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.red)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Transfer preview

    private var transferPreviewCard: some View {
        let source = data.profiles.first(where: { $0.id == profileID })
        let destination = data.profiles.first(where: { $0.id == transferToProfileID })
        let fromName = source?.name ?? "From"
        let toName = destination?.name ?? "To"
        let amountDisplay = CurrencyFormatter.format(parsedAmount ?? 0, currency: currency)
        let dateDisplay = TxFormat.fullDate(date)

        return MontraCard(padding: 0) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                        previewAvatars(source: source, destination: destination)
                        previewLabels
                    }
                } else {
                    HStack(spacing: MontraSpacing.sm) {
                        previewAvatars(source: source, destination: destination)
                        previewLabels
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 12 : 0)
            .frame(minHeight: 67)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Transfer preview: from \(fromName) to \(toName), \(amountDisplay), \(dateDisplay)")
        }
    }

    private func previewAvatars(source: Profile?, destination: Profile?) -> some View {
        HStack(spacing: MontraSpacing.sm) {
            ProfileAvatar(initial: source?.initial ?? "?", tone: source?.colorTone ?? .blue, size: 36)

            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 15))
                .foregroundColor(MontraColor.secondaryLabel)
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)

            ProfileAvatar(initial: destination?.initial ?? "?", tone: destination?.colorTone ?? .orange, size: 36)
        }
    }

    private var previewLabels: some View {
        let source = data.profiles.first(where: { $0.id == profileID })
        let destination = data.profiles.first(where: { $0.id == transferToProfileID })
        let fromName = source?.name ?? "From"
        let toName = destination?.name ?? "To"
        let amountDisplay = CurrencyFormatter.format(parsedAmount ?? 0, currency: currency)
        let dateDisplay = TxFormat.fullDate(date)
        return VStack(alignment: .leading, spacing: 2) {
            Text("\(fromName) → \(toName)")
                .font(MontraFont.body)
                .foregroundColor(MontraColor.label)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(0.75)
                .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
            Text("\(amountDisplay) · \(dateDisplay)")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        }
    }

    // MARK: - Delete section (edit mode)

    private var deleteSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            Button {
                deleteTapped()
            } label: {
                Text("Delete Transaction")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.red)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 10 : 0)
                    .frame(minHeight: 50)
                    .background(
                        RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous)
                            .fill(MontraColor.surface)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete Transaction")
            .alert("Delete Transfer?", isPresented: $showingDeleteAlert) {
                Button("Delete Transaction", role: .destructive) {
                    performDelete()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("\(deleteTransferWarning) This cannot be undone.")
            }

            if isStoredTransfer {
                Text(deleteTransferWarning)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var deleteTransferWarning: String {
        let source = editing
            .flatMap { transaction in data.profiles.first(where: { $0.id == transaction.profileID }) }?.name
            ?? "the source profile"
        let destination = editing
            .flatMap { transaction in
                transaction.transferToProfileID.flatMap { id in
                    data.profiles.first(where: { $0.id == id })?.name
                }
            } ?? "the destination profile"
        return "Deleting this transfer removes it from both \(source) and \(destination)."
    }

    // MARK: - Single-profile transfer state [57]

    private var singleProfileBlockedBody: some View {
        VStack(spacing: MontraSpacing.md) {
            ZStack {
                Circle()
                    .fill(MontraColor.fill)
                    .frame(width: 72, height: 72)
                Image(systemName: "info.circle")
                    .font(.system(size: 30))
                    .foregroundColor(MontraColor.secondaryLabel)
            }
            .accessibilityHidden(true)

            Text("Transfers Need Two Profiles")
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .multilineTextAlignment(.center)

            Text("You only have one profile right now. Add a second profile to transfer money between them.")
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, MontraSpacing.lg)
        .padding(.vertical, MontraSpacing.sm)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Pickers

    private var kindBinding: Binding<TransactionKind> {
        Binding(
            get: { kind },
            set: { newKind in changeKind(to: newKind) }
        )
    }

    @ViewBuilder
    private func pickerSheet(_ route: EditorPickerRoute) -> some View {
        switch route {
        case .category:
            EditorCategoryPicker(
                kind: TxFormat.categoryKind(for: kind) ?? .expense,
                selectedID: $categoryID
            )
        case .profile:
            EditorProfilePicker(title: "Profile", selectedID: $profileID)
        case .from:
            EditorProfilePicker(
                title: "From Profile",
                selectedID: $profileID,
                disabledID: transferToProfileID
            )
        case .to:
            EditorProfilePicker(
                title: "To Profile",
                selectedID: $transferToProfileID,
                disabledID: profileID
            )
        case .date:
            EditorDatePickerSheet(title: "Date", selection: $date)
        }
    }

    private var sheetHeight: CGFloat {
        // Hidden mirror reports the natural content height for the active state (form or
        // single-profile blocked body); until its first report use a state-aware estimate.
        if contentHeight > 0 {
            return contentHeight + topInset + headerHeight + TxSheetMetrics.detentAdjustment
        }
        return isSingleProfileBlocked ? 381.83 : estimatedFormSheetHeight
    }

    private var estimatedFormSheetHeight: CGFloat {
        let base = topInset + TxSheetMetrics.headerHeight + TxSheetMetrics.detentAdjustment
        let formCardHeight: CGFloat = 55 + 3 * 49 + 3 * 1
        let descriptionHeight: CGFloat = dynamicTypeSize.isAccessibilitySize
            ? 280
            : 15.67 + 8 + 92 + 8 + 15.67
        var content: CGFloat = 4 + 36 + 16 + formCardHeight + 16 + descriptionHeight
        if isTransfer {
            content += 16 + 67 + (dynamicTypeSize.isAccessibilitySize ? 24 : 0)
        }
        if isEditing {
            content += 16 + 50 + (isStoredTransfer ? 24 : 0)
        }
        return base + content
    }

    // MARK: - Defaults & kind switching

    private func loadDefaultsIfNeeded() {
        guard baseline == nil else { return }
        applyDefaults()
        baseline = currentSnapshot
    }

    /// Re-groups the live amount text (and the saved baseline) when the currency changes while
    /// the editor is open, keeping dirty tracking accurate.
    private func regroupAmount(for newCurrency: Currency) {
        let reformatted = CurrencyInputFormatter.liveFormat(amountText, currency: newCurrency)
        if reformatted != amountText {
            amountText = reformatted
        }
        if var snapshot = baseline {
            let reformattedBaseline = CurrencyInputFormatter.liveFormat(
                snapshot.amountText,
                currency: newCurrency
            )
            if reformattedBaseline != snapshot.amountText {
                snapshot.amountText = reformattedBaseline
                baseline = snapshot
            }
        }
    }

    private func applyDefaults() {
        let profiles = data.profiles
        if profileID == nil || !profiles.contains(where: { $0.id == profileID }) {
            profileID = profiles.first?.id
        }

        switch kind {
        case .income, .expense:
            let targetKind: CategoryKind = kind == .income ? .income : .expense
            if categoryID == nil
                || !data.categories.contains(where: { $0.id == categoryID && $0.kind == targetKind }) {
                categoryID = firstCategoryID(for: targetKind)
            }
            if kind == .income {
                lastIncomeCategoryID = categoryID
            } else {
                lastExpenseCategoryID = categoryID
            }
            transferToProfileID = nil
        case .transfer:
            ensureTransferDestination()
        }

        if let editing {
            amountText = TxFormat.editingAmountText(for: editing.amount, currency: currency)
        }
    }

    private func firstCategoryID(for targetKind: CategoryKind) -> UUID? {
        let matching = data.categories.filter { $0.kind == targetKind }
        return matching.first(where: { !$0.isSystem })?.id ?? matching.first?.id
    }

    private func ensureTransferDestination() {
        let profiles = data.profiles
        if profileID == nil || !profiles.contains(where: { $0.id == profileID }) {
            profileID = profiles.first?.id
        }
        let destinationIsValid = transferToProfileID.map { destination in
            destination != profileID && profiles.contains(where: { $0.id == destination })
        } ?? false
        if !destinationIsValid {
            transferToProfileID = profiles.first(where: { $0.id != profileID })?.id
        }
    }

    private func changeKind(to newKind: TransactionKind) {
        guard newKind != kind else { return }

        switch kind {
        case .income:
            lastIncomeCategoryID = categoryID
        case .expense:
            lastExpenseCategoryID = categoryID
        case .transfer:
            break
        }

        kind = newKind
        saveError = nil

        switch newKind {
        case .income, .expense:
            let targetKind: CategoryKind = newKind == .income ? .income : .expense
            let remembered = newKind == .income ? lastIncomeCategoryID : lastExpenseCategoryID
            if let remembered,
               let category = data.categories.first(where: { $0.id == remembered && $0.kind == targetKind }) {
                categoryID = category.id
            } else if let current = data.categories.first(where: { $0.id == categoryID && $0.kind == targetKind }) {
                categoryID = current.id
            } else {
                categoryID = firstCategoryID(for: targetKind)
            }
        case .transfer:
            ensureTransferDestination()
        }
    }

    // MARK: - Actions

    private func profileName(_ id: UUID?) -> String? {
        guard let id, let profile = data.profiles.first(where: { $0.id == id }) else { return nil }
        return profile.name
    }

    private func cancelTapped() {
        if isDirty {
            showingDiscardAlert = true
        } else {
            dismiss()
        }
    }

    private func saveTapped() {
        guard canSave, let amount = parsedAmount, let profileID else {
            if parsedAmount == nil || (parsedAmount ?? 0) <= 0 {
                amountTouched = true
            }
            return
        }
        saveError = nil
        do {
            try store.saveTransaction(
                id: editing?.id,
                kind: kind,
                amount: amount,
                date: date,
                categoryID: kind == .transfer ? nil : categoryID,
                profileID: profileID,
                transferToProfileID: kind == .transfer ? transferToProfileID : nil,
                details: details
            )
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func deleteTapped() {
        if isStoredTransfer {
            showingDeleteAlert = true
        } else {
            performDelete()
        }
    }

    private func performDelete() {
        guard let editing else { return }
        store.deleteTransaction(id: editing.id)
        dismiss()
    }

    private func addProfileFromBlocked() {
        dismiss()
        router.showProfilesTab()
    }
}

// MARK: - Previews

#Preview("Transaction Editor — New") {
    TransactionEditorView()
        .environmentObject(MontraStore.preview())
        .environmentObject(AppRouter())
}

#Preview("Transaction Editor — Edit Transfer") {
    TransactionEditorView(
        editing: SeedData.demo().transactions.first(where: { $0.kind == .transfer })
    )
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
}

#Preview("Transaction Editor — Single Profile") {
    TransactionEditorView()
        .environmentObject(
            MontraStore.preview(
                data: AppData(
                    profiles: [Profile(name: "Personal", colorTone: .blue, openingBalance: 25_000_000)],
                    categories: SeedData.defaultCategories,
                    transactions: [],
                    settings: AppSettings()
                )
            )
        )
        .environmentObject(AppRouter())
}
