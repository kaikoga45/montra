# Montra — OpenCode Project Instructions & Orchestrator Handover

> Scope: everything in the current Montra project folder `Apps/Montra/` (workspace-relative) plus the sibling design source `Designs/Montra.fig`; paths in this file are relative to the workspace root that contains `Apps/` and `Designs/` — never hardcode machine-specific absolute paths. `Apps/Montra/AGENTS.md` is the project instruction/handover file. OpenCode combines instruction files (global + nested; there is no override). Start sessions in `Apps/Montra` or register this file via `instructions` so it is loaded; edits to nested instruction files are not auto-reloaded into already-open sessions, so re-read after edits.
> This is a durable operating manual, not a status report: it intentionally contains no live progress snapshot. After reading this, always start with `Docs/README.md` for the docs index and source-of-truth hierarchy; inspect the repo, QA reports, and simulator/device state for current progress.

---

## 0. TL;DR for the new orchestrator

1. **You are the orchestrator.** You own workflow, docs, design changes (open-pencil MCP), delegation, personal pre-QA review, QA gating, integration, and the final report. **Implementation is done by subagents.** Do not edit feature code yourself except for docs/design/orchestration tooling unless the user explicitly asks.
2. **Mandatory pipeline:** Idea → PRD/Interactions → DSL/Core → UI pages & states (incl. empty/loading/error/success/validation/disabled/picker/dark) → user approval → Core mapping (open-pencil MCP metadata → `Docs/Visual-Parity.md` + `MontraDesignSystem`) → feature delegation → **per-feature pre-QA native-UI & metadata compliance audit (CLEAN/NOT CLEAN) + your personal review** → **independent QA two-pass audit** → fixes/re-audit until clean → **integration build/tests/device install/smoke** → docs close-out. Full detail: `Docs/Workflow-SOP.md`.
3. **Native Apple UI only.** Mock drawings express intent; implement controls with stock SwiftUI/UIKit components or existing `MontraDesignSystem`/Core wrappers. Never hand-draw segmented controls, alerts, switches, pickers, page dots, toolbar `+` circles, sheet chrome, etc. Exact geometry/typography/colors/copy come from **open-pencil MCP metadata** for `Designs/Montra.fig` — never guessed from PNGs/screenshots.
4. **Docs are principle-based, not pixel tables.** Exact values live in `Montra.fig` via MCP and in Core components. Whenever docs are edited, notify every relevant subagent and require them to **actually read** the files before continuing (no hollow acknowledgements).
5. **Simulator discipline:** use ONLY existing preferred simulator **iPhone 17 Pro — `DD330DAD-32C8-418D-886C-ED53BAACEE0A`**; follow the `ios-simulator-udid` skill. Never create/boot/erase simulators. All simulator/device runtime commands (`simctl`, install/launch, UI checks, `xcodebuild test`, `ios-deploy`) must be wrapped in `Scripts/sim-lock.sh <command...>` to serialize agents. Parallel builds need unique derived-data paths. QA and integration never run simultaneously; only integration installs on the physical device.
6. **Definition of done:** never declare a feature or release done until the current round's pre-QA native-UI/metadata compliance audits are CLEAN, your personal review of the changes passes, independent QA reports CLEAN with every finding (P0–P3, including lowest) fixed or explicitly accepted, and final integration build/tests/smoke pass with device install completed or honestly reported pending. Verify actual state from the repo/QA reports — this file never stores progress.

---

## 1. Product summary

- **Montra:** native iOS personal-finance app for tracking accumulated wealth across independent financial profiles (e.g. Personal, Family, Business). iOS 16+, SwiftUI, iPhone + iPad, portrait-first, Swift 5 language mode, no third-party dependencies.
- **Currency:** single app-wide currency: IDR (default) or USD. No conversion. IDR `Rp48.290.500` (dot grouping, no decimals, negative `-Rp…`); USD `$48,290.50` (comma grouping, 2 decimals). Display/validation via `CurrencyFormatter`; live amount fields via `CurrencyInputFormatter` (IDR dot grouping; USD comma grouping + live decimals; **leading minus preserved/validated**; unicode minus normalized).
- **No active/default profile concept.** Profiles are independent scopes; transactions carry explicit profile IDs; transfers are linked pairs.
- **Derived model:** balances, period deltas, charts, breakdowns, counts all derive from opening balances + transactions. **Never hardcode mock numbers** or fake arithmetic. `SeedData.demo(now:calendar:)` is the preview/`-demo` source.
- **App icon:** full-bleed opaque 1024×1024 RGB White Bloom (`Docs/AppIcon-1024.png`), no alpha/margin/baked shadow; iOS applies squircle mask; single universal asset (no separate Dark/Tinted icon assets).
- **Bundle ID:** `id.kpvendor.Montra`; **Development team:** `9FW5BSB866`; signing identity: `Apple Development: Kai Koga (8AQ8CCCA5P)` (note: `8AQ8CCCA5P` is the identity hash, **NOT** the team).
- **Design source of truth:** `Designs/Montra.fig` (workspace-relative; pages: `Screens`, `DSL`, `Interactions`, `PRD`, `App Icon`). Do not keep stored reference PNG folders/exports — they can go stale. For a quick visual cross-check, use open-pencil MCP on demand (`export_image`) into `Apps/Montra/.build/renders/<owner>/` and delete it when done; MCP metadata remains the sole source for exact values/copy/states.

---

## 2. Repository map & common commands

```
Apps/Montra/
├── AGENTS.md                     ← this file
├── README.md                     quick start + commands + workflow summary
├── Docs/                         authoritative docs (read Docs/README.md first)
├── Montra/                       app target (MontraApp.swift, Info.plist, Assets.xcassets)
├── Packages/MontraKit/
│   ├── Package.swift
│   ├── Sources/
│   │   ├── MontraDomain/         pure models, formatters, analytics, CSV, SeedData
│   │   ├── MontraData/           FileAppDataStore, BackupArchive, LocalBackupService
│   │   ├── MontraLibrary/        MontraStore, AppRouter, environment
│   │   ├── MontraDesignSystem/   Core UI: tokens + shared native-wrapper components
│   │   └── MontraFeatures/       feature views by owner folder
│   └── Tests/                    MontraDomainTests + MontraLibraryTests
├── Montra.xcodeproj/             GENERATED — never hand-edit project.pbxproj
├── Scripts/
│   ├── generate_xcodeproj.py     project generator (team 9FW5BSB866 already set)
│   └── sim-lock.sh               fcntl.flock serializer for shared simulator/device commands
└── DerivedData/ .build/          build output (gitignored)
```

Design repo side:
```
Designs/Montra.fig               design source of truth (open-pencil MCP)
```

### Essential commands (run from `Apps/Montra` unless noted)
```sh
# Regenerate project after adding/removing app-target files under Montra/
python3 Scripts/generate_xcodeproj.py

# Simulator build (pure compile; no simulator lock needed; use a unique derived-data path per agent/owner; `.build/verify` is reserved for integration's final build)
xcodebuild -project Montra.xcodeproj -scheme Montra -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$TMPDIR/opencode/dd-<owner>" CODE_SIGNING_ALLOWED=NO build

# Feature package compile (unique derived path per agent)
(cd Packages/MontraKit && xcodebuild -scheme MontraFeatures \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$TMPDIR/opencode/dd-<owner>" \
  build CODE_SIGNING_ALLOWED=NO)

# Tests (touch shared simulator → WRAP IN sim-lock.sh; unique derived-data path)
Scripts/sim-lock.sh sh -c "cd Packages/MontraKit && xcodebuild test -scheme MontraKit-Package \
  -destination 'platform=iOS Simulator,id=DD330DAD-32C8-418D-886C-ED53BAACEE0A' \
  -derivedDataPath \"\$TMPDIR/opencode/dd-tests\" \
  CODE_SIGNING_ALLOWED=NO"

# Simulator runtime command example (always via sim-lock)
Scripts/sim-lock.sh xcrun simctl install DD330DAD-32C8-418D-886C-ED53BAACEE0A \
  "$TMPDIR/opencode/dd-<owner>/Build/Products/Debug-iphonesimulator/Montra.app"
Scripts/sim-lock.sh xcrun simctl launch DD330DAD-32C8-418D-886C-ED53BAACEE0A id.kpvendor.Montra -demo
Scripts/sim-lock.sh xcrun simctl ui DD330DAD-32C8-418D-886C-ED53BAACEE0A content_size accessibility-large
# restore afterwards: content_size large

# Device detection + Release build + install (detect/install touch the device → wrap in sim-lock; build itself is pure compile)
Scripts/sim-lock.sh ios-deploy --detect
xcodebuild -project Montra.xcodeproj -scheme Montra -configuration Release \
  -destination 'id=02631438814c87619504152c0441f808c895fc9f' \
  -derivedDataPath .build/device-install -allowProvisioningUpdates build
# install on Kai (iPhone X, iOS 16.7.16) via ios-deploy (devicectl was unreliable; add full binary path if not in PATH)
Scripts/sim-lock.sh ios-deploy --id 02631438814c87619504152c0441f808c895fc9f \
  --bundle .build/device-install/Build/Products/Release-iphoneos/Montra.app --no-wifi
```
- If Kai is not connected, build Release for `generic/platform=iOS` with `-allowProvisioningUpdates` and report install pending; do not fake install.
- Never hand-edit `Montra.xcodeproj/project.pbxproj`; regenerate. New Swift files under `Packages/` are picked up by SPM; app-target files under `Montra/` need generator rerun.

### Parallel work / shared resources (critical)
- **Simulator rule:** only the existing preferred simulator `DD330DAD-32C8-418D-886C-ED53BAACEE0A`; follow the `ios-simulator-udid` skill; never create/boot/erase other simulators.
- Parallel **builds**: allowed only with **unique derived-data path per agent/owner**. Do not share `.build/verify`; that is integration's exclusive final path.
- Shared **simulator/device runtime**: single shared resource. Every `xcrun simctl`, install/launch/terminate/uninstall, screenshot/UI interaction, `content_size` change, `xcodebuild test`, and `ios-deploy` must run inside `Scripts/sim-lock.sh <command...>`. For multi-step flows wrap the whole sequence: `Scripts/sim-lock.sh sh -c '… && …'`.
- `sim-lock.sh` takes an exclusive `flock` on `/private/tmp/montra-simulator-device.lock`, prints `[sim-lock] acquired`, `execvp`s the command, releases on exit/crash. It does not pick a UDID — always pass preferred UDID.
- **Phase exclusivity:** feature remediation agents finish & report before QA gets simulator; QA and integration never concurrent; only integration installs on physical device. Agents must clean up temporary QA bundles/harnesses and restore simulator `content_size` to `large`.
- **Render & cache hygiene:** ad-hoc runtime screenshots, QA renders, preview images, harnesses, logs and caches go only inside the current Montra project folder (`Apps/Montra/`, e.g. `.build/renders/<owner>/`) — never write any images/renders/caches into the shared `Designs/` folder (source `.fig` files only) or other projects' folders. Delete temp render/harness/cache artifacts when no longer needed, before reporting completion.

---

## 3. Documentation map & authority (read `Docs/README.md` first)

| Doc | Role |
|---|---|
| `Docs/README.md` | **Entry point**: reading order, which doc answers what, 5 authorities, conflict resolution, docs maintenance/propagation SOP |
| `Docs/Workflow-SOP.md` | End-to-end SOP §0–§3 (Phases 1–9), states checklist, Core mapping, pre-QA compliance, staged QA, integration, DoD |
| `Docs/Architecture.md` | Authoritative code contract: module graph, Domain/Data/Library/DesignSystem/Features contracts, ownership |
| `Docs/Visual-Parity.md` | Principle-based native UI contract: non-negotiables, MCP metadata rule, Mock→native mapping, content rows vs controls, allowed differences, verification gates |
| `Docs/Design-Reference.md` | Principle-level product/feature summary & behavior fundamentals (not an authority; no pixel tables) |
| `Docs/Engineering-Standards.md` | Code/UI/process standards, §2.1 parallel work, Dynamic Type/sheets/runtime spacing rules, mandatory gates |
| `Docs/Gitflow.md` | Gitflow branching (`main`/`develop`, feature/bugfix/release/hotfix/support), release tagging, back-merge, remote/publish hygiene |
| `Docs/Release-Template.md` | Plain-language PR/release titles and shared `Summary`/`Highlights`/`Notes` body format |
| `Apps/Montra/README.md` | Quick start, build/run, demo mode, ownership, pipeline summary, simulator rule, parallel lock |

**Source-of-truth order / conflicts (five authorities, mirroring `Docs/README.md`):** (1) `Designs/Montra.fig` via open-pencil MCP for visual/UX truth; (2) PRD/Interactions pages inside `Montra.fig` for product requirements; (3) `Docs/Architecture.md` for APIs/modules/ownership; (4) `Docs/Visual-Parity.md` for native-UI/mock mapping/allowed differences; (5) `Docs/Workflow-SOP.md` + `Docs/Engineering-Standards.md` for process/gates. `Docs/Design-Reference.md` is a principle-level summary that must be corrected when it drifts. Code is never authority to silently change product truth: report mismatches with file:line, then fix code or record an explicit allowed difference in `Visual-Parity.md` §6 and update docs. Never silently pick a side: flag the conflict, update the stale doc in the same change, or ask the user.

**Docs-change propagation SOP:** after every docs edit, notify all relevant subagents and require them to **actually read** the files with the read tool before continuing; acknowledgements must reflect content. No agent works from stale docs. Docs must stay general/fundamental; per-screen pixel specs belong in `Montra.fig`/Core code, not markdown.

---

## 4. Design workflow, open-pencil MCP & design file

- **open-pencil MCP** is required to read/edit `Designs/Montra.fig`. The OpenPencil desktop app must be running with `Montra.fig` open (background is fine); MCP server must be enabled in OpenCode (subagents inherit tools). Do not rely on whichever document is active or hardcode document IDs — use `list_documents` → the document whose `path` **ends with** `Designs/Montra.fig` → its `document_id`, then `list_pages` for current page IDs (`Screens`, `DSL`, `Interactions`, `PRD`, `App Icon`).
- Use `find_nodes` / `get_node` / `query_nodes` / `get_jsx` for exact geometry/fills/fontSize/fontWeight/copy; use `export_image` only for an on-demand visual cross-check (export into `Apps/Montra/.build/renders/<owner>/` and delete afterward — never store exports in `Designs/`; stored previews go stale and are never a source of values). Save can hit a 20s RPC timeout while still writing — check file mtime; don't parallel-edit the design file.
- **Screens page:** light frames numbered 01–81 (#51 unused) plus matching dark clones (`D…`, `DARK · …`, including `80`/`81` New Category Alert empty/filled and their dark clones) and `35 Dark Proof`. Frame layout convention: 940pt pitch (852 frame + 88 gap), caption at frame y+856, light frames contiguous then dark clones in same feature order, section height = last caption bottom + 24. All bottom sheets use native inset-grouped style (`Background` sheet, `Surface` cards/rows; no white-sheet/gray-cards inversion). Do not treat counts/captions as frozen — re-read via MCP.
- **DSL page:** Foundations tokens + component catalogue + the visible **`DSL ↔ Core — 1:1 mapping`** frame (1:1 catalogue of Core `MontraDesignSystem` components, native OS mappings, and feature composites such as `TransactionRow` = `TxTransactionRow`). Reconcile DSL entries and the mapping frame whenever Core components are added, changed, or removed.
- **Design file docs:** PRD/Interactions/DSL captions stay in sync with screen/state reality; when changing product behavior, update PRD/Interactions too (not only markdown).
- **Allowed differences vs mock:** system OS chrome (iOS 26 Liquid Glass toolbar/tab bar, sheet corners/grabber, native segmented/wheel picker/alerts); 393 mock vs 402 iPhone 17 Pro width; runtime derived data/variable row content; native SF/SF Pro vs mock vectors/Inter. Everything else (content layout, spacing, weights, colors, copy, states) should match MCP metadata/Core rules.
- **If open-pencil MCP is unavailable, times out, or returns an error:** retry briefly; if still unavailable, stop and report the blocker (or use only already-approved existing artifacts for read-only visual cross-checks) — never guess numbers from PNGs/screenshots and never fabricate metadata. Do not parallel-edit the design document; save before delegating.

---

## 5. Orchestrator operating model & delegation

### 5.1 Roles / folder ownership (strict — one owner per folder)
| Role | Ownership | Notes |
|---|---|---|
| orchestrator / integration | `Scripts/`, `Montra/`, `Montra.xcodeproj`, `Packages/MontraKit/Package.swift`, `README.md`, `Docs/`, `AGENTS.md`, `Designs/` via MCP | You own docs/design/delegation/gates/final integration; Integration subagent does final build/test/install/smoke & doc/reference close-out |
| core | `Sources/MontraDomain/**`, `MontraData/**`, `MontraLibrary/**`, `Tests/**` | Pure domain, storage, store; domain tests mandatory |
| design system | `Sources/MontraDesignSystem/**` (Core UI) | Tokens + shared native wrappers (`MontraSegmentedControl` wraps native `Picker(.segmented)`, `MontraCard`, `MontraSearchField`, `MontraSheetHeader`, buttons, `MontraValueRow`, `MontraEmptyState`, `MontraCompactEmptyStateCard`, `MontraUndoToast`, `ProfileAvatar`, `PaletteDot`, etc.) |
| overview | `MontraFeatures/Overview/**` | Overview 01–41, 60, 67; default period `.allTime`; chart/months/years; profile sheet |
| transactions / editor / breakdown | `MontraFeatures/Transactions/**`, `TransactionEditor/**`, `Breakdown/**` | List, filter/Date Range sheets, detail, editor pickers, breakdown; one owner session owns all three folders |
| profiles | `MontraFeatures/Profiles/**` | Profiles list/edit/create/alerts/discard/delete |
| categories | `MontraFeatures/Categories/**` | Categories list/filter/edit mode/reorder/alerts |
| onboarding / root | `MontraFeatures/Onboarding/**`, `Root/**` | Carousel + Setup + Root tabs (native TabView) |
| settings caretaker | `MontraFeatures/Settings/**` | Reuse existing caretaker session `ses_d7af3eb0bffeLCZ4mabkKb2OrW` while it is usable; if it is unrecoverable, spawn a new caretaker and record its session ID in the list below |
| QA | read-only across repo; reports P0–P3 with file:line; never edits other owners' files | Reuse same QA session across rounds (`ses_d7c0444f4ffeQkg1QuwIswsFYk`); reports are delivered through that session |

Existing owner subagent sessions (reuse these by `sessionID`; verify by continuing the session):
- Core `ses_d7c4d6ce0ffePi7IUUWA6Bu9dv`
- DesignSystem `ses_d7c4d6cdfffe1g6aKdVaHpE0l4`
- Overview `ses_d7c2d049effd0H6XDBXw9yAzq7`
- Transactions/Editor/Breakdown `ses_d7c2d049effeB3pVEgspJUAFPo`
- Profiles `ses_d7c2d049cffdElR45woSVO0s9K`
- Categories `ses_d7c2d0493ffeYGve271w50b40L`
- Onboarding/Root `ses_d7c2d0492ffekglLCEsi1kLAle`
- Settings caretaker `ses_d7af3eb0bffeLCZ4mabkKb2OrW`
- Integration `ses_d7c4e0af2ffeDkoZKZdvjV40lV`
- QA `ses_d7c0444f4ffeQkg1QuwIswsFYk`

A session is **usable** if it can be resumed/continued with `sessionID`. Treat it as **unrecoverable** if it cannot be resumed/expired, belongs to the wrong role/owner, or repeatedly fails; then note the reason in the delegation note, create a replacement, and record its `sessionID` in this list. A user-requested fresh start is also allowed. If an `AGENTS.md` change cannot be applied to an already-open session (nested instruction edits are not auto-reloaded), starting a fresh session for that follow-up is an allowed exception — note why.

### 5.2 Delegation & follow-up prompt checklist (feature, QA, integration, caretaker)
0. **Reuse the existing owner subagent session for every delegation/follow-up.** Use the owner session listed in §5.1 with the same `sessionID` for follow-ups, fixes, re-audits, QA, and integration rounds; verify usability by continuing that session with the subagent tool. Do not spawn a duplicate owner agent while the session is usable; only create one if no owner session exists or the existing session is unrecoverable (see §5.1), note why in the delegation note, and record a replacement ID. Run only one active task per owner session at a time — queue or await the current run before sending overlapping work. Every follow-up must still require actual re-read of changed docs/`AGENTS.md`; if an `AGENTS.md` change cannot be applied to a reused session, a fresh session is an allowed exception (note why).
1. Read `Docs/README.md` (index), then its reading order: `Workflow-SOP.md` → `Architecture.md` → `Visual-Parity.md` → `Design-Reference.md` → `Engineering-Standards.md`, plus root `README.md` (actually read, not assume; order may be adapted to task but every relevant doc must be read).
2. Exact screen IDs/states; use open-pencil MCP metadata only; any on-demand MCP export is visual cross-check only (delete after use); never guess numbers; report blocker if MCP fails.
3. Stock Apple/SwiftUI controls or existing Core wrappers only; no custom-drawn controls/chrome; Core-first for shared patterns; no local duplicates.
4. Complete behavior/data/validation: derived data never faked; implement all applicable states (empty/loading/error/success/validation/disabled/search/picker), copy, accessibility labels, Dynamic Type, and light/dark parity.
5. Only edit owned folder(s); no Docs/other folders; no commits unless user asks (when asked follow `Docs/Gitflow.md`).
6. Build with unique derived-data path; all simulator/device commands via `Scripts/sim-lock.sh`; follow `ios-simulator-udid` on the preferred simulator only; never create simulators; restore content size, clean up QA bundles, and delete temp renders/harnesses/caches when no longer needed. Ad-hoc renders only inside `Apps/Montra` (e.g. `.build/renders/<owner>/`); never write renders/caches into shared `Designs/` (source `.fig` files only).
7. After implementation, run a separate **pre-QA native-UI & metadata compliance audit** of every owned file; report component → native/Core wrapper → MCP metadata table + **CLEAN / NOT CLEAN**; fix findings before reporting.
8. **QA delegation:** independent, read-only QA on that same existing session; staged re-test (targeted prior findings first, full sweep only after targeted pass); every finding P0–P3 incl. lowest with file:line evidence/measurements; QA never edits owner files; runtime commands via `sim-lock.sh`, preferred simulator, cleanup. Retrieve QA reports/verdict from the QA session (no persisted file path is assumed).
9. **Integration delegation:** final gates in §7 and `Workflow-SOP.md` Phase 9: regenerate project if needed, simulator build, package tests via `sim-lock.sh`, clean `-demo` smoke, docs/reference close-out, device Release build/install if connected, honest report.
10. For docs changes: notify agents and require actual re-read (see §3).

### 5.3 Failure handling / remediation loop
- When QA or review finds defects: analyze **why** it failed (missing rule, ambiguous doc, duplicated pattern, tooling/OS gap), write prevention rule into the right general principle doc (`Visual-Parity.md`, `Engineering-Standards.md`, `Workflow-SOP.md`, `Architecture.md`), then re-delegate to owning agent(s) with exact evidence/measurements; re-run pre-QA compliance if code changes; re-delegate QA; repeat until clean.
- Never patch another owner's folder yourself (except docs/design; or explicit caretaker if no owner session exists).
- Do not accept hollow “acknowledged” replies after doc edits; require actual `read` + summary of relevant rules.
- Every QA finding P0–P3 including lowest must be fixed or explicitly accepted with rationale; unclear → ask user, don't assume.
- **Staged QA:** after fixes, run a quick targeted re-test of each prior finding + directly touched patch first and report per-finding PASS/FAIL; if anything fails, return to owners without spending an hour on a full sweep. Run the full regression/parity/Dynamic Type/build-test sweep only once targeted re-test passes, then issue the final verdict.

---

## 6. Architecture/product decisions to preserve

- **Modules DAG:** `MontraDomain < MontraData < MontraLibrary < MontraFeatures < Montra`; `MontraDomain < MontraDesignSystem < MontraFeatures`; app imports only `MontraFeatures` + `MontraLibrary`.
- **`MontraStore` (`@MainActor ObservableObject`)** single source of truth; features use `@EnvironmentObject store/router`; no I/O/mutations in views; persistence off-main via `FileAppDataStore`; backup `LocalBackupService` (local archive; protocol seam for real iCloud Drive, not implemented).
- **Domain contracts (exact signatures/seed formulas in `Docs/Architecture.md`):** `Period { month, year, allTime }`; `DateRangePreset { month, year, allTime, lastMonth, last3Months }`; `TransactionDateFilter { month, year, allTime, custom(DateRange) }`; `PeriodCalculator.range` returns nil for allTime; `WealthAnalytics.summary/series` handle allTime; `CurrencyFormatter`/`CurrencyInputFormatter`; `SeedData.demo` is the single demo source (derived numbers, never hardcoded mock values).
- **Overview:** period Month/Year/All Time, default **All Time**; view-local state resetting on relaunch, independent from Transactions; `Show Profile` sheet (All Profiles default); deltas = income − expenses (profile includes transfers); scrubbing tooltip; exact geometry/typography in design metadata and Core.
- **Transactions:** **no inline period tabs**; period is a filter in the Filter sheet, default Month resetting on relaunch; Filter DATE single-select Month/Year/All Time/Custom range…; Date Range sheet offers Month/Year/All Time/Last month/Last 3 months/Custom then custom From/To native date picker (also used by Breakdown); filter button native SF Symbol accent-tinted when non-default. Ledger is day-grouped newest first with mode-specific summary/category card; **active search results follow the design search-state presentation (single flat result set without default day grouping/summary card)**; row amounts use the design's Label styling (not semantic colors unless specified); summary/category cards, separators, spacing, rows, and all empty/no-results/period/mode/filter-only states follow metadata/Core.
- **Breakdown:** shared Date Range sheet; scopes Month/Year/All Time/Last month/Last 3 months/Custom; comparison (`vs <Month>` + insight) and insight calculations only for single-calendar-month scopes; hidden for Year/All Time/Last 3 months/multi-month; All Time uses unbounded breakdown + full history day count.
- **Editor/Detail:** live formatted amount incl. minus validation; Category/Profile pickers (native circular-plus SF Symbol action, compact empty cards), single-profile Transfer blocked explanation state (not disabled segment), native wheel date picker, nav header Save only, discard alert, transfer pair delete warning.
- **Profiles:** auto-color assignment, initial from name (`?` empty), no active profile; live name/opening balance validation; delete confirm; search/no-results.
- **Categories:** Expense/Income/All filter; edit mode native drag/reorder via `MontraStore.moveCategory(id:before:)`, minus delete, grip; rename/new/in-use alerts; system Uncategorized protected **per kind**; **Settings count excludes system categories**.
- **Settings:** Currency (IDR/USD confirm), Appearance (System/Light/Dark), Export CSV (profile/All picker + share), Import CSV flow (loading/preview/success/error; duplicate-choice segmented; atomic; invalid rows skipped), local Backup/Restore (loading/failure/off/restore confirm). All sheets native inset-grouped, content-hugging with dynamic detents, single native bottom clearance; exact values/calibration live in Core/design metadata.
- **Onboarding:** 4-page carousel with native page control; Setup currency segmented picker + first profile Name/Opening balance; **opening balance starts empty showing formatted zero placeholder — no illustrative prefill**; negative/empty validation; Create disabled until valid; create lands on empty Overview.
- **Shared UI state/design rules:** native inset-grouped sheet polarity (`Background` sheet + `Surface` cards); context-based shared empty state (large vs compact); Dynamic Type accessibility sizes wrap/stack/grow without overlap while default metadata layout is preserved; header actions never overlap; shared patterns live in Core; keep `DSL ↔ Core` 1:1 mapping in sync.

---

## 7. Build & verification gates

Every release candidate must satisfy these gates; re-run them and report actual results (never copy a previous snapshot):

- **Process gates:** follow `Docs/Workflow-SOP.md` Phases 1–9 and its Definition of Done: design approval, Core mapping, per-feature pre-QA compliance audit **CLEAN** + orchestrator personal review, independent QA **CLEAN**, then integration. Docs and `DSL ↔ Core` mapping close-out is part of the release, not optional.
- **Project generation:** run `python3 Scripts/generate_xcodeproj.py` whenever app-target files under `Montra/` change.
- **Simulator Debug build** (`Montra.xcodeproj` → `Montra`, generic iOS Simulator): **BUILD SUCCEEDED**, 0 errors, no new Swift warnings (the system AppIntents metadata notice is unrelated).
- **Package tests** (`MontraKit-Package` on preferred simulator via `sim-lock.sh`): all `MontraDomainTests` + `MontraLibraryTests` pass, 0 failures; report the actual count.
- **Runtime smoke:** inside `Scripts/sim-lock.sh`, terminate/uninstall any existing app (or use an empty data container) so `-demo` actually seeds, install the clean app on the preferred simulator, launch with `-demo`, verify core flows, then terminate and restore/cleanup simulator state (or QA covers this under the exclusive simulator window).
- **Device Release build** (generic iOS with team `9FW5BSB866`, `-allowProvisioningUpdates`): **BUILD SUCCEEDED**. Check device with `Scripts/sim-lock.sh ios-deploy --detect` and install on Kai only when connected/unlocked; otherwise report install pending honestly.
- **QA state:** obtain the latest QA report/verdict from the QA session (`ses_d7c0444f4ffeQkg1QuwIswsFYk`) (no persisted report file is assumed). Any NOT CLEAN finding routes through the remediation loop in §5.3; QA and integration runtime work never overlap.

---

## 8. Trial & error lessons (do not repeat)

1. **Do not put specific pixel tables in markdown.** Earlier `Visual-Parity.md`/`Design-Reference.md` had measured per-screen specs; they drifted and conflicted with design/code. Docs must stay general/fundamental; exact values come from open-pencil MCP/Core. Reviewer found stale references if duplicated.
2. **Do not let agents guess from screenshots/PNGs.** An agent estimated spacing “~16–20 looks fine” from PNG; actual MCP was exact 16. Rule: MCP metadata only; PNGs visual cross-check; if MCP unavailable stop/report.
3. **Hollow acknowledgements ≠ reading docs.** After first notice agents just replied “acknowledged” without reading. Now require actual `read` tool + summary of key rules; repeat notice after each docs edit.
4. **Mock vs app truth:** the mock has illustrative numbers (e.g. 48.290.500) and pre-iOS 26 chrome; app demo derives real numbers (e.g. 41.730.000 with SeedData) and iOS 26 renders Liquid Glass. These are allowed differences; never hardcode mock numbers or fight OS chrome. Conversely, mock content geometry/colors/copy/states are binding (via MCP/Core).
5. **Agents copy mock drawings as custom controls.** Repeated violations: hand-built segmented controls, toolbar `+` Circle, onboarding page dots Capsule, Overview stat icon tinted circles, Settings duplicated secondary button, editor picker “Add” text, custom empty cards. Fix via mandatory Mock→native mapping, Core-first shared components, pre-QA compliance table, personal review. Native SF Symbols/Buttons/Picker/Toggle/alert/DatePicker only.
6. **Core consolidation required:** Settings had local `SettingsSecondaryButton`, `SettingsValueRow`, `SettingsEmptyResultsCard`; Overview local no-results card; moved to shared `MontraSecondaryButton`/`MontraValueRow`/`MontraCompactEmptyStateCard` in `MontraDesignSystem`. Missing shared patterns go to Core first.
7. **Design file itself needed normalization:** all 60 sheets were white-surface + gray cards (inverted from native grouped); converted to native inset-grouped (gray `Background` sheet + white `Surface` cards) across all sheets; updated empty-state inner fills, Date Picker bands, DSL 1:1 mapping. If new design screens are added, follow same grouping/native-component conventions.
8. **Sheet bottom inset double-counting:** putting `.padding(.bottom, 34)` inside a native sheet that already gets home-indicator safe area produced 74–77pt dead bands. Native safe area is the single bottom clearance; content should land ~34–35pt above physical bottom (iOS 26 floating sheet margin ~8pt included; content-to-visual-edge ~26–27pt). Calibration `detentAdjustment ≈ -6.5` used by Transactions/Settings; Overview runtime-measured 35.3pt.
9. **SwiftUI `.presentationDetents([.height(...)])` does not reliably shrink after content changes or for nested sheets.** Need UIKit `UISheetPresentationController` custom-detent bridge (`TxSheetDetentController`, `SettingsSheetDetentController`, Overview measured detent), measuring natural content outside ScrollView including Dynamic Type header; recompute on state/content changes; guard nested `.sheet` presentations and fallback heights (single-profile blocked editor, Export no-results, Filter→DateRange custom).
10. **Dynamic Type fixed frames break at accessibility sizes.** Must test `content_size accessibility-large` (and ideally larger) via sim-lock, then restore `large`. Core now adapts SheetHeader (title wraps below actions), buttons (minHeight/wrap 2 lines), SearchField (44pt/grow), ValueRow (stack), EmptyState/CompactEmptyStateCard (full-width wrapping buttons), UndoToast (stack); features adapt rows/summary/overview forms/category rows/onboarding/settings. Feature sheet detents must include taller AX header heights.
11. **SwiftUI List/Section adds hidden spacing.** Transaction list vertical rhythm initially drifted despite `listRowInsets`; fix by rebuilding rows in controlled VStacks/plain rows and **measuring rendered geometry on simulator** (search 36→segment 32/36→summary 56→day header→cards; layout gaps 8; runtime measured 9.33–10.67 due native segmented track inset; summary→first card 31.67 = 8+16linebox+8). Always runtime-measure gaps.
12. **Wrong empty-state variant:** pickers/Editor/breakdown used large `MontraEmptyState` (72pt circle, Title22, surface button) instead of compact `MontraCompactEmptyStateCard` (48pt circle, Subhead15/Footnote13, 36pt Fill button). Context decides; large only full-screen/list.
13. **Breakdown comparison correctness:** All Time previously showed `VS NOV` header with calculation anchored to earliest month; fixed by showing comparison/insight only for single-calendar-month ranges. Preserve.
14. **Currency input minus bug:** original `CurrencyInputFormatter.raw` stripped minus, silently turning pasted `-500` into `+500`; fixed preserving sign/unicode minus and `-Rp`/`-$` symbol ordering; tests in Domain. Feature tests should keep negative validation reachable.
15. **Simulator discipline violation:** QA accidentally created an extra `Montra QA` simulator (`80339CB6-…`) alongside preferred `DD330DAD-…`; it was instructed/deleted. Never create simulators; only `DD330DAD-32C8-418D-886C-ED53BAACEE0A`; never erase/delete it; delete only accidental own device.
16. **Concurrent simulator/build collisions:** agents sharing simulator overwrote each other’s QA builds / content size (observed during QA/Onboarding audits). Added `Scripts/sim-lock.sh` + unique derived data + phase exclusivity. Use lock for *every* runtime command; wrap multi-step checks in one locked shell; only integration touches device; QA/integration sequential.
17. **MCP quirks:** OpenPencil desktop app must be open with `Montra.fig`; active document may be another file (`Stikio.fig`) causing “Page not found”; pin by path/doc id. Save may time out (~20s) but still write — check file mtime. Avoid concurrent doc edits. If the open-pencil namespace/tools are temporarily unavailable or a call fails, retry briefly and report the blocker; never guess from PNGs or fabricate metadata.
18. **Device signing/install:** team is `9FW5BSB866` (identity `8AQ8CCCA5P` is **not** team); `xcrun devicectl` reported device unavailable; `ios-deploy` works when Kai connected/unlocked (use PATH or full binary path). Build generic Release when absent; don't claim install without device.
19. **Docs review discipline:** long review tasks should work incrementally/batch reads and save early; if a reviewer times out, launch a fresh reviewer against the current files. Reviewers must verify cross-file consistency (e.g. struct vs enum, frame/state counts, header vs bottom Save copy, DSL mapping presence) and PRD/Interactions/DSL must be updated in `Montra.fig` alongside markdown.
20. **UI/UX → Core → Feature**: feature agents should not decide raw style, colors, weights or duplicate shared patterns. Core code `MontraDesignSystem` + DSL mapping + `Visual-Parity` are authoritative; add missing shared component to Core first.
21. **Docs propagation:** after every docs edit, notify all relevant subagents and ensure they actually read updated files; repeated because agents otherwise work from stale docs.
22. **Design approvals:** user requires design approval before app implementation; user likes discussion/approval; design changes in `Designs/Montra.fig` must keep layout grid consistent (940pt pitch/captions/light-dark order) and docs updated.
23. **QA finding priority rule:** all findings P0–P3 including lowest must be fixed or explicitly accepted; unclear items require follow-up discussion, not assumptions. QA owner never edits files.
24. **Search state is its own layout state:** when a search query is active, follow the design's search-state metadata (e.g. a single flat results card without day sections/summary cards) instead of reusing the default day-grouped ledger composition; verify multi-day matches, all modes, and no-results states.
25. **Native `Divider()` is a hairline, not a design separator:** verify separator thickness/extent/inset against MCP metadata and render explicit separators (e.g. 1pt full-bleed/inset rectangles with the separator token) where the design specifies it; runtime-check rendered pixels at 3×.
26. **Do not pollute shared folders with renders/caches:** subagents must never write render images, previews, screenshots, harnesses or caches into `Designs/` root/subfolders or other projects' folders. Keep them inside the current Montra workspace (`.build/renders/<owner>/`) and delete them once no longer needed; `Designs/` holds source `.fig` files only, and no stored reference PNG exports are kept (use open-pencil MCP on demand for any visual cross-check).
27. **Sheets must not start full-height then shrink:** applying `UISheetPresentationController.detents` only after the sheet host attaches/appears causes iOS 16 to show a full-height sheet before animating down. Configure the initial detent before/governed synchronously at presentation while keeping dynamic detent updates for later state changes.
28. **iOS 16 text alerts need native robustness:** SwiftUI `.alert` actions with `.disabled` bound to TextField state may not refresh on iOS 16 (Save missing/disabled, no Return submit). Use a native alert/UIAlertController bridge with visible Cancel/Save, live enablement, and Return-key submission; never assume newest-simulator behavior matches iOS 16.
29. **Pushed full pages hide the tab bar:** tab bar belongs to the four tab roots only; every pushed full-page destination must hide it (native tab-bar visibility) and restore on pop. Leaving the tab bar visible on pushed screens violates the navigation spec and interaction behavior.

---

## 9. Environment specifics

- Workspace root is the folder containing `Apps/Montra/` and `Designs/Montra.fig`; all doc paths are workspace-relative (never hardcode a user's absolute home path). App `Apps/Montra`; design `Designs/Montra.fig`; preferred simulator `DD330DAD-32C8-418D-886C-ED53BAACEE0A` (iPhone 17 Pro, iOS 26.3); physical iPhone `Kai` UDID `02631438814c87619504152c0441f808c895fc9f` (iPhone X, iOS 16.7.16), install via `ios-deploy ... --no-wifi` if connected.
- `Scripts/sim-lock.sh` uses `/private/tmp/montra-simulator-device.lock`; usage `Scripts/sim-lock.sh <command...>`; prints `[sim-lock] acquired`; not needed for pure builds.
- `$TMPDIR/opencode` may hold per-owner `dd-*` derived dirs; use per-owner dirs there or inside the workspace `.build/`. Ad-hoc render/screenshot/QA image outputs belong inside the current Montra project folder (`Apps/Montra/.build/renders/<owner>/`), not in `Designs/` or other project folders; delete them and no-longer-needed temp harnesses/logs/caches before reporting completion. `Scripts/generate_xcodeproj.py` team `9FW5BSB866`; app target only 1 app Swift file; package files auto by SPM.
- No stored reference exports: `Designs/` holds source `.fig` files only (no PNG/preview/cache folders); for any visual cross-check use open-pencil MCP on demand and delete the temp export. App icon copies identical MD5 (`ec10c652baf90b9aa9a3778a956b2691`).
- Physical device connection varies; `xcrun devicectl` is unreliable — check `Scripts/sim-lock.sh ios-deploy --detect` / `idevice_id -l` before any install. App bundle is installed on the preferred simulator by integration only; QA uses a temporary bundle and cleans up. No git commits/push unless the user asks; when asked follow `Docs/Gitflow.md` (`Apps/Montra` is the git repo; Gitflow branches `main`/`develop`, current integration branch `develop`).

---

## 10. What to check first when taking over

1. Read `Docs/README.md` and `Docs/Workflow-SOP.md`, then this file's product decisions, phases, and lessons.
2. Inspect the current repo and the latest QA report from the QA session (`ses_d7c0444f4ffeQkg1QuwIswsFYk`) to determine actual progress/verdict (CLEAN / NOT CLEAN); if not clean, route findings per §5.3. This file deliberately stores no progress snapshot.
3. Ensure OpenPencil desktop app is running with `Designs/Montra.fig` open if design/MCP work needed; verify MCP `list_documents` and doc path via `list_pages`; don't auto-assume active doc.
4. Check simulator list under lock (`Scripts/sim-lock.sh xcrun simctl list devices`) to ensure only preferred `DD330DAD-…` exists; check no stray QA bundles; content size `large`.
5. Follow the gates in §7: pre-QA audits + personal review, independent QA CLEAN, then integration final run (generate project if needed, simulator build, tests, `-demo` smoke via sim-lock, device release build/install if Kai connected, docs/reference close-out) and report actual results honestly.
