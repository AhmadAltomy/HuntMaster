# Drive Forever addons with events

On **WoW Forever** (Mainline UI, Interface **16001**), gameplay and lifecycle work is **event-driven**: create a Frame, `RegisterEvent` / `RegisterUnitEvent`, and handle `OnEvent`. Prefer events and `C_Timer` over perpetual `OnUpdate`. Login order is fixed—**SavedVariables are ready at `ADDON_LOADED`**, not at file load. Forever shares Midnight/Mainline APIs, including addon-disarmament / secret-value constraints; treat combat-log access as version-sensitive. ([AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process); [Handling events](https://warcraft.wiki.gg/wiki/Handling_events); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes))

## RegisterEvent vs RegisterUnitEvent

| API | Behavior | When to use |
|-----|----------|-------------|
| `Frame:RegisterEvent(event)` | Receives the event for **all** units / global firings | Login, combat regen, roster, target changed, CLEU (where available) |
| `Frame:RegisterUnitEvent(event, unit1, …)` | Up to **four** units; only those fire the handler | Health/power/aura updates for known tokens |
| No units to `RegisterUnitEvent` | Same as `RegisterEvent` | — |

Re-registering the same event **overwrites** the prior registration. Calling `RegisterEvent` after `RegisterUnitEvent` (or the reverse) also overwrites. Unregister with `UnregisterEvent` / `UnregisterAllEvents` when finished. ([RegisterUnitEvent](https://warcraft.wiki.gg/wiki/API:Frame_RegisterUnitEvent); [Handling events](https://warcraft.wiki.gg/wiki/Handling_events))

### Core handler pattern

```lua
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self, event, ...)
  -- handle
end)
```

([Handling events](https://warcraft.wiki.gg/wiki/Handling_events))

### Dispatch-table pattern (many events)

```lua
local f = CreateFrame("Frame")

function f:OnEvent(event, ...)
  self[event](self, ...)
end

function f:ADDON_LOADED(addOnName)
  if addOnName ~= "MyAddOn" then return end
  self:UnregisterEvent("ADDON_LOADED")
  -- init SavedVariables
end

function f:PLAYER_ENTERING_WORLD(isInitialLogin, isReloadingUi)
  -- instance / zoning work
end

f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", f.OnEvent)
```

([Handling events](https://warcraft.wiki.gg/wiki/Handling_events); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes))

**Always gate `ADDON_LOADED` on your addon name**—the event fires once per addon that finishes loading.

## Login and load-order events

Within an addon: TOC files run top-to-bottom; XML Include/Script expand inline; SavedVariables load (default after files); then `ADDON_LOADED`. Blizzard native UI addons load first; then custom addons alphabetically unless TOC Dependencies/OptionalDeps alter order. ([AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

| Event | When | Use for |
|-------|------|---------|
| `ADDON_LOADED` (`addOnName`) | Each addon finished files + SavedVariables | Init SVs; match name; then UnregisterEvent |
| `PLAYER_LOGIN` | Login/reload, before first PEW; world info available | One-time init, frame placement |
| `PLAYER_ENTERING_WORLD` (`isInitialLogin`, `isReloadingUi`) | Every load screen (login, reload, instance) | Recurring / instance-dependent init |
| `PLAYER_REGEN_DISABLED` | Entering combat lockdown | Finish secure-frame edits ASAP |
| `PLAYER_REGEN_ENABLED` | Leaving combat lockdown | Apply deferred secure Show/Hide/attrs |
| `SPELLS_CHANGED` | Spellbook populated/changed | Non-secure spell UI updates |
| `PLAYER_LOGOUT` | Last chance before SVs write | Persist last-minute SV changes |
| `VARIABLES_LOADED` | CVars/keybinds; may fire after PEW | Override layout-cache positioning only—not primary SV init |

Typical sequence: **`ADDON_LOADED` → `PLAYER_LOGIN` → `PLAYER_ENTERING_WORLD`** → optional `PLAYER_REGEN_DISABLED` if already in combat. ([AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process))

## Unit and gameplay events

| Event | When | Notes |
|-------|------|-------|
| `UNIT_HEALTH` / `UNIT_MAXHEALTH` | Unit health/max changes | Prefer `RegisterUnitEvent`; arg1 = unit |
| `UNIT_POWER_UPDATE` / `UNIT_POWER_FREQUENT` / `UNIT_MAXPOWER` | Power changes | Frequent variant is client-dependent |
| `GROUP_ROSTER_UPDATE` | Party/raid form/disband/join/leave | No payload; replaced `PARTY_MEMBERS_CHANGED` / `RAID_ROSTER_UPDATE` in 5.0.4 ([GROUP_ROSTER_UPDATE](https://warcraft.wiki.gg/wiki/GROUP_ROSTER_UPDATE)) |
| `PLAYER_TARGET_CHANGED` | Target changed | Refresh target frames |
| `PLAYER_ENTERING_WORLD` | Zoning | Re-acquire unit tokens, reset state |
| `COMBAT_LOG_EVENT_UNFILTERED` | Unfiltered combat log | See CLEU section below |

Full catalog: [Events listing](https://warcraft.wiki.gg/wiki/Events).

For raid-scale health bars: either multiple `RegisterUnitEvent` batches (≤4 units each) or `RegisterEvent("UNIT_HEALTH")` plus a manual unit filter in the handler. ([RegisterUnitEvent](https://warcraft.wiki.gg/wiki/API:Frame_RegisterUnitEvent))

## COMBAT_LOG_EVENT_UNFILTERED (CLEU)

Since 8.0, CLEU payload is **not** on the event args—read it with `CombatLogGetCurrentEventInfo()`. Filter by GUID/subevent inside the handler. ([CombatLogGetCurrentEventInfo](https://warcraft.wiki.gg/wiki/API_CombatLogGetCurrentEventInfo); [COMBAT_LOG_EVENT](https://warcraft.wiki.gg/wiki/COMBAT_LOG_EVENT))

### Recipe — CLEU (Classic / pre-12.0 Retail)

```lua
f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
f:SetScript("OnEvent", function()
  local _, subevent, _, sourceGUID = CombatLogGetCurrentEventInfo()
  -- filter by GUID / subevent; never assume payload on the event itself (8.0+)
end)
```

([CombatLogGetCurrentEventInfo](https://warcraft.wiki.gg/wiki/API_CombatLogGetCurrentEventInfo))

### Midnight / Retail 12.0 and Forever caveats

| Client context | CLEU for addons |
|----------------|-----------------|
| Classic / older Retail | Available; use `CombatLogGetCurrentEventInfo()` |
| **Retail 12.0 Midnight** | **Not accessible to addons** ([Patch 12.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes)) |
| **Forever (Mainline)** | Shares Midnight-era disarmament / secrets; confirm CLEU at runtime—do not assume Classic-era CLEU habits |

Feature-detect for Forever + multi-flavor: if registering CLEU errors or `CombatLogGetCurrentEventInfo` is deprecated/secret, fall back to `UNIT_*` events. Forever ships a built-in damage meter, reducing CLEU demand for meter-style addons. ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [stillsixty](https://www.stillsixty.com/addons))

## Slash commands (`SLASH_*`)

Pick a unique uppercase key, assign `SLASH_KEY1` / `SLASH_KEY2` globals to `/command` strings, and set `SlashCmdList["KEY"]` to a function `(msg, editBox)`. The key must match exactly. Default UI commands often take precedence; addon-vs-addon conflicts are non-deterministic—last writer of a conflicting `SlashCmdList` key wins. ([Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command); [Wowpedia](https://wowpedia.fandom.com/wiki/Creating_a_slash_command))

### Recipe

```lua
SLASH_MYADDON1 = "/myaddon"
SLASH_MYADDON2 = "/ma"
SlashCmdList["MYADDON"] = function(msg, editBox)
  msg = msg and msg:match("^%s*(.-)%s*$") or ""
  if msg == "show" then
    MyAddonFrame:Show()
  elseif msg == "hide" then
    MyAddonFrame:Hide()
  else
    print("Usage: /myaddon show|hide")
  end
end
```

([Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command))

Localize the `SLASH_*` **string values**; keep the `SlashCmdList` key stable. Prefer distinctive commands (`/myaddon`) over short ones that collide with emotes (`/hi`, `/hello`). FrameXML also exposes `RegisterNewSlashCommand()` for Blizzard-style registration. ([Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes))

## OnUpdate throttling and C_Timer

`OnUpdate` fires every drawn frame (can be hundreds of FPS) and is blocked when the frame or its parent is hidden. Prefer **events** and **`C_Timer.After` / `C_Timer.NewTicker`** (or Animations). If you need per-frame work (animation, high-frequency bars), throttle with elapsed accumulation, or enable OnUpdate only while dirty then clear the script. ([OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate))

| Approach | Best for | Cost |
|----------|----------|------|
| Event + handler | Health, combat, login | Lowest steady-state |
| `C_Timer.After` / `NewTicker` | Infrequent / periodic work | Generally cheaper than perpetual OnUpdate |
| Throttled OnUpdate | ~0.05s+ cadence while visible | OK when short intervals make ticker churn costly |
| Dirty one-shot OnUpdate | Layout flush after bursty events | Near-zero when idle |

`C_Timer.After` is generally more efficient than Animation or OnUpdate for infrequent callbacks; for very short periods (~every couple frames / 0.05s), OnUpdate can be cheaper than constantly creating ticker callbacks. ([C_Timer.After (Wowpedia)](https://wowpedia.fandom.com/wiki/API_C_Timer.After); [Blizzard forums: Optimizing CPU usage](https://us.forums.blizzard.com/en/wow/t/optimizing-cpu-usage/1366572))

### Recipes

```lua
-- 1) Prefer timer
C_Timer.NewTicker(1, function()
  frame:Update()
end)

-- 2) Throttled OnUpdate
local t = 0
f:SetScript("OnUpdate", function(_, elapsed)
  t = t + elapsed
  if t >= 0.2 then
    t = 0
    DoWork()
  end
end)

-- 3) Dirty / one-shot OnUpdate (LayoutFrame pattern)
function f:MarkDirty()
  if self.dirty then return end
  self.dirty = true
  self:SetScript("OnUpdate", self.Flush)
end

function f:Flush()
  self.dirty = false
  self:SetScript("OnUpdate", nil)
  self:Layout()
end
```

([OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate); [WoWAddonDevGuide](https://github.com/tjlo3/WoWAddonDevGuide-fork/blob/master/05_Patterns_And_Best_Practices.md); [AddOn Studio: Using OnUpdate correctly](https://addonstudio.org/wiki/WoW:Using_OnUpdate_correctly))

For bursty events (e.g. bag updates), debounce: reset a short timer/OnUpdate on each event and run once after a quiet period. Pair combat-sensitive secure updates with `PLAYER_REGEN_*` rather than polling `InCombatLockdown` every frame. ([Blizzard forums: Optimizing CPU usage](https://us.forums.blizzard.com/en/wow/t/optimizing-cpu-usage/1366572))

## Performance do / don’t

| Do | Don’t |
|----|-------|
| Prefer events over polling | Leave `OnUpdate` registered forever “just in case” |
| `RegisterUnitEvent` for unit data | Handle every `UNIT_HEALTH` for all units when you only need `"player"` |
| Gate `ADDON_LOADED` on your name, then Unregister | Re-init SVs on every other addon’s load |
| Hide unused frames (or `SetScript("OnUpdate", nil)`) when windows close | Keep hidden trees with active OnUpdate (parent hide already stops children—verify your root) |
| Debounce bursty event storms | Rebuild full UI on every bag/roster tick |
| Defer secure Show/Hide/attrs to `PLAYER_REGEN_ENABLED` | Poll lockdown every frame |
| Feature-detect CLEU / secret APIs on Forever/Midnight | Assume Classic CLEU recipes work unchanged on Mainline 12.x / Forever |

Profiling is environment-specific (`/console scriptProfile`, `C_AddOnProfiler` on some clients). Continuous OnUpdate at 60–144 FPS adds up across addons—keep the default path event-driven. ([OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate); [Blizzard forums: Optimizing CPU usage](https://us.forums.blizzard.com/en/wow/t/optimizing-cpu-usage/1366572))
