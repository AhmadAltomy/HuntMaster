# Write Forever addons in sandboxed Lua 5.1

**WoW Forever** embeds a modified **Lua 5.1** with Blizzard extensions and a hard sandbox. Target **Mainline APIs** (`Interface: 16001`, `_forever_` folder)—not Classic Era habits or stock PUC-Rio Lua 5.2+/5.4. This guide covers the language surface, sandbox limits, namespacing, file layout, performance, and the day-to-day debug loop.

## Lua version and available libraries

Forever runs the same family of Lua as Retail/Midnight: **modified Lua 5.1** with taint tracking, upgraded from 5.0 in Burning Crusade ([Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions); [Lua Workshop 2008 PDF](https://www.lua.org/wshop08/lua-whitehead.pdf)). Treat the dialect as **5.1 + bitlib + Blizzard extras**, not vanilla Lua.

| Available | Role |
| --- | --- |
| Base (`pairs`, `ipairs`, `pcall`, `loadstring`, `setfenv`/`getfenv`, …) | Core language |
| `math` | Math + WoW helpers (`math.clamp`, `math.lerp`, `math.round`, `math.saturate`, `fastrandom`) |
| `string` | Strings + WoW helpers (`strjoin`, `strsplit`, `strtrim`, UTF-8 helpers) |
| `table` | Tables + WoW helpers (`wipe`, `tContains`, `table.create`, `table.freeze`) |
| `coroutine` | Coroutines |
| `bit` | 32-bit ops (`band`, `bor`, `bxor`, `bnot`, `lshift`, `rshift`, `arshift`, `mod`) since Patch 1.9 |

([Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions); [better-addons: Lua API](https://www.better-addons.com/lua-api/))

**Trig gotcha:** `math.sin` / `math.cos` take **radians**. Global aliases `sin` / `cos` / `tan` / `acos` are **degree** wrappers. Pick one style deliberately ([Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)).

**Deprecated:** prefer `#t` over `table.getn` / `getn`; prefer `wipe(t)` when clearing reusable tables ([Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)).

```lua
-- Prefer wipe + reuse over allocating a new table every tick
wipe(cache)
for i = 1, n do
  cache[i] = values[i]
end
```

`print(...)` is FrameXML-backed and prints to the default chat frame by default ([Warcraft Wiki: Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions)).

## Sandbox limits and forbidden APIs

Addons cannot touch the OS or filesystem. Load order is the TOC, not Lua packages ([better-addons: Lua API](https://www.better-addons.com/lua-api/); [Lua Workshop PDF](https://www.lua.org/wshop08/lua-whitehead.pdf)).

| Forbidden / absent | Use instead |
| --- | --- |
| `os`, `io`, `debug` libraries | Never available |
| `dofile`, `require`, `package` | List files in the `.toc` |
| Arbitrary file I/O | `## SavedVariables` / `## SavedVariablesPerCharacter` |
| Precompiled Lua bytecode | Source `.lua` only (historical client rule) |

`loadstring` exists but produces **tainted** code that cannot call protected APIs ([better-addons: Lua API](https://www.better-addons.com/lua-api/); [WoWInterface sandbox archive](https://www.wowinterface.com/forums/archive/index.php/t-41313.html)). `setfenv` / `getfenv` on functions are taint risks—avoid unless you know the secure model ([better-addons: Lua API](https://www.better-addons.com/lua-api/)).

### Taint and protected execution

Since ~Patch 2.0, addon code and data start **tainted**. Reading tainted values taints execution; protected functions fail under tainted execution until `/reload` or relog ([Warcraft Wiki: Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)).

Restriction categories (see [restricted APIs](https://warcraft.wiki.gg/wiki/Category:API_functions/restricted)):

| Category | Typical failure | Meaning |
| --- | --- | --- |
| **protected** | `ADDON_ACTION_FORBIDDEN` | Cast/target/move-class actions |
| **hwevent** | `ADDON_ACTION_BLOCKED` | Needs a hardware input event |
| **nocombat** | Blocked in combat | Configure out of combat |
| **secureframe** | Combat lockdown on secure widgets | Use SecureTemplates / attributes |
| **restrictedframe** | e.g. nameplate measurement limits | Read wiki per API |
| **noscript** | Blocked from `/run` / some WA paths | Not for chat macros |

**Practical rule:** utility, health, and display addons that only **read** unit/item/spell data and draw frames rarely need SecureTemplates. Action bars, click-casting, and combat targeting do. Prefer `hooksecurefunc` and `frame:HookScript` to post-hook without spreading taint into Blizzard’s protected path ([Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)).

Configure secure-frame attributes only when `not InCombatLockdown()`. Classic flavors use the modern secure model—there is no Vanilla-era unrestricted automation ([Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)).

SavedVariables are the only durable storage; they are buffered until logout, disconnect, quit, or `/reload` ([Lua Workshop PDF](https://www.lua.org/wshop08/lua-whitehead.pdf); [Saving variables](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)).

## Namespacing: `local addonName, ns = ...`

Every Lua file listed in your TOC receives varargs: the addon name and a **private table shared only across that addon’s files**—invisible to other addons ([Using the AddOn namespace](https://warcraft.wiki.gg/wiki/Using_the_AddOn_namespace); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)).

```lua
-- Core.lua
local addonName, ns = ...
ns.version = "1.0.0"

function ns:Print(msg)
  print("|cff33ff99" .. addonName .. "|r:", msg)
end
```

```lua
-- Events.lua (later in TOC)
local addonName, ns = ...

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  ns:Print("loaded " .. ns.version)
end)
```

| Pattern | When to use |
| --- | --- |
| `local addonName, ns = ...` then `ns.foo = ...` | Default for multi-file addons |
| One unique global (`MyAddon = {}`) | Only if other addons must find you by `_G` |
| Ace3 `LibStub("AceAddon-3.0"):NewAddon("MyAddon")` | Cross-file + cross-addon modules ([WoWInterface Ace3 thread](https://www.wowinterface.com/forums/showthread.php?t=56009)) |

**Globals are shared across all addons**—colliding names silently overwrite ([better-addons: Getting Started](https://www.better-addons.com/getting-started/)). Keep intentional globals few:

- SavedVariables declared in the TOC (`## SavedVariables: HelloWorldDB`)—safe to read only after `ADDON_LOADED` for your addon ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes))
- Slash commands: `SLASH_NAME1` + `SlashCmdList.NAME`
- Named frames (`CreateFrame(..., "MyAddonFrame", ...)`) also pollute `_G`—pass `nil` for the name unless XML or another addon must look the frame up

## File organization

Forever addons live under `_forever_/Interface/AddOns/<AddonName>/` with a matching `<AddonName>.toc` (or flavor TOC such as `_Forever.toc` / `_Mainline.toc`). Use **`## Interface: 16001`** for Forever ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [foreverbase install](https://foreverbase.org/en/addons/install/)).

Typical layout:

```text
MyAddon/
  MyAddon.toc          # or MyAddon_Forever.toc
  Core.lua             # namespace, constants, helpers
  Events.lua           # CreateFrame + RegisterEvent
  UI.lua               # frames, widgets
  Options.lua          # Settings / slash commands
  Libs/                # optional embedded libraries
```

TOC load order is top to bottom. Put shared helpers before consumers:

```toc
## Interface: 16001
## Title: My Addon
## Notes: Forever-first utility addon
## Author: You
## Version: 1.0.0
## SavedVariables: MyAddonDB
## AllowLoadGameType: forever
Core.lua
Events.lua
UI.lua
Options.lua
```

Most modern addons can be **Lua-only** (`CreateFrame` + scripts). FrameXML remains the reference for Blizzard templates, secure handlers, and undocumented behavior ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes); [townlong-yak FrameXML](https://www.townlong-yak.com/framexml/live/)).

Event hub pattern:

```lua
local addonName, ns = ...

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

f:SetScript("OnEvent", function(self, event, ...)
  if self[event] then
    self[event](self, ...)
  end
end)

function f:ADDON_LOADED(name)
  if name ~= addonName then return end
  MyAddonDB = MyAddonDB or {}
  ns.db = MyAddonDB
end

function f:PLAYER_LOGIN()
  ns:Print("ready")
end
```

## Locals vs globals

| Prefer | Avoid |
| --- | --- |
| `local` for every helper, upvalue, and frame | Dumping functions into `_G` |
| Shared state on `ns` | Undeclared globals (`foo = 1` without `local`) |
| One SavedVariables global (`MyAddonDB`) | Many unprefixed globals |
| `nil`-named frames when possible | Unique frame names for every widget |

Locals are faster to resolve than globals and cannot collide with other addons. At file top, cache hot APIs you call often:

```lua
local UnitHealth, UnitHealthMax = UnitHealth, UnitHealthMax
local GetTime = GetTime
```

## Performance basics

1. **Reuse tables** with `wipe` instead of allocating every frame or event.
2. **Avoid `OnUpdate` polling** when an event or `C_Timer` delay works—tick handlers run every frame.
3. **Cache locals** for hot paths (see above).
4. **Throttle chat/CLEU spam**—unfiltered combat-log listeners are expensive; Forever also shares Midnight-era secret/disarmament constraints, so prefer Blizzard systems over CLEU-heavy designs when possible ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)).
5. **Profile when needed:** `debugprofilestart` / `debugprofilestop` and `debugstack` ([better-addons: Lua API](https://www.better-addons.com/lua-api/)).

```lua
-- Delay without OnUpdate
C_Timer.After(0.5, function()
  ns:Refresh()
end)

-- Periodic work with a cancellable ticker
ns.ticker = C_Timer.NewTicker(1, function()
  ns:Tick()
end)
-- later: ns.ticker:Cancel()
```

## Debugging

Day-to-day loop: edit → `/reload` → reproduce → inspect error → `/dump` values → `/etrace` if event-related → `/fstack` if layout-related ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)).

| Tool | Purpose |
| --- | --- |
| `/reload` | Reload UI after code/TOC edits (new addon **folders** usually need a full client restart) |
| `print(...)` / `DEFAULT_CHAT_FRAME:AddMessage` | Quick signals to chat |
| `/dump expression` | Pretty-print variables, tables, frames, call results ([Blizzard DebugTools](https://addonstudio.org/wiki/WoW:Blizzard_DebugTools)) |
| `/fstack` / `/framestack [showhidden]` | Frames under the mouse |
| `/etrace` / `/eventtrace` | EventTrace UI—start/stop carefully; filter noisy events ([MACRO eventtrace](https://warcraft.wiki.gg/wiki/MACRO_eventtrace)) |
| `/console scriptErrors 1` | Show Lua errors in the default UI |
| **BugGrabber** + **BugSack** | Persistent error capture; `/buggrabber` ([WowAce BugGrabber](https://www.wowace.com/projects/bug-grabber)) |
| `/api` | Browse official API docs; can prepare `/dump C_Namespace.Func()` lines |

Examples:

```text
/dump MyAddonDB
/dump UnitHealth("player"), UnitHealthMax("player")
/fstack
/etrace
```

```lua
-- Temporary breadcrumbs
print("aura count", C_UnitAuras.GetAuraDataByIndex("player", 1, "HELPFUL") and "ok" or "nil")
```

Prefer `print` for simple signals and `/dump` for nested tables. Install BugGrabber+BugSack early so errors survive the chat buffer. When docs are thin, read live FrameXML on [townlong-yak](https://www.townlong-yak.com/framexml/live/) or grep [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source).

## Forever checklist

- Author against **Mainline** APIs; Classic Era addons do not transfer cleanly ([stillsixty addons](https://www.stillsixty.com/addons); [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)).
- TOC: `## Interface: 16001` and/or `_Forever.toc`; optional `AllowLoadGameType: forever` ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format)).
- Detect Forever at runtime with `WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)` when branching ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)).
- Prefer the private `ns` table; one SavedVariables global; locals everywhere else.
- Next: curated APIs and lookup workflow in [04-api-reference.md](04-api-reference.md).
