# Look up Forever APIs on the Mainline path

**WoW Forever uses Mainline APIs**—the same `C_*` namespaces, Unit helpers, and FrameXML patterns as Retail/Midnight, with Forever TOC **`Interface: 16001`**. Do not start from Classic Era globals or Wrath private-server docs. This reference curates essential APIs for utility/health/UI addons, shows how `C_*` differs from legacy multi-return globals, and maps breakage patterns plus where to look up signatures.

## Forever is Mainline, not Classic

| Client | Family | Typical Interface | Addon folder | Authoring stance |
| --- | --- | --- | --- | --- |
| **Forever** | Mainline (`forever` / `camelot`) | **16001** | `_forever_` | Prefer Retail/`C_*` patterns |
| Midnight / Retail (`standard`) | Mainline | e.g. `120105` | `_retail_` | Same API family as Forever |
| Classic Era | Classic | e.g. `11509` | `_classic_era_` | Often lags or shims; separate product |
| Wrath Classic | Classic | e.g. `30405` | `_classic_` | Subset/shim matrix |

([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [stillsixty](https://www.stillsixty.com/addons))

Forever ships on Mainline UI architecture and shares the vast majority of 12.1.x-era APIs ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)). Runtime flavor check:

```lua
local isForever = WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)
local toc = select(4, GetBuildInfo()) -- Forever band ~16001
```

## How to look up APIs

**Authoritative signatures** live in Blizzard’s `Blizzard_APIDocumentation` / generated docs. **Human explanations** live primarily on warcraft.wiki.gg.

| Source | Use for |
| --- | --- |
| In-game **`/api`** | Live signatures: `/api system list`, `/api <System> list`, `/api <System> search <term>`; clickable dumps ([APILink](https://warcraft.wiki.gg/wiki/APILink)) |
| [warcraft.wiki.gg — World of Warcraft API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API) | Semantics, examples, history, Classic comparison |
| [townlong-yak FrameXML live](https://www.townlong-yak.com/framexml/live/) | Real Blizzard Lua/XML usage |
| [townlong-yak BAD](https://www.townlong-yak.com/framexml/live/Blizzard_APIDocumentation) | Browser mirror of API documentation |
| [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source) | GitHub FrameXML mirror (check `forever` branch when needed) |
| [Global functions](https://warcraft.wiki.gg/wiki/Global_functions) | Alphabetical globals index |
| [API/Classic](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API/Classic) | Classic vs Mainline presence |
| WowProgramming (`wowprogramming.com/docs/api/...`) | Legacy conceptual articles only |

**Lookup order:** (1) `/api` or townlong BAD for signature → (2) warcraft.wiki.gg for meaning/examples → (3) FrameXML for real usage → (4) WowProgramming only for old conceptual notes ([World of Warcraft API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API)).

After edits: `/reload`, enable errors (`scriptErrors` or BugSack), then `/dump`, `/etrace`, `/fstack` ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)). See [03-lua-for-wow-addons.md](03-lua-for-wow-addons.md) for the full debug toolkit.

## Core UI and event pattern

Almost every utility addon starts here ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)):

```lua
local addonName, ns = ...

local f = CreateFrame("Frame", nil, UIParent)
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:RegisterUnitEvent("UNIT_HEALTH", "player", "target")
f:SetScript("OnEvent", function(self, event, ...)
  -- handle
end)
```

| API | Role |
| --- | --- |
| `CreateFrame` | Widgets and anonymous event hubs |
| `RegisterEvent` / `RegisterUnitEvent` | Event subscription |
| `SetScript` / `HookScript` | Script handlers |
| `GetTime` | Monotonic time for throttles |
| `Mixin` / `CreateFromMixins` | Object composition |
| `hooksecurefunc` | Post-hook without owning the secure path |
| `InCombatLockdown` | Gate secure attribute / frame changes |

([better-addons: Lua API](https://www.better-addons.com/lua-api/); [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting))

## Unit and player APIs

High-frequency reads for health, power, and identity ([World of Warcraft API — Unit](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API)):

| API | Role |
| --- | --- |
| `UnitExists(unit)` | Guard before other Unit* calls |
| `UnitName(unit)` | Name (+ realm return on cross-realm) |
| `UnitGUID(unit)` | Stable GUID |
| `UnitClass(unit)` | Localized class + `FileName` token |
| `UnitHealth` / `UnitHealthMax` | Health |
| `UnitPower` / `UnitPowerMax` | Power (mana/energy/…) |
| `UnitIsUnit(a, b)` | Same unit token identity |
| `UnitIsDeadOrGhost` / `UnitIsConnected` | State checks |

Common events: `UNIT_HEALTH`, `UNIT_POWER_UPDATE`, `UNIT_AURA`, `PLAYER_TARGET_CHANGED`, `PLAYER_ENTERING_WORLD`, `ADDON_LOADED`, `PLAYER_LOGIN`.

```lua
local function RefreshTarget()
  if not UnitExists("target") then
    ns.bar:Hide()
    return
  end
  local h, m = UnitHealth("target"), UnitHealthMax("target")
  ns.bar:SetMinMaxValues(0, m)
  ns.bar:SetValue(h)
  ns.bar:Show()
end
```

## Item APIs (`C_Item`, `C_Container`)

Item data is often **async**—check cache, request load, then react to item events ([better-addons C_Item](https://www.better-addons.com/lua-api/)):

| API | Role |
| --- | --- |
| `C_Item.GetItemInfo` | Item metadata (may be nil until cached) |
| `C_Item.IsItemDataCachedByID` | Cache probe |
| `C_Item.RequestLoadItemDataByID` | Kick async load |
| `C_Container.GetContainerNumSlots` | Bag size |
| `C_Container.GetContainerItemInfo` | Slot info table |
| `C_Container.GetContainerItemID` | Item ID in slot |

```lua
local itemID = 19019
if not C_Item.IsItemDataCachedByID(itemID) then
  C_Item.RequestLoadItemDataByID(itemID)
  return
end
local info = { C_Item.GetItemInfo(itemID) } -- prefer wiki for current return shape / table APIs
```

Prefer `C_Item` / `C_Container` on Forever. Classic may still expose legacy `GetItemInfo` / bag globals as shims—feature-detect if you ever multi-flavor ship ([paradosi/wow-addon-dev](https://github.com/paradosi/wow-addon-dev); [C_Everywhere](https://github.com/Jaliborc/C_Everywhere)).

## Spell and aura APIs (`C_Spell`, `C_UnitAuras`)

Retail/Forever moved spell and aura APIs into namespaces with **table returns**. `UnitAura` / `UnitBuff` / `UnitDebuff` were removed on Mainline in 11.0.2 ([API_UnitAura](https://warcraft.wiki.gg/wiki/API_UnitAura); [Patch 11.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_11.0.0/API_changes)).

| API | Role |
| --- | --- |
| `C_UnitAuras.GetAuraDataByIndex` | Buff/debuff by index → aura data table |
| `C_UnitAuras.GetPlayerAuraBySpellID` | Player aura by spell ID |
| `C_Spell.GetSpellInfo` | Spell metadata table |
| `C_Spell.GetSpellName` / `GetSpellTexture` | Dedicated getters |
| `C_Spell.GetSpellCooldown` | Cooldown info |
| `C_SpellBook.*` | Spell book (11.0+; enums replace old `bookType` strings) |

```lua
-- Forever / Mainline aura scan
local i = 1
while true do
  local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
  if not aura then break end
  -- aura.name, aura.spellId, aura.icon, aura.applications, ...
  i = i + 1
end
```

```lua
-- Spell info is a table on modern clients — do not unpack like GetSpellInfo
local info = C_Spell.GetSpellInfo(spellID)
if info then
  local name, icon = info.name, info.iconID
end
```

## Chat and addon messaging

| API | Role |
| --- | --- |
| `print(...)` | Debug / simple output to default chat |
| `DEFAULT_CHAT_FRAME:AddMessage` | Colored / styled chat lines |
| `C_ChatInfo.RegisterAddonMessagePrefix` | Register prefix before send/receive |
| `C_ChatInfo.SendAddonMessage` | Cross-client addon comms |

([better-addons C_ChatInfo](https://www.better-addons.com/lua-api/); [Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions))

Listen for `CHAT_MSG_ADDON` after registering a prefix. Keep payloads small; respect throttling and channel rules on the wiki page for `SendAddonMessage`.

## Timers (`C_Timer`)

Prefer timers over perpetual `OnUpdate` ([better-addons C_Timer](https://www.better-addons.com/lua-api/)):

| API | Role |
| --- | --- |
| `C_Timer.After(seconds, callback)` | One-shot delay |
| `C_Timer.NewTimer(seconds, callback)` | Cancellable one-shot |
| `C_Timer.NewTicker(seconds, callback[, iterations])` | Periodic; `:Cancel()` |

```lua
local t = C_Timer.NewTicker(0.2, function()
  if InCombatLockdown() then return end
  ns:SoftRefresh()
end)
-- t:Cancel()
```

## Map, addons, options, combat log

| API | Role |
| --- | --- |
| `C_Map.GetBestMapForUnit` | Current UiMapID (replaces old stateful map APIs) |
| `C_Map.GetMapInfo` / `GetPlayerMapPosition` | Map metadata / position |
| `C_AddOns.GetAddOnMetadata` | Read TOC fields |
| `C_AddOns.IsAddOnLoaded` / `LoadAddOn` | LoD control |
| `Settings.RegisterAddOnCategory` / `OpenToCategory` | Modern options UI (replaces InterfaceOptions helpers) |
| `CombatLogGetCurrentEventInfo` | CLEU payload (8.0+); Forever may further restrict secret-heavy designs |

([better-addons: Lua API](https://www.better-addons.com/lua-api/); [Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes))

## How `C_*` namespaces work

Modern Mainline organizes hundreds of systems as **`C_<System>.Function`** instead of flat globals ([better-addons: Lua API](https://www.better-addons.com/lua-api/); [APILink](https://warcraft.wiki.gg/wiki/APILink)). Browse with `/api system list`.

| Legacy style | Modern Mainline / Forever |
| --- | --- |
| Multi-return globals (`local name, _, icon = GetSpellInfo(...)`) | Table or dedicated getters (`C_Spell.GetSpellInfo` → `info.name`) |
| `UnitAura` / `UnitBuff` / `UnitDebuff` | `C_UnitAuras.*` |
| Flat item/bag helpers | `C_Item` / `C_Container` |
| `InterfaceOptionsFrame_OpenToCategory` | `Settings.OpenToCategory` |

Compatibility patterns (mainly for Classic multi-flavor; Forever should prefer `C_*` first):

```lua
local GetItemStats = GetItemStats or C_Item.GetItemStats

if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
  -- Mainline / Forever path
else
  -- Classic shim path only if you deliberately support Classic
end
```

([EU forums item stats](https://eu.forums.blizzard.com/en/wow/t/getitemstats-deprecated-and-citemgetitemstats-not-working-in-classic/544190); [paradosi/wow-addon-dev](https://github.com/paradosi/wow-addon-dev))

## Breakage patterns: Forever/Retail vs Classic

Breakage clusters around **API moves into `C_*`**, **multi-return → tables**, **map/CLEU/sound reworks**, **options UI**, and **secure/combat rules**. Classic is “modern secure API with subset/shims,” not Vanilla unrestricted Lua ([Porting addons to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic)).

| Theme | What broke | Forever / Mainline fix |
| --- | --- | --- |
| Auras | Query-by-name gone 8.0; `UnitAura` removed 11.0.2 | `C_UnitAuras.GetAuraDataByIndex` et al. ([API_UnitAura](https://warcraft.wiki.gg/wiki/API_UnitAura)) |
| Spells | Globals → namespaces in 11.0 | `C_Spell` / `C_SpellBook` + enums ([Patch 11.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_11.0.0/API_changes)) |
| Maps | WorldMapAreaIDs / `SetMapToCurrentZone` | UiMapIDs + `C_Map.GetBestMapForUnit("player")` |
| Combat log | Arg globals | `CombatLogGetCurrentEventInfo()` (8.0.1+) |
| Sounds | Path strings | SoundKit / FileDataIDs (`PlaySound`, `PlaySoundFile`) |
| Textures | Color via `SetTexture` | `SetColorTexture` |
| Frame scripts | `this` / `argN` | `self, event, ...` |
| Options | InterfaceOptions frame | `Settings.*` (10.0+) |

**Forever-specific author notes** (beyond the shared Mainline matrix):

- TOC **16001**; `_Forever.toc` / `_Mainline.toc` flavor files ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format))
- Same Midnights-era **secrets / disarmament** posture—prefer built-in systems (Cooldown Manager, damage meter, Edit Mode) over CLEU-heavy meters when possible ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [Tautellini docs](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md))
- Content DBs and Classic static tables are incomplete for Forever—**cache item/quest data at runtime**
- Multi-client indexes (e.g. [paradosi/wow-addon-dev](https://github.com/paradosi/wow-addon-dev)) may mark APIs `native` / `deprecated_shim` / `absent` across live / classic / forever—verify with `/api` on the Forever client

Expansion updates: search `Patch X.Y.0/API changes` on warcraft.wiki.gg first. Cross-flavor rule: never assume a Retail `C_*` exists on Classic Era; never assume a Classic global still exists on Forever.

## Curated essentials (quick table)

| API | Role | Docs |
| --- | --- | --- |
| `CreateFrame` / `RegisterEvent` / `SetScript` | UI + event hub | [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes) |
| `UnitHealth` / `UnitHealthMax` / `UnitPower` / `UnitExists` / `UnitGUID` / `UnitName` / `UnitClass` | Health/power/identity | [WoW API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API) |
| `C_UnitAuras.GetAuraDataByIndex` / `GetPlayerAuraBySpellID` | Buffs/debuffs | [GetAuraDataByIndex](https://warcraft.wiki.gg/wiki/API_C_UnitAuras.GetAuraDataByIndex) |
| `C_Spell.GetSpellInfo` / `GetSpellName` / `GetSpellTexture` / `GetSpellCooldown` | Spell metadata/CD | [Patch 11.0 API changes](https://warcraft.wiki.gg/wiki/Patch_11.0.0/API_changes) |
| `C_Item.GetItemInfo` / `IsItemDataCachedByID` / `RequestLoadItemDataByID` | Item data (async) | [better-addons C_Item](https://www.better-addons.com/lua-api/) |
| `C_Container.GetContainerNumSlots` / `GetContainerItemInfo` / `GetContainerItemID` | Bags | [better-addons C_Container](https://www.better-addons.com/lua-api/) |
| `C_Timer.After` / `NewTimer` / `NewTicker` | Delays without OnUpdate | [better-addons C_Timer](https://www.better-addons.com/lua-api/) |
| `C_Map.GetBestMapForUnit` / `GetMapInfo` / `GetPlayerMapPosition` | Zone/position | [better-addons C_Map](https://www.better-addons.com/lua-api/) |
| `C_ChatInfo.RegisterAddonMessagePrefix` / `SendAddonMessage` | Addon comms | [better-addons C_ChatInfo](https://www.better-addons.com/lua-api/) |
| `C_AddOns.GetAddOnMetadata` / `IsAddOnLoaded` / `LoadAddOn` | TOC/meta/LOD | [better-addons C_AddOns](https://www.better-addons.com/lua-api/) |
| `print` / `DEFAULT_CHAT_FRAME:AddMessage` | Debug/UI text | [Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions) |
| `hooksecurefunc` / `InCombatLockdown` | Safe hooks / combat gate | [Secure Execution](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting) |
| `CombatLogGetCurrentEventInfo` | CLEU payload | [Porting to Classic](https://warcraft.wiki.gg/wiki/Porting_addons_to_Classic) |
| `Settings.RegisterAddOnCategory` / `OpenToCategory` | Options UI | [Create addon guide](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes) |

## FrameXML when docs are thin

Most Forever addons stay Lua-only. Reach for FrameXML when you need templates (`UIPanelButtonTemplate`, `BackdropTemplate`, SecureTemplates), secure attribute examples, or undocumented call order ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes); [townlong-yak FrameXML](https://www.townlong-yak.com/framexml/live/)). Grep the function name on townlong-yak or wow-ui-source; configure secure attributes only out of combat (`InCombatLockdown()`).

Language, sandbox, and debug workflow: [03-lua-for-wow-addons.md](03-lua-for-wow-addons.md).
