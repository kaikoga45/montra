# Montra Development Workflow SOP

> Owner: Integration / orchestrator. Applies to every new idea, feature, screen, state, control, visual fix, or refactor.
> Start at [`README.md`](README.md). Related: [`Architecture.md`](Architecture.md), [`Visual-Parity.md`](Visual-Parity.md), [`Design-Reference.md`](Design-Reference.md), [`Engineering-Standards.md`](Engineering-Standards.md).

## 0. Core principle

**Idea → PRD → DSL/Core → UI pages & states → approval → Core mapping → Feature implementation → Pre-QA compliance audit → QA → Integration → Build success.**

- Design is not copied pixel-for-pixel as custom UI. The mock expresses intent; controls must be **Apple/SwiftUI stock components** (or shared Core wrappers around them).
- Feature agents do not invent layout, colors, weights, or components. Exact values come from **open-pencil MCP metadata**; shared patterns live in **Core (`MontraDesignSystem`)**; features only compose screens.
- **Docs are general/fundamental:** phrase rules as principles/invariants covering every similar surface (no exhaustive per-screen pixel tables or one-off checklists in markdown; exact values belong to `Montra.fig`/Core).
- **Docs-change propagation:** after finishing any docs edit, the orchestrator must notify every relevant subagent and require them to actually read the updated file(s) before continuing; no one works from stale docs.
- **Reuse existing owner subagents:** delegate to the existing owner subagent session for that role/folder (reuse its session ID for follow-ups, fixes, re-audits, and QA/integration rounds); one active task per owner session at a time. Do not spawn a new subagent for the same owner while the existing session is usable. Only spawn a new subagent when no owner session exists or the existing session is unrecoverable (cannot be resumed/expired, wrong role/owner, repeated failure, or user-requested fresh start) — note why and record the replacement session ID. Every follow-up still requires actual re-read of changed docs/`AGENTS.md`; if an `AGENTS.md` change cannot be applied to a reused session, a fresh session is an allowed exception (note why).
- **Shared resource coordination:** builds run in parallel only with unique derived-data paths per agent; any simulator/device runtime command (`simctl`, install/launch, UI checks, `xcodebuild test`, device install) must be serialized through `Scripts/sim-lock.sh`. Feature agents never run simulator runtime checks while QA/integration owns the simulator window; QA and integration are never concurrent; only integration touches the physical device.
- **Render & cache hygiene:** ad-hoc renders/screenshots/previews/harnesses belong only inside the current Montra workspace (`Apps/Montra/...`, e.g. `.build/renders/<owner>/`) — never populate the shared `Designs/` folder (source `.fig` files only) or other project folders. Delete temp renders/harnesses/cache artifacts when no longer needed, before reporting completion.
- **Gitflow:** when committing/pushing/branching/releasing, follow [`Gitflow.md`](Gitflow.md): both `main` and `develop` are protected (PR required, 0 approvals, admin bypass disabled, force-push/deletion blocked). Work happens on `feature/<name>` or `bugfix/<name>` from `develop` and merges into `develop` **via pull request**; `release/<version>` merges to `main` **via PR**, is tagged `v<version>`, and back-merges to `develop` via PR; `hotfix/<version>` branches from `main` and merges to `main` + `develop` via PRs. Canonical remote is the personal `kaikoga45/montra` repo. Never commit build outputs/caches/secrets.
- No phase is skipped. A phase exit criterion is mandatory before the next phase starts.

## 1. Roles

| Role | Responsibility |
|---|---|
| User / product owner | Approves design before implementation; resolves product ambiguity |
| Orchestrator (primary agent) | Owns workflow, docs, delegation, conflict resolution, personal pre-QA review, final report; updates mapping/SOP when new UI patterns appear |
| Design work (orchestrator via open-pencil MCP) | Maintains `Designs/Montra.fig`: Screens, states, DSL, Interactions, PRD, captions |
| Core / Domain agents | `MontraDomain`, `MontraData`, `MontraLibrary` contracts + tests |
| DesignSystem (Core UI) agent | `MontraDesignSystem`: tokens, shared components, native wrappers, exported component rules |
| Feature agents | One owner per `MontraFeatures/<Feature>` folder; implement using Core + MCP metadata; run pre-QA compliance audit |
| QA agent | Independent two-pass audit (behavior/states/copy + visual parity); reports all defects by priority |
| Integration agent | Project generation, final simulator/device builds, tests, install, smoke, doc/reference close-out |

## 2. End-to-end phases & gates

### Phase 1 — Idea / requirement intake
1. Capture the user problem, scope, non-goals, HCI rationale, edge cases, and data implications.
2. Update the **PRD** page and **Interactions** page in `Designs/Montra.fig` (product truth).
3. If code contracts change (models/APIs), draft the `Docs/Architecture.md` contract update before implementation.
4. **Exit:** requirements understandable without asking again; PRD/Interactions updated; open questions resolved with user.

### Phase 2 — DSL / design foundations (only if needed)
When a new token, variant, pattern, or reusable component is needed:
1. Add/update it in the **DSL** page (tokens `Montra/Color`, `Montra/Type`, `Montra/Space`, `Montra/Radius`; components/variants) and keep the **`DSL ↔ Core — 1:1 mapping`** frame in sync.
2. Keep the design system fundamental: use standard Apple patterns first; create a new shared component only when no native control matches.
3. **Exit:** DSL updated and consistent with existing tokens/components; no duplicate/conflicting variants.

### Phase 3 — Create UI pages & states in `Designs/Montra.fig`
For every new screen or changed screen, design the complete set — not only the happy path:
- **Base/default state** with exact copy, hierarchy, and wireframe/layout using stock-component visual language.
- **States:** alternate variants (filters/periods/selections), empty, loading (only where async exists), error/failure, success/completion, validation/invalid, disabled, focused/search, search/no-results, picker/multi-picker/sheet/alert, swipe/delete/undo, scrubbing, permission/off etc. as relevant.
- **Dark clones** for every state; identical structure/copy.
- **Interactions/PRD/DSL** pages and **captions** updated; frame names include screen number/state; captions match content.
- Layout housekeeping: section frames on uniform grid, light screens contiguous then matching dark clones, uniform gaps, consistent captions.
- **Sheets:** native inset-grouped style (grouped `Background` surface + rounded `Surface` cards), consistent padding/hugging/grabber; empty/error/loading cards follow shared pattern.
- **Controls:** draw the *intent* with Apple-like appearance but map every control to a real native component; do not introduce bespoke controls unless approved as an allowed difference.
- **Exit:** every state exists in light+dark; captions/PRD/Interactions consistent; frame geometry sanity checked via MCP.

### Phase 4 — Design review & approval
1. Open-pencil design saved; user reviews and requests changes.
2. Iterate until user explicitly approves. **No app implementation before approval.**
3. After approval, keep no stored reference PNG exports: for any quick visual cross-check, use open-pencil MCP `export_image` on demand into `Apps/Montra/.build/renders/<owner>/` and delete it afterward (stored exports go stale).

### Phase 5 — Map into Core (design → Core)
Before any feature agent touches code:
1. Extract exact metadata via **open-pencil MCP** (path-pinned `Designs/Montra.fig`, page IDs; `find_nodes`, `get_node`, `get_jsx`). Never estimate from PNGs/screenshots.
2. Update **`Docs/Visual-Parity.md`**:
   - Add/update every new control/chrome row in the **Mock → native component mapping**.
   - Update any affected spec/principle rule (new state rule, new allowed difference, Core component contract).
   - Classify screen-specific rows/cards as **content composition** with their native container + primitives.
   - Record any new allowed difference in §6.
3. No stored reference PNG exports: use open-pencil MCP on demand for any temporary visual cross-check (inside the Montra workspace, deleted after use).
4. For shared/reusable patterns (tokens, rows, cards, buttons, sheet helpers, empty states, etc.) add/update them in **`MontraDesignSystem`** first; Core components encode the measured values (heights, padding, radii, typography, colors) from MCP metadata — never paste per-screen pixel tables into markdown. Then update the matching `DSL` component entry and the **`DSL ↔ Core — 1:1 mapping`** frame in `Designs/Montra.fig` so DSL and Core stay 1:1. Domain/API changes go to the Core agent with tests first.
5. Update **`Docs/Design-Reference.md`** behavior-level map if features/copy/state semantics changed; update **`Architecture.md`** if APIs/contracts/module dependencies changed; update **`Engineering-Standards.md`** if a rule changed.
6. Update the Docs index (`Docs/README.md`) if a new document or rule is introduced.
7. **Exit:** design fully mapped (mapping + spec rules updated, allowed differences recorded); docs conflict-free; Core contracts/components available and `DSL ↔ Core — 1:1 mapping` frame in sync; no stored reference PNG exports; no unmapped UI and no shared pattern left in a feature folder.

### Phase 6 — Delegate feature implementation
1. Delegate per ownership folder (never cross-edit). Reuse the existing owner subagent session for that folder (one active task per session; never spawn a duplicate owner while it is usable). Prompt must include:
   - Updated docs to read in `Docs/README.md` order (`Workflow-SOP.md` → `Architecture.md` → `Visual-Parity.md` → `Design-Reference.md` → `Engineering-Standards.md`) plus root `README.md`/relevant `AGENTS.md`; require actual re-read.
   - Screen IDs/states and MCP metadata instructions; no guessing from images.
   - Native-component rule + Content-vs-control boundary; Core-first rule (request missing shared components from Core).
   - Behavior/data/validation constraints; derived data must never be faked; complete applicable states (empty/loading/error/success/validation/disabled/search/picker, light/dark).
   - Mandatory build command with a unique derived-data path; simulator rule (only preferred `DD330DAD-32C8-418D-886C-ED53BAACEE0A`, never create devices, follow `ios-simulator-udid`); all runtime commands via `Scripts/sim-lock.sh`.
2. Agent implements using stock SwiftUI/UIKit components or existing Core wrappers; no custom-drawn controls; no duplicate shared code; any on-demand MCP visual preview is cross-check only and deleted after use.
3. Agent runs build and targeted tests; fixes compile errors; reports files changed + build result.

### Phase 7 — Per-feature pre-QA compliance audit (mandatory)
Every feature owner must run a separate audit pass of every file they own and report **CLEAN / NOT CLEAN** with a table:
`component/control → native component or Core wrapper → MCP metadata node IDs/measured values`.
Checklist:
- No custom UI controls (no hand-drawn segmented controls, chips, pickers, alerts, switches, page dots, toolbar `+` circles, custom nav/tab chrome, duplicate local buttons, decorative badges).
- Every interactive control maps to a native component/shared wrapper.
- Composite content rows/cards mapped to native containers + primitives + Core wrappers.
- Every spacing/font/color/copy value traceable to MCP metadata or Visual-Parity principles — no screenshot guesses.
- Only allowed differences (system chrome/OS rendering, 402 device vs 393 mock width, runtime data, native SF/Dynamic Type rendering).
- Build clean; no new simulator.

**Orchestrator personal review:** read changed files/diffs, spot-check MCP values, verify mapping/Core usage, and accept/reject each report. On failure: root-cause the miss, record the prevention rule in the affected doc(s) (`Engineering-Standards.md`, `Visual-Parity.md`, or this SOP), then re-delegate to the owning agent. Repeat until the report is **CLEAN** and personal review passes; the feature does not proceed to QA before both pass.

### Phase 8 — QA audit (independent)
Delegate to QA agent (reuse the existing QA session). QA is two-pass and covers every affected screen/state in Light + Dark on the preferred simulator (`DD330DAD-32C8-418D-886C-ED53BAACEE0A`); retrieve QA reports/verdict from that session:
1. **Behavior/states/copy:** interactions, validation, edge cases, loading/error/success/empty/disabled/search/no-results, data derivation, accessibility labels/traits, Dynamic Type/layout overflow, copy consistency.
2. **Visual parity:** geometry/spacing/weights/colors against open-pencil MCP metadata; native controls used; no custom UI; runtime-measured gaps between stacked controls/cards/rows/headers (SwiftUI List/Section defaults may add hidden spacing); sheet content hugging and bottom clearance not double-counted (detents recompute on state changes incl. nested sheets/empty transitions); correct shared empty-state variant for context; native header icon actions; Dynamic Type at accessibility content sizes (wrapping/stacking/no overlap/buttons reachable; restore default size after); cross-screen consistency; dark clones identical in structure/copy.
3. **Regression:** existing features, tests, builds still pass. Device-level platform checks: pushed full pages hide the bottom tab bar; bottom sheets show their final content-hugging height from the first frame (no full-height flash/shrink); native text-entry alerts show a usable Save, update disabled state while typing, and submit on keyboard Return on the oldest supported iOS (16.7.16) as well as the newest simulator.
4. **Defect handling:** report every issue with priority **P0–P3 (including lowest)** and evidence/file:line. All findings must be fixed or explicitly accepted with rationale. When unclear, QA asks follow-up instead of assuming, and unclear findings are discussed with the orchestrator/owner via follow-up until both agree before a fix or acceptance is recorded. Re-test after fixes; repeat until QA reports clean. QA never edits other owners' files.
5. **Staged re-testing (fast feedback first):** when a round follows fixes for prior findings, the first QA pass after the fixes is a **targeted re-test**: verify each prior finding and the directly touched states/patches only, and report per-finding PASS/FAIL quickly (with evidence/measurements). Do not run a long full regression sweep while any targeted finding fails — send the failures back to owners first. Only after all prior findings pass (or are explicitly accepted) run the full regression/visual-parity/Dynamic Type/build-test sweep; that sweep produces the final CLEAN/NOT CLEAN verdict. Every QA report states its stage (targeted re-test vs full regression), what was covered, and the verdict; both stages are required before a release is CLEAN.

### Phase 9 — Integration & release verification
1. Regenerate project if app-target files changed: `python3 Scripts/generate_xcodeproj.py` (never hand-edit pbxproj).
2. Simulator build must **BUILD SUCCEEDED** with 0 errors / 0 new warnings.
3. Run all package tests on the preferred simulator: `(cd Packages/MontraKit && xcodebuild test -scheme MontraKit-Package -destination 'platform=iOS Simulator,id=DD330DAD-32C8-418D-886C-ED53BAACEE0A' ...)`; report Domain/Library counts; all pass.
4. Preferred simulator smoke test with `-demo`: inside `Scripts/sim-lock.sh`, terminate/uninstall any existing app (or clear its data container) so `-demo` seeds `SeedData.demo`, install the Debug build, launch with `-demo`, check, terminate, and restore/clean simulator state. Only the existing preferred simulator.
5. Device Release build with team `9FW5BSB866`; install with `ios-deploy` if a physical device is connected and `ios-deploy` is available; otherwise report build succeeded + install pending device connection.
6. Final docs close-out: docs updated, `DSL ↔ Core — 1:1 mapping` in sync, index links valid, no stale/conflicting statements, no stored reference exports. Commit/push only if the user asks, following `Docs/Gitflow.md`.
7. **Release communication:** when opening release PRs or publishing GitHub Releases, follow `Docs/Release-Template.md` (PR title derived from branch name; release title matches tag; identical plain-language `Summary`/`Highlights`/`Notes` body, no `Checks`).
7. Report build/test/install outcomes, QA results, and any known allowed differences.

## 3. Definition of Done (per change)

A change is done (build success) only when every box is checked:
- [ ] PRD/Interactions/DSL/Screens updated as applicable; dark clones identical structure/text.
- [ ] Design approved; no stored reference PNG exports (use open-pencil MCP on demand for any temporary visual cross-check and delete after use).
- [ ] `Visual-Parity.md` mapping/spec rules updated, allowed differences recorded, and Core components (new or reused) done before feature work; shared patterns live in Core only; `MontraDesignSystem` and the `DSL` page (`DSL ↔ Core — 1:1 mapping` frame + component entries) are in sync when Core changed.
- [ ] Feature implementation uses native Apple/SwiftUI/UIKit controls or Core wrappers only; no custom-drawn controls or duplicate shared patterns.
- [ ] MCP metadata used for every measured value; no screenshot guessing.
- [ ] All states implemented (default/alternate/empty/loading/error/success/validation/disabled/picker/search/no-results as relevant); derived data truthful.
- [ ] Per-feature pre-QA compliance audit **CLEAN** + orchestrator personal review passed.
- [ ] QA two-pass clean; all defects incl. lowest priority fixed or explicitly accepted; unclear items resolved via follow-up discussion until agreed.
- [ ] Project regenerated when needed; simulator build clean (0 errors / 0 new warnings); all tests pass on the preferred simulator; `-demo` smoke passed; device Release build/install status reported (install pending if no device connected); simulator rule respected (`DD330DAD-32C8-418D-886C-ED53BAACEE0A` only).
- [ ] Docs and `DSL ↔ Core — 1:1 mapping` consistent; index/links valid; no conflicts; no stored reference exports.
- [ ] If committing/pushing/releasing: Gitflow followed (`main` and `develop` protected — all merges via PR, 0 approvals, admin bypass disabled; no direct/force pushes; `feature/*`/`bugfix/*` from `develop` → PR to `develop`; `release/*`/`hotfix/*` → PR to `main` + tag + back-merge PR to `develop`; personal `kaikoga45/montra` remote only). Release PR/GitHub Release follow `Docs/Release-Template.md` (plain-language title/body rules).
