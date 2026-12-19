import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - OverviewView

/// Root Overview tab: period segmented control, total wealth card with scrubbable chart,
/// income and expenses cards, and a profiles list. Navigation chrome is provided by the root.
public struct OverviewView: View {
    @EnvironmentObject private var store: MontraStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var period: OverviewPeriod = .allTime
    @State private var selectedProfileID: UUID?
    @State private var activeSheet: OverviewSheet?

    public init() {}

    public var body: some View {
        let snapshot = makeSnapshot()
        scrollContent(snapshot: snapshot)
            .background(MontraColor.background.ignoresSafeArea())
            .navigationTitle("Overview")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    addButton
                }
            }
            .sheet(item: $activeSheet) { sheet in
                sheetContent(for: sheet, snapshot: snapshot)
            }
            .onChange(of: store.data.profiles) { profiles in
                clearMissingScope(profiles)
            }
    }

    // MARK: Content

    private func scrollContent(snapshot: OverviewSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MontraSpacing.md) {
                periodControl
                wealthCard(snapshot: snapshot)
                statCards(snapshot: snapshot)
                if !snapshot.profiles.isEmpty {
                    profilesSection(snapshot: snapshot)
                }
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.sm)
            .padding(.bottom, MontraSpacing.lg)
        }
    }

    private var periodControl: some View {
        MontraSegmentedControl(
            options: OverviewPeriod.allCases,
            title: { $0.title },
            selection: $period
        )
    }

    private func wealthCard(snapshot: OverviewSnapshot) -> some View {
        OverviewWealthCard(
            summary: snapshot.summary,
            points: snapshot.points,
            period: period,
            currency: snapshot.currency,
            calendar: snapshot.calendar,
            scopeName: snapshot.scopeName,
            scopeProfile: snapshot.scopeProfile,
            onFilterTap: { activeSheet = .profileFilter }
        )
    }

    @ViewBuilder
    private func statCards(snapshot: OverviewSnapshot) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: MontraSpacing.sm) {
                incomeCard(snapshot: snapshot)
                expenseCard(snapshot: snapshot)
            }
        } else {
            HStack(alignment: .top, spacing: MontraSpacing.sm) {
                incomeCard(snapshot: snapshot)
                expenseCard(snapshot: snapshot)
            }
        }
    }

    private func incomeCard(snapshot: OverviewSnapshot) -> some View {
        OverviewStatCard(
            kind: .income,
            amount: snapshot.summary.income,
            currency: snapshot.currency
        )
    }

    private func expenseCard(snapshot: OverviewSnapshot) -> some View {
        OverviewStatCard(
            kind: .expense,
            amount: -snapshot.summary.expenses,
            currency: snapshot.currency
        )
    }

    private func profilesSection(snapshot: OverviewSnapshot) -> some View {
        OverviewProfilesSection(
            profiles: snapshot.profiles,
            balances: snapshot.balances,
            currency: snapshot.currency,
            onSelect: { router.showProfilesTab() }
        )
    }

    // MARK: Sheets

    @ViewBuilder
    private func sheetContent(for sheet: OverviewSheet, snapshot: OverviewSnapshot) -> some View {
        switch sheet {
        case .profileFilter:
            OverviewProfileSheet(
                profiles: snapshot.profiles,
                balances: snapshot.balances,
                consolidatedBalance: snapshot.consolidatedBalance,
                currency: snapshot.currency,
                selectedProfileID: $selectedProfileID
            )

        case .newTransaction:
            TransactionEditorView(editing: nil)
        }
    }

    private func clearMissingScope(_ profiles: [Profile]) {
        guard let selectedProfileID else { return }
        if !profiles.contains(where: { $0.id == selectedProfileID }) {
            self.selectedProfileID = nil
        }
    }

    // MARK: Toolbar

    /// Native SF Symbol toolbar add button, matching Transactions: `plus.circle.fill` at 26pt in
    /// Accent, centered in a 44pt hit target.
    private var addButton: some View {
        Button {
            activeSheet = .newTransaction
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 26))
                .foregroundColor(MontraColor.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Add transaction")
    }

    // MARK: Derived state

    /// Computes analytics, chart series and balances once per body evaluation and shares them
    /// with every card so rows never recompute derived values.
    private func makeSnapshot() -> OverviewSnapshot {
        let calendar = Calendar.current
        let now = Date()
        let data = store.data
        let profiles = data.profiles
        let currency = data.settings.currency

        // Ignore a scope whose profile was deleted while selected.
        let scopeID: UUID? = selectedProfileID.flatMap { id in
            profiles.contains(where: { $0.id == id }) ? id : nil
        }

        let summary = WealthAnalytics.summary(
            period: period.domainPeriod,
            profileID: scopeID,
            data: data,
            now: now,
            calendar: calendar
        )
        let points = WealthAnalytics.series(
            period: period.domainPeriod,
            profileID: scopeID,
            data: data,
            now: now,
            calendar: calendar
        )
        let balances = BalanceCalculator.balances(in: data)
        let consolidatedBalance = balances.values.reduce(Decimal(0), +)
        let scopeProfile = scopeID.flatMap { id in
            profiles.first(where: { $0.id == id })
        }
        let scopeName = scopeProfile?.name ?? "All Profiles"

        return OverviewSnapshot(
            summary: summary,
            points: points,
            balances: balances,
            consolidatedBalance: consolidatedBalance,
            profiles: profiles,
            currency: currency,
            calendar: calendar,
            scopeProfile: scopeProfile,
            scopeName: scopeName
        )
    }
}

// MARK: - OverviewSnapshot

/// Immutable derived values for one Overview render pass.
private struct OverviewSnapshot {
    let summary: ScopeSummary
    let points: [DailyPoint]
    let balances: [UUID: Decimal]
    let consolidatedBalance: Decimal
    let profiles: [Profile]
    let currency: Currency
    let calendar: Calendar
    let scopeProfile: Profile?
    let scopeName: String
}

// MARK: - OverviewSheet

/// Identifiable sheet destinations presented from Overview.
private enum OverviewSheet: String, Identifiable {
    case profileFilter
    case newTransaction

    var id: String { rawValue }
}

// MARK: - Previews

@MainActor
private enum OverviewPreviewData {
    /// First-run data: the first profile with its opening balance and no transactions.
    static func firstRunStore() -> MontraStore {
        let data = AppData(
            profiles: Array(SeedData.demo().profiles.prefix(1)),
            categories: SeedData.defaultCategories,
            transactions: [],
            settings: AppSettings()
        )
        return MontraStore.preview(data: data)
    }
}

#Preview("Overview") {
    NavigationStack {
        OverviewView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
}

#Preview("Overview — First Run") {
    NavigationStack {
        OverviewView()
    }
    .environmentObject(OverviewPreviewData.firstRunStore())
    .environmentObject(AppRouter())
}

#Preview("Overview — Dark") {
    NavigationStack {
        OverviewView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
    .preferredColorScheme(.dark)
}
