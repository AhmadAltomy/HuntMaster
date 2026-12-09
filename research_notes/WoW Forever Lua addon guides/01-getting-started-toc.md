# WoW Forever Lua Addon Guides — Getting Started, Folder Layout, TOC/Manifest Basics

Research compiled November 2026. Interface numbers and Forever client details are version-sensitive; prefer in-client `GetBuildInfo()` over stale tables.

## Where do addons live on Windows/macOS?

### Takeaway
Each Battle.net WoW product (`_retail_`, `_classic_era_`, `_classic_`, `_forever_`, etc.) has its own `Interface\AddOns` tree; folder name must match the `.toc` basename, one level deep under `AddOns`.

### Cited Findings
- Official-style install path pattern for Retail HelloWorld is `World of Warcraft\_retail_\Interface\AddOns\HelloWorld` with matching `HelloWorld.toc` — [Warcraft Wiki: Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).
- TOC and folder names must match; example path `\Interface\AddOns\AddOnName\AddOnName.toc` — [Warcraft Wiki: TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Windows Retail (common defaults): `C:\World of Warcraft\_retail_\Interface\AddOns` or under Program Files / Program Files (x86); Classic Era uses `_classic_era_`; older Classic/Wrath Classic often `_classic_` — [Arcane Intellect: How to find your WoW Addon Folder](https://arcaneintellect.com/how-to-find-your-world-of-warcraft-wow-addon-folder-classic-retail/); [WoWInterface FAQ: Installing AddOns](https://wowinterface.com/forums/faq.php?faq=install).
- macOS defaults historically: `/Applications/World of Warcraft/_retail_/Interface/AddOns` (and `_classic_` / `_classic_era_` siblings) — [Arcane Intellect](https://arcaneintellect.com/how-to-find-your-world-of-warcraft-wow-addon-folder-classic-retail/); [WoWInterface FAQ](https://wowinterface.com/forums/faq.php?faq=install).
- **WoW Forever** install folder: `World of Warcraft\_forever_\Interface\AddOns` — Windows default often `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`; macOS `/Applications/World of Warcraft/_forever_/Interface/AddOns` — [foreverbase: How to install addons](https://foreverbase.org/en/addons/install/); [stillsixty addons guide](https://www.stillsixty.com/addons); [wowforeveraddons.com Mac install](https://wowforeveraddons.com/install/mac).
- Forever beta used `_classic_beta_`; live client uses `_forever_` — do not mix folders — [stillsixty](https://www.stillsixty.com/addons); [Tautellini forever-addon-development.md](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).
- Reliable locator regardless of custom install path: Battle.net → select product/version → gear next to Play → Show in Explorer / Show in Finder — [foreverbase](https://foreverbase.org/en/addons/install/); [stillsixty](https://www.stillsixty.com/addons).
- Create `Interface` and `AddOns` yourself if missing; spelling/case matter — [stillsixty](https://www.stillsixty.com/addons); [WoWInterface FAQ](https://wowinterface.com/forums/faq.php?faq=install).
- Nested zip mistake: `AddOns\Questie-vX\Questie\Questie.toc` will not load; need `AddOns\Questie\Questie.toc` — [foreverbase](https://foreverbase.org/en/addons/install/); [stillsixty](https://www.stillsixty.com/addons).
- New addon folders: full client restart often required; `/reload` picks up new files/TOC edits after the game has already discovered the addon — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); foreverbase notes `/reload` does **not** pick up brand-new addon folders — [foreverbase](https://foreverbase.org/en/addons/install/).
- Wrath-era **private servers** (3.3.5a clients) typically use a flat client tree: `Interface\AddOns\<AddonName>\` under the private-server client root (not `_retail_`/`_forever_`) — community collections such as [Warmane WotLK addons README](https://github.com/au6usto/warmane-wotlk-addons).

### Inferences
- Authors shipping multi-flavor packages must instruct users to install into the matching product folder; copying from `_classic_era_` into `_forever_` is a common failure mode.
- Private-server clients that are not Battle.net products will not have `_forever_` / `_retail_` nesting unless the packager copied Blizzard’s layout.

### Gaps
- Exact default Windows path varies by install era (Program Files vs root `C:\World of Warcraft`); always prefer Battle.net “Show in Explorer.”
- No single Blizzard Help Center page was fetched that officially documents `_forever_` as the folder name; community + wiki + addon managers agree on `_forever_` as of early Nov 2026.

---

## What is required in a .toc file for Retail, Classic Era, Cataclysm Classic, and Wrath-era private servers?

### Takeaway
Minimum viable TOC: matching filename, `## Interface:` (correct for that client), optional Title/Notes/Author/Version, then a list of `.lua`/`.xml` files. Multi-client shipping uses comma-separated Interface values, flavor-suffixed TOC files, and/or `AllowLoadGameType` / inline filters.

### Cited Findings

#### Universal TOC rules
- Directives: `## Directive: Value`; comments `# ...`; file list of Lua/XML only; load order = top to bottom; prefer `\` in paths — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Only first 1024 characters of each line are read — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Media (textures, fonts, sounds) need not be listed — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

#### Flavor-specific TOC filenames (modern Blizzard clients)
| Game type | Product | TOC suffix |
| --- | --- | --- |
| `standard` | Midnight (Retail/Mainline “standard”) | `AddOnName_Standard.toc` |
| `forever` / `camelot` | WoW Forever | `AddOnName_Forever.toc` / `AddOnName_Camelot.toc` |
| `mists` | MoP Classic | `AddOnName_Mists.toc` |
| `cata` | Cataclysm Classic | `AddOnName_Cata.toc` |
| `wrath` | WotLK Classic / Titan Reforged | `AddOnName_Wrath.toc` |
| `tbc` | TBC Classic & Classic Anniversary | `AddOnName_TBC.toc` |
| `vanilla` | Classic Era (pre-expansion eras) | `AddOnName_Vanilla.toc` |
| Family `mainline` | standard, forever, camelot, plunderstorm, wowhack | `AddOnName_Mainline.toc` |
| Family `classic` | vanilla, tbc, wrath, cata, mists | `AddOnName_Classic.toc` |

Source: [TOC format — Naming](https://warcraft.wiki.gg/wiki/TOC_format). Client searches game-type suffix first, then family suffix, then bare `AddOnName.toc`. Wiki prefers comma-delimited Interface / inline directives over many TOC files when possible.

#### Current Interface numbers (wiki table, Nov 2026 contributor-maintained)
| Client | Interface |
| --- | --- |
| Standard (Retail/Midnight live) | `120105` |
| Standard Test | `120107` |
| Forever | `16001` |
| Mists (MoP Classic) | `50504` |
| Cata Classic | `40402` |
| Wrath Classic | `30405` |
| Wrath Titan Reforged | `38002` |
| TBC / Anniversary | `20506` |
| Classic Era (Vanilla) | `11509` |

Source: [TOC format — Interface](https://warcraft.wiki.gg/wiki/TOC_format). Example multi-value line: `## Interface: 120105, 16001, 50504, 11509`.

#### Retail / Midnight (standard)
- HelloWorld example uses `## Interface: 120105` plus Title/Notes/Author/Version and `HelloWorld.lua` — [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).
- Optional modern directives: Category, Group, IconTexture/IconAtlas, AddonCompartmentFunc*, AllowLoadGameType, ExcludeLoadGameType, LoadSavedVariablesFirst — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

#### Classic Era
- Use `11509` (as of wiki table / patch 1.15.9 notes on TOC page) and/or `AddOnName_Vanilla.toc` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Classic Era patch notes on TOC page: 1.15.9 includes Modern TOC features up through 12.0.7 — [TOC format — Classic Era](https://warcraft.wiki.gg/wiki/TOC_format).

#### Cataclysm Classic
- Use `40402` and/or `AddOnName_Cata.toc` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Note: community Masque release notes also list Cata Classic 4.4.2 — [Masque 12.1.0 on WowAce](https://www.wowace.com/projects/masque/files/8725135) (align with live `GetBuildInfo()`).

#### Official Wrath Classic vs Wrath-era private servers
- **Blizzard Wrath Classic**: Interface `30405`, TOC suffix `_Wrath` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format). Titan Reforged uses `38002`.
- **Private server 3.3.5a**: community standard is `## Interface: 30300` (patch 3.3.0-era TOC encoding) — [DivineTop Cartographer downloads table](https://www.divinetop.com/wow/addons/cartographer); [Warmane addons collection](https://github.com/au6usto/warmane-wotlk-addons); [AddOn Studio tutorial](https://addonstudio.org/wiki/WoW:AddOn_programming_tutorial/Introduction).
- Private 3.3.5 clients generally lack modern multi-flavor TOC suffixes, comma Interface lists, AddonCompartment, Category/Group, secret-value APIs, etc.; author for the **exact client build** and older FrameXML APIs.

#### Forever-specific TOC requirements
- Declare `16001` and/or ship `_Forever.toc` / `_Camelot.toc` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [foreverbase](https://foreverbase.org/en/addons/install/); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes).
- Forever 1.60.1 includes Modern TOC changes through 12.1.5; added Camelot game type with Forever alias — [TOC format — Forever](https://warcraft.wiki.gg/wiki/TOC_format).
- Restrict load to Forever: `## AllowLoadGameType: forever` plus `## ExcludeLoadGameType: standard, classic` (because unrecognized game types can still satisfy AllowLoad on older clients) — [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes).

### Inferences
- “Required” fields for the client to **detect** an addon: matching folder+TOC name and at least something loadable; `## Interface` is required for “up to date” status, not for mere discovery.
- For a Forever-first project, start with `## Interface: 16001` (and optionally also Retail numbers if sharing code).

### Gaps
- Exact Cataclysm Classic / Wrath Classic live Interface can drift between patches; wiki table and CurseForge file tags can disagree by a patch—always verify with `GetBuildInfo()`.
- Private servers are not standardized; some forks use custom Interface numbers or patched loaders—confirm per server.

---

## How does Interface= versioning work and how do you find the right number?

### Takeaway
`## Interface:` is a packed UI version (e.g. 12.1.5 → `120105`, Forever 1.60.1 → `16001`). Mismatch marks the addon out-of-date; since 10.2.7 you can list multiple values. Authoritative live value: fourth return of `GetBuildInfo()` (or Config.wtf `lastAddonVersion`).

### Cited Findings
- Interface is a single-number encoding of client version; mismatch ⇒ out-of-date classification — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).
- Example: `## Interface: 120105` or `## Interface: 120105, 16001, 50504, 11509` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Comma-delimited Interface support added in Patch 10.2.7 (2024-05-07) — [TOC format — Patch changes](https://warcraft.wiki.gg/wiki/TOC_format).
- In-game: `GetBuildInfo()`; tutorial prints `version, build, _, tocversion` — [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes). Slash: `/run print((select(4, GetBuildInfo())))` — [AddOn Studio: Getting the current interface number](https://addonstudio.org/wiki/WoW:Getting_the_current_interface_number); [Patch 1.60.1 notes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes).
- Offline: `WTF/Config.wtf` CVar `lastAddonVersion` after the client has run post-patch — [AddOn Studio](https://addonstudio.org/wiki/WoW:Getting_the_current_interface_number).
- Forever detection by range example: `version > 16000 and version < 20000` — [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes).
- Forever project ID: `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (18) — [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).
- Out-of-date bypass: character-select AddOns UI → “Load out of date AddOns” — [foreverbase](https://foreverbase.org/en/addons/install/); [stillsixty](https://www.stillsixty.com/addons); [WoWInterface FAQ](https://wowinterface.com/forums/faq.php?faq=install). Bypass does not fix API incompatibility.

### Inferences
- Encoding rule of thumb for modern x.y.z: `x*10000 + y*100 + z` (Retail/Classic family). Forever uses a distinct 16xxx band for 1.60.x rather than Classic Era’s 11xxx.
- Shipping only `_Mainline.toc` without `16001` still loads on Forever but shows out-of-date — [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).

### Gaps
- Some secondary sites still cite Retail `120100` while wiki HelloWorld/TOC use `120105`; treat as patch lag, not conflicting definitions of the encoding.

---

## What is the difference between ## SavedVariables and ## SavedVariablesPerCharacter?

### Takeaway
Both persist globals listed in the TOC; account-wide vs per-character storage paths differ. Values are unavailable until `ADDON_LOADED` for your addon (by default after TOC files execute).

### Cited Findings
- `## SavedVariables:` → per-account globals; restored for any character on the account; stored under `WTF\Account\ACCOUNTNAME\SavedVariables\AddOnName.lua` — [Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- `## SavedVariablesPerCharacter:` → separate copy per character; path `WTF\Account\ACCOUNTNAME\RealmName\CharacterName\SavedVariables\AddOnName.lua` — same sources.
- Typical use: SavedVariables for profiles/global options; PerCharacter for simple character-specific state — [Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions).
- Load timing: addon code runs first; then SVs load; then `ADDON_LOADED` — earliest safe read of SVs — [Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process).
- Default: SVs after last TOC file; `## LoadSavedVariablesFirst: 1` loads SVs before scripts (11.1.5+) — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Only strings, booleans, numbers, tables persist; functions/userdata/coroutines do not; circular table refs may not survive — [Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions).
- Written on logout/disconnect/quit/`/reload`; last chance to mutate before write: `PLAYER_LOGOUT` — [Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions).
- Forever beta had a SavedVariables load bug that was fixed during 1.60.1 builds — [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes).

### Inferences
- Prefer one account-wide DB table (`MyAddonDB`) with nested character/profile keys unless you truly want isolated files per character.
- Initialize with `MyDB = MyDB or {}` (or merge defaults) inside `ADDON_LOADED` for your addon name — [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).

### Gaps
- Exact interaction of `LoadSavedVariablesFirst` with XML OnLoad vs Lua top-level was not deeply tested in primary sources beyond the directive description.

---

## How do ## Dependencies, ## OptionalDeps, ## LoadOnDemand, ## DefaultState work? (plus AddonCompartmentFunc, load order, enable/disable)

### Takeaway
Dependencies force hard load order; OptionalDeps soft-order if present; LoadOnDemand defers until `C_AddOns.LoadAddOn`; DefaultState can ship disabled. Compartment funcs register minimap-compartment click/hover handlers (Midnight/Forever). Users enable/disable at character select (or Esc → AddOns).

### Cited Findings

#### Load order
- Blizzard native UI addons load first; then custom addons alphabetically, unless TOC directives alter behavior — [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process).
- Within an addon: files in TOC order; XML Include/Script expand inline; then SVs (default); then `ADDON_LOADED` — [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process).
- Login sequence highlights: `ADDON_LOADED` → `PLAYER_LOGIN` → `PLAYER_ENTERING_WORLD` — [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process).

#### Dependencies
- `## Dependencies:` / aliases `RequiredDeps` / any word beginning with `Dep` — addons that **must** load first; may be listed multiple times (append) — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Example: `## Dependencies: someAddOn, someOtherAddOn` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

#### OptionalDeps
- `## OptionalDeps:` — must load first **if available** — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Used so libraries (Ace3, etc.) initialize before consumers when present, without hard-requiring them.

#### LoadOnDemand / LoadWith / LoadManagers
- `## LoadOnDemand: 1` — delay until `C_AddOns.LoadAddOn` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- `## LoadWith:` — also LoD; loads when listed addons load — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- `## LoadManagers:` — if those addons exist, behave as LoD (historical AddonLoader pattern) — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Midnight/Forever: inline `Bootstrap` restricts directive/file to LoD bootstrap process — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

#### DefaultState
- `## DefaultState: disabled` — user must explicitly enable in AddOn List — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

#### AddonCompartmentFunc (Midnight & Forever)
- Registers addon into minimap addon compartment dropdown — [TOC format — Addon compartment](https://warcraft.wiki.gg/wiki/TOC_format).
- `## AddonCompartmentFunc: MyAddon_OnAddonCompartmentClick` — **required** for automatic compartment registration/visibility — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Optional: `AddonCompartmentFuncOnEnter` / `AddonCompartmentFuncOnLeave` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Values are **global function names** invoked on click/hover.

#### Enabling / disabling
- Character select → AddOns button (lower left historically); tick addons; per-character dropdown available — [foreverbase](https://foreverbase.org/en/addons/install/); [WoWInterface FAQ](https://wowinterface.com/forums/faq.php?faq=install); [stillsixty](https://www.stillsixty.com/addons).
- Also accessible from game menu (Esc) → AddOns on Forever — [foreverbase](https://foreverbase.org/en/addons/install/).
- Out-of-date addons stay off unless “Load out of date AddOns” is checked — [foreverbase](https://foreverbase.org/en/addons/install/).

#### Related loading filters
- `AllowLoadGameType` / `ExcludeLoadGameType` restrict by game type or family (`mainline`, `classic`, `forever`, `camelot`, …) — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Warning: if listed game types are **all unrecognized** by a client, AllowLoad still passes—pair with Exclude on older clients — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes).

### Inferences
- Alphabetical default order makes `OptionalDeps`/`Dependencies` essential for library embedding without relying on `!!!` prefix hacks (still seen on private servers).
- Compartment integration is Mainline-family UX; Classic Era/Cata/Wrath Classic authors should not depend on it unless their TOC page confirms support for that Classic build.

### Gaps
- Exact failure UX when a hard Dependency is missing (disabled vs error) was not quoted from a primary Blizzard page in this pass—behavior is “will not load cleanly / dependency error in AddOn list” in community practice, but cite carefully.

---

## What is "WoW Forever" in this context (private server, rebrand, or guides)?

### Takeaway
**World of Warcraft: Forever** is an official Blizzard product (Classic+-style content on a **Mainline** UI client), internal codename **Camelot**, Interface **16001**, folder **`_forever_`**. It is **not** a private server. Forever-style private servers exist as separate unofficial hosts and should not be confused with Blizzard Forever.

### Cited Findings
- Wiki TOC naming lists Forever game types `forever` / `camelot` under Mainline family alongside Midnight `standard` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Patch 1.60.1 (2026-11-04): Forever launch; TOC 16001; shares Mainline UI architecture / vast majority of 12.1.5 APIs; Midnight “addon disarmament” / secrets also active — [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [Tautellini forever-addon-development.md](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md) (quotes Blizzard 2026-09-15 notes).
- Classic Era addons do not transfer; Midnight/Mainline addons are the correct starting point; Classic data tables incomplete for Forever content — [stillsixty](https://www.stillsixty.com/addons); [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md); [azeroth.wiki forever-addons](https://azeroth.wiki/forever/guides/forever-addons).
- Author checklist: Interface 16001; optional `_Forever.toc`; CurseForge Forever filter / gameVersionTypeId community-cited as 88568; `WOW_PROJECT_CAMELOT` = 18 — [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md); [foreverbase](https://foreverbase.org/en/addons/install/).
- Built-in Forever systems reducing addon need: quest map objectives, Cooldown Manager, damage meter, Edit Mode, combined bags — [stillsixty](https://www.stillsixty.com/addons).
- Compatibility trackers: [wowforeveraddons.com](https://wowforeveraddons.com/compatibility), [stillsixty.com/addons](https://www.stillsixty.com/addons).
- **Private-server caveat (separate from Blizzard Forever):** sites like Warperia list “WoW Forever Plus” and other unofficial servers; those use their own clients/emulator APIs and are **not** the Battle.net Forever product — [Warperia](https://warperia.com/) (directory listing; treat as third-party ecosystem, not Blizzard docs).
- Wrath private servers remain 3.3.5a / Interface 30300 ecosystems — [Warmane addons](https://github.com/au6usto/warmane-wotlk-addons); [DivineTop](https://www.divinetop.com/wow/addons/cartographer).

### Client differences that matter to addon authors (Forever vs Classic vs Retail)
- **Family:** Mainline (with Midnight), not Classic Era — Classic TOC Interface numbers (11509) will show out-of-date and many Classic APIs/habits fail — [stillsixty](https://www.stillsixty.com/addons); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- **Secrets / combat-log restrictions:** same disarmament posture as Midnight; prefer Blizzard systems (`C_DamageMeter`, Cooldown Manager) over CLEU-heavy designs — [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes).
- **TOC:** `_Forever.toc` / `_Camelot.toc`; prefer `_Forever` for new work (Camelot name may change) — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).
- **Runtime detection:** `WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)`; early beta wrongly reported Mainline ID 1 — [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).
- **Content/UI:** Forever-skinned unit frames/minimap; no Warband bank (9 character bank tabs); day/night APIs (`C_DateAndTime.IsDayTime`, `DIEL_CYCLE_CHANGED`); item/quest data mining limited—cache at runtime — [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).
- **RegionalTextLocale** TOC variable: Midnight 12.1.7 and Forever — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

### Inferences
- Research title “WoW Forever Lua addon guides” should primarily target **Blizzard Forever (Camelot/Mainline)**, with an explicit sidebar that unofficial “Forever” private servers are a different authoring target (often WotLK-like or custom).
- Porting path: Midnight addon → adjust Interface/TOC flavor → retest secrets/encounters → replace Classic static DBs.

### Gaps
- Official Blizzard marketing/help URL for Forever folder naming was not retrieved; folder evidence is wiki + community + registry/manager reports.
- Full Forever-only API surface beyond day/night helpers needs ongoing reading of `wow-ui-source` `forever` branch: https://github.com/Gethe/wow-ui-source/tree/forever.

---

## What is the minimal working Lua + TOC addon?

### Takeaway
Two files in a matching folder: a `.toc` with Interface + Title and one `.lua` that prints on load. Expand with SavedVariables + `ADDON_LOADED` for persistence; use Forever `16001` when targeting Forever.

### Cited Findings
- Canonical HelloWorld from wiki (Retail numbers) — [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes); complete GitHub example referenced as [ketho-wow/HelloWorld](https://github.com/ketho-wow/HelloWorld) on that page.
- Forever minimal TOC pattern in community author docs — [Tautellini forever-addon-development.md](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).
- Addon namespace pattern: `local addonName, ns = ...` shared across files — [Create a WoW AddOn in 15 Minutes — AddOn namespace](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).

### Minimal skeleton — Retail / Midnight

Folder: `_retail_/Interface/AddOns/HelloWorld/`

**HelloWorld.toc**
```toc
## Interface: 120105
## Title: Hello World
## Notes: My first addon
## Author: YourName
## Version: 1.0.0

HelloWorld.lua
```

**HelloWorld.lua**
```lua
print("Hello World!")
```

Source pattern: [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).

### Minimal skeleton — WoW Forever

Folder: `_forever_/Interface/AddOns/HelloWorld/`

**HelloWorld.toc** (or `HelloWorld_Forever.toc` with same body)
```toc
## Interface: 16001
## Title: Hello World
## Notes: Minimal Forever addon
## Author: YourName
## Version: 1.0.0

HelloWorld.lua
```

**HelloWorld.lua**
```lua
print("Hello Forever!", select(4, GetBuildInfo()), WOW_PROJECT_ID)
```

Interface/TOC facts: [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [foreverbase](https://foreverbase.org/en/addons/install/).

### Minimal skeleton — Classic Era

Folder: `_classic_era_/Interface/AddOns/HelloWorld/`

```toc
## Interface: 11509
## Title: Hello World
## Notes: Classic Era hello
## Author: YourName

HelloWorld.lua
```

Interface: [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

### Minimal skeleton — Cataclysm Classic

```toc
## Interface: 40402
## Title: Hello World
## Notes: Cata Classic hello
## Author: YourName

HelloWorld.lua
```

Optional alternate file: `HelloWorld_Cata.toc` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

### Minimal skeleton — Wrath-era private server (3.3.5a)

Folder: `<PrivateClient>\Interface\AddOns\HelloWorld\`

```toc
## Interface: 30300
## Title: Hello World
## Notes: 3.3.5a private-server hello
## Author: YourName

HelloWorld.lua
```

Community Interface convention: [DivineTop](https://www.divinetop.com/wow/addons/cartographer); [AddOn Studio tutorial](https://addonstudio.org/wiki/WoW:AddOn_programming_tutorial/Introduction).

### Slightly-less-minimal (SavedVariables + enable check)

```toc
## Interface: 16001
## Title: Hello World
## Notes: Counts loads
## Author: YourName
## Version: 1.0.0
## SavedVariables: HelloWorldDB
## DefaultState: enabled
## IconTexture: Interface\Icons\INV_Misc_QuestionMark
## AddonCompartmentFunc: HelloWorld_OnAddonCompartmentClick

HelloWorld.lua
```

```lua
local ADDON_NAME = ...

local function OnEvent(self, event, name)
  if event == "ADDON_LOADED" and name == ADDON_NAME then
    HelloWorldDB = HelloWorldDB or { sessions = 0 }
    HelloWorldDB.sessions = HelloWorldDB.sessions + 1
    print(ADDON_NAME, "loaded", HelloWorldDB.sessions, "times")
    self:UnregisterEvent("ADDON_LOADED")
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", OnEvent)

function HelloWorld_OnAddonCompartmentClick()
  print(ADDON_NAME, "compartment click")
end
```

Patterns synthesized from [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes) + [TOC format compartment/SV directives](https://warcraft.wiki.gg/wiki/TOC_format). Compartment lines are Mainline/Forever-oriented.

### Multi-client one-TOC example
```toc
## Interface: 120105, 16001, 50504, 11509
## Title: Hello World
## Title: Hello World (Classic) [AllowLoadGameType classic]
HelloWorld.lua
```
Source pattern: [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

### Inferences
- Smallest teachable unit is print-on-load; production minimum usually adds Author/Version, IconTexture, SavedVariables, and flavor Interface list.
- For Forever+Midnight dual support with divergent file lists, prefer `_Forever.toc` + `_Mainline.toc` / `_Standard.toc` over fragile AllowLoad alone — [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).

### Gaps
- Ace3 HelloWorld / Blizzard Interface Art repos were suggested but not fully fetched this pass; wiki HelloWorld + TOC format are sufficient for the minimal skeleton claim.
- WowUp/CurseForge/Wago author packaging docs were only lightly covered via Forever filter mentions; packager detail deferred to BigWigs packager / CurseForge project setup in [Tautellini releasing section](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md).

---

## Quick reference — default files & checklist

### Cited Findings
- Default/required files for a bare addon: `AddonName/AddonName.toc` + at least one listed `.lua` or `.xml` — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).
- Optional common metadata: Title, Notes, Author, Version, IconTexture/IconAtlas, Category, Group, X-* custom fields — [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).
- Dev loop tips: `/reload`, `/console scriptErrors 1`, BugSack, `/dump`, `/etrace`, `/fstack`, FrameXML reference — [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes).

### Author checklist
1. Correct product folder (`_forever_`, `_retail_`, `_classic_era_`, … or private-server root).
2. Folder name == TOC basename (or correct `_Forever` / `_Vanilla` / … suffix).
3. `## Interface:` matches `select(4, GetBuildInfo())` (or comma list includes it).
4. Lua/XML listed; backslash paths; no extra zip nesting.
5. Enable at character select; use Load out of date only for experiments.
6. Forever: expect Mainline APIs + secrets; do not ship Classic-only builds.

### Primary sources used
- https://warcraft.wiki.gg/wiki/TOC_format
- https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes
- https://warcraft.wiki.gg/wiki/AddOn_loading_process
- https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions
- https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes
- https://foreverbase.org/en/addons/install/
- https://www.stillsixty.com/addons
- https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md
- https://wowforeveraddons.com/install/mac
- https://addonstudio.org/wiki/WoW:Getting_the_current_interface_number
- https://wowinterface.com/forums/faq.php?faq=install
