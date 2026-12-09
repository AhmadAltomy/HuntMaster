# WoW Addon SavedVariables, Localization, Packaging & Authoring Workflow

## When are SavedVariables loaded/saved relative to ADDON_LOADED / PLAYER_LOGOUT?

### Takeaway
SavedVariables are loaded **after** addon Lua/XML execute and **immediately before** `ADDON_LOADED` for that addon; they are written to disk **after** `PLAYER_LOGOUT` (on logout, disconnect, quit, or `/reload`). Initialize/merge defaults only on `ADDON_LOADED` (or AceAddon `OnInitialize`); use `PLAYER_LOGOUT` only for last-minute mutations.

### Cited Findings
- Declaring persistence: add `## SavedVariables: FOOBAR` (account-wide) or `## SavedVariablesPerCharacter: FOOBAR` (per character) to the `.toc`; names must be globals (not `local`). — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- Load order for SavedVariables: (1) FrameXML loads, (2) addon code loads and executes, (3) SavedVariables for one addon at a time are loaded/executed, then `ADDON_LOADED` fires for that addon, (4) `PLAYER_LOGIN` fires once all non-LoD addons are loaded. — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [Warcraft Wiki – AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process)
- By default, SavedVariables load after the last file listed in the TOC; `## LoadSavedVariablesFirst: 1` can load them before script files instead. — [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Warcraft Wiki – AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process)
- `ADDON_LOADED` is the earliest safe time to read SavedVariables; confirm the addon name via the first event argument and deregister to avoid repeated callbacks. — [Warcraft Wiki – AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process)
- Client writes listed globals to disk on logout, disconnect, quit, or `/reload`. — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- `PLAYER_LOGOUT` fires when the player logs out or the UI is reloaded, just before SavedVariables are saved; it fires after `PLAYER_LEAVING_WORLD`. — [Warcraft Wiki – PLAYER_LOGOUT](https://warcraft.wiki.gg/wiki/PLAYER_LOGOUT); [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- Logout sequence also lists `ADDONS_UNLOADING` as the point when all addons commit SavedVariables prior to reload/quit/logoff; it does not occur during a crash or Alt-F4 (wiki marks some of this with citation-needed). — [Warcraft Wiki – AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process)
- Talk-page note: at least one author reported `PLAYER_LOGOUT` not behaving as expected for pre-save writes while `PLAYER_LEAVING_WORLD` worked for their case — treat as anecdotal conflict. — [Warcraft Wiki – Event talk:PLAYER_LOGOUT](https://warcraft.wiki.gg/wiki/Event_talk:PLAYER_LOGOUT)
- Storage paths: `WTF\Account\<ACCOUNT>\SavedVariables\<AddOn>.lua` (account) and `WTF\Account\<ACCOUNT>\<Realm>\<Char>\SavedVariables\<AddOn>.lua` (per-character). — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- Only strings, booleans, numbers, and tables persist; functions/userdata/coroutines do not; circular table refs may not be preserved; multiple SV names pointing at the same table become separate copies after reload. — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- Pitfall: defaults assigned at file-load time are overwritten when SVs load; SVs are not available during initial file execution. — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- AceDB must be created after SVs load (`OnInitialize` / `ADDON_LOADED`); otherwise the real SV table will override what you registered. — [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)

### Inferences
- Safe pattern: register for `ADDON_LOADED`, gate on addon name, then either nil-check initialize or hand the global SV table to AceDB; never write “defaults into `_G`” at top level expecting them to survive.
- Prefer keeping live config in memory continuously; use `PLAYER_LOGOUT` only for derived/last-seen values that should not be written continuously.
- For crash resilience, persist critical state earlier (on change / periodic), because `ADDONS_UNLOADING` / normal save paths do not run on hard crash.

### Gaps
- Exact ordering between `PLAYER_LOGOUT` and the physical write vs `ADDONS_UNLOADING` still has wiki citation-needed notes; production guidance should treat both as “late logout” and not rely on undocumented ordering details.
- No official Blizzard document was found quantifying SV size limits beyond the `SAVED_VARIABLES_TOO_LARGE` event mentioned on the loading-process page.

---

## How should defaults be merged safely?

### Takeaway
Never overwrite existing SavedVariables with a full defaults table. Either nil-initialize missing keys, deep-merge defaults into absent paths only, or use AceDB-3.0’s smart defaults (metatable-backed; unchanged defaults are not written to disk). Always create/register the DB on `ADDON_LOADED` / `OnInitialize`.

### Cited Findings
- Manual first-run pattern: after `ADDON_LOADED`, if the SV is `nil`, assign defaults (wiki example sets `HaveWeMetCount = 0`). — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- Tables make defaults harder when keys are added/removed across versions; the wiki explicitly flags table defaulting as a common pitfall. — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- AceDB-3.0: declare `## SavedVariables: MyAddonDB`, then `LibStub("AceDB-3.0"):New("MyAddonDB", defaults[, defaultProfile])` in `OnInitialize`. — [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial); [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0)
- AceDB data types: `char`, `realm`, `class`, `race`, `faction`, `factionrealm`, `locale`, `global`, `profile` — usable together in one SV. — [AceDB-3.0 source / API docs](https://github.com/WoWUIDev/Ace3/blob/master/AceDB-3.0/AceDB-3.0.lua); [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- Default profile: omit 3rd arg → character-specific profile; pass `true` → shared profile named `"Default"`; pass a string → that profile name. — [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0)
- Smart defaults: AceDB applies defaults in memory; community confirmation that unchanged defaults are **not** written to the SV file (`nil` on disk still reads as the default). — [WoWInterface thread – AceDB lost default values](https://www.wowinterface.com/forums/showthread.php?t=55744); [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- Magic keys: `['*']` supplies defaults for undefined sibling keys; `['**']` also inherits into explicitly defined sibling tables for missing fields. — [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- Profile change callbacks to refresh UI: `OnProfileChanged`, `OnProfileCopied`, `OnProfileReset` (also `OnDatabaseShutdown` before SV cleanup on logout). — [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- Per-character vs profiles: AceDB `char` namespace lives in the same account SV as profiles; alternatively use a separate `## SavedVariablesPerCharacter` for large per-char datasets. — [WoWInterface archive – AceDB question](https://wowinterface.com/forums/archive/index.php/index.php/t-43181.html)

### Inferences
- Recommended merge strategies (safe → preferred):
  1. **AceDB** for any non-trivial options/profiles.
  2. Manual deep-merge: only fill `nil` keys from a defaults table; never `MyDB = CopyTable(defaults)`.
  3. Version key + migration function when renaming/removing options.
- Store account-wide profiles in `## SavedVariables`; use `## SavedVariablesPerCharacter` for true per-char state that should never follow a shared profile.
- After profile switches, re-apply settings to frames/hooks via AceDB callbacks — do not assume widgets re-read the DB automatically.

### Gaps
- No single canonical “CopyDefaults” snippet is published by Blizzard; authors either hand-roll merges or use AceDB. Exact AceDB internal `copyDefaults` semantics beyond tutorial/API descriptions were not fully re-verified against every AceDB minor version.

---

## How do you localize strings properly?

### Takeaway
Separate user-facing strings from logic; look them up via a locale table keyed by English (or stable IDs). Use `GetLocale()` for client locale, load locale files before consuming code, and prefer AceLocale-3.0 for fallback-to-default. For **correctness across locales**, identify game entities by ID (items/spells/NPCs/quests), not localized names.

### Cited Findings
- Internationalization vs localization: API is consistent across clients, but hard-coded spell/item/NPC/quest/zone **names** break on other locales; prefer IDs (`GetSpellInfo(id)`, item IDs, GUIDs, quest IDs). — [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- Alphabetically ordered API returns (spellbook, zone lists, etc.) can change order per locale — do not hardcode indices. — [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- TOC localization: `Title-frFR`, `Notes-deDE`, etc., localize the addon list UI. — [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- DIY pattern: metatable `__index` returning the key as default; locale files mutate the table when `GetLocale() == "frFR"` (etc.); load core → locale files → consuming code. — [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- UTF-8 is supported; save `.lua` as UTF-8 or use byte escapes. — [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- Reuse Blizzard `GlobalStrings.lua` where applicable; derive combat/system message patterns carefully (argument order may use `%2$s` style). — [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- AceLocale-3.0: `NewLocale(app, "enUS", true)` for default locale (`L["Key"] = true` means key==value); other locales `NewLocale(app, "deDE")` then `if not L then return end`; consume with `GetLocale(app)`. — [AceLocale-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-locale-3-0); [WelcomeHome Ace3 tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)
- AceLocale maps `enGB` → `enUS`; `GetLocale(application, silent)` errors if nothing registered unless `silent`. — [AceLocale-3.0 source (CurseForge mirror)](https://repos.curseforge.com/wow/askmrrobot/file/318c93e0cd6b/Libs/AceLocale-3.0/AceLocale-3.0.lua)
- Locale files must load **before** Core that calls `GetLocale`. — [WelcomeHome Ace3 tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)
- Packager can substitute `@localization(...)@` keywords from CurseForge localization (requires CurseForge API token). — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Localization Substitution wiki](https://github.com/BigWigsMods/packager/wiki/Localization-Substitution)

### Inferences
- Practical layout: `Locales/enUS.lua`, `deDE.lua`, … listed in TOC before feature files; or AceLocale + CurseForge localization pipeline for community translations.
- Do not localize API names, XML element names, or slash-command identifiers that must remain stable; do localize all UI labels, descriptions, print messages, and option names.
- TOC inline directive `Localization\[TextLocale].lua` can load locale files by client text locale on modern clients. — [BigWigs packager README citing TOC format](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)

### Gaps
- CurseForge’s full localization contributor UI workflow was not fetched from primary CurseForge author docs in this pass (packager keyword substitution is documented; the website contributor UX is secondary).
- Complete current list of official locale codes was not re-enumerated beyond common ones (`enUS`, `deDE`, `frFR`, `esES`, `esMX`, `ruRU`, `koKR`, `zhCN`, `zhTW`, `ptBR`, `itIT`).

---

## Slash commands and config UX

### Takeaway
Register slash commands via `SlashCmdList` + `SLASH_*` globals, or AceConsole/`AceConfig` for structured options. Prefer a real settings UI (AceConfigDialog or Blizzard Settings API) with slash commands as a shortcut (`/addon` opens config or toggles).

### Cited Findings
- Native pattern: unique key → `SLASH_KEY1 = "/cmd"`, `SlashCmdList.KEY = function(msg, editBox) ... end`; parse args with pattern matching. — [Warcraft Wiki – Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command)
- Conflicts: default UI commands often win; addon-vs-addon conflicts resolve non-deterministically; conflicting SlashCmdList keys → last writer wins. — [Warcraft Wiki – Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command)
- AceConsole: `RegisterChatCommand("mycmd", "Method")` without leading slash; `GetArgs` parses quoted strings/item links. — [AceConsole-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-console-3-0)
- AceConfig can auto-generate slash commands from an options table via `RegisterOptionsTable`. — [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- Community starter templates register Blizzard Settings panels in a dedicated `Config.lua` and keep slash commands thin. — [better-addons.com – Starter Template](https://www.better-addons.com/starter-template/)

### Inferences
- UX hierarchy: Settings panel (discoverable) → slash command (power users) → optional LibDataBroker launcher.
- Keep slash help localized via AceLocale; print usage on empty/unknown args.
- For AceDB profiles, expose AceDBOptions-3.0 profile UI rather than inventing profile commands.

### Gaps
- Modern Blizzard Settings API (`Settings.Register*` family) specifics for Midnight/Forever were not deep-fetched from warcraft.wiki.gg in this pass; treat template references as community practice, not primary Blizzard docs.

---

## What is the recommended authoring toolchain (VS Code + LuaLS / vscode-wow-api, Luacheck, BigWigs packager)?

### Takeaway
Standard modern stack: **VS Code/Cursor + sumneko LuaLS + Ketho vscode-wow-api (+ optional vscode-wow-toc)**, **Luacheck** (or Selene) in CI, and **BigWigsMods/packager** for release packaging/upload. Develop against Lua 5.1 semantics; ignore `Libs/` and `.release/`.

### Cited Findings
- vscode-wow-api: third-party LuaLS annotations for WoW API; auto-activates when a `.toc` is present; covers API, widgets, events, CVars, enums, GlobalStrings. — [Ketho/vscode-wow-api](https://github.com/Ketho/vscode-wow-api); [VS Marketplace – ketho.wow-api](https://marketplace.visualstudio.com/items?itemName=ketho.wow-api)
- Recommended extensions from community guide: `sumneko.lua`, `ketho.wow-api`, `stanzilla.vscode-wow-toc`, optional `johnnymorganz.stylua`. — [better-addons.com – Starter Template](https://www.better-addons.com/starter-template/)
- LuaLS settings pattern: runtime Lua 5.1; disable `io`/`os`/`package`/`debug` builtins; ignore `Libs`, `.release`, `.github`. — [better-addons.com – Starter Template](https://www.better-addons.com/starter-template/)
- Flavor-aware analysis: wowlua-ls can filter APIs by `retail` / `classic` / `classic_era` / `forever` via `.wowluarc.json` or TOC suffixes. — [wowlua-ls Flavor Filtering](https://tradeskillmaster.github.io/wowlua-ls/guide/flavor-filtering.html)
- Luacheck: `std = "lua51"`, exclude Libs, declare addon globals + WoW `read_globals`; CI via `nebularg/actions-luacheck`. — [better-addons.com – Starter Template](https://www.better-addons.com/starter-template/); [Luacheck config docs](https://luacheck.readthedocs.io/en/stable/config.html)
- Auto-generated WoW luacheck globals: Jayrgo/wow-luacheckrc (community). — [better-addons.com – Starter Template](https://www.better-addons.com/starter-template/)
- BigWigs packager (`release.sh` / `BigWigsMods/packager@v2`): builds zip from VCS, fetches `.pkgmeta` externals, keyword substitution, changelog from tags, uploads to CurseForge / WoWI / Wago / GitHub. — [BigWigsMods/packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Warcraft Wiki – Using the BigWigs Packager with GitHub Actions](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)

### Inferences
- Day-to-day loop: edit in VS Code → Luacheck locally → copy/symlink into `Interface/AddOns` → `/reload` → BugGrabber/Swatter for errors → tag when ready.
- Prefer OptionalDeps + standalone Ace3 during development; let packager embed libs for distribution via `.pkgmeta` `externals`.
- Multi-flavor authors should enable flavor filtering in the language server to catch Classic-only / Retail-only API mistakes early.

### Gaps
- No single “official Blizzard” IDE recommendation exists; toolchain consensus is community-driven (WowAce / BigWigs / Ketho).
- Cursor-specific addon authoring plugins beyond generic LuaLS were not surveyed.

---

## How do you publish to CurseForge and Wago?

### Takeaway
Create projects on each host, put numeric/alphanumeric IDs in the TOC (`X-Curse-Project-ID`, `X-Wago-ID`, optional `X-WoWI-ID`), store API tokens as GitHub Actions secrets, and push a **git tag** to trigger BigWigs packager. Tag name drives release channel (alpha/beta/release).

### Cited Findings
- TOC IDs:
  - `## X-Curse-Project-ID: 1234` (numeric; About Project sidebar — not the URL slug)
  - `## X-WoWI-ID: 5678` (from WowInterface URL)
  - `## X-Wago-ID: he54k6bL` (8-char alphanumeric from Wago developer dashboard)
  — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Wago docs](https://docs.wago.io/); [Warcraft Wiki – BigWigs Packager tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- Secrets / env vars (GitHub Actions community convention):
  - `CF_API_KEY` ← CurseForge token ([authors.curseforge.com / wow.curseforge.com API tokens](https://wow.curseforge.com/account/api-tokens))
  - `WAGO_API_TOKEN` ← [addons.wago.io/account/apikeys](https://addons.wago.io/account/apikeys)
  - `WOWI_API_TOKEN` ← WowInterface API tokens
  - `GITHUB_OAUTH` / `GITHUB_TOKEN` for GitHub Releases (needs **read/write** workflow permissions)
  — [Warcraft Wiki – BigWigs Packager tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions); [better-addons.com – Publishing](https://www.better-addons.com/publishing/)
- Packager README documents env names `CF_API_TOKEN`, `WAGO_API_TOKEN`, `WOWI_API_TOKEN`, `GH_API_TOKEN` for local `release.sh` — naming differs from the Actions examples that commonly use `CF_API_KEY` and `GITHUB_OAUTH`. — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); contradicted in naming by [Warcraft Wiki Actions tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- Minimal workflow: `on.push.tags`, `actions/checkout` with `fetch-depth: 0`, then `uses: BigWigsMods/packager@v2`. — [Warcraft Wiki – BigWigs Packager tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- CurseForge project setup: Author Dashboard → Create Project → Game WoW → wait for approval; missing secret or blank project ID causes packager to **silently skip** that platform. — [better-addons.com – Publishing](https://www.better-addons.com/publishing/); [XLoot release.yml comments](https://github.com/Xuerian/XLoot/blob/master/.github/workflows/release.yml)
- Tag channel heuristic (community): tag containing `alpha` → Alpha, `beta` → Beta, else Release. — [XLoot release.yml](https://github.com/Xuerian/XLoot/blob/master/.github/workflows/release.yml); [better-addons.com – Publishing](https://www.better-addons.com/publishing/)
- Wago manual API: `POST https://addons.wago.io/api/projects/<id>/version` with Bearer token, multipart `file` + JSON `metadata` (`label`, `stability`, changelog, supported_*_patch). — [Wago docs](https://docs.wago.io/)
- Wago also supports GitHub-connected upload / webhook pull paths; some authors intentionally omit packager `WAGO_API_TOKEN` to avoid double-publish with a webhook. — [CoolPlan release.yml comments](https://github.com/pingping-e/CoolPlan/blob/main/.github/workflows/release.yml); [arkinventory issue discussion](https://github.com/arkayenro/arkinventory/issues/1555)
- Version substitution: `## Version: @project-version@` becomes the tag name when building from a tag. — [Warcraft Wiki – BigWigs Packager tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- Packager generates changelog from commits since previous tag (override with `.pkgmeta` `manual-changelog` / `changelog-title`). — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)

### Inferences
- One-tag ship workflow is the community standard; do not manually zip Libs for production if using externals.
- Verify Actions → General → Workflow permissions = read and write before first GitHub Release.
- Start with CurseForge only; add Wago/WoWI when IDs and tokens exist.
- Prefer annotated semver-like tags (`v1.2.3`, `1.2.3-beta`) for human-readable `@project-version@` and channel selection.

### Gaps
- Primary CurseForge Upload API reference pages were only partially covered via secondary wikis; for edge-case metadata fields, consult CurseForge author docs / packager source.
- Exact current CurseForge project-approval SLA (“usually within 24 hours”) comes from a community guide, not an official SLA page.

---

## How do Interface bumps break addons and how to handle multi-TOC / ## Interface-Classic etc.?

### Takeaway
If `## Interface` does not include the client’s TOC interface number, the addon is marked **out-of-date** (load may require “Load out of date AddOns”). After major patches, APIs rename/remove and secure/taint rules change — TOC bumps alone do not equal compatibility. Prefer comma-separated `## Interface` values and/or `## Interface-[Type]` / suffix TOCs for Retail, Classic family, Classic Era, Cata/Mists, Forever.

### Cited Findings
- Interface number encodes client version without dots (e.g. 12.1.5 → `120105`). Mismatch ⇒ classified out-of-date. — [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Warcraft Wiki – Getting the current interface number](https://warcraft.wiki.gg/wiki/Getting_the_current_interface_number)
- Dump live value: `/dump select(4, GetBuildInfo())`. — [Warcraft Wiki – Getting the current interface number](https://warcraft.wiki.gg/wiki/Getting_the_current_interface_number)
- Comma-delimited multi-Interface supported (added Patch 10.2.7 era per TOC history notes): e.g. `## Interface: 120105, 16001, 50504, 11509`. — [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)
- Wiki-maintained example current values (may lag): Standard `120105`, Forever `16001`, Mists `50504`, Cata `40402`, TBC `20506`, Vanilla `11509`, etc. — [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- Preferred over many suffix TOCs when possible: comma-delimited Interface or inline directives. — [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- Suffix TOC search order: game-type suffix (e.g. `_Vanilla`, `_Mists`, `_Standard`, `_Forever`/`_Camelot`) then family (`_Mainline`, `_Classic`), else unsuffixed `AddOnName.toc`. — [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- `_Classic` family suffix loads on **all Classic clients** (behavior changed; not Era-only). Use `_Vanilla` for Classic Era specifically. — [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- Packager TOC splitting: multiple `## Interface-[Type]:` lines + `-S` / `enable-toc-creation: yes` generates flavor-specific TOC files. Example:
  ```toc
  ## Interface: 120100
  ## Interface-Classic: 11509
  ## Interface-Mists: 50504
  ```
  — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Warcraft Wiki – BigWigs Packager tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- Runtime flavor checks: `WOW_PROJECT_ID` constants (do not rely on packager `@version-retail@` blocks when shipping one multi-flavor zip). — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)
- Modern TOC loading conditions / inline directives: `AllowLoadGameType`, `ExcludeLoadGameType`, `[Family]\File.lua`, `[Game]\File.lua`, `[TextLocale]`, etc. — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md) citing [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- NumyAddon/ToCVersions GitHub Action can replace `@toc-version-retail@` / `@toc-version-classic@` placeholders at build time. — [NumyAddon/ToCVersions](https://github.com/NumyAddon/ToCVersions)
- Older AddOn Studio docs still say mismatch can cause the client to skip addons; current wiki TOC page emphasizes **out-of-date classification** — prefer the current wiki wording. — [AddOn Studio TOC format](https://www.addonstudio.org/wiki/WoW:TOC_format); contradicted/updated by [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)

### Inferences
- **Interface bump checklist:** update TOC numbers → fix LuaLS/flavor errors → smoke-test each flavor → ship. Never bump Interface for untested clients.
- Multi-flavor packaging today: one zip with multi-Interface (and optional AllowLoadGameType) is preferred; use split TOCs when file lists diverge heavily.
- Common post-patch break classes: removed/renamed APIs, secret values / forbidden framing, Edit Mode / Settings migrations, combat lockdown, Classic vs Retail API gaps.

### Gaps
- “Forever” / Camelot interface values and suffixes are evolving; always re-dump `GetBuildInfo()` near ship time rather than trusting wiki tables.
- Exhaustive catalog of every patch-breaking API change is out of scope; use Blizzard UI changelog / warcraft.wiki.gg API changes pages per expansion.

---

## What QA checklist should authors run before release? (incl. how-to-ship & pitfalls)

### Takeaway
Treat release as: lint → multi-flavor smoke test → SV/profile/locale/slash checks → TOC/Interface verification → tag → confirm uploads on each store. Most “broken after patch” reports are outdated Interface, untested API removals, or SV/default merge bugs — not packaging failures.

### Cited Findings
- SavedVariables pitfalls: access before `ADDON_LOADED`; defaults overwritten; non-serializable types; shared-table duplication; must re-export locals to `_G` before logout if saving locals. — [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- Localization pitfalls: hard-coded localized names; locale files loaded too late; translating things that must not be translated (API/XML names). — [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- Packaging pitfalls: missing `X-Curse-Project-ID` → silent CurseForge skip; missing write permission on `GITHUB_TOKEN`; pushing workflow+first tag simultaneously may not trigger; wrong secret names. — [XLoot release.yml](https://github.com/Xuerian/XLoot/blob/master/.github/workflows/release.yml); [Warcraft Wiki – BigWigs Packager tutorial](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- Packager build hygiene: `@debug@` blocks stripped/disabled in packages; `@do-not-package@` removed; externals fetched from `.pkgmeta`; ignore lists prevent shipping `.git`/tests. — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)
- `.pkgmeta` key directives: `package-as`, `externals`, `ignore`, `plain-copy`, `manual-changelog`, `enable-nolib-creation`, `enable-toc-creation`, dependency relation fields. — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Preparing the PackageMeta File](https://github.com/BigWigsMods/packager/wiki/Preparing-the-PackageMeta-File)
- CI pattern: lint on PR/push; release on tags with packager; optional ToCVersions replacement. — [better-addons.com – Publishing](https://www.better-addons.com/publishing/); [NumyAddon/ToCVersions](https://github.com/NumyAddon/ToCVersions)

### Inferences

#### Practical authoring toolchain checklist
1. Install LuaLS + vscode-wow-api (+ wow-toc).
2. Add `.luacheckrc` / `.luarc.json` / `.editorconfig`.
3. Structure: `Addon.toc`, `Init.lua` (SV + events), feature modules, `Locales/`, optional `Libs/` gitignored.
4. Embed strategy: OptionalDeps for dev; `.pkgmeta` externals for release.
5. Add `.github/workflows/lint.yml` + `release.yml`.

#### `.pkgmeta` minimal skeleton
```yaml
package-as: MyAddOn
externals:
  Libs/LibStub: https://repos.wowace.com/wow/libstub/trunk
  Libs/CallbackHandler-1.0: https://repos.wowace.com/wow/callbackhandler/trunk/CallbackHandler-1.0
  # Ace* as needed from repos.curseforge.com/wow/ace3/trunk/...
ignore:
  - .git
  - .github
  - .vscode
  - Tests
  - README.md
enable-toc-creation: no   # set yes if using Interface-[Type] splitting
```

#### Versioning & changelog conventions
- Tag = shipped version (`v1.4.2` or `1.4.2`); packager substitutes `@project-version@`.
- Alpha/beta in tag name selects CurseForge channel (community convention).
- Prefer packager auto-changelog from commits; or `manual-changelog:` pointing at `CHANGELOG.md`.
- Keep user-facing CHANGELOG entries: Fixed / Changed / Added; mention Interface/flavor support explicitly.

#### Pre-release QA checklist
- [ ] `luacheck` clean (or known waived warnings only)
- [ ] `/dump select(4, GetBuildInfo())` matches every claimed `## Interface` / `Interface-*` value
- [ ] Fresh install: delete SV files → defaults apply; no nil errors
- [ ] Existing SV upgrade path: old keys still work; migrations run once
- [ ] Profile create/copy/reset/switch refreshes UI (if AceDB)
- [ ] Slash command help + config panel open/save
- [ ] Non-enUS client smoke test (or at least AceLocale fallback shows English keys, not nils)
- [ ] `/reload` preserves settings; logout/login preserves settings
- [ ] Combat lockdown / restricted actions verified
- [ ] Each supported flavor launched (Retail / Classic / Era / Cata|Mists / Forever as claimed)
- [ ] No hard-coded localized spell/item names in logic paths
- [ ] TOC Title/Notes/Version/Author/X-*-ID complete
- [ ] Dry-run packager locally: `release.sh -d -z` (or Actions dry practices) and inspect `.release` zip contents (libs present, debug stripped)
- [ ] After tag: confirm CurseForge file, Wago version, GitHub Release assets, WowInterface if used

#### How-to-ship (end-to-end)
1. Create CurseForge / Wago / WoWI projects; copy IDs into TOC.
2. Create API tokens → GitHub Actions secrets; enable Actions write permission.
3. Commit `.pkgmeta`, workflows, TOC IDs.
4. Push commits; open PR → lint green.
5. Smoke-test all flavors.
6. `git tag vX.Y.Z && git push origin vX.Y.Z`.
7. Watch Actions; verify each store page.
8. If first workflow+tag failed to trigger, push another tag.

#### Common post-patch breakages
- Outdated Interface → mass “disabled/out of date” user reports.
- API removed/renamed; FrameXML global gone; event renamed.
- Secret values / untrusted UI restrictions after major expansions.
- Classic family API divergence after progression flavor swaps.
- Embed library Interface outdated inside your zip.
- SV schema change without migration → nil indexing storms.

### Gaps
- No universal automated in-game test harness is standard across the addon ecosystem (WowStyle/WoWUnit exist but adoption is uneven); this research did not evaluate specific unit-test frameworks in depth.
- Store-specific moderation rules (CurseForge ToS for obfuscation, bundling, etc.) were not reviewed.

---

## Packaging, CI, distribution cross-reference (quick map)

### Takeaway
BigWigs packager + GitHub Actions is the de facto distribution backbone for CurseForge, Wago, WowInterface, and GitHub Releases; `.pkgmeta` configures embeds/ignores; TOC carries store IDs and Interface matrix.

### Cited Findings
- Upload targets and CLI flags: `-p` Curse, `-w` WoWI, `-a` Wago; `0` unsets TOC value. — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)
- Multi-game detection: packager tags uploads from Interface / TOC suffixes automatically; avoid unnecessary `-g` single-flavor builds unless intentional. — [BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md)
- Example community CI including luacheck then packager. — [better-addons.com – Publishing](https://www.better-addons.com/publishing/)
- Wago documents packager as the easiest automation path. — [Wago docs](https://docs.wago.io/)

### Inferences
- Treat GitHub as source of truth; stores as release mirrors.
- Keep `fetch-depth: 0` so changelogs include full history.
- Document for contributors: never commit embedded Libs if using externals; never commit API tokens.

### Gaps
- WowUp / CurseForge app client caching behavior after release was not researched in detail.
