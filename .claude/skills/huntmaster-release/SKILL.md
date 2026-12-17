---
name: huntmaster-release
description: Version and deploy HuntMaster after a change. Decide patch, minor or major; write the CHANGELOG entry; bump the TOC, guide and changelog together; then build, verify and install into the local WoW Forever client for testing; and tell the user whether to /reload or restart. Use after any change to files in HuntMaster/, and when the user asks to release, publish or tag a version.
---

# Releasing and deploying HuntMaster

Every change to `HuntMaster/` gets its own version and is installed into the game right away, so the user can test exactly what will ship. Changes only to `tests/`, `docs/`, `scripts/` or `.github/` do not bump the version.

## 1. Decide the bump

The current version is `python3 scripts/hm.py version`. Decide on your own, using this table (also in CONTRIBUTING.md):

| Bump | When |
| --- | --- |
| **patch** | Fixes, and small changes to existing features: layout, wording, a tab or column in an existing view, TOC metadata. No new setting and no new saved field. |
| **minor** | A new feature, a new setting, a new file in the TOC, a new saved field with a migration, or a new Journal page or view |
| **major** | Saved data that older versions cannot read, removed features or settings, or a new minimum client. Ask the user before a major bump. |

- One request is one bump, even if it touches several files.
- If the user tests a version and asks for a fix, that fix is the next patch. Never reuse a version that was already installed.

## 2. Write the CHANGELOG entry first

Under `## [Unreleased]` in `CHANGELOG.md`, add bullets under `### Added`, `### Changed`, `### Fixed` or `### Removed`:

- Write for players. Say what they will see, not function names.
- Keep each bullet to one line. Put details in `HuntMaster/README.md`.
- If the release adds files or changes the TOC, end with: "Restart the client after updating."

`bump` refuses to run while `[Unreleased]` is empty.

## 3. Bump and deploy

```sh
python3 scripts/hm.py bump patch      # or minor / major / X.Y.Z
python3 scripts/hm.py deploy
```

- `bump` writes the version into `HuntMaster/HuntMaster.toc`, the first line of `HuntMaster/README.md` (`# HuntMaster X.Y.Z`) and `CHANGELOG.md` (`## [X.Y.Z] - date`).
- `deploy` runs these steps:
  1. **check:** versions agree, the TOC lists every Lua file, and there are no stray files
  2. **test:** the Lua simulations
  3. **build:** `dist/HuntMaster-X.Y.Z.zip`, unzipped, compared with the source and tested again
  4. **install:** backs up the installed copy to `dist/backups/` (last 10 kept), unzips the build into the AddOns folder, verifies it, and prints whether a restart is needed

If a step fails, fix the cause and run `deploy` again. Never skip the tests and never install a build that failed. If the AddOns folder is not found, tell the user to set `HUNTMASTER_ADDONS`.

## 4. Record what to check in game

Add a `### X.Y.Z` list to `docs/testing-in-game.md` under "Pending checks by version". List the concrete things only the game can confirm for this change.

## 5. Report

Tell the user:

- the new version
- what changed
- the test result
- **"restart the client"** or **"/reload is enough"**, exactly as `deploy` printed it
- the in-game checks

Mention that nothing was committed.

## Publishing (only when the user asks)

- The user commits and pushes. Do not commit, tag or push yourself unless the user asks.
- Releases are automatic: a push to `main` whose TOC version has no GitHub release yet publishes one. A push that keeps the version releases nothing.
- `.github/workflows/release.yml` then:
  - runs check, the tests and the build (a failure publishes nothing)
  - creates the tag `vX.Y.Z` on the pushed commit
  - publishes the release with the zip and the CHANGELOG section as its notes (`hm.py notes X.Y.Z`)
  - uploads the same zip to CurseForge (project 1864221, `scripts/curseforge.py`, secret `CF_API_KEY` in the `release` environment) as a WoW Forever Release file
- Pushing a tag by hand still works (it must match the TOC), and Actions → Release → Run workflow retries a failed release.
- So never push a bumped version to `main` that the user has not tested: pushing it is releasing it.

## Rolling back

Installed copies are backed up as `dist/backups/HuntMaster-<old version>-<timestamp>/`. To roll back:

1. Copy one over the AddOns `HuntMaster` folder.
2. Restart the client.

Builds older than this repository are in the user's archive folder outside the repo.
