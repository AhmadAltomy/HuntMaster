# Contributing to HuntMaster

Thanks for helping. Bug reports with the client build and `/hm debug` output are as welcome as code.

## Setup

You need Python 3.9 or later and a WoW Forever client to test in game. No system Lua is needed: the tests run Lua 5.1 through [lupa](https://pypi.org/project/lupa/), which `scripts/hm.py` installs into `.venv` the first time.

```sh
git clone https://github.com/AhmadAltomy/HuntMaster.git
cd HuntMaster
python3 scripts/hm.py test
```

The install step uses the default Forever AddOns folder for macOS or Windows. If yours is elsewhere, set it:

```sh
export HUNTMASTER_ADDONS="/path/to/World of Warcraft/_forever_/Interface/AddOns"
```

## Layout

| Path | What |
| --- | --- |
| `HuntMaster/` | The addon, exactly as it ships: TOC, Lua files, `Bindings.xml` and the player guide `README.md` |
| `tests/` | Lua simulations of the whole addon (`hunt.lua`, `features.lua`) and their runner |
| `scripts/hm.py` | Test, check, version bump, build, install, deploy |
| `docs/` | [Architecture](docs/architecture.md), [in-game checklists](docs/testing-in-game.md), feature plans, and WoW Forever addon development guides |
| `reports/`, `research_notes/` | Research behind the docs |
| `.claude/skills/` | Instructions for Claude Code when it works on this repo |

## Workflow

To contribute, fork the repository, make your change on a branch of your fork and open a pull request against `main`. Only the maintainer pushes to `main`. A pull request needs the **test** check (CI) to pass and its review conversations resolved, and it is merged as one squashed commit. Workflows on pull requests from outside contributors run after the maintainer approves them.

1. Make the change in `HuntMaster/`. Read [docs/architecture.md](docs/architecture.md) first to find the right file.
2. Add or update a test in `tests/features.lua`. Put a new feature in its own numbered `do ... end` section.
3. Describe the change under **[Unreleased]** in `CHANGELOG.md`, and in `HuntMaster/README.md` if players will notice it.
4. Bump the version (see below), then deploy to your game:

   ```sh
   python3 scripts/hm.py bump patch     # or minor / major
   python3 scripts/hm.py deploy         # check, test, build dist/HuntMaster-X.Y.Z.zip, back up and install
   ```

5. Check it in game. `deploy` says whether `/reload` is enough or the client needs a restart. See [docs/testing-in-game.md](docs/testing-in-game.md).

## Versioning

HuntMaster uses [Semantic Versioning](https://semver.org/). The version lives in `HuntMaster/HuntMaster.toc`. `hm.py bump` also writes it into the player guide's heading and dates the CHANGELOG section, and `hm.py check` fails when the three disagree.

| Bump | When | Examples |
| --- | --- | --- |
| **patch** `3.3.1 → 3.3.2` | Fixes and small changes to existing features; no new settings or saved data | a wrong count, a layout fix, tabs in an existing view, wording, TOC metadata |
| **minor** `3.3.x → 3.4.0` | New features, new settings, new files, or new saved fields with a migration | gathering, alerts, a new Journal page |
| **major** `3.x → 4.0.0` | Breaking changes: saved data that older versions cannot read, removed features, a new minimum client; or a release that changes what HuntMaster is | rewriting the saved format, dropping a mode, the 4.0 farm planner |

Changes outside `HuntMaster/` (tests, docs, scripts, CI) do not change the version.

## Releasing

Releases are automatic. On every push to `main`, the **Release** workflow reads the version in the TOC. If that version has no GitHub release yet, it checks, tests and builds the zip, then creates the tag (`v4.3.1`) and the release, with the CHANGELOG section as its notes. A push that does not change the version (tests, docs, scripts, CI) releases nothing.

So, to release: bump the version (`python3 scripts/hm.py bump patch|minor|major`), commit, and push to `main`.

- The same zip is then uploaded to [CurseForge](https://www.curseforge.com/wow/addons) as a Release file for WoW Forever, with the CHANGELOG section as its changelog (`scripts/curseforge.py`, the `CF_API_KEY` secret of the `release` environment, which only `main` and `v*` tags can use). The game version is looked up from the TOC's Interface each time; if CurseForge does not list it yet, the upload fails and the GitHub release stays.
- If a step fails, nothing is tagged or released. Fix it and push again, or use **Actions → Release → Run workflow** to retry. Run workflow with **curseforge: check** only looks up the CurseForge game version; **curseforge: upload** uploads main's version again (with **since**, such as `3.3.2`, its changelog lists every version after that one).
- Pushing a tag by hand (`git tag v4.3.1 && git push origin v4.3.1`) still works. The tag must match the TOC version.

## Code style

- Lua 5.1 with 4-space indentation, as the existing files are written. Keep functions small and file-local (`local function`) unless another file needs them, then put them on `H`.
- Guard client values with `issecretvalue`. Key mobs and items by ID, never by name.
- Build UI with the `H.U` kit (UI.lua) so it matches the rest.
- Keep the tracker calm. New numbers go in hovers, Details or the Journal, or appear only when they apply. Alerts fire once per crossing and never during combat.
