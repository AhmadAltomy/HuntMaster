# Localize UI Without Breaking Logic

**Separate every user-facing string from logic; look strings up through a locale table; identify game entities by ID, never by localized name.** Forever clients share the same localization APIs as other modern clients (`GetLocale()`, AceLocale-3.0, TOC `Title-xxXX` / `Notes-xxXX`). Hard-coded spell, item, NPC, quest, or zone **names** break the moment a player runs `deDE`, `zhCN`, or any non-`enUS` client—even if your addon folder lives correctly under `_forever_`. ([Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon); [AceLocale-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-locale-3-0))

## Forever-first layout

```
MyAddon/
  MyAddon.toc                 ## Interface: 16001 (and multi-flavor as needed)
  Locales/
    enUS.lua                  -- default / fallback
    deDE.lua
    frFR.lua
    …
  Core.lua                    -- consumes L after locales load
  Config.lua
```

### TOC load order (critical)

1. Locale files (or AceLocale locale modules)
2. Then Core / Config / feature modules that call `L["…"]`

Locale files loaded **after** consumers → nils or English-only forever. ([WelcomeHome Ace3 tutorial](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon))

Optional modern TOC inline: `Localization\[TextLocale].lua` loads by client text locale. ([BigWigs packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md) citing [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

### Common locale codes

`enUS`, `deDE`, `frFR`, `esES`, `esMX`, `ruRU`, `koKR`, `zhCN`, `zhTW`, `ptBR`, `itIT` — confirm against the live client when shipping niche locales. ([Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon))

## DIY locale table workflow

1. Create a shared table with metatable `__index` returning the key (English fallback).
2. Each locale file mutates the table only when `GetLocale() == "frFR"` (etc.).
3. Save `.lua` as **UTF-8** (or use byte escapes). ([Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon))
4. Localize TOC metadata for the addon list: `## Title-frFR:`, `## Notes-deDE:`, …. ([Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon))

```lua
-- Locales/enUS.lua (loaded first)
MyAddonL = setmetatable({}, { __index = function(t, k) return k end })

-- Locales/deDE.lua
if GetLocale() ~= "deDE" then return end
local L = MyAddonL
L["Open settings"] = "Einstellungen öffnen"
```

## AceLocale-3.0 patterns (preferred)

| Step | Call | Notes |
| --- | --- | --- |
| Register default | `NewLocale(app, "enUS", true)` | `L["Key"] = true` means key == value |
| Register other | `NewLocale(app, "deDE")` | `if not L then return end` when locale inactive |
| Consume | `GetLocale(app)` | Errors if nothing registered unless `silent` |
| enGB | Mapped → `enUS` | Do not ship a separate enGB unless intentional |

([AceLocale-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-locale-3-0); [AceLocale source mirror](https://repos.curseforge.com/wow/askmrrobot/file/318c93e0cd6b/Libs/AceLocale-3.0/AceLocale-3.0.lua); [WelcomeHome Ace3](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon))

```lua
-- Locales/enUS.lua
local L = LibStub("AceLocale-3.0"):NewLocale("MyAddon", "enUS", true)
if not L then return end
L["Open settings"] = true

-- Locales/deDE.lua
local L = LibStub("AceLocale-3.0"):NewLocale("MyAddon", "deDE")
if not L then return end
L["Open settings"] = "Einstellungen öffnen"

-- Core.lua (after locales in TOC)
local L = LibStub("AceLocale-3.0"):GetLocale("MyAddon")
print(L["Open settings"])
```

### CurseForge localization pipeline

BigWigs packager can substitute `@localization(...)@` keywords from CurseForge localization (requires CurseForge API token). Use when community translators own the string table. ([Packager README](https://raw.githubusercontent.com/BigWigsMods/packager/master/README.md); [Localization Substitution wiki](https://github.com/BigWigsMods/packager/wiki/Localization-Substitution))

## What to localize vs what never to touch

| Localize | Do **not** localize |
| --- | --- |
| UI labels, option names, tooltips | API / FrameXML global names |
| Print / chat messages, slash **help** text | XML element names |
| TOC `Title-*` / `Notes-*` | Slash command **identifiers** that must stay stable (`/myaddon`) |
| Dialog copy | Logic keyed by spell/item/**NPC name strings** |

### Correctness across locales

- Prefer **IDs**: `GetSpellInfo(id)`, item IDs, GUIDs, quest IDs — not display names. ([Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon))
- Alphabetically ordered API returns (spellbook, zone lists) **change order per locale** — never hardcode indices. ([Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon))
- Reuse Blizzard `GlobalStrings` where they fit; combat/system message patterns may use `%2$s`-style argument order — derive carefully. ([Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon))

## Localization authoring checklist

- [ ] All user-facing strings go through `L[…]` (or equivalent); zero hardcoded UI English in feature files
- [ ] Locale files listed in TOC **before** consumers
- [ ] Default locale registered (`enUS` + AceLocale `true`, or DIY metatable fallback)
- [ ] Missing keys fall back to English key/value — never `nil`
- [ ] UTF-8 encoding on all locale files
- [ ] Game logic uses IDs, not localized names
- [ ] Slash **usage** strings localized; slash **command tokens** stable
- [ ] Non-`enUS` smoke test on Forever (or at least AceLocale fallback shows English, not errors)
- [ ] Optional: CurseForge `@localization@` + packager token for community translations

### Sources

- [Warcraft Wiki – Localizing an addon](https://warcraft.wiki.gg/wiki/Localizing_an_addon)
- [AceLocale-3.0 API](https://www.wowace.com/projects/ace3/pages/api/ace-locale-3-0)
- [WelcomeHome: Your first Ace3 Addon](https://warcraft.wiki.gg/wiki/WelcomeHome:_Your_first_Ace3_Addon)
- [BigWigs packager – Localization Substitution](https://github.com/BigWigsMods/packager/wiki/Localization-Substitution)
- [Warcraft Wiki – TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
