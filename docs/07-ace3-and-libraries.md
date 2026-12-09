# Embed Ace3 once, ship Forever cleanly

**Ace3 plus LibStub is the durable way to structure a Forever addon** when you want lifecycle hooks, profiles, slash commands, and a settings panel without reinventing Blizzard APIs. Soft-embed libraries under `Libs/`, load them through `embeds.xml` before your code, and let LibStub keep only the newest minor version alive when many addons ship the same library. Ace is modular—pull the core stack for most user-facing addons, add AceTimer/AceHook/AceComm/AceLocale only when a feature needs them. Forever clients live under `_forever_`, use Interface **`16001`**, and accept `_Forever.toc` / `_Camelot.toc` suffixes; AceAddon/AceEvent/AceDB APIs stay stable across eras while AceGUI and Settings bridging are where Classic/Forever drift shows up. This guide is Forever-first: TOC caveats, a starter tree, library reference, and packaging with `.pkgmeta`.

## LibStub upgrades, not duplicate inits

LibStub is a public-domain versioning registry: libraries register a **major name** and **minor version**, and only the newest minor wins, so many addons can ship the same library without double-initializing ([WowAce LibStub](https://www.wowace.com/projects/libstub); [warcraft.wiki.gg LibStub](https://warcraft.wiki.gg/wiki/LibStub)). Core API: `LibStub:NewLibrary(major, minor)` returns a table (or `nil` if an equal/newer minor already exists); `GetLibrary(major [, silent])` returns the registered table and minor; `IterateLibraries()` walks majors ([WowAce LibStub](https://www.wowace.com/projects/libstub)).

Canonical library file pattern—upgrade or bail early:

```lua
local MAJOR, MINOR = "MyLib-1.0", 5
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end  -- equal/newer already loaded

function lib:DoThing()
  -- define or redefine APIs on the returned table
end
```

Ace3/Rock convention: libraries expose `:Embed(target)`, copy mixin methods onto the target, track `mixinTargets`, and on upgrade re-embed into previous targets. Libraries with `.Embed` can be named in `AceAddon:NewAddon(..., "AceEvent-3.0", ...)` ([WowAce LibStub](https://www.wowace.com/projects/libstub); [warcraft.wiki.gg LibStub](https://warcraft.wiki.gg/wiki/LibStub)).

**Embedding** is packaging and load order: put copies under `Libs/`, load via `embeds.xml` (or TOC) **before** addon Lua, and let LibStub upgrade in place. “Double-load” of Lua files is normal; “double-init” is what LibStub prevents. Load **`LibStub.lua` first**, then **CallbackHandler-1.0**, then Ace libs. Do **not** set LibStub (or CallbackHandler) as `X-Embedded` or OptionalDeps—load them explicitly from TOC/`embeds.xml` ([WowAce LibStub](https://www.wowace.com/projects/libstub); [WowAce CallbackHandler](https://www.wowace.com/projects/callbackhandler)). Libraries that support standalone load should load LibStub from their **own TOC**, not from embed XML, so standalone + embed paths do not double-script ([WowAce LibStub](https://www.wowace.com/projects/libstub)).

Example `embeds.xml` from Ace3 Getting Started ([Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)):

```xml
<Ui xsi:schemaLocation="http://www.blizzard.com/wow/ui/ ..\FrameXML\UI.xsd">
  <Script file="Libs\LibStub\LibStub.lua"/>
  <Include file="Libs\AceAddon-3.0\AceAddon-3.0.xml"/>
  <Include file="Libs\AceConsole-3.0\AceConsole-3.0.xml"/>
</Ui>
```

Tutorial-grade order: LibStub → CallbackHandler → Ace\*. AceConfig depends on AceConsole and AceGUI; otherwise copy load order from `Ace3.toc` ([Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies); [WelcomeHome Ace3 tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)). `## OptionalDeps: Ace3` lets developers prefer a standalone Ace3 AddOn folder for local testing; end users still need your embeds unless they also installed Ace3 ([Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies); [BigWigs packager wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)).

CallbackHandler registries must survive upgrades: `MyLib.callbacks = MyLib.callbacks or LibStub("CallbackHandler-1.0"):New(MyLib)` ([WowAce CallbackHandler](https://www.wowace.com/projects/callbackhandler)). Prefer referencing **individual Ace3 library paths** in packaging, not the whole Ace3 tree; CurseForge/WowAce SVN remains the packaging authority for `.pkgmeta` externals ([WoWUIDev/Ace3 README](https://github.com/WoWUIDev/Ace3)).

## Essential stack versus situational Ace libs

Ace3 is modular: pick only what you need ([Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)). Package contents include AceAddon, AceBucket, AceComm, AceConfig, AceConsole, AceDB, AceDBOptions, AceEvent, AceGUI, AceHook, AceLocale, AceSerializer, AceTab, AceTimer, plus shipped LibStub and CallbackHandler-1.0 ([WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3); [hurricup/WoW-Ace3](https://github.com/hurricup/WoW-Ace3/tree/master)).

| Role | Libraries | When |
| --- | --- | --- |
| Always if using Ace | LibStub, CallbackHandler-1.0 | Foundation |
| Near-core | AceAddon-3.0, AceEvent-3.0 | Lifecycle + events |
| Settings UI | AceDB-3.0; AceConfig + AceGUI + AceConfigDialog; AceDBOptions; AceConsole | Most user-facing addons |
| Optional Ace | AceHook, AceTimer, AceLocale, AceComm, AceSerializer, AceBucket, AceTab | Only if a feature needs them |
| Ecosystem (non-Ace) | LibSharedMedia, LibDataBroker + LibDBIcon, LibQTip | Media / broker / rich tooltips |

Tutorial “keep these, delete the rest” for a first addon: AceAddon, AceDB, AceConfig, AceConsole, AceEvent, AceGUI, CallbackHandler, LibStub (plus AceDBOptions in updated guides). Explicitly not required for that tutorial: AceLocale, AceTimer, AceComm ([WelcomeHome tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon); [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)). AceGUI is essential only if you ship AceConfigDialog-driven UI; pure slash + AceDB addons can skip it.

### AceAddon lifecycle

`OnInitialize` runs after the addon fully loads (SavedVariables available). `OnEnable` runs around `PLAYER_LOGIN`. `OnDisable` runs when the addon is manually disabled. Modules share the same lifecycle API ([AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0)).

```lua
local MyAddon = LibStub("AceAddon-3.0"):NewAddon("MyAddon", "AceConsole-3.0", "AceEvent-3.0")

function MyAddon:OnInitialize()
  -- create AceDB, register options — SV already loaded
end

function MyAddon:OnEnable()
  self:RegisterEvent("PLAYER_ENTERING_WORLD")
end

function MyAddon:OnDisable()
  -- AceEvent unregisters when embedded; clean custom state here
end
```

Helpers: `NewModule`, `SetDefaultModuleLibraries`, `SetDefaultModulePrototype`, `SetDefaultModuleState`, `EnableModule` / `DisableModule`, `IterateModules`, `SetEnabledState` (before enabling) ([AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0)).

### AceEvent

`RegisterEvent` / `RegisterMessage` / `SendMessage`. Embedding is recommended so events auto-unregister on disable ([Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)). AceEvent uses CallbackHandler under two registries (WoW events + addon messages).

```lua
function MyAddon:OnEnable()
  self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", "OnCombatLog")
  self:RegisterMessage("MyAddon_RefreshUI")
end

function MyAddon:OnCombatLog()
  -- handler
end
```

### AceDB and profiles

AceDB wraps TOC `## SavedVariables` with scopes: `char`, `realm`, `class`, `race`, `faction`, `factionrealm`, `locale`, `global`, `profile`. **Profile** is the user-switchable shared settings type ([AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)).

`AceDB:New(tbl, defaults, defaultProfile)`: `tbl` is the SavedVariables name or table. Omit the third arg for a character-specific default profile; pass `true` for a shared profile named `"Default"` ([AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0); [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)). **Initialize AceDB in `OnInitialize` or later**—not at file top-level—so SavedVariables are already loaded ([Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)). Smart defaults: `['*']` fills unspecified keys; `['**']` also inherits into explicitly defined sibling keys ([AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)).

Namespaces: `db:RegisterNamespace(name, defaults)` for modules; child DBs inherit the parent profile and lack independent `SetProfile` (only `RegisterDefaults` / `ResetProfile` among profile ops) ([AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0)). Root profile APIs: `SetProfile`, `GetCurrentProfile`, `GetProfiles`, `CopyProfile`, `DeleteProfile`, `ResetProfile`, `ResetDB`; callbacks via `RegisterCallback` for `OnProfileChanged` / `OnProfileCopied` / `OnProfileReset` ([AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0); [WoWInterface module namespace thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)).

For Forever-usable products, prefer `defaultProfile = true` (`"Default"`) unless per-character profiles are a deliberate feature. Declare one account-wide SavedVariables global (for example `MyAddonDB`) in the TOC; AceDB nests character/profile keys inside it.

### AceConfig and AceConfigDialog

Options tables start with `type = "group"` and nested `args`; option types include toggle/input/etc. with `get`/`set`; groups nest; the `plugins` subtable lets modules inject args ([AceConfig options tables](https://www.wowace.com/projects/ace3/pages/ace-config-3-0-options-tables)).

```lua
LibStub("AceConfig-3.0"):RegisterOptionsTable(appName, options [, slashCommands])
```

AceConfigDialog: `AddToBlizOptions(appName, name, parent, ...)` adds to the Blizzard Interface/Settings tree (one level of children); returns **frame** and **category ID** for `Settings.OpenToCategory`. Also `Open(appName)`, `SelectGroup`, `SetDefaultSize` ([AceConfigDialog-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0)). AceDBOptions: `LibStub("AceDBOptions-3.0"):GetOptionsTable(db)` generates a shared Profiles UI—**do not mutate** that table ([AceDBOptions-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-dboptions-3-0); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)).

**Unique `appName` requirement:** registering profiles as `"Profiles"` collides across addons; use `"MyAddon_Profiles"` (display name can still be `"Profiles"`) ([AceConfigDialog API comments](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0); [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)).

Post-10.0 clients use `Settings.OpenToCategory` instead of `InterfaceOptionsFrame_OpenToCategory`. AceConfigDialog changelog (r1390) requires storing the **second return value** from `AddToBlizOptions` as the category ID for `Settings.OpenToCategory` on 12.0+ ([Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies); [Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)). Treat that category ID as first-class state for Forever-usable code.

Minimal init pattern ([Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)):

```lua
function MyAddon:OnInitialize()
  self.db = LibStub("AceDB-3.0"):New("MyAddonDB", defaults, true)
  LibStub("AceConfig-3.0"):RegisterOptionsTable("MyAddon_options", options)
  self.optionsFrame, self.optionsCategory =
    LibStub("AceConfigDialog-3.0"):AddToBlizOptions("MyAddon_options", "MyAddon")
  local profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)
  LibStub("AceConfig-3.0"):RegisterOptionsTable("MyAddon_Profiles", profiles)
  LibStub("AceConfigDialog-3.0"):AddToBlizOptions("MyAddon_Profiles", "Profiles", "MyAddon")
end
```

### AceConsole

`Print` plus `RegisterChatCommand`; often mixed into `NewAddon` ([Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)). AceConfig can also bind slash commands via `RegisterOptionsTable`’s optional third argument.

```lua
MyAddon:RegisterChatCommand("myaddon", "SlashCommand")

function MyAddon:SlashCommand(input)
  if input == "config" then
    LibStub("AceConfigDialog-3.0"):Open("MyAddon_options")
  else
    self:Print("Usage: /myaddon config")
  end
end
```

### AceLocale

`NewLocale` / `GetLocale` for localization tables; locale files must load **before** consumer code ([Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)).

```lua
-- Locales/enUS.lua (listed early in TOC)
local L = LibStub("AceLocale-3.0"):NewLocale("MyAddon", "enUS", true)
if not L then return end
L["HELLO"] = "Hello"

-- Core.lua
local L = LibStub("AceLocale-3.0"):GetLocale("MyAddon")
MyAddon:Print(L["HELLO"])
```

### AceTimer

Present in the Ace3 distribution for scheduled callbacks; Getting Started omits a full public API write-up—confirm signatures against the library source in your pinned Ace revision before shipping timer-heavy logic ([Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started); package trees on [WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3)). Embed AceTimer when you need addon-scoped timers that clean up with enable/disable rather than raw `C_Timer` handles you manage yourself.

### AceHook

Safe `Hook` / `RawHook` / `SecureHook` (and Script variants). Embed so hooks do not linger after disable ([AceHook-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-hook-3-0); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)).

```lua
local MyAddon = LibStub("AceAddon-3.0"):NewAddon("MyAddon", "AceHook-3.0")

function MyAddon:OnEnable()
  self:SecureHook("SomeBlizzardFunction", "OnSomeBlizzardFunction")
end

function MyAddon:OnSomeBlizzardFunction(...)
  -- runs after the original; unhooks on disable when embedded
end
```

### AceComm

Cross-client addon messaging (PARTY/RAID/GUILD/WHISPER/BATTLEGROUND) with prefix registration; uses ChatThrottleLib. Changelog shows ongoing Classic/retail chat-lockdown fixes—pin a current Ace revision when targeting Forever ([Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started); [Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)). Pair with AceSerializer for structured payloads.

```lua
local MyAddon = LibStub("AceAddon-3.0"):NewAddon("MyAddon", "AceComm-3.0", "AceSerializer-3.0")

function MyAddon:OnEnable()
  self:RegisterComm("MyAddonPrefix")
end

function MyAddon:OnCommReceived(prefix, message, distribution, sender)
  local success, data = self:Deserialize(message)
  if success then
    -- handle data
  end
end

function MyAddon:Broadcast(payload)
  self:SendCommMessage("MyAddonPrefix", self:Serialize(payload), "RAID")
end
```

## Modules, file trees, and soft-embed packaging

Use AceAddon as the root object, one file per module with `NewModule`, AceDB namespaces for module settings, and options composed in `OnInitialize` via `IterateModules` (or AceConfig `plugins`). Keep libs in `Libs/` + `embeds.xml`; keep addon code as Core + Modules + Locales ([AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0); [module namespace thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)).

Community Mapster-style pattern: root defaults include `modules = { ["*"] = true }`; modules call `Addon.db:RegisterNamespace(...)` and `SetEnabledState(Addon:GetModuleEnabled(name))`; root refreshes on profile callbacks and Enable/Disable modules. Modules expose `GetOptions()`; root inserts `options.args[k] = v:GetOptions()` ([WoWInterface Module Namespace](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)). AceConfig `plugins` exists so modules can inject args into a parent options table ([AceConfig options tables](https://www.wowace.com/projects/ace3/pages/ace-config-3-0-options-tables)).

WeakAuras is a **reference architecture**, not a dependency: LoadOnDemand options, selective Ace embeds (core uses AceTimer/AceSerializer/AceComm; options pull AceConfig/AceGUI separately), and `.pkgmeta` with `move-folders` and per-folder externals ([WeakAuras.toc](https://github.com/WeakAuras/WeakAuras2/blob/ccfbf553/WeakAuras/WeakAuras.toc); [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta)). Mirror that selectivity without copying WeakAuras’ complexity: do not ship AceGUI on the always-loaded path if only an options LoD addon needs it.

### Soft-embed with `.pkgmeta`

BigWigs packager (`release.sh`) checks out `.pkgmeta` `externals` into the package tree, marks them embedded, then zips/uploads ([BigWigsMods/packager](https://github.com/BigWigsMods/packager)). Soft-embed: **gitignore `Libs/`**, use OptionalDeps/standalone Ace3 for local runs, and let the packager inject libs into the release zip ([BigWigs packager wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions); [Symlinking AddOns](https://warcraft.wiki.gg/wiki/Symlinking_AddOn_folders)).

Example Ace3 externals ([Using the BigWigs Packager](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions); [WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3)):

```yaml
package-as: MyAddon
externals:
  Libs/LibStub: https://repos.wowace.com/wow/libstub/trunk
  Libs/CallbackHandler-1.0: https://repos.wowace.com/wow/callbackhandler/trunk/CallbackHandler-1.0
  Libs/AceAddon-3.0: https://repos.wowace.com/wow/ace3/trunk/AceAddon-3.0
  Libs/AceEvent-3.0: https://repos.wowace.com/wow/ace3/trunk/AceEvent-3.0
  Libs/AceDB-3.0: https://repos.wowace.com/wow/ace3/trunk/AceDB-3.0
  Libs/AceConsole-3.0: https://repos.wowace.com/wow/ace3/trunk/AceConsole-3.0
  Libs/AceGUI-3.0: https://repos.wowace.com/wow/ace3/trunk/AceGUI-3.0
  Libs/AceConfig-3.0: https://repos.wowace.com/wow/ace3/trunk/AceConfig-3.0
  Libs/AceConfigDialog-3.0: https://repos.wowace.com/wow/ace3/trunk/AceConfigDialog-3.0
  Libs/AceDBOptions-3.0: https://repos.wowace.com/wow/ace3/trunk/AceDBOptions-3.0
```

Official Ace3 base path: `https://repos.wowace.com/wow/ace3/trunk` with per-library subpaths (for example `.../trunk/AceAddon-3.0`)—reference specific libraries, not the entire package ([WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3)). Pin tags/revisions for long-lived Forever addons; `tag: latest` trades stability for freshness. TOC packaging IDs (`## X-Curse-Project-ID`, `## X-WoWI-ID`, `## X-Wago-ID`) are consumed by the packager ([BigWigsMods/packager](https://github.com/BigWigsMods/packager)).

Versioning hygiene: never declare LibStub/CallbackHandler as X-Embedded/OptDep; unique AceConfig appNames; do not mutate AceDBOptions’ shared table; never let minor versions go backwards when moving repos ([WowAce LibStub](https://www.wowace.com/projects/libstub); [Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)). Shipping an outdated Ace minor can skew the whole client onto old library behavior if your minor is highest—or leave you on old APIs if others ship newer. Soft-embed plus regular packager pulls reduces skew. OptionalDeps Ace3 does **not** replace embeds for players who lack standalone Ace3.

## Companion libs and Pure Blizzard tradeoffs

**LibSharedMedia-3.0** shares fonts, sounds, and textures across addons; it is actively updated across Retail/Classic/Forever flavors ([LibSharedMedia CurseForge](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)). If users pick fonts/statusbars/sounds, register with and consume LSM rather than hardcoding.

**LibDataBroker-1.1** is an MVC-style registry so Titan/FuBar-like displays consume plugin tables; quicklaunch registration avoids every addon embedding minimap button libs ([tekkub/libdatabroker-1-1](https://github.com/tekkub/libdatabroker-1-1/)). Prefer **LDB + LibDBIcon** over custom minimap buttons for Forever UX consistency. Titan Panel embeds Ace3, LDB, LibSharedMedia, and LibQTip and acts as an LDB display server ([Titan Panel CurseForge](https://www.curseforge.com/wow/addons/titan-panel)).

**LibQTip-1.0** is a GameTooltip replacement with multiple columns/lines and recycling; release tooltips to avoid frame churn ([WowAce LibQTip](https://www.wowace.com/projects/libqtip-1-0/)). Real-world stacks (for example Broker_Everything) combine AceDB/AceConfig, LDB, LibDBIcon, LibQTip, and LSM ([Broker_Everything.toc](https://github.com/HizurosWoWAddOns/Broker_Everything/blob/4.28.6-beta/Broker_Everything.toc)).

| Dimension | Pure Blizzard | Ace3 |
| --- | --- | --- |
| Dependencies | None | Embedded libs / OptionalDeps |
| Profiles / defaults | Hand-rolled | AceDB mature |
| Options UI | Settings API / custom frames | AceConfig + AceGUI consistency |
| Interop | Direct | Shares LibStub upgrades with ecosystem |
| Learning curve | Blizzard APIs only | Ace + Blizzard |
| Size / control | Minimal | Larger embed surface |

Ace3 is optional: understand Blizzard basics before leaning on Ace ([Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies)). Pure Blizzard baseline: TOC + Lua/XML, `CreateFrame`, `RegisterEvent`, `## SavedVariables`, slash `SLASH_*` / `SlashCmdList`, modern Settings / Menu / ScrollBox ([Foundry README](https://github.com/Royaleint/Foundry); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)).

Historical peers (Rock, Dongle, RDX) are not Forever foundations—RDX is discontinued ([WoWInterface RDX](https://www.wowinterface.com/downloads/info11127-RDX.html)). Emerging Ace-like toolkits include Cairn ([ChronicTinkerer/Cairn](https://github.com/ChronicTinkerer/Cairn)), Foundry ([Royaleint/Foundry](https://github.com/Royaleint/Foundry)), and wowlua (typed toolchain with Forever/`camelot` support) ([wowlua.dev](https://wowlua.dev/)). For a public Forever addon, **Ace3 + soft embeds** maximizes player familiarity and packager support; pure Blizzard fits tiny single-purpose tools or when you refuse AceGUI weight.

## Forever and Classic caveats for Ace authors

Install Forever addons under `World of Warcraft\_forever_\Interface\AddOns` (macOS `/Applications/World of Warcraft/_forever_/Interface/AddOns`). Folder name must match the TOC basename one level deep—nested zip folders will not load ([foreverbase install](https://foreverbase.org/en/addons/install/); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)). New addon folders usually need a full client restart; `/reload` updates files after the client already discovered the addon ([foreverbase](https://foreverbase.org/en/addons/install/); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)).

Forever Interface example: **`16001`**. Flavor TOC suffixes: `AddOnName_Forever.toc` / `AddOnName_Camelot.toc` (game types `forever` / `camelot`). Client searches game-type suffix, then family (`_Mainline.toc`), then bare `AddOnName.toc`. Multiple Interface numbers are allowed in one TOC, for example `## Interface: 120105, 16001, 50504, 11509` ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format)). Verify live values with `select(4, GetBuildInfo())`. Forever detection helpers from patch notes include Interface range `> 16000 and < 20000` and `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)). Shipping only `_Mainline.toc` without `16001` can still load but shows out-of-date. Restrict load to Forever with `## AllowLoadGameType: forever` plus `## ExcludeLoadGameType: standard, classic` when unrecognized game types would otherwise satisfy AllowLoad on older clients ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)).

Ace3 ships Classic and Forever-oriented packaging on CurseForge ([Ace3 CurseForge files](https://www.curseforge.com/wow/addons/ace3/files/all)). Changelog highlights cross-client work: AceGUI checkbox/slider fixes, AceComm/ChatThrottleLib under chat lockdown, Settings category ID mandate, Classic color-picker alpha, Classic template fixes ([Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)). **AceAddon / AceEvent / AceDB Lua APIs are stable across eras; AceGUI widgets and AceConfigDialog↔Settings bridging are where Classic/Forever drift appears.** There is no official Ace3 “Forever API differences” page—track TOC flavors, changelog, and packaging. Private or frozen old patches may lack Settings APIs; pin an Ace revision that matches that client’s API age.

SavedVariables: initialize AceDB only after SV load (`OnInitialize`). Forever beta had an SV load bug fixed during 1.60.1 builds ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)). Prefer account-wide `## SavedVariables: MyAddonDB` with AceDB profiles over many PerCharacter files unless isolation is required ([Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)).

## Recommended Forever Ace3 starter tree

Soft-embed Ace via `.pkgmeta` externals; modular AceAddon with DB namespaces; unique config appNames; multi-Interface / Forever TOC; profile callbacks; optional LoD options only if UI is heavy ([Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started); [BigWigs packager wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions); [module namespace thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)).

```text
ForeverAddon/
├── ForeverAddon.toc                 # ## Interface: 16001 (and optional multi-client list)
├── ForeverAddon_Forever.toc         # optional Forever-specific file list
├── embeds.xml                       # LibStub → CallbackHandler → selected Ace*
├── .pkgmeta                         # externals → Libs/... (only libs you use)
├── .gitignore                       # /Libs  (soft-embed)
├── Core.lua                         # NewAddon + DB + options registry + profile callbacks
├── Options.lua                      # AceConfig table builders
├── Locales/
│   ├── enUS.lua                     # NewLocale(..., true) — load before Core consumers
│   └── deDE.lua
├── Modules/
│   ├── Combat.lua                   # NewModule("Combat", "AceEvent-3.0")
│   ├── Display.lua
│   └── Broker.lua                   # optional LDB + LibDBIcon module
└── Libs/                            # packager-filled / local Ace3 copies (gitignored)
    ├── LibStub/
    ├── CallbackHandler-1.0/
    ├── AceAddon-3.0/
    ├── AceEvent-3.0/
    ├── AceDB-3.0/
    ├── AceConsole-3.0/
    ├── AceGUI-3.0/
    ├── AceConfig-3.0/
    ├── AceConfigDialog-3.0/
    └── AceDBOptions-3.0/
```

Example Forever-first TOC:

```toc
## Interface: 16001
## Title: ForeverAddon
## Notes: Ace3 starter for WoW Forever
## Author: You
## Version: 1.0.0
## SavedVariables: ForeverAddonDB
## OptionalDeps: Ace3
## AllowLoadGameType: forever
## ExcludeLoadGameType: standard, classic

embeds.xml
Locales\enUS.lua
Core.lua
Options.lua
Modules\Combat.lua
Modules\Display.lua
```

`embeds.xml` skeleton:

```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/"
    xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
    xsi:schemaLocation="http://www.blizzard.com/wow/ui/ ..\FrameXML\UI.xsd">
  <Script file="Libs\LibStub\LibStub.lua"/>
  <Include file="Libs\CallbackHandler-1.0\CallbackHandler-1.0.xml"/>
  <Include file="Libs\AceAddon-3.0\AceAddon-3.0.xml"/>
  <Include file="Libs\AceEvent-3.0\AceEvent-3.0.xml"/>
  <Include file="Libs\AceDB-3.0\AceDB-3.0.xml"/>
  <Include file="Libs\AceConsole-3.0\AceConsole-3.0.xml"/>
  <Include file="Libs\AceGUI-3.0\AceGUI-3.0.xml"/>
  <Include file="Libs\AceConfig-3.0\AceConfig-3.0.xml"/>
  <Include file="Libs\AceDBOptions-3.0\AceDBOptions-3.0.xml"/>
</Ui>
```

Core assembly (APIs from [AceAddon](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0), [AceDB](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0), [AceConfigDialog](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0), [module thread](https://www.wowinterface.com/forums/archive/index.php/t-38515.html/t-49232.html)):

```lua
-- Core.lua
local Addon = LibStub("AceAddon-3.0"):NewAddon("ForeverAddon",
  "AceConsole-3.0", "AceEvent-3.0")
Addon:SetDefaultModuleLibraries("AceEvent-3.0")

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

  local options = self:GetOptions()  -- compose module GetOptions / plugins
  -- AceDBOptions table is shared — assign, do not mutate fields on it
  options.args.profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)

  LibStub("AceConfig-3.0"):RegisterOptionsTable("ForeverAddon", options, {"foreveraddon"})
  self.optionsFrame, self.optionsCategory =
    LibStub("AceConfigDialog-3.0"):AddToBlizOptions("ForeverAddon", "ForeverAddon")
end

function Addon:RefreshConfig()
  -- re-bind db.profile upvalues; re-layout UI; sync module enable state
  for name, mod in self:IterateModules() do
    local want = self.db.profile.modules[name]
    if want and not mod:IsEnabled() then
      mod:Enable()
    elseif not want and mod:IsEnabled() then
      mod:Disable()
    end
  end
end

function Addon:OnEnable()
  self:RefreshConfig()
end
```

Module file (listed after `Core.lua` in the TOC):

```lua
-- Modules/Combat.lua
local Combat = ForeverAddon:NewModule("Combat", "AceEvent-3.0")

function Combat:OnInitialize()
  self.db = ForeverAddon.db:RegisterNamespace("Combat", {
    profile = { enabled = true, threshold = 3 },
  })
end

function Combat:OnEnable()
  self:RegisterEvent("PLAYER_REGEN_DISABLED")
end

function Combat:PLAYER_REGEN_DISABLED()
  ForeverAddon:Print("Entered combat")
end
```

Longevity checklist: (1) soft-embed, (2) pin or regularly bump externals, (3) Forever Interface `16001` and/or `_Forever.toc`, (4) Settings category ID handling, (5) module namespaces, (6) unique config appNames, (7) no chat spam on load.

## Conclusion

Forever Ace addons succeed when packaging discipline matches API choice: soft-embed only the Ace libraries you need, initialize AceDB after SavedVariables, keep AceConfig appNames unique, and treat Settings category IDs as part of your options surface. AceAddon modules plus AceDB namespaces scale better than a single megascript, while LibSharedMedia, LDB, and LibQTip cover media and broker UX without inventing new embed conventions. Pure Blizzard remains the right call for tiny tools; for anything with profiles and a settings panel on `_forever_`, Ace3’s LibStub ecosystem is still the path that other Forever players’ addons already upgrade in place.

## Primary sources

- [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started)
- [AceAddon-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-addon-3-0) · [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0) · [AceDB Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- [AceConfig options tables](https://www.wowace.com/projects/ace3/pages/ace-config-3-0-options-tables) · [AceConfigDialog-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-config-dialog-3-0) · [AceDBOptions-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-dboptions-3-0)
- [AceHook-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-hook-3-0) · [LibStub](https://www.wowace.com/projects/libstub) · [CallbackHandler-1.0](https://www.wowace.com/projects/callbackhandler)
- [WoWUIDev/Ace3](https://github.com/WoWUIDev/Ace3) · [Ace3 changelog](https://github.com/WoWUIDev/Ace3/blob/master/changelog.txt)
- [Ace3 for Dummies](https://warcraft.wiki.gg/wiki/Ace3_for_Dummies) · [WelcomeHome tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)
- [TOC format](https://warcraft.wiki.gg/wiki/TOC_format) · [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes) · [foreverbase install](https://foreverbase.org/en/addons/install/)
- [BigWigs packager](https://github.com/BigWigsMods/packager) · [Packager + GHA wiki](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions)
- [LibDataBroker](https://github.com/tekkub/libdatabroker-1-1/) · [LibQTip](https://www.wowace.com/projects/libqtip-1-0/) · [LibSharedMedia](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)
- [WeakAuras .pkgmeta](https://github.com/WeakAuras/WeakAuras2/blob/main/.pkgmeta)
