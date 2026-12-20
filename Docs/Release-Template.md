# Montra — Release & PR Communication Template

Use this same format for every release pull request and GitHub Release. Keep it short and understandable to people who are not software engineers.

## Titles

- **PR title** comes from the branch name: replace the first `/` with `: ` and replace hyphens/underscores with spaces.
  - `release/1.0.0` → `release: 1.0.0`
  - `feature/new-charts` → `feature: new charts`
  - `bugfix/sheet-flash` → `bugfix: sheet flash`
  - `hotfix/1.0.1` → `hotfix: 1.0.1`
  - `support/1.0` → `support: 1.0`
- **GitHub Release title** must exactly match the git tag: tag `v1.0.0` → release title `v1.0.0`.

## Body template

Use this for both the PR description and the GitHub Release body:

```md
## Summary
One or two simple sentences: what this release gives people and why it matters.

## Highlights
- Three to five short user-facing points, starting with an action verb.
- Plain language only: no file names, tools, commits, or implementation details.

## Notes
Optional, only if needed: upgrade notes or known limitations. Keep it short.
```

## Rules

- Use the same body text for the release PR and the GitHub Release.
- Do not add a `Checks` section.
- Keep it short (≤120 words), plain language, and user-focused; omit `Notes` if there is nothing useful to add.
- Only state what has been verified; never claim an untested installation or device check.
