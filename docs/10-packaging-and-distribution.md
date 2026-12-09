# Ship Forever Addons That Survive Patches

**Treat GitHub as source of truth, BigWigs packager as the release zipper/uploader, and Forever Interface `16001` (verify live) as a first-class TOC target—not an afterthought.** A Forever-first package installs into `World of Warcraft\_forever_\Interface\AddOns`, declares the Forever interface number (and optional `_Forever.toc` / multi-Interface), embeds libs via `.pkgmeta`, and ships on a git tag to CurseForge / Wago / GitHub. TOC bumps alone do not equal compatibility; smoke-test APIs after every patch. ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [foreverbase install](https://foreverbase.org/en/addons/install/); [Using the BigWigs Packager with GitHub Actions](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions))

## Authoring toolchain

| Piece | Role |
| --- | --- |
| VS Code / Cursor | Edit Lua 5.1 addon code |
| sumneko LuaLS (`sumneko.lua`) | Language server |
| [Ketho/vscode-wow-api](https://github.com/Ketho/vscode-wow-api) | WoW API annotations; activates when a `.toc` is present |
| `stanzilla.vscode-wow-toc` | TOC editing |
| Optional StyLua | Formatting |
| Luacheck (or Selene) | Lint / CI |
| [BigWigsMods/packager](https://github.com/BigWigsMods/packager) | Zip, externals, changelog, uploads |

Community starter guidance: [better-addons.com – Starter Template](https://www.better-addons.com/starter-template/); Marketplace: [ketho.wow-api](https://marketplace.visualstudio.com/items?itemName=ketho.wow-api).

### LuaLS / Luacheck checklist

- [ ] Runtime **Lua 5.1**; disable `io` / `os` / `package` / `debug` builtins
- [ ] Ignore `Libs/`, `.release/`, `.github/`
- [ ] Flavor filtering via [wowlua-ls](https://tradeskillmaster.github.io/wowlua-ls/guide/flavor-filtering.html) (`.wowluarc.json` / TOC suffixes) including **`forever`**
- [ ] `.luacheckrc`: `std = "lua51"`; declare addon globals + WoW `read_globals` ([Luacheck config](https://luacheck.readthedocs.io/en/stable/config.html); community globals: Jayrgo/wow-luacheckrc via starter template)
- [ ] CI: `nebularg/actions-luacheck` on PR/push

### Day-to-day loop

1. Edit → Luacheck locally
2. Copy/symlink into `_forever_\Interface\AddOns\MyAddon`
3. Full restart for **new** folders; `/reload` for file/TOC edits after discovery ([foreverbase](https://foreverbase.org/en/addons/install/); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))
4. BugGrabber / Swatter for errors
5. Tag when ready

Prefer OptionalDeps + standalone Ace3 in development; let packager embed libs for distribution via `.pkgmeta` `externals`.

## Forever + multi-Interface TOC

**Authoritative live number:** `/dump select(4, GetBuildInfo())` (or `/run print((select(4, GetBuildInfo())))`). Wiki tables lag. ([Getting the current interface number](https://warcraft.wiki.gg/wiki/Getting_the_current_interface_number); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

| Client | Interface (wiki, Nov 2026 — re-dump before ship) | TOC suffix |
| --- | --- | --- |
| **Forever** | **`16001`** | `_Forever` / `_Camelot` |
| Standard (Retail/Midnight) | `120105` | `_Standard` |
| Mists | `50504` | `_Mists` |
| Cata | `40402` | `_Cata` |
| Classic Era | `11509` | `_Vanilla` |
| Family mainline | — | `_Mainline` (standard, forever, camelot, …) |
| Family classic | — | `_Classic` (**all** Classic clients — not Era-only) |

([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); Forever notes: [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes))

### Forever-first TOC patterns

**Minimal Forever-only:**

```toc
## Interface: 16001
## Title: MyAddon
## Version: @project-version@
## X-Curse-Project-ID: 1234
## X-Wago-ID: he54k6bL
MyAddon.lua
```

**Multi-flavor one TOC (preferred when file lists match):**

```toc
## Interface: 16001, 120105, 50504, 11509
```

Comma-delimited Interface supported since Patch 10.2.7. ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

**Restrict load to Forever:**

```toc
## AllowLoadGameType: forever
## ExcludeLoadGameType: standard, classic
```

Unrecognized AllowLoad types can still pass on older clients — pair with Exclude. ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

**Suffix search order:** game-type (`_Forever`) → family (`_Mainline`) → bare `MyAddon.toc`. Shipping only `_Mainline.toc` without `16001` can load on Forever but show **out-of-date**. ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md))

**Runtime flavor:** use `WOW_PROJECT_ID` / `WOW_PROJECT_CAMELOT` (18) — do not rely on packager `@version-retail@` blocks when shipping one multi-flavor zip. ([Packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Patch 1.60.1](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes))

**Packager TOC split:** multiple `## Interface-[Type]:` lines + `-S` / `enable-toc-creation: yes` generates flavor-specific TOC files. ([Packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md))

```toc
## Interface: 120100
## Interface-Classic: 11509
## Interface-Mists: 50504
```

Optional CI: [NumyAddon/ToCVersions](https://github.com/NumyAddon/ToCVersions) replaces `@toc-version-retail@` / `@toc-version-classic@` at build time.

### Interface bump checklist

- [ ] `/dump select(4, GetBuildInfo())` on **Forever** (and every claimed flavor)
- [ ] Update `## Interface` / `Interface-*` / suffix TOCs
- [ ] Fix LuaLS / flavor-filter errors
- [ ] Smoke-test each claimed client — never bump Interface for untested flavors
- [ ] Re-test embed library Interfaces inside the zip

## `.pkgmeta` and BigWigs packager

[Packager](https://github.com/BigWigsMods/packager) (`release.sh` / `BigWigsMods/packager@v2`): builds zip from VCS, fetches externals, keyword substitution, changelog from tags, uploads to CurseForge / WoWI / Wago / GitHub. ([README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [wiki tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions); [.pkgmeta wiki](https://github.com/BigWigsMods/packager/wiki/Preparing-the-PackageMeta-File))

### Minimal `.pkgmeta`

```yaml
package-as: MyAddOn
externals:
  Libs/LibStub: https://repos.wowace.com/wow/libstub/trunk
  Libs/CallbackHandler-1.0: https://repos.wowace.com/wow/callbackhandler/trunk/CallbackHandler-1.0
  # Ace* from repos.curseforge.com/wow/ace3/trunk/... as needed
ignore:
  - .git
  - .github
  - .vscode
  - Tests
  - README.md
enable-toc-creation: no   # yes if using Interface-[Type] splitting
```

Key directives: `package-as`, `externals`, `ignore`, `plain-copy`, `manual-changelog`, `enable-nolib-creation`, `enable-toc-creation`, dependency relation fields. ([Packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md))

Build hygiene: `@debug@` stripped/disabled in packages; `@do-not-package@` removed; never commit API tokens or embedded Libs when using externals.

CLI upload flags: `-p` Curse, `-w` WoWI, `-a` Wago; `0` unsets TOC value. Multi-game detection follows Interface / TOC suffixes — avoid unnecessary `-g` single-flavor builds. ([Packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md))

Dry-run: `release.sh -d -z` and inspect `.release` zip (libs present, debug stripped).

## CurseForge, Wago, GitHub Releases

### TOC project IDs

| Field | Value |
| --- | --- |
| `## X-Curse-Project-ID:` | Numeric ID from About Project sidebar (**not** URL slug) |
| `## X-Wago-ID:` | 8-char alphanumeric from Wago developer dashboard |
| `## X-WoWI-ID:` | From WowInterface URL |

([Packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Wago docs](https://docs.wago.io/); [wiki Actions tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions))

Missing secret or blank project ID → packager **silently skips** that platform. ([better-addons Publishing](https://www.better-addons.com/publishing/); [XLoot release.yml](https://github.com/Xuerian/XLoot/blob/master/.github/workflows/release.yml))

### Secrets (GitHub Actions convention)

| Secret | Source |
| --- | --- |
| `CF_API_KEY` | [CurseForge API tokens](https://wow.curseforge.com/account/api-tokens) |
| `WAGO_API_TOKEN` | [addons.wago.io/account/apikeys](https://addons.wago.io/account/apikeys) |
| `WOWI_API_TOKEN` | WowInterface API tokens |
| `GITHUB_OAUTH` / `GITHUB_TOKEN` | Needs **read/write** workflow permissions |

Local `release.sh` env names in packager README often differ (`CF_API_TOKEN`, `GH_API_TOKEN`) from Actions examples (`CF_API_KEY`, `GITHUB_OAUTH`) — match the path you use. ([Packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [wiki tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions))

### Minimal release workflow

```yaml
on:
  push:
    tags:
      - "*"
jobs:
  release:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0   # full history for changelogs
      - uses: BigWigsMods/packager@v2
        env:
          CF_API_KEY: ${{ secrets.CF_API_KEY }}
          WAGO_API_TOKEN: ${{ secrets.WAGO_API_TOKEN }}
          GITHUB_OAUTH: ${{ secrets.GITHUB_TOKEN }}
```

([wiki tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions))

Wago also supports manual `POST https://addons.wago.io/api/projects/<id>/version` and GitHub-connected webhooks — omit packager `WAGO_API_TOKEN` if a webhook would double-publish. ([Wago docs](https://docs.wago.io/); [CoolPlan release.yml](https://github.com/pingping-e/CoolPlan/blob/main/.github/workflows/release.yml))

## Versioning and changelog

- Tag = shipped version (`v1.4.2` or `1.4.2`); packager substitutes `## Version: @project-version@`
- Tag containing `alpha` → Alpha channel; `beta` → Beta; else Release (community convention). ([XLoot release.yml](https://github.com/Xuerian/XLoot/blob/master/.github/workflows/release.yml); [better-addons Publishing](https://www.better-addons.com/publishing/))
- Prefer packager auto-changelog from commits since previous tag; or `.pkgmeta` `manual-changelog` / `changelog-title`
- User-facing entries: Fixed / Changed / Added; call out Forever / Interface / flavor support explicitly

## End-to-end ship workflow

1. Create CurseForge / Wago / WoWI projects; paste IDs into TOC
2. Create API tokens → GitHub Actions secrets; enable Actions **write** permission
3. Commit `.pkgmeta`, lint + release workflows, TOC IDs
4. Push; PR lint green
5. Smoke-test Forever (and every claimed flavor)
6. `git tag vX.Y.Z && git push origin vX.Y.Z`
7. Watch Actions; verify each store page + GitHub Release assets
8. If first workflow+tag failed to trigger, push another tag ([XLoot notes](https://github.com/Xuerian/XLoot/blob/master/.github/workflows/release.yml))

Start with CurseForge only; add Wago/WoWI when IDs and tokens exist.

## Pre-release QA checklist

- [ ] `luacheck` clean (or known waived warnings only)
- [ ] Forever `GetBuildInfo()` TOC matches every claimed `## Interface` / `Interface-*`
- [ ] Install path documented: `_forever_\Interface\AddOns` ([foreverbase](https://foreverbase.org/en/addons/install/))
- [ ] Fresh SV + upgrade SV paths tested
- [ ] Profile / slash / config / locale fallback smoke-tested
- [ ] `/reload` and logout preserve settings
- [ ] Combat lockdown / restricted actions verified
- [ ] No hard-coded localized spell/item names in logic
- [ ] TOC Title / Notes / Version / Author / `X-*-ID` complete
- [ ] Dry-run packager; inspect `.release` zip (libs in, debug out, no `.git`)
- [ ] After tag: CurseForge file, Wago version, GitHub Release, WowInterface if used

## Patch-break survival tips

| Failure mode | Survival move |
| --- | --- |
| Mass “out of date” reports | Bump Interface only after Forever smoke test; instruct users not to rely on “Load out of date” as a fix |
| API removed/renamed | Flavor-filter LuaLS; gate with `WOW_PROJECT_ID`; ship hotfix tag |
| Secret values / untrusted UI | Re-audit frames that read combat/unit secrets after major expansions |
| Classic vs Forever API gaps | Separate TOC file lists or inline `[Game]` / `AllowLoadGameType` filters |
| Stale embed libs in zip | Refresh `.pkgmeta` externals; verify lib Interfaces |
| SV schema without migration | Ship `dbVersion` + one-shot migrator before nil storms |
| Double Wago publish | Pick packager **or** webhook, not both |
| Silent CurseForge skip | Confirm numeric `X-Curse-Project-ID` + `CF_API_KEY` |

Most post-patch fires are outdated Interface, untested API removals, or SV/default merge bugs—not packaging failures.

### Sources

- [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- [Warcraft Wiki – Getting the current interface number](https://warcraft.wiki.gg/wiki/Getting_the_current_interface_number)
- [Warcraft Wiki – Using the BigWigs Packager with GitHub Actions](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- [BigWigsMods/packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)
- [Preparing the PackageMeta File](https://github.com/BigWigsMods/packager/wiki/Preparing-the-PackageMeta-File)
- [Wago docs](https://docs.wago.io/)
- [better-addons – Starter Template](https://www.better-addons.com/starter-template/)
- [better-addons – Publishing](https://www.better-addons.com/publishing/)
- [Ketho/vscode-wow-api](https://github.com/Ketho/vscode-wow-api)
- [foreverbase – How to install addons](https://foreverbase.org/en/addons/install/)
- [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)
