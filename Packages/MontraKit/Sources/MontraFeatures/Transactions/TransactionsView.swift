import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI
import UIKit

// MARK: - TransactionsView

/// Root Transactions tab: search, All / Income / Expense modes, summary or category card,
/// day-grouped swipe-to-delete list and entry points to filters, editor, detail and breakdown.
public struct TransactionsView: View {
    @EnvironmentObject private var store: MontraStore

    @State private var query = ""
    @State private var filters = TxFilters()
    @State private var isSearchActive = false
    @State private var activeSheet: TxSheet?
    @State private var showUndoToast = false
    @State private var undoToastToken = UUID()
    @State private var pendingTransferDelete: MontraDomain.Transaction?
    @State private var showingTransferDeleteAlert = false
    @State private var hidesTabBarForPushedRoute = false
    @State private var qaOpenDetail = false
    @State private var qaOpenBreakdown = false

    public init() {}

    public var body: some View {
        Group {
            if store.data.transactions.isEmpty {
                emptyAllState
            } else {
                transactionsList
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .navigationTitle("Transactions")
        .navigationBarTitleDisplayMode(.large)
        .toolbar { toolbarContent }
        .toolbar(hidesTabBarForPushedRoute ? .hidden : .visible, for: .tabBar)
        .overlay(alignment: .bottom) { undoToastOverlay }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .editor:
                TransactionEditorView(editing: nil)
            case .filters:
                TxFilterSheet(filters: $filters)
            }
        }
        .alert(
            "Delete Transfer?",
            isPresented: $showingTransferDeleteAlert,
            presenting: pendingTransferDelete
        ) { transaction in
            Button("Delete Transaction", role: .destructive) {
                confirmTransferDelete(transaction)
            }
            Button("Cancel", role: .cancel) {
                pendingTransferDelete = nil
            }
        } message: { transaction in
            Text(transferDeleteMessage(for: transaction))
        }
        .onChange(of: store.lastDeletedTransaction) { deleted in
            if let deleted, !deleted.isTransfer {
                presentUndoToast()
            }
        }
        .onChange(of: store.data.profiles) { profiles in
            let validIDs = Set(profiles.map(\.id))
            if !filters.profileIDs.isSubset(of: validIDs) {
                filters.profileIDs.formIntersection(validIDs)
            }
        }
        .onChange(of: store.data.categories) { categories in
            let validIDs = Set(categories.map(\.id))
            if !filters.categoryIDs.isSubset(of: validIDs) {
                filters.categoryIDs.formIntersection(validIDs)
            }
        }
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if args.contains("-qaOpenFilter") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { activeSheet = .filters }
                }
                if args.contains("-qaOpenEditor") {
                    if args.contains("-qaBlocked") {
                        for profile in store.data.profiles.dropFirst() {
                            try? store.deleteProfile(id: profile.id)
                        }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { activeSheet = .editor }
                }
                if args.contains("-qaOpenDetail") { qaOpenDetail = true }
                if args.contains("-qaOpenBreakdown") { qaOpenBreakdown = true }
            }
        }
    }

    // MARK: - Derived data

    private var data: AppData { store.data }
    private var currency: Currency { data.settings.currency }
    private var calendar: Calendar { .current }
    private var trimmedQuery: String { TxFormat.trimmed(query) }
    private var isSearching: Bool { isSearchActive || !query.isEmpty }

    private var filteredTransactions: [MontraDomain.Transaction] {
        filters.transactionFilter(query: query).filter(data.transactions, data: data)
    }

    private var sections: [(day: Date, transactions: [MontraDomain.Transaction])] {
        TransactionGrouping.groupedByDay(filteredTransactions, calendar: calendar)
    }

    private var summary: (income: Decimal, expenses: Decimal) {
        var income: Decimal = 0
        var expenses: Decimal = 0
        for transaction in filteredTransactions {
            switch transaction.kind {
            case .income: income += transaction.amount
            case .expense: expenses += transaction.amount
            case .transfer: break
            }
        }
        return (income, expenses)
    }

    private var categoryBreakdown: Breakdown? {
        guard let kind = filters.mode.categoryKind else { return nil }
        return BreakdownAnalytics.breakdown(
            kind: kind,
            transactions: filteredTransactions,
            categories: data.categories,
            range: nil,
            searchText: ""
        )
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarTrailing) {
            if isSearching {
                Button("Cancel") {
                    endSearch()
                }
                .font(MontraFont.body)
                .foregroundColor(MontraColor.accent)
                .accessibilityLabel("Cancel search")
            } else {
                filterButton

                Button {
                    activeSheet = .editor
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 26))
                        .foregroundColor(MontraColor.accent)
                }
                .accessibilityLabel("Add transaction")
            }
        }
    }

    /// Native SF Symbol toolbar button in a 44pt hit target; Accent-tinted when any non-default
    /// profile, category, date or type filter is active, otherwise Label-tinted.
    private var filterButton: some View {
        let isActive = filters.activeFilterCount > 0
        return Button {
            activeSheet = .filters
        } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 17))
                .foregroundColor(isActive ? MontraColor.accent : MontraColor.label)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(
            isActive
                ? "Filter transactions, \(filters.activeFilterCount) active"
                : "Filter transactions"
        )
    }

    // MARK: - Empty all state [10]

    private var emptyAllState: some View {
        ScrollView {
            VStack(spacing: MontraSpacing.md) {
                MontraEmptyState(
                    icon: "banknote",
                    title: "No Transactions Yet",
                    message: "When you add income or expenses, they will appear here — grouped by day, newest first."
                )

                MontraPrimaryButton(title: "+ Add Transaction") {
                    activeSheet = .editor
                }
                .padding(.horizontal, MontraSpacing.lg)
                .frame(maxWidth: 252)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 150)
            .padding(.bottom, MontraSpacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MontraColor.background)
    }

    // MARK: - List

    private var transactionsList: some View {
        List {
            headerControlsRow
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

            if filteredTransactions.isEmpty {
                emptyResultsRow
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                if trimmedQuery.isEmpty {
                    dayRows
                } else {
                    searchResultRows
                }
                bottomSpacerRow
            }
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 1)
        .scrollContentBackground(.hidden)
        .background(MontraColor.background)
        .scrollDismissesKeyboard(.interactively)
        .navigationDestination(for: TxRoute.self) { route in
            pushedDestination {
                switch route {
                case .detail(let id):
                    TransactionDetailView(transactionID: id)
                case .breakdown(let kind):
                    BreakdownView(kind: kind)
                }
            }
        }
        .navigationDestination(isPresented: $qaOpenDetail) {
            pushedDestination {
                if let id = data.transactions.first?.id { TransactionDetailView(transactionID: id) }
            }
        }
        .navigationDestination(isPresented: $qaOpenBreakdown) {
            pushedDestination {
                BreakdownView(kind: .expense)
            }
        }
    }

    /// Applies native tab-bar visibility at the destination boundary as well as inside the
    /// pushed screens, and restores the tab bar when the pushed page is popped.
    private func pushedDestination<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .toolbar(.hidden, for: .tabBar)
            .onAppear { hidesTabBarForPushedRoute = true }
            .onDisappear { hidesTabBarForPushedRoute = false }
    }

    // MARK: - Header controls

    /// Search, type segment, optional results count and summary/category card stacked with
    /// measured 8pt gaps (16pt for the empty-results state) inside a single List row so SwiftUI
    /// List row/section defaults cannot add hidden spacing.
    private var headerControlsRow: some View {
        VStack(alignment: .leading, spacing: headerControlSpacing) {
            MontraSearchField(text: $query, placeholder: "Search transactions")
                .simultaneousGesture(
                    TapGesture().onEnded {
                        if !isSearchActive { isSearchActive = true }
                    }
                )

            MontraSegmentedControl(
                options: TxListMode.allCases,
                title: { $0.title },
                selection: $filters.mode
            )

            if !trimmedQuery.isEmpty && !filteredTransactions.isEmpty {
                resultsCountRow
            }

            if trimmedQuery.isEmpty && !filteredTransactions.isEmpty {
                if filters.mode == .all {
                    let totals = summary
                    TxSummaryStripCard(
                        income: totals.income,
                        expenses: totals.expenses,
                        currency: currency
                    )
                } else if let kind = filters.mode.categoryKind, let breakdown = categoryBreakdown {
                    TxCategoryCard(kind: kind, breakdown: breakdown, currency: currency)
                }
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.bottom, headerBottomPadding)
    }

    private var headerControlSpacing: CGFloat {
        filteredTransactions.isEmpty ? MontraSpacing.md : MontraSpacing.sm
    }

    private var headerBottomPadding: CGFloat {
        if filteredTransactions.isEmpty { return MontraSpacing.md }
        if !trimmedQuery.isEmpty { return MontraSpacing.sm }
        return 0
    }

    private var resultsCountRow: some View {
        let count = filteredTransactions.count
        let noun = count == 1 ? "result" : "results"
        return HStack {
            Text("\(count) \(noun) for \"\(trimmedQuery)\"")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
            Spacer(minLength: 0)
        }
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Day rows

    /// Non-search ledger: day headers + per-day grouped cards.
    @ViewBuilder
    private var dayRows: some View {
        ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
            dayHeaderRow(section.day)
            ForEach(Array(section.transactions.enumerated()), id: \.element.id) { index, transaction in
                transactionRow(
                    transaction,
                    isFirst: index == 0,
                    isLast: index == section.transactions.count - 1
                )
            }
        }
    }

    /// Search results [16]: no day headers and one flat grouped card across every matching
    /// day, with `isFirst`/`isLast` and 1pt separators spanning the whole filtered result list.
    @ViewBuilder
    private var searchResultRows: some View {
        let matches = sections.flatMap(\.transactions)
        ForEach(Array(matches.enumerated()), id: \.element.id) { index, transaction in
            transactionRow(
                transaction,
                isFirst: index == 0,
                isLast: index == matches.count - 1
            )
        }
    }

    private func dayHeaderRow(_ day: Date) -> some View {
        Text(TxFormat.dayHeader(day, calendar: calendar).uppercased())
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.sm)
            .padding(.bottom, MontraSpacing.sm)
            .background(MontraColor.background)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Empty results [09]

    @ViewBuilder
    private var emptyResultsRow: some View {
        Group {
            if !trimmedQuery.isEmpty {
                MontraEmptyState(
                    icon: "magnifyingglass",
                    title: "No Results",
                    message: "No transactions match \"\(trimmedQuery)\". Try a different search, or clear the search and filters to see everything.",
                    buttonTitle: "Clear Search"
                ) {
                    clearSearchAndFilters()
                }
            } else if filters.hasChipFilters {
                MontraEmptyState(
                    icon: "magnifyingglass",
                    title: "No Results",
                    message: "No transactions match the selected filters. Clear the filters to see everything.",
                    buttonTitle: "Clear Filters"
                ) {
                    filters.clearChipFilters()
                }
            } else if filters.mode != .all {
                MontraEmptyState(
                    icon: "tray",
                    title: "No Results",
                    message: modeOnlyEmptyMessage,
                    buttonTitle: "Show All Transactions"
                ) {
                    filters.mode = .all
                }
            } else {
                MontraEmptyState(
                    icon: "calendar",
                    title: "No Transactions",
                    message: "There are no transactions in this period. Show all time to see every transaction.",
                    buttonTitle: "Show All Time"
                ) {
                    filters.dateFilter = .allTime
                }
            }
        }
        .padding(.top, 120)
        .padding(.bottom, 24)
    }

    private var modeOnlyEmptyMessage: String {
        switch filters.mode {
        case .income:
            return "There is no income in this view. Switch to All to see every transaction."
        case .expense:
            return "There are no expenses in this view. Switch to All to see every transaction."
        case .all:
            return "There are no transactions in this view."
        }
    }

    private func transactionRow(_ transaction: MontraDomain.Transaction, isFirst: Bool, isLast: Bool) -> some View {
        let category = transaction.categoryID.flatMap { id in
            data.categories.first(where: { $0.id == id })
        }
        let source = data.profiles.first(where: { $0.id == transaction.profileID })
        let destination = transaction.transferToProfileID.flatMap { id in
            data.profiles.first(where: { $0.id == id })
        }
        let label = rowAccessibilityLabel(
            for: transaction,
            category: category,
            source: source,
            destination: destination
        )

        return TxPushLink(value: .detail(transaction.id), accessibilityLabel: label) {
            VStack(spacing: 0) {
                TxTransactionRow(
                    transaction: transaction,
                    category: category,
                    sourceProfile: source,
                    destinationProfile: destination,
                    categories: data.categories,
                    currency: currency
                )
                .background(TxRowSurfaceBackground(isFirst: isFirst, isLast: isLast))

                if !isLast {
                    TxRowSeparator()
                }
            }
            .padding(.horizontal, MontraSpacing.md)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                requestDelete(transaction)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(MontraColor.red)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var bottomSpacerRow: some View {
        Color.clear
            .frame(height: 28)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    // MARK: - Undo toast

    @ViewBuilder
    private var undoToastOverlay: some View {
        if showUndoToast {
            MontraUndoToast(text: "Transaction deleted", actionTitle: "Undo") {
                undoLastDelete()
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.bottom, MontraSpacing.sm)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: undoToastToken) {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    showUndoToast = false
                }
            }
        }
    }

    // MARK: - Actions

    private func requestDelete(_ transaction: MontraDomain.Transaction) {
        if transaction.isTransfer {
            pendingTransferDelete = transaction
            showingTransferDeleteAlert = true
        } else {
            store.deleteTransaction(id: transaction.id)
        }
    }

    private func confirmTransferDelete(_ transaction: MontraDomain.Transaction) {
        store.deleteTransaction(id: transaction.id)
        pendingTransferDelete = nil
    }

    private func transferDeleteMessage(for transaction: MontraDomain.Transaction) -> String {
        let from = data.profiles.first(where: { $0.id == transaction.profileID })?.name ?? "the source profile"
        let to = transaction.transferToProfileID
            .flatMap { id in data.profiles.first(where: { $0.id == id })?.name } ?? "the destination profile"
        return "Deleting this transfer removes it from both \(from) and \(to). This cannot be undone."
    }

    private func presentUndoToast() {
        undoToastToken = UUID()
        withAnimation(.easeOut(duration: 0.2)) {
            showUndoToast = true
        }
    }

    private func undoLastDelete() {
        withAnimation(.easeInOut(duration: 0.2)) {
            showUndoToast = false
        }
        store.undoDeleteLastTransaction()
    }

    private func endSearch() {
        query = ""
        isSearchActive = false
        hideKeyboard()
    }

    private func clearSearchAndFilters() {
        query = ""
        filters = TxFilters()
        isSearchActive = false
        hideKeyboard()
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    // MARK: - Accessibility

    private func rowAccessibilityLabel(
        for transaction: MontraDomain.Transaction,
        category: MontraDomain.Category?,
        source: Profile?,
        destination: Profile?
    ) -> String {
        let amount = TxFormat.signedAmount(for: transaction, currency: currency)
        let date = TxFormat.fullDate(transaction.date)
        switch transaction.kind {
        case .transfer:
            let from = source?.name ?? "Unknown Profile"
            let to = destination?.name ?? "Unknown Profile"
            return "\(transaction.title), transfer from \(from) to \(to), \(amount), \(date)"
        case .income, .expense:
            let title = TxFormat.trimmed(transaction.title)
            let profileName = source?.name ?? "Unknown Profile"
            let categoryName = category?.name ?? "Uncategorized"
            var parts: [String] = [
                transaction.kind.displayName,
                title.isEmpty ? categoryName : title,
                profileName,
                categoryName,
                amount,
                date,
            ]
            if TxFormat.showsDetails(transaction) {
                parts.append(TxFormat.trimmed(transaction.details))
            }
            return parts.joined(separator: ", ")
        }
    }
}

// MARK: - Previews

#Preview("Transactions") {
    NavigationStack {
        TransactionsView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
}

#Preview("Transactions — Empty") {
    NavigationStack {
        TransactionsView()
    }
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
