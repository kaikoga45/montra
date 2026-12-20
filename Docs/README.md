# Montra Documentation — Start Here

This folder is the single entry point for **which document to read** and **which document wins** when something looks conflicting. Read this page first; every other doc links back here.

## Reading order

| # | Document | What it answers | Read when |
|---|---|---|---|
| 1 | [`../README.md`](../README.md) | Repository quick start, build/test commands, demo mode, ownership table | First clone / running the app |
| 2 | [`Workflow-SOP.md`](Workflow-SOP.md) | End-to-end SOP: Idea → PRD → DSL/Core → UI pages & states → approval → Core mapping → Feature implementation → Pre-QA audit → QA → Integration → Build success | Before starting any new feature, screen, state, control, or fix |
| 3 | [`Architecture.md`](Architecture.md) | Module graph, public contracts/APIs, data flow, ownership boundaries | Before changing any Swift API/module/file ownership |
| 4 | [`Visual-Parity.md`](Visual-Parity.md) | Native-UI principles, mock → native mapping, allowed OS/data differences, parity rules | Before designing/implementing/reviewing any UI |
| 5 | [`Design-Reference.md`](Design-Reference.md) | Product/feature map and behavior fundamentals | When you need feature semantics and screen/state orientation |
| 6 | [`Engineering-Standards.md`](Engineering-Standards.md) | Code-level standards and mandatory gates | While writing or reviewing code |
| 7 | [`Gitflow.md`](Gitflow.md) | Branching, integration, release, hotfix, and publish workflow | Before committing, branching, merging, tagging, releasing, or pushing |
| 8 | [`Release-Template.md`](Release-Template.md) | Plain-language titles and shared body format for release PRs and GitHub Releases | Before opening any PR or publishing a GitHub Release |

Supporting assets:
- [`../AGENTS.md`](../AGENTS.md) — OpenCode project instruction/handover manual (orchestrator workflow, roles/ownership, commands, product decisions, lessons). Durable: no live status/progress snapshot.
- `Designs/Montra.fig` — design source (`Screens`, `DSL`, `Interactions`, `PRD`, `App Icon`); read through **open-pencil MCP**, pinned by document path (`list_documents` → the document whose `path` **ends with** `Designs/Montra.fig` → `document_id`, then `list_pages`; never rely on whichever tab is active). The **`DSL`** page holds the tokens plus the **`DSL ↔ Core — 1:1 mapping`** frame — the 1:1 catalogue of all Core `MontraDesignSystem` components and native/feature classifications.
- [`AppIcon-1024.png`](AppIcon-1024.png) — shipping app-icon master (`Apps/Montra/Docs/AppIcon-1024.png`).

**Path conventions:** `Designs/...` paths are relative to the workspace root (the folder containing `Apps/` and `Designs/`); `Docs/...`, `Packages/...`, `Scripts/...` and `Montra/...` are relative to `Apps/Montra/`. Markdown links are relative to the file that contains them.

## Sources of truth & conflict resolution

There are exactly five authorities; do not duplicate their details into prose when a link is enough:

1. **Designs/Montra.fig (via open-pencil MCP)** — visual/UX truth: exact geometry, spacing, typography, colors, copy, screen/state inventory, captions, dark clones, and `DSL` tokens/components with their `DSL ↔ Core — 1:1 mapping` frame. Exact numbers live here and in Core components, not in markdown prose.
2. **PRD / Interactions pages inside `Montra.fig`** — product requirements and interaction behavior. The codebase `Design-Reference.md` summarizes behavior at a principle level; the PRD remains the detailed product authority.
3. **`Docs/Architecture.md`** — code architecture, public contracts/APIs, module boundaries, ownership.
4. **`Docs/Visual-Parity.md`** — native-component principles, mock → native mapping, allowed platform/data differences, parity gate.
5. **`Docs/Workflow-SOP.md` + `Docs/Engineering-Standards.md`** — process and code standards.

If two docs appear to conflict:
- Visual/copy/states/layout → **design file via MCP wins** (not preview exports or old prose).
- Product behavior/requirements → **PRD/Interactions pages in `Montra.fig` win**; `Design-Reference.md` is a principle-level summary that must be corrected when it drifts.
- API/module/ownership → **Architecture wins**.
- Process/gates → **Workflow-SOP + Engineering-Standards win**.
- Do not silently guess or pick a side: flag the conflict with file:line, update the stale doc in the same change, and record the resolution. If unresolved, ask the user.
- **Code vs docs/design:** code is never the authority for silently changing product truth. If the implementation disagrees with `Montra.fig`, the PRD/Interactions, or `Architecture.md`, report the mismatch with file:line and ask the user — then either fix the code or record an explicit allowed difference in `Visual-Parity.md` §6 and update the docs.

## Documentation maintenance rules

- Keep docs **principle-based**. Do not copy measured pixel tables per screen into markdown; query open-pencil MCP and let Core components encode exact values. No stored reference PNG exports (they go stale); for any quick visual cross-check use open-pencil MCP on demand into the current Montra workspace (`Apps/Montra/.build/renders/...`) and delete afterward. `AGENTS.md` must stay consistent with these docs and avoid duplicating measured specs.
- A design/API/process change must update every affected doc in the same task. No document may contradict another. Every new doc must link back to this index and be listed in the reading-order table above (no orphan docs). Whenever a Core component is added, changed, or removed, update its `DSL` entry and the `DSL ↔ Core — 1:1 mapping` frame in `Montra.fig` in the same task so DSL and Core stay 1:1.
- Each feature owner must pass the pre-QA native-UI/metadata compliance audit in `Workflow-SOP.md` §2 (Phase 7) and `Visual-Parity.md` §7 before QA is delegated.
- **Docs-change propagation SOP:** every time the orchestrator finishes editing docs, it must notify every relevant subagent of the updated file(s) and require them to actually read those files with the read tool before continuing any task/audit; acknowledgements must reflect the new content, and no agent may work from stale docs. This applies to active and future tasks.
- Simulator standard: use only the existing preferred simulator **iPhone 17 Pro — `DD330DAD-32C8-418D-886C-ED53BAACEE0A`**; never create/boot/erase other simulators; delete any accidentally created device immediately.
- **New UI patterns are orchestrator-gated:** before delegating any new screen/component/control/state/pattern, the orchestrator must (1) update the Mock → native mapping and any affected spec rules in `Visual-Parity.md`, (2) record new allowed differences, (3) update the Mock → native mapping/spec rules without storing reference PNG exports (use open-pencil MCP on demand if a temporary visual cross-check is needed; delete after), and (4) route shared patterns into Core (`MontraDesignSystem`) first. Measured values live in the design file/Core components, never in markdown tables.
