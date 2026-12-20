# Montra

Montra is a native iOS personal-finance app for tracking accumulated wealth across independent financial profiles (Personal, Family, Business). Built with SwiftUI for iOS 16+, iPhone and iPad, Swift 5 language mode, no third-party dependencies.

## Start here: documentation

**Read [`Docs/README.md`](Docs/README.md) first** — it is the index, reading order and source-of-truth/conflict-resolution map. Project instructions/handover for agents live in [`AGENTS.md`](AGENTS.md).

| Document | Purpose |
|---|---|
| [`AGENTS.md`](AGENTS.md) | OpenCode project instructions & orchestrator handover manual (durable; no live status snapshot) |
| [`Docs/Workflow-SOP.md`](Docs/Workflow-SOP.md) | End-to-end SOP: Idea → PRD → DSL/Core → UI pages/states → approval → Core mapping → Feature implementation → Pre-QA audit → QA → Integration → build success |
| [`Docs/Architecture.md`](Docs/Architecture.md) | Module graph, public contracts/APIs, ownership, state flow |
| [`Docs/Visual-Parity.md`](Docs/Visual-Parity.md) | Native-UI principles, mock → native mapping, allowed differences, parity gates |
| [`Docs/Design-Reference.md`](Docs/Design-Reference.md) | Product/feature map and behavior fundamentals |
| [`Docs/Engineering-Standards.md`](Docs/Engineering-Standards.md) | Code-level standards and mandatory gates |
| [`Docs/Gitflow.md`](Docs/Gitflow.md) | Gitflow branching, integration, release/hotfix, tagging, and publish rules |
| [`Docs/Release-Template.md`](Docs/Release-Template.md) | Plain-language PR title/body and GitHub Release format (same body for both) |
| `Designs/Montra.fig` | Design source of truth — pages `Screens` (80 light frames numbered 01–81, #51 unused, plus dark clones; #35 is the Dark Proof), `DSL` (tokens, Core components, and the `DSL ↔ Core — 1:1 mapping` frame), `Interactions`, `PRD`, `App Icon` — access via **open-pencil MCP** (pin the document whose `path` ends with `Designs/Montra.fig`). No stored reference PNG exports: use MCP on demand for any visual cross-check. |

## Architecture at a glance

Montra is a modular monolith: one app target + one local Swift package.

```
Montra (app target)          MontraApp, Info.plist, Assets.xcassets
  └── Packages/MontraKit
        MontraDomain         pure models, formatters, analytics, CSV codec, seed data
        MontraData           JSON persistence, backup archive service
        MontraLibrary        MontraStore (@MainActor), AppRouter, AppTab, ToastMessage
        MontraDesignSystem   design tokens + shared SwiftUI components (Core UI)
        MontraFeatures       feature views (Overview, Transactions, Profiles, …)
```

Strict DAG: `MontraData → MontraDomain`, `MontraLibrary → MontraDomain + MontraData`, `MontraDesignSystem → MontraDomain`, `MontraFeatures → MontraDomain + MontraLibrary + MontraDesignSystem`. The app target imports only `MontraFeatures` and `MontraLibrary`.

`MontraStore` is the single source of truth for `AppData`; views read it through `@EnvironmentObject` and call intent methods. Persistence happens off the main actor behind `AppDataPersisting` / `BackupServicing`. Authoritative API contracts live in `Docs/Architecture.md`.

## Build and run

> **Simulator rule (mandatory):** use only the existing preferred simulator **iPhone 17 Pro — UDID `DD330DAD-32C8-418D-886C-ED53BAACEE0A`**. Never create new simulator devices/instances, never boot another simulator, never erase/delete the preferred device. If a simulator is accidentally created, shut it down and delete only that device immediately. Follow the `ios-simulator-udid` skill.

```sh
# Regenerate the Xcode project after adding/removing files under Montra/
python3 Scripts/generate_xcodeproj.py

# Build for iOS Simulator (no signing required).
# Single local run only; parallel agents must use a unique -derivedDataPath per agent.
xcodebuild -project Montra.xcodeproj -scheme Montra \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData/Quickstart CODE_SIGNING_ALLOWED=NO build

# Run domain + library tests on the preferred simulator.
# Tests touch the shared simulator → wrap with Scripts/sim-lock.sh (see below).
Scripts/sim-lock.sh sh -c "(cd Packages/MontraKit && xcodebuild test -scheme MontraKit-Package \
  -destination 'platform=iOS Simulator,id=DD330DAD-32C8-418D-886C-ED53BAACEE0A' \
  -derivedDataPath ../../DerivedData/Quickstart CODE_SIGNING_ALLOWED=NO)"

# Or open in Xcode
open Montra.xcodeproj
```

Never hand-edit `Montra.xcodeproj/project.pbxproj`; change `Scripts/generate_xcodeproj.py` and regenerate. The generated project discovers Swift files under `Montra/` recursively; new package files are picked up by SwiftPM.

**Parallel build/runtime lock:** builds may run concurrently only with unique derived-data paths per agent. Any command using the shared simulator or physical device (`simctl`, install/launch, UI checks, `xcodebuild test`, device install) must be wrapped with `Scripts/sim-lock.sh <command...>` so agents serialize instead of overwriting each other. Feature agents don't run runtime checks while QA/integration owns the simulator; QA and integration never run at the same time; only integration installs to device.

## Demo mode

Pass `-demo` (Scheme → Run → Arguments, or `Scripts/sim-lock.sh xcrun simctl launch DD330DAD-32C8-418D-886C-ED53BAACEE0A id.kpvendor.Montra -demo`) to populate an empty store with `SeedData.demo(...)`: three profiles and consistent current/previous-month sample transactions. Existing data is left untouched, so start from an empty store (terminate + uninstall or clear the app data container first). `-startTab overview|transactions|profiles|settings` is available as a QA launch hook.

## Parallel workflow

Implementation is split across agents with one owner per directory; see `Docs/Workflow-SOP.md` for roles, phases, gates and definition of done.

| Owner | Scope |
|---|---|
| integration | `Packages/MontraKit/Package.swift`, `Montra/`, `Scripts/`, `Montra.xcodeproj/`, `README.md`, `Docs/` (builds/install/docs) |
| core | `Sources/MontraDomain`, `MontraData`, `MontraLibrary`, `Tests/` |
| design | `Sources/MontraDesignSystem` (Core UI) |
| feature owners | their folder under `Sources/MontraFeatures` (Overview, Transactions/Breakdown/Transaction Editor, Profiles, Categories, Onboarding/Root, Settings) |
| QA | independent behavior + visual parity audit; never edits others' files |

**Mandatory pipeline:** Design (`Designs/Montra.fig` via open-pencil MCP) → Core (`MontraDesignSystem` + `Visual-Parity.md` mapping/spec rules; shared patterns routed to Core first) → Feature agents (native components/Core wrappers only, metadata-backed specs, no guessing) → per-feature pre-QA compliance audit **CLEAN** + orchestrator personal review → QA two-pass (all findings incl. lowest priority fixed/accepted) → integration build/tests/install. No stored reference PNG exports — use open-pencil MCP on demand. Agents edit only files they own; no commit unless asked (when asked follow `Docs/Gitflow.md`). Full steps and gates: `Docs/Workflow-SOP.md`.
