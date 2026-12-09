# Ace3 and Common WoW Addon Libraries

## What is LibStub and how does embedding Ace3 work?

### Takeaway
LibStub is a tiny public-domain versioning registry: libraries register a major name + minor version; only the newest minor wins, so many addons can ship the same library without double-initializing. Embedding Ace3 means shipping copies under `Libs/`, loading them via `embeds.xml` (or TOC) before your code, and letting LibStub upgrade in place.

### Cited Findings
- LibStub is “a minimalistic versioning library that allows other libraries to easily register themselves and upgrade” and is “meant to be a cross-community library sharing system,” placed in the Public Domain. — [WowAce LibStub](https://www.wowace.com/projects/libstub); [warcraft.wiki.gg LibStub](https://warcraft.wiki.gg/wiki/LibStub)
- Core API: `LibStub:NewLibrary(major, minor)` returns a table (or nil if an equal/newer minor already exists); `GetLibrary(major [, silent])` returns the registered table + minor; `IterateLibraries()` iterates majors. — [WowAce LibStub](https://www.wowace.com/projects/libstub)
- Canonical library registration pattern: call `NewLibrary`, `return` early if nil (already loaded / no upgrade), then (re)define APIs on the returned table. — [WowAce LibStub](https://www.wowace.com/projects/libstub)
- Ace3/Rock convention: libraries expose `:Embed(target)` which copies mixin methods onto the target and tracks `mixinTargets`; on upgrade, re-embed into all previous targets. Libraries with `.Embed` can be named in `AceAddon:NewAddon(..., "AceEvent-3.0", ...)`. — [WowAce LibStub](https://www.wowace.com/projects/libstub); [warcraft.wiki.gg LibStub](https://warcraft.wiki.gg/wiki/LibStub)
- Embedding Ace3 in practice: put libs under `Libs/`, load with an `embeds.xml` that scripts LibStub first, then Includes each lib’s XML; list `embeds.xml` before addon Lua in the TOC. — [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started); [WelcomeHome Ace3 tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)
- Example embeds.xml from official Getting Started:

```xml
<Ui xsi:schemaLocation="http://www.blizzard.com/wow/ui/ ..\FrameXML\UI.xsd">
  <Script file="Libs\LibStub\LibStub.lua"/>
  <Include file="Libs\AceAddon-3.0\AceAddon-3.0.xml"/>
  <Include file="Libs\AceConsole-3.0\AceConsole-3.0.xml"/>
</Ui>
```

— [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)

- Tutorial-grade load order (LibStub → CallbackHandler → Ace*): AceConfig depends on AceConsole and AceGUI; otherwise copy order from Ace3.toc. — [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies); [WelcomeHome tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)
- `## OptionalDeps: Ace3` lets users prefer a standalone Ace3 AddOn folder instead of (or in addition to) your embeds; libraries with their own TOC can load standalone. — [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies); [BigWigs packager wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- LibStub inclusion rules for addons: load `LibStub.lua` from TOC/`embeds.xml`; do **not** set LibStub as `X-Embedded` or OptDep. Libraries that support standalone loading should load LibStub from their TOC, not from their embed XML. — [WowAce LibStub](https://www.wowace.com/projects/libstub)
- CallbackHandler-1.0 is a separate WowAce library (not “Ace*”), used as AceEvent’s event/message engine and by many other libs; load after LibStub. — [WowAce CallbackHandler](https://www.wowace.com/projects/callbackhandler)
- Ace3 development mirror notes that CurseForge/WowAce SVN remains the authoritative source for `.pkgmeta` externals; prefer referencing individual Ace3 library paths rather than the whole Ace3 tree. — [WoWUIDev/Ace3 README](https://github.com/WoWUIDev/Ace3)

### Inferences
- “Embedding” is a packaging/load-order concern; “double-load” is prevented at runtime by LibStub majors/minors, not by shipping only one physical copy.
- Soft-embed workflow (gitignore `Libs/`, OptionalDeps Ace3 for local testing, packager fills Libs on release) is the maintainable forever-usable pattern for Ace-based addons.

### Gaps
- Exact AceTimer-3.0 public API is not documented on the Getting Started page (commenters requested it); only package presence and third-party usage are confirmed here.

---

## Which Ace3 libs are essential vs optional?

### Takeaway
Ace3 is intentionally modular: pick only what you need. For a typical config-driven addon, the “core stack” is LibStub + CallbackHandler + AceAddon + AceEvent + AceDB (+ AceConsole/AceConfig/AceGUI/AceDBOptions for options UI). Everything else is situational.

### Cited Findings
- Official stance: “Ace3 is designed to be modular: not all addons may need to use every portion of it. Feel free to pick and choose.” — [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- Ace3 package contents (libraries present in the Ace3 distribution): AceAddon-3.0, AceBucket-3.0, AceComm-3.0, AceConfig-3.0, AceConsole-3.0, AceDB-3.0, AceDBOptions-3.0, AceEvent-3.0, AceGUI-3.0, AceHook-3.0, AceLocale-3.0, AceSerializer-3.0, AceTab-3.0, AceTimer-3.0, plus shipped LibStub and CallbackHandler-1.0. — [hurricup/WoW-Ace3 tree](https://github.com/hurricup/WoW-Ace3/tree/master); [WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3)
- AceAddon-3.0: lifecycle (`OnInitialize` after full load; `OnEnable` around `PLAYER_LOGIN`; `OnDisable` when manually disabled) and module system. — [AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0)
- AceEvent-3.0: RegisterEvent/RegisterMessage/SendMessage; embedding recommended for auto-unregister on disable. — [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- AceDB-3.0: SavedVariables wrapper with scopes and profiles. — [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0)
- AceConsole-3.0: Print + RegisterChatCommand; often mixed into NewAddon. — [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- AceConfig-3.0: declarative options tables; can auto-bind slash commands via `RegisterOptionsTable`. Depends on AceConsole + AceGUI for dialog UI. — [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started); [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)
- AceConfigDialog-3.0: AceGUI windows from options tables; `AddToBlizOptions` / `Open` / `Settings.OpenToCategory` integration. — [AceConfigDialog-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0)
- AceDBOptions-3.0: generates a shared AceConfig profile-management options table via `GetOptionsTable(db)`. — [AceDBOptions-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-dboptions-3-0); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- AceHook-3.0: safe Hook / RawHook / SecureHook (+ Script variants); embed so hooks don’t linger after disable. — [AceHook-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-hook-3-0); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- AceComm-3.0: cross-client addon messaging (PARTY/RAID/GUILD/WHISPER/BATTLEGROUND) with prefix registration; uses ChatThrottleLib (changelog shows ongoing Classic/retail chat lockdown fixes). — [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started); [Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)
- AceLocale-3.0: `NewLocale` / `GetLocale` for localization tables; locale files must load before consumer code. — [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- AceSerializer-3.0: Serialize/Deserialize Lua values to strings (often paired with AceComm). — [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- Tutorial “keep these, delete the rest” set for a first addon: AceAddon, AceDB, AceConfig, AceConsole, AceEvent, AceGUI, CallbackHandler, LibStub (plus AceDBOptions in the updated Dummies guide). Explicitly not required for that tutorial: AceLocale, AceTimer, AceComm. — [WelcomeHome tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon); [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)
- CallbackHandler-1.0: library callback registries (`RegisterCallback` / `Fire`); AceEvent uses two registries (events + messages). — [WowAce CallbackHandler](https://www.wowace.com/projects/callbackhandler)

**Essential vs optional (practical matrix for a maintainable addon):**

| Role | Libraries | When |
| --- | --- | --- |
| Always if using Ace | LibStub, CallbackHandler-1.0 | Foundation |
| Near-core Ace | AceAddon-3.0, AceEvent-3.0 | Lifecycle + events |
| Settings | AceDB-3.0; AceConfig + AceGUI + AceConfigDialog; AceDBOptions; AceConsole | Most user-facing addons |
| Optional Ace | AceHook, AceTimer, AceLocale, AceComm, AceSerializer, AceBucket, AceTab | Only if feature needs them |
| Ecosystem (non-Ace) | LibSharedMedia, LibDataBroker + LibDBIcon, LibQTip | Media / broker / rich tooltips |

### Inferences
- “Essential” is project-dependent: a tiny event printer needs AceAddon+AceEvent; a panel-heavy config addon needs the full AceConfig stack; a raid sync tool needs AceComm (+ usually AceSerializer).
- AceGUI is only “essential” if you ship AceConfigDialog-driven UI; pure slash+AceDB addons can skip it.

### Gaps
- AceBucket-3.0 and AceTab-3.0 appear in the package tree but were not researched in depth for this note set.
- AceTimer API surface not fetched from primary docs (Getting Started omits it).

---

## How do AceDB defaults, profiles, and AceConfigDialog options panels work?

### Takeaway
AceDB layers profiles and smart defaults on top of TOC `## SavedVariables`, initialized in `OnInitialize` (after SV load). AceConfig registers a declarative options table; AceConfigDialog renders it (standalone window or Blizzard Settings tree); AceDBOptions injects a ready-made Profiles UI—always under unique appNames.

### Cited Findings
- AceDB data types: `char`, `realm`, `class`, `race`, `faction`, `factionrealm`, `locale`, `global`, `profile`. Profile is the user-switchable shared settings type. — [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- `AceDB:New(tbl, defaults, defaultProfile)`: `tbl` is SavedVariables name or table; third arg omitted → character-specific default profile; `true` → shared profile named `"Default"`. — [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0); [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)
- Initialize AceDB in `OnInitialize` or later—not in file top-level—so SavedVariables are already loaded. — [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- Smart defaults: `['*']` supplies defaults for unspecified keys; `['**']` also inherits into explicitly defined sibling keys. — [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- Namespaces: `db:RegisterNamespace(name, defaults)` for modules; child DBs inherit parent profile and lack independent SetProfile APIs (only RegisterDefaults / ResetProfile among profile ops). — [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0)
- Profile APIs on root DB: SetProfile, GetCurrentProfile, GetProfiles, CopyProfile, DeleteProfile, ResetProfile, ResetDB; callbacks via CallbackHandler-style `RegisterCallback` for OnProfileChanged / OnProfileCopied / OnProfileReset (shown in community module patterns). — [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0); [WoWInterface module namespace thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)
- AceConfig options tables start with `type = "group"` and nested `args`; option types include toggle/input/etc. with get/set; groups can nest; `plugins` subtable lets modules inject args. — [AceConfig options tables](https://www.wowace.com/projects/ace3/pages/ace-config-3-0-options-tables)
- Register: `LibStub("AceConfig-3.0"):RegisterOptionsTable(appName, options [, slashCommands])`. — [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- AceConfigDialog: `AddToBlizOptions(appName, name, parent, ...)` adds to Blizzard Interface/Settings tree (one level of children); returns frame + category ID for `Settings.OpenToCategory`. Also `Open(appName)`, `SelectGroup`, `SetDefaultSize`. — [AceConfigDialog-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0)
- AceDBOptions: `options.args.profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)` — note the generated table is **shared**; do not mutate it. — [AceDBOptions-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-dboptions-3-0); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- Unique appName requirement: registering profiles as `"Profiles"` collides across addons; use `"MyAddon_Profiles"` (display name can still be `"Profiles"`). — [AceConfigDialog comments on WowAce](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0); [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)
- Retail/modern clients: `InterfaceOptionsFrame_OpenToCategory` replaced by `Settings.OpenToCategory` (10.0+); AceConfigDialog changelog (r1390, Feb 2026) requires storing the **second return value** from `AddToBlizOptions` as the category ID for `Settings.OpenToCategory` on 12.0+. — [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies); [Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)
- Forever Interface version example: `16001` (alongside retail `120105`, classic era `11509`, etc.). TOC may list multiple Interface values or use `_Forever` / `_Camelot` suffixes. — [TOC format wiki](https://warcraft.wiki.gg/wiki/TOC_format)

**Minimal init pattern (cited from Ace3 for Dummies / Getting Started):**

```lua
function MyAddon:OnInitialize()
  self.db = LibStub("AceDB-3.0"):New("MyAddonDB", defaults, true)
  LibStub("AceConfig-3.0"):RegisterOptionsTable("MyAddon_options", options)
  self.optionsFrame = LibStub("AceConfigDialog-3.0"):AddToBlizOptions("MyAddon_options", "MyAddon")
  local profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)
  LibStub("AceConfig-3.0"):RegisterOptionsTable("MyAddon_Profiles", profiles)
  LibStub("AceConfigDialog-3.0"):AddToBlizOptions("MyAddon_Profiles", "Profiles", "MyAddon")
end
```

— [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)

### Inferences
- For Forever-usable codebases: treat Settings category ID as first-class state; keep profile-refresh callbacks that re-bind `db.profile` upvalues and re-layout UI.
- Prefer `defaultProfile = true` (“Default”) for multi-character shareability unless per-char profiles are a product feature.

### Gaps
- Exact Forever-client differences for Settings API vs Classic Era Settings/Interface Options were not exhaustively tested; rely on Ace3 releases that declare Forever/Classic flavors and TOC multi-Interface support.
- LibDualSpec-1.0 is mentioned by AceDB docs for auto profile switching on spec change; not researched here. — referenced only via [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0)

---

## How do you structure a multi-file AceAddon with modules?

### Takeaway
Use AceAddon as the root object, one file per module with `NewModule`, AceDB namespaces for module settings, and options tables composed in `OnInitialize` via `IterateModules`. Keep libs in `Libs/` + `embeds.xml`; keep addon code as Core + Modules + Locales.

### Cited Findings
- `addon:NewModule(name[, prototype|lib, ...])` creates a module with the same API as an addon (including nested modules); can embed libs / use prototypes. — [AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0)
- Helpers: `SetDefaultModuleLibraries`, `SetDefaultModulePrototype`, `SetDefaultModuleState`, `EnableModule`/`DisableModule`, `IterateModules`, `SetEnabledState` (before enabling). — [AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0)
- Community-recommended Mapster-style pattern: root defaults include `modules = { ["*"] = true }`; modules call `Addon.db:RegisterNamespace(...)` and `SetEnabledState(Addon:GetModuleEnabled(name))`; root refreshes on profile callbacks and Enable/Disable modules. — [WoWInterface Module Namespace](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)
- Options composition: modules expose `GetOptions()`; root inserts `options.args[k] = v:GetOptions()` and optionally `AddToBlizOptions` per module. — [WoWInterface Module Namespace](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)
- AceConfig `plugins` key exists specifically so modules/libraries can inject args into a parent options table. — [AceConfig options tables](https://www.wowace.com/projects/ace3/pages/ace-config-3-0-options-tables)
- WeakAuras (reference architecture, not a required dependency): multi-folder AddOn suite (`WeakAuras`, `WeakAurasOptions` LoadOnDemand, templates/model paths); core embeds AceTimer/AceSerializer/AceComm + many libs; options embeds AceConfig/AceGUI separately; `.pkgmeta` uses `move-folders` and per-folder `externals`. — [WeakAuras.toc](https://github.com/WeakAuras/WeakAuras2/blob/ccfbf553/WeakAuras/WeakAuras.toc); [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta); [DeepWiki architecture](https://deepwiki.com/WeakAuras/WeakAuras2/1.2-architecture-overview)

**Recommended maintainable file tree (synthesis of Getting Started + wiki tutorials + module thread):**

```text
MyAddon/
├── MyAddon.toc                 # or MyAddon_Forever.toc + multi-Interface
├── embeds.xml                  # LibStub + CallbackHandler + selected Ace*
├── .pkgmeta                    # externals → Libs/...
├── .gitignore                  # Libs/ if soft-embedding
├── Core.lua                    # NewAddon + OnInitialize/OnEnable
├── Options.lua                 # root AceConfig table (optional split)
├── Locales/
│   ├── enUS.lua                # NewLocale(..., true)
│   └── deDE.lua
├── Modules/
│   ├── Combat.lua              # NewModule("Combat", "AceEvent-3.0")
│   └── Display.lua
└── Libs/                       # filled by packager / local Ace3
    ├── LibStub/
    ├── CallbackHandler-1.0/
    ├── AceAddon-3.0/
    └── ...
```

**Init / module pattern:**

```lua
-- Core.lua
MyAddon = LibStub("AceAddon-3.0"):NewAddon("MyAddon", "AceConsole-3.0", "AceEvent-3.0")
MyAddon:SetDefaultModuleLibraries("AceEvent-3.0")

-- Modules/Combat.lua (listed after Core.lua in TOC)
local Combat = MyAddon:NewModule("Combat", "AceEvent-3.0")
function Combat:OnInitialize()
  self.db = MyAddon.db:RegisterNamespace("Combat", { profile = { enabled = true } })
end
function Combat:OnEnable()
  self:RegisterEvent("PLAYER_REGEN_DISABLED")
end
```

— Patterns from [AceAddon API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0) + [module namespace thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)

### Inferences
- For forever-usable code: modules own their defaults/options/enable state; Core owns DB creation, profile callbacks, and options registry composition.
- WeakAuras teaches LoadOnDemand options + split embedding (don’t ship AceGUI in the always-loaded path if only options need it).

### Gaps
- Mapster source was recommended in forum text but not fetched file-by-file in this pass.
- No single “official Ace3 multi-module template repo” was located beyond tutorials and community threads.

---

## What are popular alternatives (Pure Lua, RDX legacy, custom frameworks)?

### Takeaway
Ace3 remains the dominant shared-library framework. Viable alternatives range from pure Blizzard APIs, legacy frameworks (Dongle, Rock, RDX), to newer Ace-like toolkits (Cairn, Foundry) and compile-time stacks (wowlua). Choose Ace for ecosystem/interop; pure Blizzard for minimal deps; modern frameworks only if you accept smaller communities.

### Cited Findings
- Ace3 purpose: framework for lifecycles, saved variables, configuration, events, network comms, etc.; docs at WowAce; SVN is packaging authority. — [WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3)
- Pure Ace is optional: “not required for writing addons and it's recommended to understand the basics first before using Ace3.” — [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)
- Pure Blizzard baseline: TOC + Lua/XML, `CreateFrame`, `RegisterEvent`, `## SavedVariables`, slash `SLASH_*` / `SlashCmdList`, modern Settings / Menu / ScrollBox APIs (documented as what Foundry wraps). — [Foundry README](https://github.com/Royaleint/Foundry); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- LibStub historical peers: Rock (ckknight), Dongle-related libraries, Auctioneer plans—LibStub was designed as cross-community. — [WowAce LibStub](https://www.wowace.com/projects/libstub)
- Dongle: older WoW AddOn framework; mirrored GitHub last pushed 2017. — [martinjlowm/Dongle](https://github.com/martinjlowm/Dongle)
- RDX: discontinued module-based UI suite/IDE (themes, windows, unit frames); last WoWInterface package for 7.1.5 / version 10.2.3_beta; source at github.com/sigg/RDX; listed under Discontinued and Outdated. — [WoWInterface RDX](https://www.wowinterface.com/downloads/info11127-RDX.html); [sigg/RDX](https://github.com/sigg/RDX)
- Cairn: self-described “modern alternative to Ace3” with LibStub majors (Addon, DB, Slash, Events, Locale, Hooks, Timer, Settings→native Settings, GUI, Media/LSM, etc.). — [ChronicTinkerer/Cairn](https://github.com/ChronicTinkerer/Cairn)
- Foundry: Ace3 alternative/companion focused on modern Blizzard Settings, Menu, ScrollBox, TooltipDataProcessor; modules map to AceConsole/AceEvent/AceAddon/AceDB/AceConfig equivalents; can coexist with Ace3. — [Royaleint/Foundry](https://github.com/Royaleint/Foundry)
- EmeraldFramework: pure-Lua (no XML) UI widget/layout framework (beta). — [EmeraldFramework](https://gitlab.com/woblight/EmeraldFramework)
- wowlua: typed Lua toolchain/framework/packager; claims Ace-like runtime features without embedding third-party libs; explicitly lists WoW Forever (`camelot`) support. — [wowlua.dev](https://wowlua.dev/)

**Pure-Blizzard vs Ace3 tradeoffs (sourced claims + inference labeled):**

| Dimension | Pure Blizzard | Ace3 |
| --- | --- | --- |
| Dependencies | None | Embedded libs / OptionalDeps |
| Profiles / defaults | Hand-rolled | AceDB mature |
| Options UI | Settings API / custom frames | AceConfig + AceGUI consistency |
| Interop | Direct | Shares LibStub upgrades with ecosystem |
| Learning curve | Blizzard APIs only | Ace + Blizzard |
| Size / control | Minimal | Larger embed surface |

- Interop evidence: Titan Panel embeds Ace3, LibDataBroker, LibSharedMedia, LibQTip and displays LDB plugins. — [Titan Panel CurseForge](https://www.curseforge.com/wow/addons/titan-panel)
- WeakAuras shows hybrid: selective Ace libs + many specialized libs, not “all of Ace3”. — [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta)

### Inferences
- For a forever-usable public addon, Ace3 + soft embeds maximizes player familiarity and packager support; pure Blizzard is better for tiny single-purpose tools or when avoiding AceGUI weight.
- RDX is historical reference only—not a viable Forever foundation.
- Cairn/Foundry/wowlua are emerging options; community size and Forever longevity are less proven than Ace3’s multi-decade presence.

### Gaps
- No quantitative popularity metrics (download shares of Ace vs pure) found in this pass.
- Rock framework docs were not fetched beyond LibStub’s mention.

---

## How do CurseForge packaging and .pkgmeta / BigWigs packager work with libs?

### Takeaway
`.pkgmeta` `externals` map destination paths (usually `Libs/...`) to SVN/Git URLs; BigWigs `release.sh` checks them out at build time, marks them embedded, and can zip/upload. Soft-embed: don’t commit Libs; OptionalDeps/standalone Ace3 for local runs; packager injects libs into the release zip.

### Cited Findings
- BigWigs packager (`release.sh`) copies checkout files, checks out externals into the package tree, then zips; can upload to CurseForge, WoWInterface, Wago, GitHub. — [BigWigsMods/packager](https://github.com/BigWigsMods/packager)
- Supported `.pkgmeta` directives include: `externals`, `ignore`, `plain-copy`, `package-as`, `enable-nolib-creation` (default no), `enable-toc-creation`, `tools-used`, `required-dependencies`, `optional-dependencies`, `embedded-libraries`, `move-folders`, changelogs. Fetched externals are marked embedded, overriding manual embedded-libraries relations. — [BigWigsMods/packager](https://github.com/BigWigsMods/packager)
- Example Ace3 externals (wiki):

```yaml
package-as: MyAddOn
externals:
  Libs/LibStub: https://repos.wowace.com/wow/libstub/trunk
  Libs/CallbackHandler-1.0: https://repos.wowace.com/wow/callbackhandler/trunk/CallbackHandler-1.0
  Libs/AceAddon-3.0: https://repos.curseforge.com/wow/ace3/trunk/AceAddon-3.0
  # ... per-library Ace* paths ...
```

— [Using the BigWigs Packager](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)

- Official Ace3 guidance: base path `https://repos.wowace.com/wow/ace3/trunk`; example `.../trunk/AceAddon-3.0`; reference specific libraries, not the entire package. — [WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3)
- Local vs packaged embeds: keep working copy via standalone Ace3 + `## OptionalDeps: Ace3`, or local `Libs/` gitignored; packager supplies Libs in the zip. — [BigWigs packager wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions); [Symlinking AddOns wiki](https://warcraft.wiki.gg/wiki/Symlinking_AddOn_folders)
- `enable-nolib-creation`: second zip without libraries; packager notes nolib uploads to GitHub only—unlike CurseForge packager behavior for separately downloaded libraries. — [BigWigsMods/packager](https://github.com/BigWigsMods/packager)
- Annotated publishing guide: pin tags for stability; YAML indentation matters; common URLs for LibStub, CallbackHandler, AceDB, LibDBIcon, LibDataBroker. — [better-addons.com publishing](https://www.better-addons.com/publishing/)
- WeakAuras advanced pattern: externals under `WeakAuras/Libs/...` and `WeakAurasOptions/Libs/...`; `move-folders` flattens monorepo folders into top-level AddOns at package time. — [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta)
- TOC packaging IDs: `## X-Curse-Project-ID`, `## X-WoWI-ID`, `## X-Wago-ID` consumed by packager. — [BigWigsMods/packager](https://github.com/BigWigsMods/packager)

### Inferences
- Soft-embedding + per-library externals is the Forever best practice: reproducible releases, smaller git history, LibStub still dedupes at runtime against other addons’ embeds.
- Prefer pinning library tags/revisions for long-lived addons; `tag: latest` trades stability for freshness.

### Gaps
- CurseForge’s own cloud packager behavior vs BigWigs was only contrasted for nolib handling; full CurseForge author UI docs were not fetched end-to-end.
- Exact current `repos.wowace.com` vs `repos.curseforge.com` URL preferences vary across examples; both appear in authoritative pages—verify which host resolves for your build environment.

---

## Best practices for library versioning and avoiding double-load issues?

### Takeaway
LibStub majors are the double-load firewall: every embed runs, but only the highest minor initializes. Load LibStub once first; never declare LibStub/CallbackHandler as X-Embedded/OptDep; re-embed mixins on upgrade; use unique AceConfig appNames; release via packager externals so minors stay current.

### Cited Findings
- `NewLibrary` returns nil when no upgrade is needed → library file should `return` immediately, preserving existing table state (`lib.foo = lib.foo or {}` pattern). — [WowAce LibStub](https://www.wowace.com/projects/libstub)
- After defining Embed, upgrade path re-runs `lib:Embed(target)` for all `mixinTargets`. — [WowAce LibStub](https://www.wowace.com/projects/libstub)
- Do not set LibStub (or CallbackHandler) as `X-Embedded` or OptDep; load explicitly from TOC/embeds. — [WowAce LibStub](https://www.wowace.com/projects/libstub); [WowAce CallbackHandler](https://www.wowace.com/projects/callbackhandler)
- Libraries supporting standalone load: load LibStub/CallbackHandler from the library TOC, **not** from the XML meant for embedding (avoids double script load when both standalone and embed paths exist). — [WowAce LibStub](https://www.wowace.com/projects/libstub); [WowAce CallbackHandler](https://www.wowace.com/projects/callbackhandler)
- CallbackHandler registries must survive upgrades: `MyLib.callbacks = MyLib.callbacks or LibStub("CallbackHandler-1.0"):New(MyLib)`. — [WowAce CallbackHandler](https://www.wowace.com/projects/callbackhandler)
- AceDBOptions generated options table is shared across addons—do not modify it. — [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- AceConfigDialog appNames must be unique across the client (profiles collision example). — [AceConfigDialog API comments](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0)
- Packager marks externals as embedded libraries for CurseForge dependency metadata. — [BigWigsMods/packager](https://github.com/BigWigsMods/packager)
- Minor versions should never go backwards when moving repos; revision-tag pitfalls documented on LibStub page. — [WowAce LibStub](https://www.wowace.com/projects/libstub)

### Inferences
- “Double-load” of Lua files is normal and cheap; “double-init” is the bug LibStub prevents.
- Shipping outdated Ace minors can force the whole client onto old library behavior if your minor is somehow highest—or leave you on old APIs if others ship newer. Soft-embed + frequent packager pulls reduces skew.
- OptionalDeps Ace3 does not replace embeds for end users who lack standalone Ace3; embeds remain the distribution guarantee.

### Gaps
- No formal Ace3 document quantifying performance cost of many embed copies was found.
- Private-server / extremely old Classic clients may ship incomplete Settings APIs; AceGUI/AceConfigDialog changelogs show ongoing Classic-specific fixes, but a definitive “missing API matrix” for Forever private clients was not available from primary Ace docs.

---

## Companion libraries: LibSharedMedia, LibDataBroker/Broker, LibQTip (and WeakAuras as reference)

### Takeaway
These are the common non-Ace “ecosystem” libs: LSM for shared fonts/sounds/textures; LDB for broker/minimap data plugins; LibQTip for multi-column tooltips. WeakAuras is a reference for selective Ace usage, LoD options, and sophisticated `.pkgmeta`—not a dependency to embed.

### Cited Findings
- LibSharedMedia-3.0: “Shared handling of media data (fonts, sounds, textures, ...) between addons”; actively updated across Retail/Classic/Forever flavors on CurseForge. — [LibSharedMedia CurseForge](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)
- LibDataBroker-1.1: MVC-style registry so Titan/FuBar-like displays consume plugin tables; also quicklaunch registration to avoid every addon embedding minimap button libs. — [tekkub/libdatabroker-1-1](https://github.com/tekkub/libdatabroker-1-1/)
- LibQTip-1.0: GameTooltip replacement with multiple columns/lines, recycling; tooltips must be released to avoid frame churn. — [WowAce LibQTip](https://www.wowace.com/projects/libqtip-1-0/)
- Real-world embedding: Broker_Everything TOC OptionalDeps + loads AceDB/AceConfig, LDB, LibDBIcon, LibQTip, LSM together. — [Broker_Everything.toc](https://github.com/HizurosWoWAddOns/Broker_Everything/blob/4.28.6-beta/Broker_Everything.toc)
- Titan Panel embeds Ace3 + LDB + LSM + LibQTip and acts as LDB display server. — [Titan Panel CurseForge](https://www.curseforge.com/wow/addons/titan-panel)
- WeakAuras core libs include LibStub, CallbackHandler, AceTimer, AceSerializer, AceComm, LSM, LDB, LibDBIcon, compression/serialize helpers, etc.; options separately pull AceConfig/AceGUI. — [WeakAuras DeepWiki deps](https://deepwiki.com/WeakAuras/WeakAuras2/6.2-external-dependencies); [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta)

### Inferences
- Prefer LDB + LibDBIcon over custom minimap buttons for Forever UX consistency.
- If offering user-selectable fonts/statusbars/sounds, register with / consume LibSharedMedia rather than hardcoding.

### Gaps
- LibSharedMedia registration API details were not fetched from a dedicated API page in this pass (project page is marketplace-oriented).

---

## Classic / Forever / older-client Ace API notes

### Takeaway
Ace3 is actively released for multiple flavors (including Classic and Forever packaging). TOC multi-Interface and `_Forever`/`_Camelot` suffixes matter more than Ace API forks; GUI/Settings/chat throttling are the usual breakage points—track Ace3 changelog when targeting Forever.

### Cited Findings
- Forever TOC support: game type `forever`/`camelot` with suffixes `AddOnName_Forever.toc` / `AddOnName_Camelot.toc`; Interface example `16001`. Multiple Interface numbers allowed in one TOC. — [TOC format wiki](https://warcraft.wiki.gg/wiki/TOC_format)
- Ace3 Release-r1403 (Aug 2026) changelog entries relevant to cross-client: AceGUI checkbox/slider fixes for WoW 12.1; AceComm/ChatThrottleLib secrets during chat lockdown; earlier r1390 Settings category ID mandate; r1377 AceComm for 12.0; r1341 Classic color picker alpha; r1294 Settings panel integration for 10.0; r1227 missing template fix on Classic. — [Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)
- Ace3 CurseForge/files listing includes Classic, TBC Classic, MoP Classic, Forever-oriented packaging in distribution channels. — [Ace3 CurseForge files](https://www.curseforge.com/wow/addons/ace3/files/all); [wowaddons.net Ace3](https://wowaddons.net/addon/ace3/)
- Opening options: post-10.0 use `Settings.OpenToCategory`; older tutorials used `InterfaceOptionsFrame_OpenToCategory`. — [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)

### Inferences
- AceAddon/AceEvent/AceDB Lua APIs are stable across eras; AceGUI widgets and AceConfigDialog↔Settings bridging are where Classic/Forever drift appears.
- Private servers on frozen old patches may lack Settings API or newer chat throttle behavior—pin an Ace3 revision known to match that client’s API age.

### Gaps
- No official Ace3 “Forever API differences” page was found; Forever-specific Ace behavior must be inferred from TOC flavors + changelog + packaging, not a dedicated compatibility matrix.
- Private-client (non-Blizzard) Ace gaps are inherently undocumented by WowAce.

---

## Recommended project structure for a maintainable forever-usable Ace codebase

### Takeaway
Soft-embed Ace via `.pkgmeta` externals; modular AceAddon with DB namespaces; unique config appNames; multi-Interface / Forever TOC; profile callbacks; optional LoD options addon only if UI is heavy. Mirror WeakAuras’ selectivity without copying its complexity.

### Cited Findings
- File setup pattern (TOC → embeds.xml → Core.lua) is the Ace3 Getting Started standard. — [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- Soft embed + OptionalDeps documented on wiki packager page. — [BigWigs packager wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- Module + namespace + options composition pattern from WoWInterface guidance. — [Module Namespace thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)
- Multi-flavor TOC Interface lists and Forever suffixes. — [TOC format wiki](https://warcraft.wiki.gg/wiki/TOC_format)
- Selective Ace embedding example (WeakAuras). — [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta)

**Concrete recommended skeleton:**

```text
ForeverAddon/
├── ForeverAddon.toc              ## Interface: 120105, 16001, 50504, 11509
├── ForeverAddon_Forever.toc      # optional flavor-specific file list
├── embeds.xml
├── .pkgmeta                      # externals only for libs you use
├── .gitignore                    # /Libs
├── Core.lua                      # NewAddon + DB + options registry
├── Options.lua                   # AceConfig table builders
├── Locales/enUS.lua
├── Modules/
│   ├── Aura.lua
│   └── Broker.lua                # optional LDB plugin module
└── (release) Libs/…              # packager output
```

```lua
-- Core.lua (illustrative assembly of cited APIs)
local Addon = LibStub("AceAddon-3.0"):NewAddon("ForeverAddon",
  "AceConsole-3.0", "AceEvent-3.0")

local defaults = {
  profile = {
    modules = { ["*"] = true },
    message = "hi",
  },
}

function Addon:OnInitialize()
  self.db = LibStub("AceDB-3.0"):New("ForeverAddonDB", defaults, true)
  self.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
  self.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
  self.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")

  local options = self:GetOptions() -- includes module GetOptions / plugins
  options.args.profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)
  LibStub("AceConfig-3.0"):RegisterOptionsTable("ForeverAddon", options, {"foreveraddon"})
  self.optionsFrame, self.optionsCategory =
    LibStub("AceConfigDialog-3.0"):AddToBlizOptions("ForeverAddon", "ForeverAddon")
end

function Addon:OnEnable()
  for name, mod in self:IterateModules() do
    -- enable according to self.db.profile.modules[name]
  end
end
```

APIs drawn from [AceAddon](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0), [AceDB](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0), [AceConfigDialog](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0), [module thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html), [changelog category ID note](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt).

### Inferences
- Longevity checklist: (1) soft-embed, (2) pin or regularly bump externals, (3) multi-Interface TOC, (4) Settings category ID handling, (5) module namespaces, (6) unique config names, (7) no chat spam on load (tutorial etiquette).

### Gaps
- “Best” module folder naming (`Modules/` vs flat files) is convention, not standardized by Ace docs.

---

## Primary source index

- [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- [AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0)
- [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0) · [AceDB Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- [AceConfig options tables](https://www.wowace.com/projects/ace3/pages/ace-config-3-0-options-tables)
- [AceConfigDialog-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0) · [AceDBOptions-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-dboptions-3-0)
- [AceHook-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-hook-3-0)
- [LibStub](https://www.wowace.com/projects/libstub) · [CallbackHandler-1.0](https://www.wowace.com/projects/callbackhandler)
- [WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3) · [Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)
- [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies) · [WelcomeHome tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)
- [LibStub wiki](https://warcraft.wiki.gg/wiki/LibStub) · [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- [BigWigs packager](https://github.com/BigWigsMods/packager) · [Packager + GHA wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- [LibDataBroker](https://github.com/tekkub/libdatabroker-1-1/) · [LibQTip](https://www.wowace.com/projects/libqtip-1-0/) · [LibSharedMedia](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)
- [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta)
- Alternatives: [Cairn](https://github.com/ChronicTinkerer/Cairn) · [Foundry](https://github.com/Royaleint/Foundry) · [RDX](https://www.wowinterface.com/downloads/info11127-RDX.html) · [wowlua](https://wowlua.dev/)
