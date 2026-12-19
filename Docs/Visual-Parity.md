# Montra Visual Parity — Principles & Native UI Contract

> Start at [`README.md`](README.md). Process: [`Workflow-SOP.md`](Workflow-SOP.md). Design source: `Designs/Montra.fig` via **open-pencil MCP** (no stored reference PNG exports; use MCP on demand for any temporary visual cross-check and delete after).

## 1. Non-negotiables

1. **Native Apple components first.** Every interactive control and system surface is a stock SwiftUI/UIKit component or an existing thin `MontraDesignSystem` wrapper around one. No bespoke drawn controls or chrome.
2. **The mock is intent, not a drawing tutorial.** `Montra.fig` defines content layout, spacing, typography, colors, copy and states. For control chrome, use the native component and accept the OS's own rendering as the closest match (iOS 26 Liquid Glass toolbar/tab bar, segmented picker, sheet grabber/corners, alerts, wheel picker, keyboard). Never hand-draw a segment track/thumb, chip, picker, alert, switch, page indicator, toolbar `+` circle or nav chrome to copy mock pixels.
3. **Exact values come from metadata, never from images.** Read open-pencil MCP (`find_nodes` → `get_node`/`get_jsx` on the path-pinned `Designs/Montra.fig`; resolve page IDs with `list_pages` rather than relying on whichever tab is active) for geometry, fills, radii, font sizes/weights and copy. Estimate-from-PNG (“gap looks ~16–20”) is forbidden; if MCP fails, stop and report the blocker.
4. **Core owns shared UI; features compose.** Tokens and reusable patterns live in `MontraDesignSystem`. Feature folders only own screen-specific content rows/cards built from native primitives + Core wrappers. Missing shared patterns go to Core first — never a local duplicate.
5. **Data truth.** App numbers/charts/counts are derived from real store data. Design mock values are illustrative; never hardcode them. Row/card layouts must handle runtime variation (e.g. optional third description line, currency/locale formats).
6. **Complete states, accessible by default.** Every interactive surface covers its applicable states (default, alternate, empty, loading, error, success, validation, disabled, search/no-results, picker/sheet) in Light and Dark, with native accessibility labels/traits, Dynamic Type, ≥44pt hit targets, and signs/labels not relying on color alone.

## 2. How to read the design

1. `list_documents` → find the document whose `path` **ends with** `Designs/Montra.fig` (it is an absolute path, and another document may be the active tab); use its `document_id` (never rely on whichever doc is active).
2. `list_pages` / known pages: `Screens`, `DSL`, `Interactions`, `PRD`, `App Icon`. The `DSL` page holds the token collections, the Core component specimens, and the **`DSL ↔ Core — 1:1 mapping`** frame (1:1 catalogue of Core `MontraDesignSystem` components + native/feature classifications).
3. `find_nodes({name, page_id, document_id})` → `get_node({id, page_id, document_id, depth})` / `get_jsx` for exact values.
4. `export_image` is for a temporary on-demand visual cross-check only — export inside the current Montra workspace (`Apps/Montra/.build/renders/...`), delete after use, and never use any image as a source of numbers; there are no stored reference PNG exports.

## 3. Mock → native component mapping (mandatory)

| Design intent / mock drawing | Implement with (never hand-draw) |
|---|---|
| Segmented control (track + thumb) | `MontraSegmentedControl` → native SwiftUI `Picker(...).pickerStyle(.segmented)` |
| Modal sheet with grabber + Cancel/Title/Done | SwiftUI `.sheet` (+ native grabber), `MontraSheetHeader` (native `Button`s), content in native inset-grouped-style cards (`MontraCard`) / `List`/`ScrollView` rows |
| Single-select row (checkmark) / drill-down row (chevron) | Native `Button` row inside grouped card with SF Symbol `checkmark` (Accent) / `chevron.right` (Tertiary); `MontraValueRow` for label/value rows; never a custom gesture-only control |
| Grouped section header / label above a card | `MontraSectionLabel` (Footnote 13 regular, secondary, uppercase, header trait) |
| Multi-select picker rows (Profiles / Categories) | Native `Button` row inside grouped card with SF Symbol `checkmark` when selected; selected row disabled/dimmed with no checkmark for the already-used side of a transfer; grouped card inside a `.sheet` |
| Search field with magnifier + clear | `MontraSearchField` (native `TextField` + clear `Button`; SF Symbols) or native `.searchable` when layout matches |
| Primary / secondary / text button | Shared `MontraPrimaryButton` / `MontraSecondaryButton` / `MontraTextButton` (wrappers over SwiftUI `Button`). Never duplicate their backgrounds locally |
| Toolbar `+` / icon action | Native `ToolbarItem` `Button` with SF Symbol (e.g. `plus.circle.fill`, `slider.horizontal.3`); no hand-built Circle+glyph |
| Tab bar / nav bar / large title | Native `TabView` + `NavigationStack` + `.navigationTitle` + `.toolbar`; OS provides Liquid Glass/chrome |
| Alert / destructive confirmation | Native `.alert` / `.confirmationDialog`; never a custom modal in a ZStack |
| Alert with text field (rename / new category) | Native `.alert` (or native UIKit `UIAlertController` wrapper where iOS 16 dynamic action state/Return requires it) with visible Cancel/Save; Save disabled dynamically while empty; Return submits non-empty input; no custom modal. States: `28` Rename, `80` New Category empty (Save disabled), `81` New Category filled |
| Toggle / progress | Native `Toggle(.switch)` + `ProgressView` (linear/circular) |
| Date input | Native `DatePicker` (e.g. `.wheel` in a sheet) + native `Button` shortcuts; no custom wheel drawing |
| Carousel page dots | Native page control (`UIPageControl` / `TabView` page style) |
| Empty / no-results state | Shared `MontraEmptyState` (large) or `MontraCompactEmptyStateCard` (compact sheet/list variant); native `Button` for Clear Search |
| Undo after swipe delete | Shared `MontraUndoToast` wrapper (single approved banner); native `.swipeActions` for delete |
| File picker / share sheet | Native `.fileImporter`; `UIActivityViewController` (or `ShareLink` when it fits) for exporting CSV — never a custom picker or share UI |
| Icons | SF Symbols via `Image(systemName:)`; mock icons are approximations only |
| Decorative content (avatars, dots, chart, onboarding illustrations, card surfaces) | Ordinary SwiftUI content/cards using tokens + `ProfileAvatar`/`PaletteDot`/`MontraCard` — passive content, not controls |

## 4. Content rows/cards vs controls

Apple has no stock “transaction row”, “summary strip”, or “stat card” view. These are **content compositions** and are allowed — provided they:
- sit in a native container (`List` row + `NavigationLink`/`Button` + native `.swipeActions`, or grouped cards in `ScrollView`/`List`),
- are built from native primitives (`Text`, `Image(systemName:)`, SF Symbols, shared `ProfileAvatar`/`PaletteDot`/`MontraCard`) and token colors/fonts,
- take every measured value from open-pencil MCP metadata,
- do not contain hand-drawn interactive controls, gesture-only hit areas replacing `Button`/`NavigationLink`/swipe actions, or invented badges/decorations/colors.

Every composite content row/card must be listed in the owner's pre-QA compliance table (component → native container/primitives/Core wrappers → MCP node IDs).

## 5. Visual & semantic principles

- **Color = meaning from the design, not decoration.** Use `MontraColor` tokens only; semantic colors (accent/green/red/tones) appear only where the design metadata assigns them. Do not add tinted icon circles, badges, dividers, chip rows or colored row amounts that are not in the design.
- **Typography by tokens.** Use `MontraFont` text styles; design metadata is regular (400) weight for text styles unless a specific measured element says otherwise (Core `Weight` helpers exist for measured exceptions). No arbitrary `.semibold`/`.bold`/raw `.system(size:)` on text; raw symbol sizing is allowed only for SF Symbol glyphs/avatars where measured.
- **Spacing/radius/height from metadata.** Use `MontraSpacing`/`MontraRadius`/measured values from MCP; do not invent approximations. Core components encode shared values so features don't restate them.
- **Grouped sheet style.** Bottom sheets use native inset-grouped polarity: `MontraColor.background` sheet surface, `MontraColor.surface` rounded cards/rows, separators, content hugging with consistent padding and no dead gap. Sheets must feel like stock iOS grouped sheets.
- **Copy & labels.** Use design copy verbatim (including placeholders/error/empty copy); no invented labels. Localize-style punctuation/dashes must match the design.
- **State clarity.** Selection is always visible (checkmark/tint/label); destructive actions use red roles; loading/error/success states use native progress/alert patterns.
- **Sheet bottom clearance comes from the native sheet safe area once.** Never double-count bottom clearance with additional large inner bottom padding. Sheets must hug their natural content height, expose the correct bottom clearance measured against design metadata on the preferred simulator, and recompute detents whenever content height or state changes (including nested sheets and populated↔empty transitions).
- **Empty-state variant follows context.** Full-screen/list empty blocks use the shared large empty-state component; sheets, pickers and in-card contexts use the shared compact card. Never duplicate empty-state components locally; choose the shared variant the design specifies for that context.
- **Header/toolbar icon actions use native SF Symbol buttons** (toolbar items or native palette-rendered symbol buttons) — never text substitutes or hand-built shape controls.
- **Dynamic Type must remain usable at accessibility content sizes.** Layouts must wrap, grow or stack gracefully; sheet header actions must never overlap; critical values/copy must never collide or truncate. Preserve default-size metadata layout while allowing accessible fallback layouts.
- **Tab bar lives on the tab roots only.** Pushed full-page destinations (Categories, Edit/Create Profile, Transaction Detail, Breakdown, etc.) hide the bottom tab bar for the whole page with native tab-bar visibility APIs; the tab bar is restored when popping back to the tab root. Never leave the tab bar under a pushed full page.
- **Sheets present at their intended content-hugging height from the first frame.** The initial detent must be known/applied before or at presentation; never start at default full height then animate/shrink to the measured detent. Dynamic content/state changes (nested sheets, populated↔empty, AX sizes) may update the detent afterward without a full-height flash.
- **Alerts with text entry:** use native alert components with a visible Cancel and Save; Save is disabled while trimmed input is empty and updates dynamically as the user types, and keyboard Return/Done submits non-empty input. Verify these behaviors on the oldest supported OS (iOS 16) as well as the newest simulator; never rely on dynamic alert button state that only refreshes on newer OS versions.
- **Spacing is verified at runtime, not assumed from modifiers.** SwiftUI `List`/`Section` defaults, navigation chrome, headers and safe areas add hidden spacing. After applying layout modifiers, measure actual rendered gaps between stacked controls, cards, headers and rows on the preferred simulator against design metadata; fix any extra/missing spacing. Modifier values alone do not prove parity.
- **Each state follows its own design metadata.** Active search/filter states may intentionally omit default-state grouping, day sections, or summary/category cards and present a different composition (e.g. one flat grouped result set). Never reuse default-state composition for another state when the design differs; verify every state against its metadata.
- **Separators follow metadata thickness/extent.** Native `Divider()` renders a hairline and does not guarantee the design's separator thickness. Render explicit separators matching the design's height, inset and bleed (e.g. a 1pt separator-token rectangle) and verify rendered pixels on the simulator.

## 6. Allowed differences (do not “fix” these to match the mock)

- **System chrome:** navigation bar metrics, iOS 26 Liquid Glass toolbar/tab bar, sheet corner/grabber rendering, native segmented/switch/DatePicker geometry, keyboard.
- **Device width:** mock 393pt vs preferred simulator iPhone 17 Pro 402pt; fixed margins/paddings stay, content stretches.
- **Runtime data:** derived values/charts/counts and variable row content (e.g. description lines) come from the store/`SeedData`; mock numbers are illustrative.
- **Native rendering:** SF Symbols/SF Pro/Dynamic Type vs mock vectors/Inter approximations; system alert layouts.
- **Dark mode:** same structure with token dark values.

## 7. Verification gates

- **New UI mapping gate (orchestrator):** before delegating any new screen/component/control/state/pattern, update the mapping table above and any affected spec/principle rules, record new allowed differences in §6, keep no stored reference exports (use open-pencil MCP on demand for any temporary visual cross-check inside the Montra workspace and delete after), and put shared patterns into Core first (Core components encode the measured values; markdown stays principle-based), keeping the `DSL ↔ Core — 1:1 mapping` frame in sync. No unmapped UI is delegated.
- **Pre-QA per-feature compliance audit:** before QA, each feature owner audits every owned file and reports **CLEAN/NOT CLEAN** with a component → native/Core wrapper → MCP metadata table, confirming no custom controls, no guessed values, only allowed differences, clean build, no new simulator. The orchestrator personally verifies changed files; failures are root-caused, documented, and sent back to the owning agent; repeat until CLEAN + personal review pass.
- **QA two-pass gate:** behavior/states/copy + visual parity (Light/Dark) on the preferred simulator `DD330DAD-32C8-418D-886C-ED53BAACEE0A`. Every finding incl. lowest priority must be fixed or explicitly accepted; unclear findings are followed up (never assumed) and discussed until agreed.
- **On-demand visual cross-check gate:** never store reference PNG exports (they go stale); any `export_image` output is temporary inside the current Montra workspace, deleted after use, visual cross-check only — never a source of numbers and never hand-edited design.
- **Simulator rule:** never create/erase/boot other simulators. Preferred simulator only.

See [`Workflow-SOP.md`](Workflow-SOP.md) for the full end-to-end process and definition of done.
