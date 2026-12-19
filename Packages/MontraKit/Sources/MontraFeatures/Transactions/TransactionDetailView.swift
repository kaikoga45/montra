import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - TxDetailValueRow

/// Read-only label/value row used inside the detail info card: Body title leading at 14pt,
/// Body secondary value trailing, 49pt tall with a full-width hairline separator between rows.
private struct TxDetailValueRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let title: String
    let value: String

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    rowTitle
                    rowValue
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 10)
            } else {
                HStack(spacing: MontraSpacing.sm) {
                    rowTitle
                    Spacer(minLength: MontraSpacing.sm)
                    rowValue
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 49)
        .accessibilityElement(children: .combine)
    }

    private var rowTitle: some View {
        Text(title)
            .font(MontraFont.body)
            .foregroundColor(MontraColor.label)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
    }

    private var rowValue: some View {
        Text(value)
            .font(MontraFont.body)
            .foregroundColor(MontraColor.secondaryLabel)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
    }
}

// MARK: - TransactionDetailView

/// Pushed transaction detail [58]: signed amount hero (Label color), subtitle and date,
/// info card, description card and a bottom-pinned Delete Transaction action. Edit opens the
/// prefilled editor sheet.
public struct TransactionDetailView: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss
    private let transactionID: UUID

    @State private var showingEditor = false
    @State private var showingTransferDeleteAlert = false
    @State private var lastKnownTransaction: MontraDomain.Transaction?

    public init(transactionID: UUID) {
        self.transactionID = transactionID
    }

    public var body: some View {
        Group {
            if let transaction = displayedTransaction {
                detailContent(transaction)
            } else {
                missingState
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .navigationTitle("Detail")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if resolvedTransaction != nil {
                    Button("Edit") {
                        showingEditor = true
                    }
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.accent)
                    .accessibilityLabel("Edit transaction")
                }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showingEditor) {
            if let transaction = resolvedTransaction {
                TransactionEditorView(editing: transaction)
            }
        }
        .alert("Delete Transfer?", isPresented: $showingTransferDeleteAlert) {
            Button("Delete Transaction", role: .destructive) {
                deleteConfirmed()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(transferDeleteMessage)
        }
        .onAppear {
            if lastKnownTransaction == nil {
                lastKnownTransaction = resolvedTransaction
            }
        }
        .onChange(of: resolvedTransaction) { updated in
            if let updated {
                lastKnownTransaction = updated
            }
        }
        .onChange(of: store.lastDeletedTransaction) { deleted in
            if let deleted, deleted.id == transactionID {
                dismiss()
            }
        }
    }

    // MARK: - Derived data

    private var resolvedTransaction: MontraDomain.Transaction? {
        store.data.transactions.first(where: { $0.id == transactionID })
    }

    /// Keeps the last resolved value visible while the pushed screen pops after a delete.
    private var displayedTransaction: MontraDomain.Transaction? {
        resolvedTransaction ?? lastKnownTransaction
    }

    private var currency: Currency {
        store.data.settings.currency
    }

    private func category(for transaction: MontraDomain.Transaction) -> MontraDomain.Category? {
        guard let categoryID = transaction.categoryID else { return nil }
        return store.data.categories.first(where: { $0.id == categoryID })
    }

    private func profile(_ id: UUID?) -> Profile? {
        guard let id else { return nil }
        return store.data.profiles.first(where: { $0.id == id })
    }

    // MARK: - Content

    private func detailContent(_ transaction: MontraDomain.Transaction) -> some View {
        let resolvedCategory = category(for: transaction)
        let source = profile(transaction.profileID)
        let destination = profile(transaction.transferToProfileID)
        let trimmedDetails = TxFormat.trimmed(transaction.details)

        return ScrollView {
            VStack(spacing: MontraSpacing.md) {
                hero(
                    transaction,
                    category: resolvedCategory,
                    source: source,
                    destination: destination
                )
                infoCard(
                    transaction,
                    category: resolvedCategory,
                    source: source,
                    destination: destination
                )
                MontraSectionLabel("Description")
                descriptionCard(trimmedDetails)
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.sm)
            .padding(.bottom, MontraSpacing.md)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            deleteButton
                .padding(.horizontal, MontraSpacing.md)
                .padding(.top, MontraSpacing.sm)
                .padding(.bottom, MontraSpacing.sm)
                .background(MontraColor.background)
        }
    }

    private func hero(
        _ transaction: MontraDomain.Transaction,
        category: MontraDomain.Category?,
        source: Profile?,
        destination: Profile?
    ) -> some View {
        let amountText = TxFormat.signedAmount(for: transaction, currency: currency)
        return VStack(spacing: 4) {
            Text(amountText)
                .font(MontraFont.largeTitle)
                .foregroundColor(MontraColor.label)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .accessibilityLabel("Amount \(amountText)")

            Text(subtitle(transaction, category: category, source: source, destination: destination))
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(TxFormat.fullDate(transaction.date))
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, MontraSpacing.sm)
    }

    private func infoCard(
        _ transaction: MontraDomain.Transaction,
        category: MontraDomain.Category?,
        source: Profile?,
        destination: Profile?
    ) -> some View {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                TxDetailValueRow(title: "Type", value: transaction.kind.displayName)
                rowDivider

                switch transaction.kind {
                case .transfer:
                    TxDetailValueRow(title: "From", value: source?.name ?? "Unknown Profile")
                    rowDivider
                    TxDetailValueRow(title: "To", value: destination?.name ?? "Unknown Profile")
                case .income, .expense:
                    TxDetailValueRow(title: "Category", value: category?.name ?? "Uncategorized")
                    rowDivider
                    TxDetailValueRow(title: "Profile", value: source?.name ?? "Unknown Profile")
                }

                rowDivider
                TxDetailValueRow(title: "Date", value: TxFormat.fullDate(transaction.date))
            }
        }
    }

    private var rowDivider: some View {
        TxRowSeparator()
    }

    private func descriptionCard(_ details: String) -> some View {
        MontraCard(padding: 14) {
            Text(details.isEmpty ? "No description" : details)
                .font(MontraFont.subhead)
                .foregroundColor(details.isEmpty ? MontraColor.secondaryLabel : MontraColor.label)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var deleteButton: some View {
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
    }

    private var missingState: some View {
        ScrollView {
            MontraEmptyState(
                icon: "questionmark.circle",
                title: "Transaction Not Found",
                message: "This transaction may have been deleted. Go back to see your remaining transactions."
            )
            .padding(.top, 80)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Presentation helpers

    private func subtitle(
        _ transaction: MontraDomain.Transaction,
        category: MontraDomain.Category?,
        source: Profile?,
        destination: Profile?
    ) -> String {
        switch transaction.kind {
        case .transfer:
            let from = source?.name ?? "Unknown Profile"
            let to = destination?.name ?? "Unknown Profile"
            return "\(from) → \(to)"
        case .income, .expense:
            let trimmedTitle = TxFormat.trimmed(transaction.title)
            let title = trimmedTitle.isEmpty ? (category?.name ?? transaction.kind.displayName) : trimmedTitle
            let profileName = source?.name ?? "Unknown Profile"
            let categoryName = category?.name ?? "Uncategorized"
            return "\(title) · \(profileName) · \(categoryName)"
        }
    }

    private var transferDeleteMessage: String {
        guard let transaction = resolvedTransaction else {
            return "Deleting this transfer removes it from both profiles. This cannot be undone."
        }
        let from = profile(transaction.profileID)?.name ?? "the source profile"
        let to = profile(transaction.transferToProfileID)?.name ?? "the destination profile"
        return "Deleting this transfer removes it from both \(from) and \(to). This cannot be undone."
    }

    // MARK: - Actions

    private func deleteTapped() {
        guard let transaction = resolvedTransaction else { return }
        if transaction.isTransfer {
            showingTransferDeleteAlert = true
        } else {
            store.deleteTransaction(id: transaction.id)
        }
    }

    private func deleteConfirmed() {
        guard let transaction = resolvedTransaction else { return }
        store.deleteTransaction(id: transaction.id)
    }
}

// MARK: - Previews

#Preview("Transaction Detail") {
    TxDetailPreviewHost()
}

@MainActor
private struct TxDetailPreviewHost: View {
    @StateObject private var store = MontraStore.preview()
    @StateObject private var router = AppRouter()

    var body: some View {
        NavigationStack {
            TransactionDetailView(
                transactionID: store.data.transactions.first(where: { $0.kind == .expense })?.id ?? UUID()
            )
        }
        .environmentObject(store)
        .environmentObject(router)
        .tint(MontraColor.accent)
    }
}
