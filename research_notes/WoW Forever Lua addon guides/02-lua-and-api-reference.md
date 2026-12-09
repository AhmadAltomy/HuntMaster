# Lua Programming and WoW API Reference Landscape

## Which Lua version does modern WoW use, and what libraries are available?

### Takeaway
Modern WoW embeds a **modified Lua 5.1** (upgraded from 5.0 in Burning Crusade) with taint tracking and many Blizzard/WoW-specific extensions on `math`, `string`, and `table`; `bit` and `coroutine` are available, while `os`/`io`/`package` are not.

### Cited Findings
- World of Warcraft uses a modified version of Lua 5.1 that supports taint; OS and file I/O libraries are not present — [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)
- Blizzard upgraded from Lua 5.0 to Lua 5.1 with the first expansion (Jan 2007); the sandbox does not use Lua’s package/`require` system — [Lua Workshop 2008: Whitehead PDF](https://www.lua.org/wshop08/lua-whitehead.pdf)
- Available standard libraries include base functions (`pairs`, `ipairs`, `pcall`, `loadstring`, `setfenv`/`getfenv`, etc.), **math**, **string**, **table**, **coroutine**, and **bit** (Lua bitlib since Patch 1.9) — [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions); [better-addons: Lua API](https://www.better-addons.com/lua-api/)
- WoW-specific math helpers include `math.clamp`, `math.lerp`, `math.round`, `math.saturate`, `fastrandom`; trig: `math.sin`/`math.cos` take **radians**, while global aliases `sin`/`cos`/`tan`/`acos` are **degree** wrappers — [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)
- WoW string helpers include `string.join`/`strjoin`, `string.split`/`strsplit`, `string.trim`/`strtrim`, `string.contains`, UTF-8 helpers (`strlenutf8`, `strcmputf8i`) — [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)
- WoW table helpers include `table.wipe`/`wipe`, `table.contains`/`tContains`, `table.count`, `table.freeze`/`table.isfrozen`, `table.create`; `table.getn`/`getn` are **deprecated** (prefer `#`) — [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)
- `bit` ops: `bit.band`, `bit.bor`, `bit.bxor`, `bit.bnot`, `bit.lshift`, `bit.rshift`, `bit.arshift`, `bit.mod` (32-bit int semantics) — [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)
- `print(...)` is FrameXML-backed and by default prints to the default chat frame — [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)

### Inferences
- Authors should treat WoW Lua as “5.1 + bitlib + Blizzard extras,” not stock PUC-Rio Lua 5.1 or 5.2+/5.4.
- Prefer `#t` and `wipe(t)` over deprecated `getn` / recreating empty tables when clearing caches.
- Prefer `math.sin` (radians) or documented degree globals (`sin`) deliberately; do not assume “all trig is degrees” as some third-party guides claim.

### Gaps
- No single public Blizzard statement found confirming the exact Lua patch level beyond “modified 5.1” for current Retail (12.x); community/docs consensus is consistent.
- Exact availability of every WoW-only `math`/`string`/`table` helper on every Classic flavor was not exhaustively verified per-client in this pass.

---

## What security/sandbox restrictions apply?

### Takeaway
Addons run in a hard sandbox (no filesystem/OS, no `require`/`dofile`) plus a **taint/secure-execution** model that blocks protected actions (cast/target/move, combat UI lockdown) unless the call path is secure and often requires a **hardware event**.

### Cited Findings
- **Removed entirely:** `os`, `io`, `debug` libraries — no filesystem or OS access — [better-addons: Lua API](https://www.better-addons.com/lua-api/); [Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)
- **Removed:** `dofile`, `require` — load order is controlled by the TOC, not Lua packages — [better-addons: Lua API](https://www.better-addons.com/lua-api/); [Lua Workshop PDF](https://www.lua.org/wshop08/lua-whitehead.pdf)
- **No file I/O API; no OS-level API;** persisted settings use SavedVariables buffered until logout/`/reload` — [Lua Workshop PDF](https://www.lua.org/wshop08/lua-whitehead.pdf)
- `loadstring` exists but produces **tainted** code that cannot call protected APIs; historical notes say precompiled Lua bytecode is not accepted — [better-addons: Lua API](https://www.better-addons.com/lua-api/); [WoWInterface sandbox archive](https://www.wowinterface.com/forums/archive/index.php/t-41313.html)
- `setfenv`/`getfenv` are taint risks when used on functions — [better-addons: Lua API](https://www.better-addons.com/lua-api/)
- Restriction categories for API calls: **protected** (fires `ADDON_ACTION_FORBIDDEN`), **hwevent** (needs hardware input; `ADDON_ACTION_BLOCKED`), **nocombat**, **secureframe** (widget ops on secure frames in combat), **restrictedframe** (e.g. nameplate measurement), **noscript** (blocked from `/run`/WeakAuras in some cases) — [Warcraft Wiki: Category API functions/restricted](https://warcraft.wiki.gg/wiki/Category:API_functions/restricted)
- Taint model (since ~Patch 2.0): addon code/data starts tainted; reading tainted values taints execution; protected functions fail under tainted execution; taint lasts until reload/relog — [Warcraft Wiki: Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)
- Prefer `hooksecurefunc` and `frame:HookScript` to post-hook without spreading taint into Blizzard’s protected path — [Warcraft Wiki: Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)
- Protected frames / SecureTemplates: configure attributes **out of combat** (`InCombatLockdown()`); Classic uses the modern secure model (no Vanilla-era unrestricted automation) — [Warcraft Wiki: Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)

### Inferences
- Utility/health/UI addons that only **read** unit/item/spell data and draw frames rarely need secure templates; action bars / click-casting / combat targeting do.
- Treat SavedVariables as the only durable storage; never design around writing arbitrary files from Lua.

### Gaps
- Complete enumerated list of every protected/hwevent API was not compiled here (use the restricted category + `/api` + wiki per function).
- Exact modern behavior of `loadstring` edge cases (error vs silent fail on bytecode) may differ by client; rely on wiki/runtime checks.

---

## How should addons namespace their globals to avoid conflicts?

### Takeaway
Prefer the **private addon namespace** (`local addonName, ns = ...`) shared across an addon’s Lua files; only expose a carefully named global (or AceAddon registry) when other addons must integrate.

### Cited Findings
- Every Lua file in an addon receives varargs: `addonName, addonTable = ...` — a private table shared across that TOC’s files only (not visible to other addons) — [Warcraft Wiki: Using the AddOn namespace](https://warcraft.wiki.gg/wiki/Using_the_AddOn_namespace); [Warcraft Wiki: Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- Pattern: `local _, ns = ...` then `ns.foo = ...` in FileA; `local addonName, ns = ...` in FileB — [Warcraft Wiki: Using the AddOn namespace](https://warcraft.wiki.gg/wiki/Using_the_AddOn_namespace)
- Alternative: one unique global table (`MyAddon = {}`) with a distinctive name — collision risk if another addon uses the same name — [Warcraft Wiki: Using the AddOn namespace](https://warcraft.wiki.gg/wiki/Using_the_AddOn_namespace)
- Globals are shared across all addons; colliding names silently overwrite — [better-addons: Getting Started](https://www.better-addons.com/getting-started/)
- Ace3: `LibStub("AceAddon-3.0"):NewAddon("MyAddon")` / `:GetAddon("MyAddon")` for cross-file and cross-addon module access — [WoWInterface Ace3 namespace discussion](https://www.wowinterface.com/forums/showthread.php?t=56009)
- SavedVariables must be declared in the TOC (`## SavedVariables: HelloWorldDB`) and are only safe after `ADDON_LOADED` for that addon — [Warcraft Wiki: Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- Slash commands use reserved globals: `SLASH_NAME1`, `SlashCmdList.NAME` — [Warcraft Wiki: Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)

### Inferences
- For multi-file addons: put shared state/functions on `ns`; keep SavedVariables as the one intentional global (prefixed with addon name).
- Frame names (`CreateFrame(..., "MyAddonFrame", ...)`) also pollute `_G`; use `nil` name unless another addon/XML must find the frame.

### Gaps
- No official Blizzard style guide beyond the namespace feature itself; Ace3 vs bare `ns` is community preference.

---

## What are the most-used API categories for a typical utility/health/UI addon?

### Takeaway
A typical utility/health/UI addon centers on **Unit* queries**, **events + CreateFrame**, **C_Timer**, **C_UnitAuras / C_Spell / C_Item / C_Container**, chat/output, and FrameXML templates — not protected combat actions.

### Cited Findings
- Core UI pattern: `CreateFrame` → `RegisterEvent` → `SetScript("OnEvent", ...)` — [Warcraft Wiki: Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- Common globals for UI authors: `CreateFrame`, `GetTime`, `print`/`format`, string/table helpers, `hooksecurefunc`, `InCombatLockdown`, `Mixin`/`CreateFromMixins` — [better-addons: Lua API](https://www.better-addons.com/lua-api/)
- High-frequency modern namespaces: `C_Timer`, `C_ChatInfo`, `C_Map`, `C_Item`, `C_Spell`, `C_AddOns`, `C_Container`, `C_UnitAuras` — [better-addons: Lua API](https://www.better-addons.com/lua-api/); categorized Retail API index — [Warcraft Wiki: World of Warcraft API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API)

#### Curated essential APIs (practical short list)

| API | Role | Doc |
| --- | --- | --- |
| `CreateFrame` / `RegisterEvent` / `SetScript` | UI + event hub | [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes) |
| `UnitHealth` / `UnitHealthMax` / `UnitPower` / `UnitExists` / `UnitGUID` / `UnitName` / `UnitClass` | Health/power/identity | [World of Warcraft API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API) (Unit section) |
| `C_UnitAuras.GetAuraDataByIndex` / `GetPlayerAuraBySpellID` | Buffs/debuffs (Retail) | [API_C_UnitAuras.GetAuraDataByIndex](https://warcraft.wiki.gg/wiki/API_C_UnitAuras.GetAuraDataByIndex) |
| `C_Spell.GetSpellInfo` / `GetSpellName` / `GetSpellTexture` / `GetSpellCooldown` | Spell metadata/CD | [better-addons C_Spell](https://www.better-addons.com/lua-api/); [Patch 11.0 API changes](https://warcraft.wiki.gg/wiki/Patch_11.0.0/API_changes) |
| `C_Item.GetItemInfo` / `IsItemDataCachedByID` / `RequestLoadItemDataByID` | Item data (often async) | [better-addons C_Item](https://www.better-addons.com/lua-api/) |
| `C_Container.GetContainerNumSlots` / `GetContainerItemInfo` / `GetContainerItemID` | Bags | [better-addons C_Container](https://www.better-addons.com/lua-api/) |
| `C_Timer.After` / `NewTimer` / `NewTicker` | Delays without OnUpdate | [better-addons C_Timer](https://www.better-addons.com/lua-api/) |
| `C_Map.GetBestMapForUnit` / `GetMapInfo` / `GetPlayerMapPosition` | Zone/position | [better-addons C_Map](https://www.better-addons.com/lua-api/) |
| `C_ChatInfo.RegisterAddonMessagePrefix` / `SendAddonMessage` | Addon comms | [better-addons C_ChatInfo](https://www.better-addons.com/lua-api/) |
| `C_AddOns.GetAddOnMetadata` / `IsAddOnLoaded` / `LoadAddOn` | TOC/meta/LOD | [better-addons C_AddOns](https://www.better-addons.com/lua-api/) |
| `print` / `DEFAULT_CHAT_FRAME:AddMessage` | Debug/UI text | [Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions) |
| `hooksecurefunc` / `InCombatLockdown` | Safe hooks / combat gate | [Secure Execution](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting) |
| `CombatLogGetCurrentEventInfo` | CLEU payload (8.0+) | [Porting to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic) |
| `Settings.RegisterAddOnCategory` / `OpenToCategory` | Options UI (modern) | [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes) |

### Inferences
- Health/unit frames: Unit* + auras + status bars + `UNIT_HEALTH`/`UNIT_AURA`/`PLAYER_TARGET_CHANGED`.
- Bags/loot helpers: `C_Container` + item async load patterns.
- Avoid designing around protected APIs unless the product is click-to-cast / secure action buttons.

### Gaps
- Exact event payload shapes for every Unit event should be looked up per-event on the wiki; not duplicated here.
- Classic may still expose some legacy Unit*/Get* globals as shims while Retail requires `C_*` (see version differences below).

---

## Where are authoritative API docs, and how do you look up APIs?

### Takeaway
**Authoritative signatures** live in Blizzard’s `Blizzard_APIDocumentation` / `Blizzard_APIDocumentationGenerated` (in-game `/api`, mirrored on townlong-yak and Gethe’s GitHub); **human-curated explanations** live primarily on **warcraft.wiki.gg** (Wowpedia-era content migrated). WowProgramming is legacy conceptual reference.

### Cited Findings
- Official documentation is in `Blizzard_APIDocumentation`, accessible via the in-game `/api` command; FrameXML can be exported from the client — [Warcraft Wiki: World of Warcraft API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API)
- `/api` usage: `/api system list`, `/api <System> list`, `/api <System> search <term>`; clickable hyperlinks dump args/returns — [Warcraft Wiki: APILink](https://warcraft.wiki.gg/wiki/APILink)
- Townlong-Yak hosts live FrameXML dumps and BAD docs (example: build 70783 / 12.1.5) — [townlong-yak FrameXML live](https://www.townlong-yak.com/framexml/live/); [BAD view](https://www.townlong-yak.com/framexml/live/Blizzard_APIDocumentation)
- GitHub mirrors of UI source / docs: e.g. Gethe `wow-ui-source`, tomrus88 `BlizzardInterfaceCode` — referenced from wiki and [BAD bootstrap](https://github.com/tomrus88/BlizzardInterfaceCode/blob/master/Interface/AddOns/Blizzard_APIDocumentation/Blizzard_APIDocumentation.lua)
- Warcraft Wiki provides categorized API (`World of Warcraft API`), alphabetical globals, Classic comparison pages, and per-function pages — [World of Warcraft API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API); [Global functions](https://warcraft.wiki.gg/wiki/Global_functions); [API/Classic](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API/Classic)
- Wowpedia (fandom) historically linked Townlong BAD, GitHub docs, offline `/api` web UIs, and WowProgramming — [Wowpedia Module:API info/elink](https://wowpedia.fandom.com/wiki/Module:API_info/elink)
- WowProgramming docs URLs remain linked as legacy (`wowprogramming.com/docs/api/...`) — [Wowpedia elink module](https://wowpedia.fandom.com/wiki/Module:API_info/elink)
- Practical lookup workflow: `/reload` after edits; enable errors; use `/dump`, `/etrace`, `/fstack`; read FrameXML when docs are thin — [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- Globe (townlong-yak) can flag Classic-missing APIs when TOC is Retail + `## Globe: check-classic` — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)

### Inferences
- Lookup order for authors: (1) `/api` or townlong BAD for signature, (2) warcraft.wiki.gg for semantics/examples/history, (3) FrameXML for real usage, (4) WowProgramming only for old conceptual articles.
- wow.tools is more of a game data/file explorer ecosystem than the primary Lua API reference; FrameXML/BAD + wiki cover addon APIs better.

### Gaps
- Exact current role/status of wow.tools vs wago.tools for addon API lookup was not fully verified in this research pass.
- CurseForge/WowAce “author guides” were not deeply fetched; Ace3/LibStub patterns are inferred from community sources above.

---

## How do C_ namespaces work vs legacy global functions?

### Takeaway
Retail has been migrating flat globals into **`C_<System>.Function`** namespaces with structured table returns; Classic flavors often lag, keep deprecated shims, or lack some `C_*` APIs — always feature-detect or branch on `WOW_PROJECT_ID`.

### Cited Findings
- Modern API is organized into 260+ `C_` namespaces — [better-addons: Lua API](https://www.better-addons.com/lua-api/)
- Systems are browsable via `/api system list` and appear as namespaces like `C_Item`, `C_Map` in hyperlinks — [APILink](https://warcraft.wiki.gg/wiki/APILink)
- Patch 11.0: many Spell/SpellBook APIs moved under `C_Spell` / `C_SpellBook`; `bookType` strings → `Enum.SpellBookSpellBank` — [Patch 11.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_11.0.0/API_changes)
- `UnitAura`/`UnitBuff`/`UnitDebuff` removed in 11.0.2; replaced by `C_UnitAuras.GetAuraDataByIndex` (table return) — [API_UnitAura](https://warcraft.wiki.gg/wiki/API_UnitAura)
- Multi-client pain: Retail moved globals into `C_*`; Classic may keep deprecated shims or lack replacements — [paradosi/wow-addon-dev](https://github.com/paradosi/wow-addon-dev); [C_Everywhere](https://github.com/Jaliborc/C_Everywhere)
- Common compatibility pattern: `local GetItemStats = GetItemStats or C_Item.GetItemStats` — [EU forums item stats thread](https://eu.forums.blizzard.com/en/wow/t/getitemstats-deprecated-and-citemgetitemstats-not-working-in-classic/544190)
- `GetSpellInfo` → often `C_Spell.GetSpellInfo` (table) or `C_Spell.GetSpellName` + `GetSpellTexture` — [r/wowaddons GetSpellInfo](https://www.reddit.com/r/wowaddons/comments/1ew5tj5/assistance_with_the_getspellinfo_changes/); [Patch 11.0 API changes](https://warcraft.wiki.gg/wiki/Patch_11.0.0/API_changes)
- Example availability matrix: `UnitAura` absent on live / shim on Classic; `C_UnitAuras.GetAuraDataByIndex` native across checked clients — [paradosi/wow-addon-dev](https://github.com/paradosi/wow-addon-dev)

### Inferences
- Prefer `C_*` on Retail; on Classic, probe `if C_Foo and C_Foo.Bar then` or use a compatibility layer.
- Table-returning APIs break unpacking code (`local name, _, icon = GetSpellInfo(...)`) — rewrite for `info.name` / dedicated getters.

### Gaps
- Per-function Retail vs Classic Era vs Cataclysm/Anniversary matrices are huge; use wiki Classic comparison + tools like Globe/`wowdev api` rather than memorizing.

---

## How do you debug: print, DEFAULT_CHAT_FRAME, /dump, /fstack, /etrace, BugGrabber?

### Takeaway
Use **`print`/`/dump`** for values, **`/fstack`** for UI hierarchy, **`/etrace`** for events, enable **`scriptErrors`**, and install **BugGrabber+BugSack** for persistent Lua error capture; DevTools pioneered these and Blizzard shipped equivalents in DebugTools.

### Cited Findings
- Development tips: `/reload`; BugSack or `/console scriptErrors 1`; `/dump`, `/etrace`, `/fstack`; read FrameXML — [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- `/dump expression` prints variables/tables/frames/function results — [AddOn Studio: Blizzard DebugTools](https://addonstudio.org/wiki/WoW:Blizzard_DebugTools); inspired by Iriel’s DevTools — [WoWInterface DevTools](https://wowinterface.com/downloads/info3999-DevTools.html)
- `/framestack` / `/fstack [showhidden]` shows frames under the mouse — [Blizzard DebugTools](https://addonstudio.org/wiki/WoW:Blizzard_DebugTools)
- `/eventtrace` / `/etrace` opens EventTrace; start/stop evolved (9.1 moved to Blizzard_EventTrace); `EventTrace:TogglePause()` / `SetLoggingPaused` workarounds noted — [MACRO eventtrace](https://warcraft.wiki.gg/wiki/MACRO_eventtrace)
- Table inspection examples: `/dump HelloWorldDB`, `/tinspect HelloWorldDB`, `pairs` loops; `wipe` to clear — [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- `print(...)` defaults to default chat frame — [Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)
- BugGrabber captures Lua errors for `/buggrabber`; pair with BugSack for UI; can be embedded — [WowAce BugGrabber](https://www.wowace.com/projects/bug-grabber)
- Porting tip: BugSack/Swatter or `scriptErrors` CVar — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Profiling helpers: `debugprofilestart` / `debugprofilestop`; `debugstack` — [better-addons: Lua API](https://www.better-addons.com/lua-api/)
- `/api` can open a prepared `/dump C_Namespace.Func()` chat line for documented functions — [Blizzard_APIDocumentation.lua](https://github.com/tomrus88/BlizzardInterfaceCode/blob/master/Interface/AddOns/Blizzard_APIDocumentation/Blizzard_APIDocumentation.lua)

### Inferences
- Day-to-day loop: edit → `/reload` → reproduce → BugSack error → `/dump` suspect values → `/etrace` if event-related → `/fstack` if layout-related.
- Prefer `print` for quick signals; `/dump` for nested tables; avoid spamming CLEU without filters in `/etrace`.

### Gaps
- Exact Classic parity of every DebugTools slash command variant was not re-verified client-by-client.
- `DEFAULT_CHAT_FRAME:AddMessage` color/API nuances beyond “print goes to chat” were not deeply sourced here.

---

## What APIs commonly break between expansions? (Retail vs Classic)

### Takeaway
Breakage clusters around **API moves into `C_*`**, **multi-return → table returns**, **map/CLEU/sound ID reworks**, **options UI**, and **secure/combat rules**; Classic is “modern secure API with subset/shims,” not Vanilla unrestricted Lua.

### Cited Findings
- Aura API: query-by-name removed 8.0; `UnitAura` deprecated 10.2.5, removed 11.0.2 → `C_UnitAuras.*` — [API_UnitAura](https://warcraft.wiki.gg/wiki/API_UnitAura)
- Spell APIs heavily namespaced in 11.0 (`C_Spell`, `C_SpellBook`) — [Patch 11.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_11.0.0/API_changes)
- Maps: WorldMapAreaIDs → UiMapIDs; use `C_Map.GetBestMapForUnit("player")` instead of stateful `SetMapToCurrentZone` — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Combat log: `CombatLogGetCurrentEventInfo()` since 8.0.1 — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Sounds: `PlaySound` SoundKit IDs (7.0.3); `PlaySoundFile` FileDataIDs (8.2) — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Textures: `SetColorTexture` instead of color via `SetTexture` (7.0.3) — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Frame scripts: `this`/`argN` globals removed (4.0.1); use `self, event, ...` — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Options: `InterfaceOptionsFrame_OpenToCategory` → `Settings.OpenToCategory` (10.0) — [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- Detect flavor: `WOW_PROJECT_ID == WOW_PROJECT_CLASSIC` (and related project IDs) — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Classic comparison tables maintained on wiki — [World of Warcraft API/Classic](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API/Classic)
- Multi-client tooling examples track live / classic_anniversary / classic_era / forever API presence including `deprecated_shim` vs `absent` — [paradosi/wow-addon-dev](https://github.com/paradosi/wow-addon-dev)

### Inferences
- Expansion updates: search `Patch X.Y.0/API changes` on warcraft.wiki.gg first.
- Cross-flavor addons: never assume a Retail `C_*` exists on Classic Era; never assume a Classic global still exists on Retail.

### Gaps
- “APIs that break every expansion” is open-ended; this list covers the highest-traffic breakage themes, not a complete changelog.
- WoW Forever–specific API deltas beyond what multi-client indexes mention were not separately audited in this pass.

---

## FrameXML patterns (practical)

### Takeaway
Most modern addons can be **Lua-only** (`CreateFrame` + scripts); FrameXML remains the reference for Blizzard templates, secure handlers, and undocumented behavior.

### Cited Findings
- HelloWorld-style flow: TOC lists Lua files; events via anonymous/named frames; slash cmds; SavedVariables; Settings category registration — [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- Event dispatch refactor: `self[event](self, event, ...)` method table pattern — [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- XML OnLoad/OnEvent must pass `self, event, ...` explicitly on modern clients — [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)
- Templates commonly reused: `UIPanelButtonTemplate`, `InterfaceOptionsCheckButtonTemplate`, `BackdropTemplate` — [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes); [better-addons CreateFrame examples](https://www.better-addons.com/lua-api/)
- SecureTemplates / attributes / `InCombatLockdown` for combat-safe actionable UI — [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)
- Live FrameXML tree for reading Blizzard implementations — [townlong-yak FrameXML](https://www.townlong-yak.com/framexml/live/)

### Inferences
- When an API page is thin, grep FrameXML for the function name on townlong-yak or Gethe’s repo.
- Prefer inheriting Blizzard templates over reinventing button/checkbox visuals unless branding requires it.

### Gaps
- Full XML schema / Widget API catalog is out of scope for this Lua/API landscape note; see Widget API pages on the wiki for deep UI work.
