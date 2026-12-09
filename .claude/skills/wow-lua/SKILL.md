---
name: wow-lua
description: Lua 5.1 and World of Warcraft Forever (Interface 16001, Mainline API) rules for writing addon code. Covers the sandbox, secret values, taint and combat lockdown, events, frames, saved variables, and how to verify an API against the installed client and reference sources. Use when writing or reviewing Lua for HuntMaster or any Forever addon, or when unsure whether a game API exists.
---

# Lua for WoW Forever addons

## The client

- **WoW Forever** 1.60.1, Interface **16001**, codename Camelot. It uses the **Mainline (retail) API family**, like Midnight, so Classic Era APIs and addons do not apply.
- **Addons folder:** `World of Warcraft/_forever_/Interface/AddOns/`. On macOS this is `/Applications/World of Warcraft/_forever_/Interface/AddOns`.
- **Verify the build in game:** `/dump GetBuildInfo()`. The 4th value is the interface number.

## Language: Lua 5.1 in a sandbox

- **Not available:**
  - `goto`, integer division `//`, bitwise operators (use `bit.band` and related), `table.pack`, `utf8`
  - the `io` and `os` libraries (except `date`, `time` and `difftime` as globals), `require`, `loadfile`, `dofile`
- **Use instead:**
  - `unpack` and `select("#", ...)`
  - `string.format`, `strsplit`, `strjoin`, `strtrim`, `wipe(t)`, `tinsert`, `tremove`, `Mixin`, `CopyTable`
- **Patterns are Lua patterns, not regex.** Escape magic characters with `%`. To turn a format string into a pattern, escape it, then swap `%s` and `%d` for captures, as HuntMaster does in `Gains.lua`.
- **Gotchas:**
  - `#t` is unreliable on tables with holes.
  - `gsub` returns two values: wrap it in parentheses when passing it on.
  - Floating-point rounding: use `math.ceil(x - 1e-9)` for counts.
- **Scope:** every file gets the addon name and private table: `local addonName, ns = ...`. Keep globals to the saved variables, slash command and binding names, and callbacks the TOC names.

## Forever-specific rules

- **Secret values.**
  - The client can return opaque "secret" values for unit data and chat text, mostly in combat and instances.
  - Comparing, concatenating or indexing with them errors or misbehaves.
  - Check `issecretvalue and issecretvalue(x)` before using any client string or number you did not create. Skip the value if it is secret.
- **Combat log.** Combat-log-heavy designs are discouraged. Prefer events and Blizzard systems: `PARTY_KILL`, loot window APIs, chat messages built from global strings.
- **Taint and combat lockdown.**
  - Never modify protected frames or call protected functions from addon code.
  - Check `InCombatLockdown()` before anything that could touch secure UI.
  - Queue work until `PLAYER_REGEN_ENABLED`.
  - Use `hooksecurefunc` to hook Blizzard functions, never replace them.
- **Tooltips.** Use `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, fn)` (Item, Object and others work the same way). Guard `tooltip:IsForbidden()`.
- **IDs over names.**
  - NPC IDs come from the 6th field of a `Creature-…` GUID. Object IDs come from `GameObject-…` GUIDs.
  - Item IDs come from links.
  - Names are localized and only for display.

## Events and lifecycle

1. `ADDON_LOADED` (with your addon name): saved variables are now loaded. Initialize and migrate here, not at file load.
2. `PLAYER_LOGIN` and `PLAYER_ENTERING_WORLD`: the world and units are ready. `PLAYER_ENTERING_WORLD` also fires on every loading screen.
3. **Saved variables** are written on logout or `/reload`. TOC `## SavedVariables` holds account-wide data and `## SavedVariablesPerCharacter` per-character data.
4. **One event frame**, routing by event name. Unregister events you no longer need.
5. **OnUpdate** runs every frame. Throttle it: accumulate `elapsed` and do the work about once a second.
6. **Item data** may not be cached yet. `C_Item.GetItemInfo` returns nil until `GET_ITEM_INFO_RECEIVED`. Request it with `C_Item.RequestLoadItemDataByID`.

## APIs HuntMaster already uses successfully on Forever

- `C_Item`: `GetItemInfo`, `GetItemInfoInstant` (class and subclass), `GetItemCount`, `GetItemIconByID`, `GetItemMaxStackSizeByID`, `RequestLoadItemDataByID`
- `C_Container`: `GetContainerNumSlots`, `GetContainerNumFreeSlots`, `GetContainerItemID`, `GetContainerItemLink`
- Loot: `GetNumLootItems`, `GetLootSlotType`, `GetLootSlotLink`, `GetLootSourceInfo`, `IsFishingLoot`
- Units: `UnitGUID`, `UnitName`, `UnitCreatureType`, `UnitCanAttack`, `UnitIsTapDenied`, `UnitIsDead`, `UnitIsDeadOrGhost`, `UnitDetailedThreatSituation`, `UnitAffectingCombat`, `UnitOnTaxi`, `UnitXP`, `UnitXPMax`, `UnitLevel`, `GetXPExhaustion`, `IsResting`, `IsInInstance`
- Other APIs:
  - Durability: `GetInventoryItemDurability`
  - Time: `GetServerTime`, `GetTime`
  - Location: `GetRealZoneText`, `GetNormalizedRealmName`
  - Settings panel: `Settings.RegisterCanvasLayoutCategory` with `Settings.RegisterAddOnCategory`
  - Alerts: `RaidNotice_AddMessage`, `PlaySound`, `StaticPopup_Show`
  - Auction House: `C_AuctionHouse` commodity and item search results
- Events: `ADDON_LOADED`, `PARTY_KILL`, `LOOT_READY`, `LOOT_CLOSED`, `CHAT_MSG_LOOT`, `CHAT_MSG_MONEY`, `CHAT_MSG_COMBAT_XP_GAIN`, `PLAYER_XP_UPDATE`, `GET_ITEM_INFO_RECEIVED`, `BAG_UPDATE_DELAYED`, `UPDATE_INVENTORY_DURABILITY`, `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED`, `PLAYER_TARGET_CHANGED`, `UPDATE_MOUSEOVER_UNIT`, `NAME_PLATE_UNIT_ADDED`, `PLAYER_UPDATE_RESTING`

## Verifying an API before using it

Do not guess. Check in this order:

1. **Installed addons.** Search other addons in the local `_forever_/Interface/AddOns/` folder, which are known to work on this client:

   ```sh
   grep -rn "ApiName" "/Applications/World of Warcraft/_forever_/Interface/AddOns" --include=*.lua | grep -v "/HuntMaster/"
   ```

2. **Blizzard's FrameXML for Forever:** https://github.com/Gethe/wow-ui-source/tree/forever. API documentation is in `Interface/AddOns/Blizzard_APIDocumentationGenerated/`.
3. **Other references:** https://warcraft.wiki.gg/wiki/World_of_Warcraft_API and the Forever API changes at https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes.
4. **In game:**
   - `/dump C_Item.GetItemInfoInstant(2447)`
   - `/api` (the built-in API browser)
   - `/etrace` to see events as they fire
   - `/console scriptErrors 1` to show Lua errors

If an API might be missing, guard it: `if C_Foo and C_Foo.Bar then … end`. The tests stub only what exists in the client.

## Reference docs in this repo

`docs/` has a full guide to writing Forever addons. Read the part you need:

| Topic | Doc |
| --- | --- |
| TOC directives, load order | `docs/02-toc-and-addon-structure.md` |
| Lua sandbox, namespaces, debugging | `docs/03-lua-for-wow-addons.md` |
| API lookup, `C_*` vs legacy globals | `docs/04-api-reference.md` |
| Frames, anchoring, templates, Settings panel | `docs/05-ui-frames-and-xml.md` |
| Events, login order, slash commands, OnUpdate | `docs/06-events-system.md` |
| Saved variables, defaults, migrations | `docs/08-savedvariables-and-config.md` |
| Localization | `docs/09-localization.md` |
| Packaging and distribution | `docs/10-packaging-and-distribution.md` |
| Copy-paste recipes | `docs/11-cookbook-recipes.md` |
| Forever-only caveats (secrets, paths) | `docs/12-forever-client-notes.md` |

The research behind these docs is in `reports/` and `research_notes/`.
