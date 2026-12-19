# Montra Architecture

> **Status:** Authoritative contract · **Owner:** Integration
> **Platform:** iOS 16.0+, SwiftUI, iPhone and iPad, Swift 5 language mode
> **Project:** generated `Montra.xcodeproj`, app target `Montra`, local Swift package `Packages/MontraKit`
> **Start at:** [`README.md`](README.md) (docs index/sources of truth) · process: [`Workflow-SOP.md`](Workflow-SOP.md) · UI parity: [`Visual-Parity.md`](Visual-Parity.md)

Montra is a native personal-finance app for tracking accumulated wealth across independent financial profiles. This document is the contract shared by every implementation agent.

## Principles

1. **Modular monolith, one-way dependencies.** One app target, one local Swift package, library targets with a compiler-enforced DAG.
2. **Domain is pure.** `MontraDomain` has no UI, persistence, or networking. All rules and number formatting live there and are unit-tested.
3. **Single source of truth.** `MontraStore` (`MontraLibrary`, `@MainActor ObservableObject`) owns `AppData`; features read it and call intent methods. Views never perform I/O or mutate models directly.
4. **One owner per file.** Subagents edit only files in their assigned directory. Integration owns the manifest, xcodeproj generator, app target, and docs.
5. **Performance.** Balances, analytics and filters are pure derived functions. Cache derived values per screen in `@State`/view-model computed properties, never recompute per row. Use `LazyVStack`/`List`. Persistence writes are atomic and happen off the main actor.
6. **UI/UX → Core → Feature flow.** Screen design is created in `Designs/Montra.fig`; open-pencil metadata is mapped into shared tokens/components in `MontraDesignSystem` + `Docs/Visual-Parity.md`, and the `DSL ↔ Core — 1:1 mapping` frame in `Montra.fig` mirrors Core components 1:1; feature agents compose screens only from Core components/specs (requesting missing shared patterns from Core first) and never hand-roll custom controls or local duplicates.
7. **Scalability.** Any list that can grow to N (profiles, categories, transactions, pickers, export picker, breakdown rows) has a search field and a No Results state.
8. **Native Cupertino.** SwiftUI `NavigationStack`, `TabView`, `List`/`Form`, `.sheet`, `.confirmationDialog`, `.alert`, `ShareLink`/`UIActivityViewController`, SF Symbols. No custom UI controls or custom navigation chrome. Tokens map to Montra design tokens.

## Target map

```
MontraDomain          pure models, formatters, analytics, validation, CSV codec, seed data
MontraData            JSON persistence, backup archive service, file-backed backup
MontraLibrary         MontraStore (@MainActor), AppRouter, AppTab, ToastMessage
MontraDesignSystem    tokens, shared SwiftUI components
MontraFeatures        all feature views + lightweight feature state
Montra (app target)   MontraApp, Info.plist, Assets.xcassets
```

Dependency graph (strict, no cycles):

```
MontraDomain  <──  MontraData  <──  MontraLibrary  <──  MontraFeatures  <──  Montra (app)
MontraDomain  <──  MontraDesignSystem  <──  MontraFeatures
```

- `MontraDomain`: imports Foundation only (CoreGraphics/CryptoKit allowed). No UIKit/SwiftUI.
- `MontraData`: imports Foundation, `MontraDomain`.
- `MontraLibrary`: imports Foundation, Combine, `MontraDomain`, `MontraData`.
- `MontraDesignSystem`: imports SwiftUI, UIKit, CoreGraphics (token constants), `MontraDomain`.
- `MontraFeatures`: imports SwiftUI, UIKit, Charts, UniformTypeIdentifiers, Combine, Foundation, `MontraDomain`, `MontraLibrary`, `MontraDesignSystem`.
- `Montra` app target imports `MontraFeatures`, `MontraLibrary` only.

## Domain contract (`MontraDomain`)

All types `public`, value types `Sendable`, `Codable`, `Hashable` where reasonable.

```swift
public enum Currency: String, Codable, CaseIterable, Sendable { case idr = "IDR", usd = "USD" }
public enum AppearancePreference: String, Codable, CaseIterable, Sendable { case system, light, dark }
public enum CategoryKind: String, Codable, CaseIterable, Sendable { case income, expense }
public enum PaletteTone: String, Codable, CaseIterable, Sendable { case blue, orange, purple, green, red, pink }

public struct Profile: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var colorTone: PaletteTone
    public var openingBalance: Decimal // >= 0
    public var createdAt: Date
}

public struct Category: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: CategoryKind // income | expense
    public var isSystem: Bool // Uncategorized fallback
}

public enum TransactionKind: String, Codable, CaseIterable, Sendable { case income, expense, transfer }

public struct Transaction: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var kind: TransactionKind
    public var amount: Decimal          // always > 0
    public var date: Date
    public var title: String
    public var details: String          // description text, "" when none
    public var categoryID: UUID?        // income/expense only
    public var profileID: UUID          // income/expense profile; transfer source profile
    public var transferToProfileID: UUID? // transfer destination only
    public var createdAt: Date
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var currency: Currency
    public var appearance: AppearancePreference
    public var backupEnabled: Bool
    public var lastBackupAt: Date?
}

public struct AppData: Codable, Equatable, Sendable {
    public var profiles: [Profile]
    public var categories: [Category]
    public var transactions: [Transaction]
    public var settings: AppSettings
    public var schemaVersion: Int
}
```

Default settings: IDR, System, backupEnabled true, lastBackupAt nil, schemaVersion 1.

### Domain utilities (exact names are part of the contract)

```swift
public enum CurrencyFormatter {
    public static func format(_ amount: Decimal, currency: Currency) -> String
    // IDR: "Rp1.450.000", negative "-Rp1.450.000"; USD: "$1,200.00", negative "-$500.00"
    public static func signed(_ amount: Decimal, currency: Currency) -> String
    // "+Rp6.800.000", "-Rp84.200", "+$1,200.00"
    public static func parse(_ text: String, currency: Currency) -> Decimal?
    public static func abs(_ amount: Decimal, currency: Currency) -> String
}

public enum Period: String, CaseIterable, Codable, Hashable, Sendable {
    case month, year, allTime
    public var displayName: String // "Month", "Year", "All Time"
    public var scopeLabel: String // "this month", "this year", "since opening"
}

public struct DateRange: Equatable, Hashable, Sendable { public var start: Date; public var end: Date }

/// Single-select options shared by the Transactions Filter DATE card and the Date Range sheet (63/79).
public enum DateRangePreset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case month, year, allTime, lastMonth, last3Months
    public var id: String { rawValue }
    public var title: String // "Month", "Year", "All Time", "Last month", "Last 3 months"
    /// Calendar range; nil means unbounded (All Time).
    public func range(containing date: Date, calendar: Calendar) -> DateRange?
    /// Detail text: "Dec 1 – Dec 31, 2026", "Jan 1 – Dec 31, 2026", "All transactions", "Nov 2026", "Oct – Dec 2026".
    public func subtitle(containing date: Date, calendar: Calendar) -> String
    public static func matching(range: DateRange, containing date: Date, calendar: Calendar) -> DateRangePreset?
}

/// Transactions period filter state (default .month). `.custom` covers custom dates and quick ranges (Last month / Last 3 months).
public enum TransactionDateFilter: Equatable, Sendable {
    case month, year, allTime, custom(DateRange)
    /// nil = unbounded (All Time / no date restriction).
    public func range(containing date: Date, calendar: Calendar) -> DateRange?
    public var isDefault: Bool { self == .month }
}

public enum PeriodCalculator { // calendar-aware, injectable Calendar/Date
    /// nil for .allTime (unbounded).
    public static func range(for period: Period, containing date: Date, calendar: Calendar) -> DateRange?
    public static func previousMonthRange(containing date: Date, calendar: Calendar) -> DateRange
    public static func endOfDay(for date: Date, calendar: Calendar) -> Date
}

public enum BalanceCalculator {
    public static func balance(for profileID: UUID, in data: AppData) -> Decimal
    public static func balances(in data: AppData) -> [UUID: Decimal]
    public static func consolidatedBalance(in data: AppData) -> Decimal
}

public struct TransactionFilter: Equatable, Hashable, Sendable {
    public var query: String = ""
    public var profileIDs: Set<UUID>? = nil
    public var categoryIDs: Set<UUID>? = nil
    public var from: Date? = nil // inclusive calendar-day lower bound; nil = unbounded
    public var to: Date? = nil // inclusive calendar-day upper bound; nil = unbounded
    public var kind: TransactionKind? = nil
    public var includeTransfers: Bool = true
    public init(query: String = "", profileIDs: Set<UUID>? = nil, categoryIDs: Set<UUID>? = nil, from: Date? = nil, to: Date? = nil, kind: TransactionKind? = nil, includeTransfers: Bool = true)
    public func matches(_ transaction: Transaction, data: AppData) -> Bool
    public func filter(_ transactions: [Transaction], data: AppData) -> [Transaction]
    // Transactions filter derives from/to from `TransactionDateFilter.range(containing:calendar:)`; All Time => nil/nil (unbounded).
}

public enum TransactionGrouping {
    public static func groupedByDay(_ transactions: [Transaction], calendar: Calendar) -> [(day: Date, transactions: [Transaction])] // newest day first, newest transaction first
}

public struct DailyPoint: Identifiable, Equatable, Sendable { public var date: Date; public var balance: Decimal }
public struct ScopeSummary: Equatable, Sendable {
    public var totalWealth: Decimal; public var periodChange: Decimal; public var income: Decimal; public var expenses: Decimal
    public var periodLabel: String // "this month" / "this year" / "since opening"
}
public enum WealthAnalytics {
    public static func summary(period: Period, profileID: UUID?, data: AppData, now: Date, calendar: Calendar) -> ScopeSummary
    // .month: current calendar month, .year: current calendar year, .allTime: full history.
    public static func series(period: Period, profileID: UUID?, data: AppData, now: Date, calendar: Calendar) -> [DailyPoint]
    // daily closing balances for the period, derived from openings + transactions up to each day.
    // .allTime returns daily closing balances from the earliest activity (earliest profile createdAt / transaction) through today; the chart aggregates axis ticks to years.
}

public struct BreakdownRow: Identifiable, Equatable, Sendable {
    public var id: UUID? // category id, nil for Other/Uncategorized group
    public var name: String
    public var amount: Decimal // positive magnitude
    public var share: Double // 0...1 of total
    public var tone: PaletteTone
    public var transactionCount: Int
}
public struct Breakdown: Equatable, Sendable {
    public var total: Decimal // unfiltered range total (positive magnitude)
    public var rows: [BreakdownRow] // display rows: sorted largest first; filtered by searchText when non-empty
    public var topRows: [BreakdownRow] // unfiltered top 3 + aggregated "Other" for compact card (53/62)
    public var othersTotal: Decimal // sum folded into the "Other" row (0 when ≤3 categories)
    public var allRows: [BreakdownRow] // every unfiltered row, sorted largest first
    public var searchText: String // trimmed search applied to `rows` ("" when unfiltered)
    public var filteredBySearch: Bool // true when `rows` is filtered by a non-empty query
}
public struct ExpenseInsights: Equatable, Sendable {
    public var averagePerDay: Decimal
    public var topCategory: BreakdownRow?
    public var previousMonthTotal: Decimal
    public var deltaFromPreviousMonth: Decimal // negative = spent less
}
public enum BreakdownAnalytics {
    // `searchText` filters only `Breakdown.rows`; total/topRows/othersTotal/allRows always describe the full unfiltered range.
    public static func breakdown(kind: CategoryKind, transactions: [Transaction], categories: [Category], range: DateRange?, searchText: String = "") -> Breakdown
    public static func expenseInsights(transactions: [Transaction], categories: [Category], range: DateRange, data: AppData, calendar: Calendar) -> ExpenseInsights
    public static func incomeBreakdown(transactions: [Transaction], categories: [Category], range: DateRange?) -> Breakdown
}
```

CSV import/export (Montra format v1: `date,description,category,profile,type,amount`; ISO-8601 dates; type ∈ income|expense|transfer; transfers exported as two legs for profile export; signed amounts). Implement `CSVCodec` and `CSVImportPlanner`:

```swift
public struct CSVExportResult: Sendable { public var csv: String; public var rowCount: Int; public var fileDisplayName: String }
public enum CSVCodec {
    public static func export(_ data: AppData, profileIDs: Set<UUID>? = nil) -> CSVExportResult // nil = all profiles
}
public struct CSVImportIssue: Identifiable, Equatable, Sendable { public var id: String; public var rowNumber: Int; public var reason: String }
public struct CSVImportPlan: Equatable, Sendable {
    public var fileName: String; public var rowsFound: Int; public var validCount: Int; public var duplicateCount: Int
    public var issues: [CSVImportIssue]; public var targetProfileID: UUID?; public var newTransactions: [Transaction]
    public var importCount: Int // newTransactions.count - duplicateCount if skipDuplicates else newTransactions.count
    public var skippedCount: Int { issues.count }
}
public enum CSVImportPlanner {
    public static func plan(csvText: String, fileName: String, data: AppData, targetProfileID: UUID?, skipDuplicates: Bool) throws -> CSVImportPlan
    public static func apply(_ plan: CSVImportPlan, skipDuplicates: Bool, to data: AppData) -> [Transaction] // returns transactions to append
}
```

Profile colour rule: first unused tone in `PaletteTone.allCases` order blue, orange, purple, green, red, pink; cycles when exhausted (`ProfileColorAssigner.nextTone(used:)`). Initial = first letter uppercased, `?` when trimmed empty.

`SeedData.demo(now:calendar:) -> AppData` (for previews and `-demo` launch argument): Personal/Family/Business profiles with opening balances 25_000_000 / 8_000_000 / 5_000_000, palette tones blue/orange/purple; categories Food, Housing, Transport, Shopping, Utilities, Entertainment, Health, Education (expense) and Salary, Freelance (income), plus a system Uncategorized category per kind (12 total; 10 non-system). Include coordinated demo transactions: Salary 6_800_000 (today, Personal), expenses per categories summing 2_140_000, transfer 500_000 Personal→Family Dec 12, etc. Numbers must derive consistently from formulas even if they differ from the static mock data.

## Data contract (`MontraData`)

```swift
public protocol AppDataPersisting: Sendable { // actor recommended
    func load() async throws -> AppData?
    func save(_ data: AppData) async throws
}

public actor FileAppDataStore: AppDataPersisting { public init(directory: URL? = nil) } // Application Support/Montra/app-data.json, atomic write

public struct BackupArchive: Codable, Equatable, Sendable { public var formatVersion: Int; public var createdAt: Date; public var checksum: String; public var payload: AppData }
public protocol BackupServicing: Sendable {
    func isAvailable() async -> Bool
    func backup(_ data: AppData) async throws -> Date // returns completion timestamp
    func restore() async throws -> AppData
    var lastBackupDate: Date? { get async }
}
public actor LocalBackupService: BackupServicing { public init(directory: URL? = nil) }
// Writes a checksummed backup archive under Application Support/Montra/Backups (iCloud-ready protocol seam; simulator/demo). Replaceable by an iCloud Drive implementation.
```

## Library contract (`MontraLibrary`)

```swift
public enum AppTab: Hashable, Sendable { case overview, transactions, profiles, settings }

@MainActor public final class AppRouter: ObservableObject {
    @Published public var selectedTab: AppTab = .overview
    public init()
    public func showProfilesTab()
}

public struct ToastMessage: Identifiable, Equatable, Sendable { public var id = UUID(); public var text: String; public var actionTitle: String? }

@MainActor public final class MontraStore: ObservableObject {
    @Published public private(set) var data: AppData
    @Published public private(set) var isLoading: Bool
    @Published public var toast: ToastMessage?
    @Published public private(set) var isBackingUp: Bool
    @Published public var backupMessage: String? // failure/last action message
    @Published public var lastDeletedTransaction: Transaction?

    public init(data: AppData = .init(profiles: [], categories: SeedData.defaultCategories, transactions: [], settings: .init()), persistence: AppDataPersisting, backups: BackupServicing)
    public static func live() -> MontraStore // production store using FileAppDataStore + LocalBackupService
    public convenience init() // equivalent to live()
    public static func preview(data: AppData = SeedData.demo()) -> MontraStore // in-memory persistence/backup; never touches disk
    public static func previewEmpty() -> MontraStore
    public static let backupFailureMessage: String // inline copy when backup fails
    public func load() async
    public func loadDemoIfNeeded(now: Date = Date(), calendar: Calendar = .current) async // -demo: seeds only when no profiles exist
    public func flushPendingWrites() async

    // Profiles
    @discardableResult public func addProfile(name: String, openingBalance: Decimal) throws -> Profile
    public func updateProfile(_ profile: Profile) throws
    public func deleteProfile(id: UUID) throws // throws if last profile; removes transactions & transfer pairs
    public func validateProfileName(_ name: String) -> String? // nil = valid; empty => "Name can't be empty."
    public func canDeleteProfile(id: UUID) -> Bool

    // Categories
    @discardableResult public func addCategory(name: String, kind: CategoryKind) throws -> Category
    public func renameCategory(id: UUID, name: String) throws
    public func deleteCategory(id: UUID) throws // in-use throws MontraStoreError.categoryInUse(transactionCount:)
    public func reassignAndDeleteCategory(id: UUID) // moves its transactions to Uncategorized(kind) then deletes
    public func transactionCount(categoryID: UUID) -> Int
    public func uncategorizedID(for kind: CategoryKind) -> UUID?
    public func moveCategory(id: UUID, before targetID: UUID?) throws // same-kind user categories; system categories stay last; nil target = end

    // Transactions
    @discardableResult public func saveTransaction(id: UUID?, kind: TransactionKind, amount: Decimal, date: Date, categoryID: UUID?, profileID: UUID, transferToProfileID: UUID?, details: String) throws -> Transaction
    public func deleteTransaction(id: UUID) // stores lastDeletedTransaction for Undo
    public func undoDeleteLastTransaction()

    // Settings / backup / import / export
    public func setCurrency(_ currency: Currency)
    public func setAppearance(_ appearance: AppearancePreference)
    public func setBackupEnabled(_ enabled: Bool)
    public func performBackup() async
    public func restoreFromBackup() async throws
    public func exportCSV(profileIDs: Set<UUID>?) -> CSVExportResult
    public func planImport(csvText: String, fileName: String, targetProfileID: UUID?, skipDuplicates: Bool) throws -> CSVImportPlan
    public func commitImport(_ plan: CSVImportPlan, skipDuplicates: Bool) -> Int
}

public enum MontraStoreError: LocalizedError, Equatable, Sendable { case emptyName, invalidAmount, lastProfile, categoryInUse(transactionCount: Int), notFound, duplicateNotAllowed }
```

Every mutation validates first, updates `data`, and schedules persistence off the main actor; writes are chained (each `Task` awaits the previous one and saves its captured snapshot) so the file always ends with the latest state. Invalid input uses `MontraStoreError` or validation helpers.

## Design system contract (`MontraDesignSystem`)

Public tokens: `MontraColor` (background, surface, label, secondaryLabel, tertiaryLabel, separator, accent, green, red, orange, purple, teal, pink, segmentBackground, fill, onAccent; plus `color(for: PaletteTone)`), `MontraFont` (largeTitle, title, headline, body, subhead, footnote, caption, tab — all regular 400 by default, plus weight helpers `MontraFont.<style>(_ weight:)` for measured exceptions), `MontraSpacing` (xs 4, sm 8, md 16, lg 24, xl 32), `MontraRadius` (card 16, control 10, small 8, pill 999). Colors are dynamic `Color`s matching the Light/Dark token values in the **`DSL` page of `Designs/Montra.fig`** (collection `Montra/Color`) and the hex values in `MontraColor.swift`; exact numbers live in the design/source, not in `Design-Reference.md`.

Public components:
- `ProfileAvatar(initial: String, tone: PaletteTone, size: CGFloat = 36)`
- `PaletteDot(tone: PaletteTone, size: CGFloat = 10)`
- `MontraCard<Content: View>` (surface, radius 16, padding 16; `init(padding: CGFloat = MontraSpacing.md, content:)`)
- `MontraPrimaryButton(title: String, isEnabled: Bool = true, action: () -> Void)` (accent filled, height 50, radius 10, white body text; disabled Fill + secondary label)
- `MontraSecondaryButton(title: String, isEnabled: Bool = true, action: () -> Void)` (surface fill, radius 16, height 50, accent body text; disabled 0.5 opacity + secondary label)
- `MontraTextButton(title: String, isEnabled: Bool = true, color: Color = MontraColor.accent, action: () -> Void)` (centered body text button, 44pt min height)
- `MontraSectionLabel(_ title: String)` / `MontraSectionLabel(text: String)` (Footnote 13 regular secondary, uppercase, `.isHeader`)
- `MontraSearchField(text: Binding<String>, placeholder: String)` (36pt, fill background, radius 10, 16pt magnifier, 22pt clear button when non-empty, accent focus border)
- `MontraSegmentedControl<Value: Hashable>(options: [Value], title: (Value) -> String, selection: Binding<Value>)` (thin wrapper over native SwiftUI `Picker(...).pickerStyle(.segmented)`, token tint; also a trailing-closure `init(options:selection:title:)`)
- `MontraEmptyState(icon: String = "magnifyingglass", title: String = "No Results", message: String, buttonTitle: String? = nil, action: (() -> Void)? = nil)` (large shared empty state — 72pt circle, Title 22 regular, Subhead 15, 50pt surface button)
- `MontraCompactEmptyStateCard(icon: String = "magnifyingglass", title: String = "No Results", message: String, buttonTitle: String = "Clear Search", action: @escaping () -> Void)` (compact no-results card for sheets/lists — 48pt circle, Subhead 15 title, Footnote 13 message, 36pt Fill button)
- `MontraSheetHeader(title: String, leadingTitle: String = "Cancel", trailingTitle: String = "Done", trailingEnabled: Bool = true, onLeading: @escaping () -> Void, onTrailing: @escaping () -> Void)` (44pt-tall header row, 16pt horizontal padding; leading/trailing native text `Button`s with 44pt hit areas, Accent text; disabled trailing uses tertiary label; an empty trailing title renders a 36×36 clear placeholder; centered Headline title; convenience `init(title:leadingTitle:onLeading:)` for leading-only headers)
- `MontraValueRow(title: String, value: String, showsChevron: Bool = false, valueColor: Color = MontraColor.secondaryLabel, chevronColor: Color = MontraColor.tertiaryLabel, titleColor: Color = MontraColor.label, minHeight: CGFloat = 49)` (49pt row, 14pt horizontal padding, body 17 regular, 16×16 chevron)
- `MontraUndoToast(text: String, actionTitle: String = "Undo", action: @escaping () -> Void)` (single shared undo banner wrapper, native Button action)

Feature views may compose screen-specific content from SwiftUI primitives + tokens + existing Core wrappers; shared patterns/tokens still belong in `MontraDesignSystem` first — never duplicate a shared component locally (see `Visual-Parity.md` §1.4 and §3). `MontraPressableButtonStyle` and `MontraPreviewContainer` are behavior/preview helpers, not visual components. The `DSL` page's `DSL ↔ Core — 1:1 mapping` frame is the 1:1 catalogue of these Core components plus native/feature classifications; keep it synchronized whenever a component is added, changed, or removed.

## Features contract (`MontraFeatures`)

Public entry points (must be named exactly):
- `public struct MontraRootView: View` — reads `@EnvironmentObject var store: MontraStore` and `@EnvironmentObject var router: AppRouter`. If `store.isLoading` show ProgressView; if `store.data.profiles.isEmpty` show `OnboardingView()`; otherwise `TabView(selection: $router.selectedTab)` with Overview, Transactions, Profiles, Settings tabs (SF Symbols: chart.bar.xaxis / list.bullet / person.2 / gearshape; labels Overview, Transactions, Profiles, Settings). Applies `.preferredColorScheme(colorScheme(for: store.data.settings.appearance))` (System → nil, Light/Dark override) and `.tint(MontraColor.accent)`. Supports the `-startTab overview|transactions|profiles|settings` QA launch hook (applied once the tab bar appears). Toolbar `.navigationTitle` style per screen (large title where designed).
- `public struct OnboardingView: View` — 4-page carousel (Profiles, Track, Charts, CSV & iCloud) with Skip → Setup form (currency IDR/USD, name, opening balance, validation, Create Profile).
- `public struct OverviewView: View` — period Picker `Month | Year | All Time` default **All Time** (view `@State`, independent from Transactions date filter, not persisted); profile scope picker (`Show Profile` sheet); scrubbable chart with period-aware axis labels/copy.
- `public struct TransactionsView: View` — filter `TxFilters` with `dateFilter: TransactionDateFilter = .month` (no inline period tabs); filter button accent-tinted when any non-default date/profile/category/type filter is active; Filter sheet DATE single-select list (Month/Year/All Time/Custom range…); `BreakdownView` uses the shared Date Range sheet (Month/Year/All Time/Last month/Last 3 months/Custom range…).
- `public struct ProfilesView: View`
- `public struct CategoriesView: View` (pushed from Settings; search, Expense/Income/All segments, edit mode, rename/create alerts, in-use reassign)
- `public struct SettingsView: View` — Categories row count excludes system Uncategorized categories (10 categories for the default set: 8 expense + 2 income).
- `public struct BreakdownView: View` (pushable from Transactions; needs store; `init(kind: CategoryKind = .expense)`)
- `public struct TransactionEditorView: View` (sheet; `init(editing: Transaction? = nil)`) — add/edit income/expense/transfer.
- `public struct TransactionDetailView: View` (pushed detail; `init(transactionID: UUID)`) — read-only detail with Edit → editor and Delete Transaction.
- Additional picker/detail helper views are internal to `MontraFeatures`.

Features may not import `MontraData`; get `MontraStore` and `AppRouter` via `@EnvironmentObject`. App target injects them.

## App target (`Montra/`)

- `MontraApp.swift` (`@main`): builds `MontraStore.live()`, `AppRouter`, sets `store.load()` on appear/task, root `MontraRootView().environmentObject(store).environmentObject(router)`.
- Support `-demo` launch argument: if present and no persisted data, load `SeedData.demo(...)` into the store so screenshots/QA show populated screens.
- `Info.plist`, `Assets.xcassets` (AppIcon from `Docs/AppIcon-1024.png`, AccentColor `#007AFF`; light/dark appearance handled by SwiftUI).
- Bundle id `id.kpvendor.Montra`, DEVELOPMENT_TEAM `9FW5BSB866`, automatic signing, iOS 16.0, iPhone+iPad portrait/landscape.

## Parallel agent ownership

| Owner | Files |
|---|---|
| `integration` | `Packages/MontraKit/Package.swift`, `Montra/`, `Scripts/`, `Montra.xcodeproj/`, `README.md`, `Docs/` |
| `core` | `Packages/MontraKit/Sources/MontraDomain/**`, `MontraData/**`, `MontraLibrary/**`, `Tests/**` |
| `design` | `Packages/MontraKit/Sources/MontraDesignSystem/**` |
| `transactions` | `Packages/MontraKit/Sources/MontraFeatures/Transactions/**`, `TransactionEditor/**`, `Breakdown/**` |
| `overview` | `Packages/MontraKit/Sources/MontraFeatures/Overview/**` |
| `profiles` | `Packages/MontraKit/Sources/MontraFeatures/Profiles/**` |
| `categories` | `Packages/MontraKit/Sources/MontraFeatures/Categories/**` |
| `settings` | `Packages/MontraKit/Sources/MontraFeatures/Settings/**` |
| `onboarding` | `Packages/MontraKit/Sources/MontraFeatures/Onboarding/**`, `Root/**` |

No agent edits another owner's files. Shared types go through contracts above. Integration regenerates the Xcode project and runs the final build/tests. Before QA is delegated, each feature owner must pass the pre-QA native-UI & metadata compliance audit in `Docs/Visual-Parity.md` §7 (`Docs/Engineering-Standards.md` §6) and report CLEAN; the orchestrator (parity reviewer) personally checks the results first, and the change does not proceed to QA until CLEAN + personal review pass.
