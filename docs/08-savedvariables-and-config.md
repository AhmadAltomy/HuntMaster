# Persist Settings Without Losing Data

**SavedVariables are loaded after your addon’s Lua/XML run and immediately before `ADDON_LOADED`; they are written after logout/`/reload`.** On WoW Forever (`_forever_`, Interface **`16001`** as of the wiki table), declare globals in the TOC, merge defaults only after SVs exist, and treat slash commands as a thin shortcut over a real settings UI. Forever’s early SavedVariables load bugs were fixed in 1.60.1 builds—still follow the standard lifecycle so upgrades and crashes do not wipe user config. ([Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

## Declare persistence in the TOC

| Directive | Scope | Disk path (under `WTF\Account\<ACCOUNT>\`) |
| --- | --- | --- |
| `## SavedVariables: MyAddonDB` | Account-wide | `SavedVariables\MyAddon.lua` |
| `## SavedVariablesPerCharacter: MyAddonCharDB` | Per character | `<Realm>\<Char>\SavedVariables\MyAddon.lua` |

- Names must be **globals** (not `local`). ([Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))
- Prefer **one account SV** for options/profiles; use PerCharacter only for large data that must never ride a shared profile. ([AceDB tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial); [WoWInterface AceDB archive](https://wowinterface.com/forums/archive/index.php/index.php/t-43181.html))
- Forever install tree: `World of Warcraft\_forever_\Interface\AddOns\…` — SV files still live under that client’s `WTF` tree, not `_retail_` or `_classic_era_`. ([foreverbase install guide](https://foreverbase.org/en/addons/install/))

```toc
## Interface: 16001
## Title: MyAddon
## SavedVariables: MyAddonDB
## SavedVariablesPerCharacter: MyAddonCharDB
MyAddon.lua
```

## Lifecycle workflow

```
TOC files execute → SavedVariables load → ADDON_LOADED → … → PLAYER_LOGOUT → client writes SVs
```

1. **File load:** Your code runs; listed SV globals are **not** ready yet (unless `## LoadSavedVariablesFirst: 1`). ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process))
2. **SV load:** Client executes the SV file for this addon.
3. **`ADDON_LOADED`:** Earliest safe read/merge. Gate on `arg1 == "MyAddon"`, then deregister. ([AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process))
4. **Play:** Keep live config in the global table continuously.
5. **`PLAYER_LOGOUT` / `ADDONS_UNLOADING`:** Last chance to mutate before disk write (logout, quit, disconnect, `/reload`). Hard crashes skip this path. ([PLAYER_LOGOUT](https://warcraft.wiki.gg/wiki/PLAYER_LOGOUT); [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process))

### Forever-first init pattern

```lua
local ADDON_NAME = ...
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
  if event == "ADDON_LOADED" and name == ADDON_NAME then
    self:UnregisterEvent("ADDON_LOADED")
    MyAddonDB = MyAddonDB or {}
    -- merge defaults / AceDB:New here — never at file top level
  end
end)
```

Do **not** assign defaults into `_G` at file scope expecting them to survive; the SV load overwrites that table. ([Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions))

## Merge defaults safely

**Never** replace an existing SV with a full defaults copy (`MyAddonDB = CopyTable(defaults)`).

| Strategy | When to use |
| --- | --- |
| Nil-init first run | Tiny flat keys (`if MyAddonDB.count == nil then …`) |
| Deep-merge only `nil` paths | Hand-rolled tables across versions |
| **AceDB-3.0** | Any real options + profiles (preferred) |

### AceDB workflow

1. TOC: `## SavedVariables: MyAddonDB`
2. In `OnInitialize` / `ADDON_LOADED`: `LibStub("AceDB-3.0"):New("MyAddonDB", defaults[, defaultProfile])`
3. Create AceDB **after** SVs load — otherwise the real SV table overrides what you registered. ([AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial); [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0))

**Smart defaults:** AceDB applies defaults in memory; unchanged defaults stay **`nil` on disk** and still read as the default. ([WoWInterface – AceDB lost defaults](https://www.wowinterface.com/forums/showthread.php?t=55744); [AceDB tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial))

**Namespaces in one SV:** `char`, `realm`, `class`, `race`, `faction`, `factionrealm`, `locale`, `global`, `profile`. ([AceDB source/API](https://github.com/WoWUIDev/Ace3/blob/master/AceDB-3.0/AceDB-3.0.lua))

**Default profile arg:** omit → character-specific profile; `true` → shared `"Default"`; string → that profile name. ([AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0))

**Magic keys:** `['*']` defaults for undefined siblings; `['**']` also fills missing fields inside explicitly defined sibling tables. ([AceDB tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial))

### Profile refresh checklist

- [ ] Register `OnProfileChanged` / `OnProfileCopied` / `OnProfileReset` and re-apply frames/hooks
- [ ] Expose profiles via AceDBOptions rather than custom slash inventiveness
- [ ] Run `OnDatabaseShutdown` only for last-minute cleanup before SV write
- [ ] Ship a `dbVersion` + one-shot migration when renaming/removing keys

## Slash commands and config UX

**Hierarchy:** Settings panel (discoverable) → slash shortcut → optional LibDataBroker launcher.

### Native slash registration

```lua
SLASH_MYADDON1 = "/myaddon"
SLASH_MYADDON2 = "/ma"
SlashCmdList.MYADDON = function(msg, editBox)
  -- parse msg; empty/unknown → localized usage
end
```

- Unique `SlashCmdList` key; last writer wins on collisions. Default UI commands often win. ([Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command))
- AceConsole: `RegisterChatCommand("mycmd", "Method")` (no leading `/`); `GetArgs` handles quotes/item links. ([AceConsole-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-console-3-0))
- AceConfig can auto-generate slash from an options table via `RegisterOptionsTable`. ([Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started))
- Keep a dedicated `Config.lua` for the Blizzard Settings / AceConfigDialog panel; keep slash thin (`/myaddon` opens config or toggles). ([better-addons starter template](https://www.better-addons.com/starter-template/))

### Config UX checklist

- [ ] Empty/unknown slash args print localized help
- [ ] Panel open/save round-trips to the same SV keys
- [ ] Profile switch refreshes UI without `/reload`
- [ ] Combat lockdown: defer restricted actions; do not error spam

## Serialization and crash pitfalls

| Pitfall | Fix |
| --- | --- |
| Read SV before `ADDON_LOADED` | Init only in that event / `OnInitialize` |
| Defaults at file top level | Overwritten when SV loads |
| Store functions/userdata/coroutines | Only strings, booleans, numbers, tables persist |
| Circular table refs | May not survive reload |
| Two SV names → same table | Become **separate copies** after reload |
| Locals you want saved | Re-export to `_G` before logout |
| Crash / Alt-F4 | Normal save path may not run — persist critical state on change or periodically |
| Schema rename without migration | Nil storms on upgrade |

Sources: [Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process); anecdotal `PLAYER_LOGOUT` vs `PLAYER_LEAVING_WORLD` notes on [Event talk:PLAYER_LOGOUT](https://warcraft.wiki.gg/wiki/Event_talk:PLAYER_LOGOUT).

## Pre-ship SV / config QA

- [ ] Fresh install: delete Forever SV files under `_forever_` WTF → defaults apply, no nil errors
- [ ] Existing SV: old keys still work; migration runs once
- [ ] `/reload` and logout/login preserve settings
- [ ] AceDB profile create / copy / reset / switch refreshes UI
- [ ] Slash help + config panel open/save
- [ ] Claimed Forever Interface (`16001` or live `GetBuildInfo()`) matches TOC

### Sources

- [Warcraft Wiki – Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- [Warcraft Wiki – AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process)
- [Warcraft Wiki – PLAYER_LOGOUT](https://warcraft.wiki.gg/wiki/PLAYER_LOGOUT)
- [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- [AceDB-3.0 Tutorial](https://www.wowace.com/projects/ace3/pages/ace-db-3-0-tutorial)
- [AceDB-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-db-3-0)
- [Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command)
- [AceConsole-3.0](https://www.wowace.com/projects/ace3/pages/api/ace-console-3-0)
