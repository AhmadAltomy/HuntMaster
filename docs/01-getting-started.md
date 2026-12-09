# Getting started with WoW Forever addons

**World of Warcraft: Forever** is an official Blizzard product on Battle.net. It uses the **Mainline UI family** (same architectural line as Midnight/Retail), internal codename **Camelot**, product folder **`_forever_`**, and TOC Interface **`16001`**. It is not a private server. Classic Era addons do not transfer; Midnight/Mainline-style addons are the correct starting point ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [stillsixty addons guide](https://www.stillsixty.com/addons); [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)).

This guide walks you from an empty folder to a working HelloWorld on Forever.

## What Forever is (for addon authors)

| Fact | Value |
| --- | --- |
| Product | Official Blizzard **WoW Forever** |
| Install folder | `_forever_` |
| Game types | `forever` / `camelot` |
| UI family | **Mainline** (with `standard`, `forever`, `camelot`, …) |
| Interface (TOC) | **`16001`** (Forever 1.60.1 era) |
| Project ID | `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (**18**) |
| Preferred flavor TOC | `AddonName_Forever.toc` (Camelot alias also exists) |

Sources: [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [foreverbase: How to install addons](https://foreverbase.org/en/addons/install/).

Forever shares the vast majority of Midnight **12.1.5**-era APIs and the same “addon disarmament” / secret-value posture. Prefer Blizzard systems (quest map objectives, Cooldown Manager, damage meter, Edit Mode) over Classic-era CLEU-heavy designs where those systems already cover the job ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [stillsixty](https://www.stillsixty.com/addons)).

> Unofficial hosts sometimes brand themselves “Forever.” Those are a different client and API target. This series documents **Battle.net Forever** only.

## Install paths

Each Battle.net WoW product has its **own** `Interface\AddOns` tree. Forever addons go under `_forever_`, not `_retail_` or `_classic_era_` ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [foreverbase](https://foreverbase.org/en/addons/install/)).

### Windows

Common defaults:

```text
C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns
```

or

```text
C:\World of Warcraft\_forever_\Interface\AddOns
```

([foreverbase](https://foreverbase.org/en/addons/install/); [stillsixty](https://www.stillsixty.com/addons); [Arcane Intellect](https://arcaneintellect.com/how-to-find-your-world-of-warcraft-wow-addon-folder-classic-retail/))

### macOS

```text
/Applications/World of Warcraft/_forever_/Interface/AddOns
```

([wowforeveraddons.com Mac install](https://wowforeveraddons.com/install/mac); [Arcane Intellect](https://arcaneintellect.com/how-to-find-your-world-of-warcraft-wow-addon-folder-classic-retail/))

### Reliable locator (any custom path)

1. Open **Battle.net**.
2. Select **World of Warcraft: Forever**.
3. Click the **gear** next to Play → **Show in Explorer** / **Show in Finder**.
4. Open `Interface\AddOns` (create `Interface` and `AddOns` if they are missing).

([foreverbase](https://foreverbase.org/en/addons/install/); [stillsixty](https://www.stillsixty.com/addons))

Beta clients used `_classic_beta_`. Live Forever uses **`_forever_`** — do not mix folders ([stillsixty](https://www.stillsixty.com/addons)).

### Sibling products (for contrast)

| Product | Folder |
| --- | --- |
| Forever | `_forever_` |
| Retail / Midnight | `_retail_` |
| Classic Era | `_classic_era_` |
| Cataclysm / Wrath Classic (era-dependent) | often `_classic_` |

Private Wrath **3.3.5a** clients usually use a flat `Interface\AddOns` under the private client root — not `_forever_`.

## Enable addons

1. At the **character select** screen, open **AddOns** (lower left on many layouts).
2. Tick your addon. Use the character dropdown if you want per-character enablement.
3. If the addon shows **out of date**, either fix `## Interface:` to match the client, or temporarily check **Load out of date AddOns** (experiments only — it does not fix API mismatches).
4. In-game on Forever you can also open **Esc → AddOns**.

([foreverbase](https://foreverbase.org/en/addons/install/); [WoWInterface FAQ: Installing AddOns](https://wowinterface.com/forums/faq.php?faq=install); [stillsixty](https://www.stillsixty.com/addons))

## Minimal HelloWorld (Forever)

You need **two files** in a folder whose name matches the TOC basename ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)).

### 1. Create the folder

```text
…\World of Warcraft\_forever_\Interface\AddOns\HelloWorld\
```

### 2. Create `HelloWorld.toc`

```toc
## Interface: 16001
## Title: Hello World
## Notes: Minimal Forever addon
## Author: YourName
## Version: 1.0.0

HelloWorld.lua
```

You may instead use `HelloWorld_Forever.toc` with the same body; the client prefers the game-type suffix when present ([TOC format — Naming](https://warcraft.wiki.gg/wiki/TOC_format)).

### 3. Create `HelloWorld.lua`

```lua
print("Hello Forever!", select(4, GetBuildInfo()), WOW_PROJECT_ID)
```

On a healthy Forever client you should see Interface **`16001`** and project ID **`18`** (`WOW_PROJECT_CAMELOT`) ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)).

### 4. Restart, enable, enter world

- **Brand-new addon folders** usually need a **full client restart** before they appear in the AddOns list. `/reload` alone does not discover new folders ([foreverbase](https://foreverbase.org/en/addons/install/); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)).
- Enable **HelloWorld** at character select.
- Log in and look for the print in the default chat frame.

### Optional: SavedVariables + Addon Compartment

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

Read SavedVariables only after `ADDON_LOADED` for your addon name ([Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)). Compartment directives are Mainline/Forever-oriented ([TOC format — Addon compartment](https://warcraft.wiki.gg/wiki/TOC_format)).

## Reload UI and the edit loop

| Change | What to do |
| --- | --- |
| Edit existing `.lua` / `.xml` / TOC contents | `/reload` in chat |
| Add a **new** addon folder | Full client **restart** |
| Fix Interface / enable flags | Character select → AddOns, then enter world |

Useful while developing ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)):

```text
/console scriptErrors 1
/run print((select(4, GetBuildInfo())))
/dump
/fstack
/etrace
```

Confirm Interface offline via `WTF/Config.wtf` CVar `lastAddonVersion` after the client has run post-patch ([AddOn Studio: Getting the current interface number](https://addonstudio.org/wiki/WoW:Getting_the_current_interface_number)).

## Common first errors

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Addon missing from list | Nested zip (`AddOns\HelloWorld-v1\HelloWorld\…`) | Path must be `AddOns\HelloWorld\HelloWorld.toc` ([foreverbase](https://foreverbase.org/en/addons/install/)) |
| Addon missing after copy | New folder, only `/reload` | Full restart |
| Folder wrong product | Installed under `_retail_` or `_classic_era_` | Move to `_forever_\Interface\AddOns` |
| Folder/TOC name mismatch | `MyAddon\` but `HelloWorld.toc` | Names must match ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format)) |
| Marked out of date | Wrong `## Interface:` (e.g. Classic `11509`) | Use **`16001`** or a comma list that includes it |
| No chat print / silent Lua error | Errors suppressed | `/console scriptErrors 1` |
| SavedVariables always `nil` at top level | Read too early | Wait for `ADDON_LOADED` |
| Classic addon “works” but APIs fail | Classic Era port | Start from Mainline/Midnight patterns |

Spelling and case of `Interface` / `AddOns` matter on case-sensitive volumes ([stillsixty](https://www.stillsixty.com/addons); [WoWInterface FAQ](https://wowinterface.com/forums/faq.php?faq=install)).

## Verify you are on Forever

```lua
/run local v,b,_,toc=GetBuildInfo() print(v,b,toc,WOW_PROJECT_ID)
```

Expect TOC around **`16001`** and `WOW_PROJECT_ID` **`18`**. Forever Interface values also sit in the **16xxx** band (`version > 16000 and version < 20000` is a common range check) ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)).

## Next documents

- **[02 — TOC and addon structure](02-toc-and-addon-structure.md)** — folder layout, every important TOC directive, Interface table, multi-TOC (`_Forever` / Camelot), Dependencies, load order, Forever caveats.
- Later in this series (planned): Lua/API landscape, frames & events, Ace3 & libraries, packaging & localization.

## Primary references

- [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)
- [foreverbase: How to install addons](https://foreverbase.org/en/addons/install/)
- [stillsixty addons guide](https://www.stillsixty.com/addons)
- [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)
