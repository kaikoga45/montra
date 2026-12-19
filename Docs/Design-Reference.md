# Montra Design Reference — Product & Feature Principles

> Start at [`README.md`](README.md). Exact visuals/geometry/copy/states live in **`Designs/Montra.fig`** (Screens/DSL/Interactions/PRD) read via open-pencil MCP; there are no stored reference PNG exports (use MCP on demand for any temporary visual cross-check). Native UI rules: [`Visual-Parity.md`](Visual-Parity.md). Process: [`Workflow-SOP.md`](Workflow-SOP.md).

This document is intentionally **principle-level**. It explains what Montra is and how features behave; it does not duplicate pixel specs, which would drift. If this document and the design/PRD disagree, the design file wins and this document must be updated.

## 1. Identity & fundamentals

- Native iOS app (iOS 16+, SwiftUI, iPhone + iPad) for tracking accumulated wealth across independent financial profiles (e.g. Personal, Family, Business).
- **Cupertino / HIG:** large titles, native `TabView`/`NavigationStack`/`.toolbar`, grouped inset lists/cards, native sheets/alerts/pickers/switches/DatePicker/SF Symbols. No custom-drawn controls.
- **Appearance:** System (default) / Light / Dark; one token mode switch; all screens/sheets/alerts restyle together.
- **No active/default profile concept.** Profiles are independent scopes; every transaction explicitly stores its profile (and transfer destination). The Profile filter on Overview is a view scope only.
- **Derived model:** balances, period deltas, charts, breakdowns and insights are pure derived calculations from opening balances + transactions. UI never fakes arithmetic; static mock values are illustrative.
- **Single app currency:** IDR (default) or USD; no conversion. Display and validation use `CurrencyFormatter`; live amount fields use `CurrencyInputFormatter` (IDR dot grouping/no decimals; USD comma grouping + live decimals; negative sign preserved and validated). Never mix currencies.
- **App icon:** final White Bloom whale, full-bleed opaque 1024×1024 RGB (no alpha/margin/baked shadow) at `Docs/AppIcon-1024.png`; iOS applies squircle mask from one universal asset.

## 2. Navigation map

Four tab roots:
- **Overview** — wealth at a glance, period/profile scopes, chart, income/expenses, profiles preview.
- **Transactions** — searchable/filterable day-grouped ledger, category views, breakdown, detail, editor.
- **Profiles** — independent wealth scopes + create/edit/delete forms.
- **Settings** — tasks: Currency/Appearance/Categories, CSV Export/Import, Backup/Restore (design/PRD intent is iCloud Drive; current `LocalBackupService` is a local file-backed seam behind `BackupServicing` — see `Architecture.md`).

Onboarding appears before the tabs on first launch (4-page carousel → Setup). Pushed screens use native back navigation; modal tasks use native sheets with Cancel/Done.

## 3. Feature behavior fundamentals

### Overview
- Period selector: **Month / Year / All Time**, default **All Time**; selection is local view state, persists while app runs/switches tabs, independent from Transactions filter, resets on relaunch.
- Scope: profile filter pill opens searchable `Show Profile` sheet (All Profiles default + every profile with balance); re-scopes total, delta, chart, income/expenses only; profile list below always shows all profiles.
- Copy/axis/labels follow period: Month shows current month, Year current year, All Time full history with "since opening" semantics; deltas equal period income − expenses (profile deltas include transfers).
- Chart supports drag scrubbing with edge clamping (tooltip shows date/label, balance, change vs previous point; opening balance at All Time start).
- Must handle empty/first-run and no-results states.

### Transactions
- Ledger grouped by day (newest first), search field + `All | Income | Expense` mode. Search filters live across title/description/category/profile; active search results follow the design search-state composition (single flat grouped result set without day grouping, day headers, or summary/category card); no results → native No Results state with Clear Search; empty-all/empty-period/empty-mode states as designed.
- **Period is a filter, not an inline tab:** filter toolbar button (accent-tinted when any non-default filter/period is active) opens Filter sheet. Filter sheet sections: Profile picker, Category picker, **Date** single-select card, Type segmented, Clear All Filters.
- **Date filter** default **Month**, resets to Month on relaunch, independent from Overview. Options: Month, Year, All Time, Custom range… (opens Date Range sheet). Active period scopes list, summary strip, and Expense/Income by-category cards.
- **Date Range sheet:** single-select grouped list Month / Year / All Time / Last month / Last 3 months / Custom range…; Custom reveals From/To rows using native date picker; Done applies, Cancel reverts. Used from Filter custom range and Breakdown date pill.
- Modes: All shows Income/Expenses/Net summary strip; Expense shows bounded expenses-by-category card (top 3 + Other; transfers excluded from totals) + expenses-only list; Income shows income-by-category card + income-only list. View All Categories → Breakdown.
- Row swipe → native destructive Delete + Undo toast (transfer delete asks confirmation for linked pair). Row tap → Detail; Detail Edit → Editor.
- **Breakdown:** pushed from category cards; date-range pill opens Date Range sheet; scoped total, share bar, Avg/day, Top category, ranked categories, insight card; category search with No Results state. Month-over-month comparison (`vs <Month>` + insight) appears only for single-calendar-month scopes; hidden for Year/All Time/Last 3 months/multi-month custom so labels never mismatch calculation.
- **Filter/Date Range empty cards and rows** use shared Core components; sheet hugs content with native grouped style.

### Transaction Editor, Detail & pickers
- Modal sheet, native keyboard/toolbar; type selector Income/Expense/Transfer; Amount required > 0 with live formatting and inline error on invalid/negative; Category/Profile for income/expense; From/To for transfers (From ≠ To enforced; used side disabled/greyed in picker); Date picker with Today/Yesterday; optional multiline description.
- Save disabled until valid; dirty dismiss → discard confirmation; successful save dismisses and updates lists/balances/charts. Edit mode shows prefilled form + Delete Transaction (transfer pair warning); delete removes both legs atomically.
- Single-profile Transfer remains selectable but shows disabled explanation screen with Add a Profile action.
- Pickers: searchable native grouped lists with checkmarks; single-select profile/category; multi-select filters; empty/search state via shared empty state components.

### Profiles
- Root list: search + consolidated wealth card + one card per profile (avatar, name, current balance, opening + transaction count, chevron) + `+ New Profile`; no-results state under search keeps consolidated card/CTA.
- Create/Edit pushed forms: auto-assigned palette tone + initial from name (`?` when empty), never user-picked; Name required; Opening balance ≥ 0 with live formatting/negative validation; Created read-only in Edit; changing opening balance shifts complete history (explained); Delete with confirmation naming profile + transaction count; last profile cannot be deleted; duplicate names allowed.

### Categories
- Pushed from Settings; search + `Expense | Income | All` segments; grouped sections/cards with avatar, name, live transaction count; search no-results states.
- Edit mode: reorder via native drag/drop + store move; delete control per row; system Uncategorized rows cannot be deleted/renamed; New Category & Rename use native text-entry alerts — New Category has empty (Save disabled, placeholder `e.g. Groceries`) and filled (Save enabled) states, Save and keyboard Return submit, Cancel dismisses; deleting an in-use category blocked with reassign-to-Uncategorized confirmation; renaming applies everywhere.
- Pushed Categories is a full page: bottom tab bar is hidden while on Categories and restored on back to Settings.

### Settings, Export/Import, Backup/Restore
- General grouped sections: Currency (native single-select picker with exactly IDR/USD; switching to USD asks for confirmation (frame 33) and re-labels all amounts — IDR applies immediately), Categories (live count excludes system Uncategorized; default 10), Appearance (System/Light/Dark instant).
- Export CSV: sheet lists profiles + All Profiles (searchable; compact empty-results state); rows generate CSV and open native share sheet/file activity. CSV columns: `date, description, category, profile, type, amount`; transfers exported per profile legs; proper spreadsheet quoting.
- Import CSV: native file importer → loading (progress/steps/cancel writes nothing) → preview (rows found/valid/skipped reasons, target profile, duplicate choice segmented default skip duplicates, confirm count) → success or wrong-format error (expected columns guidance, nothing imported). Row-level invalid rows never block valid rows; import is atomic on confirm.
- Backup/Restore: native toggle; Back Up Now writes a versioned/checksummed archive atomically via `BackupServicing` and reports status/last backup; failure keeps the previous good backup + Retry; restore validates the archive before confirmation then replaces all data and lands on Overview. All in-flight/error/success states are represented and derived from store state.

### Onboarding
- 4-page carousel (Profiles, Track, Charts, CSV & iCloud) with Skip → Setup; native paging + native page control; illustrations are passive content.
- Setup: currency segmented picker (IDR default/USD) + first profile Name/Opening balance with live formatting; opening balance starts empty showing formatted zero placeholder (no default prefill; design 47/34 show illustrative filled/validation examples); Create disabled until valid; inline validation errors; empty name/negative balance handled; create → main app on Overview empty state.

## 4. States & search principles

- Every async operation designs loading, success, failure, and cancel-safe behavior. Every list designs populated, empty, search/no-results, and relevant filtered/segment empty states.
- Every growable list (Transactions, Profiles, Categories, all picker/multi-picker sheets, Export picker, Breakdown categories, Profile filter picker) has a search field and a No Results state with query quoted + Clear Search action.
- Empty/error/success UI uses shared Core components (`MontraEmptyState`, `MontraCompactEmptyStateCard`, native alerts/progress) — never local duplicates.
- Accessibility: labels for icon-only buttons, ≥44pt hit areas, Dynamic Type via tokens/system text styles, signs + labels not color alone.

## 5. Sample data

`SeedData.demo(now:calendar:)` is the single source for demo/preview data (default expense/income categories incl. system Uncategorized, three profiles, coordinated current/previous-month transactions and linked transfer). Its numbers must always reconcile with derived totals/balances/charts. The static design mock uses a richer illustrative dataset; the app must never copy mock numbers or fake arithmetic.
