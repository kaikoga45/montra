# Montra — Gitflow Branching & Release Workflow

> Start at [`README.md`](README.md). Process: [`Workflow-SOP.md`](Workflow-SOP.md). Standards: [`Engineering-Standards.md`](Engineering-Standards.md).

Montra uses a **Gitflow** branching model for all git work (feature work, bug fixes, releases, hotfixes, publishing). The local repository is configured for `main` + `develop` with the prefixes below.

## Branches

| Branch | Purpose | Branches from | Merges into |
|---|---|---|---|
| `main` | Production/released baseline. Release-only; never commit directly. Every release is tagged. | — | — |
| `develop` | Integration branch for ongoing work; always the next release baseline. | `main` (initial) | — |
| `feature/<name>` | New capability or non-urgent change. | `develop` | `develop` |
| `bugfix/<name>` | Non-urgent defect fix. | `develop` | `develop` |
| `release/<version>` | Release stabilization: only release fixes, docs, versioning, and verification. | `develop` | `main` + back into `develop` |
| `hotfix/<version>` | Urgent production fix. | `main` | `main` + back into `develop` (and active release if present) |
| `support/<version>` (optional) | Long-lived maintenance for an old release. | `main` | — |

Prefixes are configured locally: `feature/`, `bugfix/`, `release/`, `hotfix/`, `support/`.

**Branch protection:** both `main` and `develop` are protected on GitHub: pull requests are required (0 required approvals), force pushes and deletions are blocked, and the rules apply to administrators too (no bypass). All merges into either branch go through a pull request; direct pushes are rejected.

## Day-to-day flow

1. Start from an up-to-date `develop`:
   ```sh
   git switch develop
   git pull --ff-only
   ```
2. Branch for the task:
   ```sh
   git switch -c feature/<name>       # or bugfix/<name>
   ```
   Pull-request titles follow the branch name: replace the first `/` with `: ` and replace hyphens/underscores with spaces (for example `feature/new-charts` → `feature: new charts`).
3. Make scoped changes in the owned files; never commit build output, caches, local secrets, or render artifacts (`.build/`, `DerivedData/`, `.DS_Store`, temp renders).
4. Commit logically grouped changes with concise imperative messages; keep commits focused (for example docs separately from behavior changes). Report what changed and the commit(s).
5. Push the branch, open a pull request into **`develop`**, and merge it with a merge commit through GitHub; then delete the finished branch. Both `develop` and `main` are protected — never push directly to them:
   ```sh
   git push -u origin feature/<name>
   # Open PR: feature/<name> → develop (title derived from branch; plain-language body)
   # Merge the PR on GitHub (merge commit), then:
   git switch develop
   git pull --ff-only
   git branch -d feature/<name>
   ```
6. Never commit directly to `main` or `develop`; `main` only receives release/hotfix pull requests, and `develop` only receives feature/bugfix/back-merge pull requests.

## Release flow

1. When `develop` is release-ready (QA CLEAN, integration build/tests/smoke complete), create and push the release branch:
   ```sh
   git switch develop
   git pull --ff-only
   git switch -c release/<version>
   git push -u origin release/<version>
   ```
2. Run final verification on the release branch; only release fixes/docs/version changes belong here. Any additional commit stays on `release/<version>` and is pushed there.
3. Open a pull request `release/<version>` → `main` and merge it through GitHub. Sync `main` locally and tag the merged release:
   ```sh
   git switch main
   git pull --ff-only
   git tag -a v<version> -m "v<version>"
   git push origin v<version>
   ```
4. Back-merge into `develop` so release fixes are not lost: open a pull request `release/<version>` → `develop` (or merge the release tip via PR if it has commits not yet in `develop`), merge through GitHub, then delete the release branch locally and remotely:
   ```sh
   git switch develop
   git pull --ff-only
   git branch -d release/<version>
   git push origin --delete release/<version>
   ```
5. If the release branch has no commits beyond what `develop` already has, the back-merge PR is unnecessary; delete the release branch after tagging.

## Hotfix flow

1. Branch from `main`: `git switch -c hotfix/<version> main`.
2. Fix and verify the production issue (same QA/build gates as normal changes).
3. Push the branch and open a pull request `hotfix/<version>` → `main`; merge through GitHub, then sync `main`, tag the patch release, and push the tag:
   ```sh
   git switch main
   git pull --ff-only
   git tag -a v<version> -m "v<version>"
   git push origin v<version>
   ```
4. Back-merge into `develop` via a pull request `hotfix/<version>` → `develop` (and any active release branch) and merge through GitHub; delete the hotfix branch.

## Release & PR communication

Every release pull request and GitHub Release uses the concise, plain-language format in [`Release-Template.md`](Release-Template.md):

- **PR title** is derived from the branch name (`release/1.0.0` → `release: 1.0.0`; hyphens/underscores become spaces).
- **GitHub Release title** exactly matches the git tag (`v1.0.0` → `v1.0.0`).
- **Body:** identical `Summary`, `Highlights`, and optional `Notes` for both PR and release; no `Checks` section; short, user-focused, no implementation jargon.
- Never claim an untested install or check in the PR/release text.

## Remote & publish hygiene

- Canonical repository: `kaikoga45/montra` on the **personal** GitHub account. Verify the active git identity/remote before any push; never push to a work account or another project.
- Protected branches (`main`, `develop`) reject direct pushes and force pushes — merges happen only through pull requests. Tag pushes are allowed; pushing a branch other than the protected target is allowed.
- Push only the current branch (or tag) to its configured upstream; do not force-push unless explicitly requested. Branch rules are strict for admins too; temporary settings changes are needed only for an intentional emergency.
- When the user asks to commit/push/release, follow this flow and report branches, commit hashes, tags, and push results. Do not create commits or push without an explicit request.
- Keep the working tree clean between tasks; docs/design/QA changes follow their own propagation gates before commit.
