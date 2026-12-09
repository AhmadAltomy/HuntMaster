# WoW Addon UI: Frames, XML, Widgets, Secure Templates, and Events

## When to use XML vs Lua for UI definition?

### Takeaway
XML and Lua are complementary: XML (and virtual templates) shine for static layouts and reusable inheritance; pure Lua `CreateFrame` is preferred for dynamic, conditional, or factory-built UI. Most modern addons define frames in Lua and only use XML for virtual templates or Blizzard-style inheritance.

### Cited Findings
- WoW has two complementary UI approaches: XML predefines layout; Lua manipulates widgets at runtime. Until patch 1.10, customization required XML+Lua; `CreateFrame()` later made pure-Lua UI common, while the XML schema remains supported and updated. — [XML user interface](https://warcraft.wiki.gg/wiki/XML_user_interface)
- `CreateFrame(frameType [, name [, parent [, template [, id]]]])` creates widgets in Lua; `template` is a comma-delimited list of virtual XML templates to inherit. — [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame)
- Virtual templates (`virtual="true"`) are not instantiated until inherited via XML `inherits="..."` or `CreateFrame(..., "MyTemplate")`. Templates do not live in `_G` at runtime. — [Virtual XML template](https://warcraft.wiki.gg/wiki/Virtual_XML_template)
- XML non-virtual frames are created automatically when their file loads; `CreateFrame` creates frames on demand. Inherit Blizzard templates (e.g. `UIPanelButtonTemplate`) via XML `inherits` or CreateFrame’s 4th argument. Frame names (including virtuals) are global and must be unique. — [Blizzard forums (Fizzlemizz)](https://us.forums.blizzard.com/en/wow/t/documentation-for-addons/415658)
- Event handling is identical in XML vs Lua: register on a Frame, set `OnEvent` via XML `<Scripts>` or `SetScript`. Binding a named Lua function from XML (`function="FooHandler_OnEvent"`) avoids duplicating function bodies and saves memory. — [Handling events](https://warcraft.wiki.gg/wiki/Handling_events)
- Common FrameXML templates addons inherit: `BackdropTemplate` (background/border since 9.0 / Classic 1.14), `UIPanelButtonTemplate` (styled button + text), `SecureActionButtonTemplate` (protected actions). Multiple templates can be comma-combined: `"BackdropTemplate,SecureActionButtonTemplate"`. — [BackdropTemplate](https://warcraft.wiki.gg/wiki/BackdropTemplate); [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame); [SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate)
- Frames cannot be deleted or garbage-collected; reuse/pools are preferred over repeated CreateFrame. Creating a frame fires inherited `OnLoad` if present. — [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame)

**Practical recipe — pure Lua panel + Blizzard button template:**
```lua
local f = CreateFrame("Frame", "MyAddonFrame", UIParent, "BackdropTemplate")
f:SetSize(300, 200)
f:SetPoint("CENTER")
f:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 8, edgeSize = 8,
  insets = { left = 1, right = 1, top = 1, bottom = 1 },
})
local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
btn:SetPoint("BOTTOM", 0, 12)
btn:SetSize(100, 24)
btn:SetText("OK")
btn:SetScript("OnClick", function() f:Hide() end)
```
— Patterns from [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame); [BackdropTemplate](https://warcraft.wiki.gg/wiki/BackdropTemplate)

### Inferences
- Prefer Lua for Forever-style unit frames, dynamic raid grids, and option UIs that branch by client; keep XML mainly for reusable virtual templates shared across many instances.
- Anonymous frames (`name = nil`) avoid `_G` pollution; named frames are needed when Escape-closing via `UISpecialFrames` or when other addons must find them by name.

### Gaps
- No single official Blizzard “style guide” prescribing XML vs Lua for third-party addons; guidance is community/forum consensus plus wiki examples.
- Exact memory savings of XML `function="..."` vs Lua closures are asserted on the wiki without quantified benchmarks.

---

## How does parent/child frame hierarchy and SetPoint anchoring work?

### Takeaway
Parentage controls visibility, scale, and alpha inheritance; anchoring (`SetPoint`) controls position relative to another region (usually the parent or `UIParent`). Always `ClearAllPoints()` before re-anchoring; avoid bridging restricted anchor families (e.g. nameplates vs `UIParent`).

### Cited Findings
- `CreateFrame` parent must be a Frame object (not a string); can also be set later with `Region:SetParent()`. Parentless frames are allowed (`nil`). — [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame)
- Widget types include Frame, Button, CheckButton, EditBox, ScrollFrame, Slider, StatusBar, GameTooltip, Cooldown, and others from UI.xsd / intrinsics. FontString and Texture are created as child regions via `frame:CreateFontString()` / `frame:CreateTexture()`, not as top-level CreateFrame types in typical addon usage. — [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame); [Widget API](https://warcraft.wiki.gg/wiki/Widget_API)
- `SetPoint(point [, relativeTo [, relativePoint]] [, offsetX, offsetY])` anchors a region. Points: `TOPLEFT`, `TOPRIGHT`, `BOTTOMLEFT`, `BOTTOMRIGHT`, `TOP`, `BOTTOM`, `LEFT`, `RIGHT`, `CENTER`. If `relativeTo` is omitted, anchors to parent (or screen). Explicit `nil` for `relativeTo` anchors to screen dimensions. — [SetPoint](https://warcraft.wiki.gg/wiki/API:ScriptRegionResizing_SetPoint); [Anchors](https://warcraft.wiki.gg/wiki/Anchors)
- Equivalent SetPoint forms for a child of UIParent: `SetPoint("BOTTOMLEFT")`, `SetPoint("BOTTOMLEFT", 0, 0)`, `SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)`. — [SetPoint](https://warcraft.wiki.gg/wiki/API:ScriptRegionResizing_SetPoint)
- `ClearAllPoints()` removes all anchors before repositioning; typically required to avoid distorted layout. As of 11.2.0, ClearAllPoints immediately invalidates rects (GetWidth/GetRect may be wrong until re-anchored). — [ClearAllPoints](https://warcraft.wiki.gg/wiki/API_ScriptRegionResizing_ClearAllPoints)
- Anchor-family rules (8.2+): frames anchored to restricted regions (nameplates, chat bubbles) cannot also anchor into a different family (e.g. UIParent + screen). Mixing `SetPoint(..., UIParent)` with a second point that resolves to screen can error: “SetPoint would result in anchor family connection”. — [SetPoint](https://warcraft.wiki.gg/wiki/API:ScriptRegionResizing_SetPoint); [Object security](https://warcraft.wiki.gg/wiki/Object_security)
- Protected regions (action buttons, unit frames) restrict Show/Hide/SetPoint/SetAttribute during combat from insecure code. — [Object security](https://warcraft.wiki.gg/wiki/Object_security); [InCombatLockdown](https://warcraft.wiki.gg/wiki/API:InCombatLockdown)
- Frame strata/level (`SetFrameStrata`, `SetFrameLevel`) control draw order within the UI stack; Raise/Lower are marked `#secureframe` on the Widget API. — [Widget API](https://warcraft.wiki.gg/wiki/Widget_API)
- `OnUpdate` is blocked when a frame or its parent is hidden — parent visibility gates child script updates. — [OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate)

**Widget quick reference (common addon types):**

| Type | Role | Typical creation |
|------|------|------------------|
| Frame | Container, event sink | `CreateFrame("Frame", ...)` |
| Button | Clicks / secure actions | `CreateFrame("Button", ..., "UIPanelButtonTemplate")` |
| CheckButton | Toggle | `CreateFrame("CheckButton", ...)` |
| StatusBar | Health/power/progress | `CreateFrame("StatusBar", ...)` |
| EditBox | Text input | `CreateFrame("EditBox", ...)` |
| ScrollFrame | Scrollable content | `CreateFrame("ScrollFrame", ...)` + child |
| FontString | Text | `parent:CreateFontString()` |
| Texture | Image/color | `parent:CreateTexture()` |

— [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame)

**Scripts:** `SetScript("OnEvent"|"OnClick"|"OnUpdate"|..., func)` replaces the handler; `HookScript` runs after existing handlers without replacing them (also used to avoid tainting secure paths). — [Handling events](https://warcraft.wiki.gg/wiki/Handling_events); [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)

### Inferences
- Parent to `UIParent` for UI-scale and Alt-Z hide-with-UI behavior; parent to a custom root if you want one Show/Hide to control an entire addon tree.
- Size a frame with `SetSize`/`SetWidth`/`SetHeight`, or stretch with two opposite SetPoints (e.g. TOPLEFT + BOTTOMRIGHT to parent).
- For Escape-to-close: insert the frame’s global name into `UISpecialFrames` (community pattern; see slash-command tutorials).

### Gaps
- Parent alpha/scale inheritance details (`SetIgnoreParentAlpha`, etc.) are listed on Widget API but not fully expanded here with recipes.
- Edit Mode interactions can override addon anchors for frames Blizzard manages; permanent PlayerFrame repositioning is explicitly discouraged. — [SetPoint](https://warcraft.wiki.gg/wiki/API:ScriptRegionResizing_SetPoint)

---

## How do StatusBar health/power bars typically work?

### Takeaway
Create a StatusBar, set texture/color/size, call `SetMinMaxValues(0, UnitHealthMax(unit))` then `SetValue(UnitHealth(unit))`, and refresh on `UNIT_HEALTH` / `UNIT_MAXHEALTH` (and power equivalents), ideally via `RegisterUnitEvent` for the units you care about.

### Cited Findings
- `StatusBar:SetMinMaxValues(minValue, maxValue [, interpolation])` defines the bar range; values outside the range are clamped. Retail 12.0 added optional interpolation enum. — [StatusBar:SetMinMaxValues](https://warcraft.wiki.gg/wiki/API_StatusBar_SetMinMaxValues)
- Practical health-bar pattern: StatusBar with `SetStatusBarTexture` / `SetStatusBarColor`; update max on `UNIT_MAXHEALTH`, value on `UNIT_HEALTH` (older clients used `UNIT_HEALTH_FREQUENT`); filter `unit` payload to `"player"` (or use RegisterUnitEvent). Power uses `UNIT_POWER_FREQUENT` / `UNIT_MAXPOWER` + `UnitPower` / `UnitPowerMax`. — [Blizzard forums health/resource bar](https://us.forums.blizzard.com/en/wow/t/custom-health-resource-bar/236455); [wowlua StatusBar](https://wowlua.dev/api/widgets/StatusBar)
- Set range before value: a SetValue before the first SetMinMaxValues can be lost; Blizzard unit frames set range first (`UnitFrameHealthBar_Update` pattern). — [wowlua StatusBar](https://wowlua.dev/api/widgets/StatusBar)
- FontString child for numeric text (`FormatLargeNumber(cur) .. "/" .. FormatLargeNumber(max)`) is a common overlay. — [Blizzard forums health/resource bar](https://us.forums.blizzard.com/en/wow/t/custom-health-resource-bar/236455)

**Recipe — player health bar:**
```lua
local bar = CreateFrame("StatusBar", nil, UIParent)
bar:SetSize(200, 16)
bar:SetPoint("CENTER", 0, -120)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetStatusBarColor(0.1, 0.8, 0.2)
bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bar.text:SetPoint("CENTER")

local function Update(unit)
  local max = UnitHealthMax(unit)
  bar:SetMinMaxValues(0, max)
  local cur = UnitHealth(unit)
  bar:SetValue(cur)
  bar.text:SetText(cur .. " / " .. max)
end

bar:RegisterUnitEvent("UNIT_HEALTH", "player")
bar:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
bar:SetScript("OnEvent", function(_, _, unit) Update(unit) end)
Update("player")
```
— Adapted from [wowlua StatusBar](https://wowlua.dev/api/widgets/StatusBar); [Blizzard forums](https://us.forums.blizzard.com/en/wow/t/custom-health-resource-bar/236455); [RegisterUnitEvent](https://warcraft.wiki.gg/wiki/API:Frame_RegisterUnitEvent)

### Inferences
- For multi-unit frames, one shared event frame with RegisterUnitEvent listing up to four units, or one StatusBar per unit each registering its own unit, both work; the four-unit limit means raid frames need multiple registrations or RegisterEvent + manual filter.
- Reverse-fill / deficit bars are cosmetic math (`SetValue(max - cur)`), not a separate API.

### Gaps
- Midnight/Retail secret-value interactions with UnitHealth/StatusBar GetValue are evolving; wowlua notes secrets on camelot/Midnight-era APIs — treat GetValue after secret UnitHealth carefully on affected clients. — [wowlua StatusBar](https://wowlua.dev/api/widgets/StatusBar)
- Exact Classic vs Retail presence of `UNIT_HEALTH_FREQUENT` vs `UNIT_HEALTH` varies by client; forum posts note FREQUENT as legacy. Verify per TOC/interface version.

---

## What are secure action buttons and taint?

### Takeaway
Secure action buttons inherit `SecureActionButtonTemplate`, are configured via attributes (`type`, `spell`, `macrotext`, etc.) out of combat, and can cast/use items during combat lockdown. Addon code is inherently tainted; spreading taint into Blizzard protected paths breaks default UI. Use `HookScript` / `hooksecurefunc`, not `SetScript` on secure handlers, when observing Blizzard frames.

### Cited Findings
- SecureTemplates (FrameXML) include: SecureActionButtonTemplate, SecureUnitButtonTemplate, SecureAuraHeaderTemplate, SecureGroupHeaderTemplate / Party / Raid / Pet variants. Configured by attributes; defined in SecureTemplates.xml/.lua. — [SecureTemplates](https://warcraft.wiki.gg/wiki/SecureTemplates)
- Create SecureActionButton in Lua or XML; set attributes such as `type="spell"|"macro"|"action"|"item"|...`, plus type-specific keys (`spell`, `macrotext`, `action`, `unit`). Register clicks: `RegisterForClicks("AnyUp", "AnyDown")`. — [SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate)
- Macro example: `SetAttribute("type1","macro")`, `SetAttribute("macrotext1","/raid ...")`. Max macrotext length 255; cannot `/click` buttons that would run other macros. — [SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate)
- Modified attributes support modifiers/buttons: `shift-type2`, `*type1`, `alt-ctrl-shift-type*`. helpbutton/harmbutton remaps clicks by assist/attackability. — [SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate)
- `SecureActionButtonTemplate` makes the button (and parents) Protected. `InsecureActionButtonTemplate` (7.2+) performs protected actions only out of combat and does not protect the frame the same way; still create/set attributes out of combat. — [SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate)
- `InCombatLockdown()` is true after `PLAYER_REGEN_DISABLED` and clears before `PLAYER_REGEN_ENABLED`. During lockdown, insecure code cannot Show/Hide/SetAttribute/re-anchor protected frames (or their parents / frames they are anchored to); macro/binding edits are also blocked. User-driven moves still allowed. — [InCombatLockdown](https://warcraft.wiki.gg/wiki/API:InCombatLockdown)
- Taint: UI starts secure; reading/executing addon (third-party) code/data taints the execution path. Tainted values written become tainted. Protected functions refuse tainted execution (especially in combat). Relog/`/reload` clears taint. — [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)
- Safe observation: `hooksecurefunc` post-hooks secure globals; `frame:HookScript` runs after existing scripts without replacing secure handlers. Prefer these over SetScript on Blizzard secure frames. — [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting)

**Recipe — out-of-combat attribute configure, in-combat click works:**
```lua
local btn = CreateFrame("Button", "MySecureBtn", UIParent, "SecureActionButtonTemplate")
btn:SetSize(64, 64)
btn:SetPoint("CENTER")
btn:RegisterForClicks("AnyUp", "AnyDown")
btn:SetAttribute("type", "spell")
btn:SetAttribute("spell", "Mark of the Wild") -- or spell ID number
btn:SetAttribute("unit", "player")
btn:SetAttribute("useOnKeyDown", false)
-- NEVER call SetAttribute/Show/Hide/ClearAllPoints on this while InCombatLockdown()
```
— [SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate); [InCombatLockdown](https://warcraft.wiki.gg/wiki/API:InCombatLockdown)

### Inferences
- Defer Show/Hide/reposition of secure headers/buttons until `PLAYER_REGEN_ENABLED` if the change was requested during combat (queue a flag, apply on regen).
- Pure display frames (StatusBars that only set texture/value) need not be secure; only frames that cast, target, or drive protected headers do.

### Gaps
- Full restricted-snippet / SecureHandler* programming is a large subtopic; this note covers attribute-driven SecureActionButton only.
- Forever/Camelot-specific secure differences beyond wiki “forever” game-type tags were not separately verified against Forever docs.

---

## Which events fire when, and how do you filter unit events?

### Takeaway
Use a Frame + `RegisterEvent`/`RegisterUnitEvent` + `OnEvent`. Login order: `ADDON_LOADED` (SVs ready) → `PLAYER_LOGIN` → `PLAYER_ENTERING_WORLD` → optional `PLAYER_REGEN_DISABLED` if already in combat. Filter unit events with `RegisterUnitEvent(event, unit1, ...)` (≤4 units) or by checking the unit argument in the handler.

### Cited Findings

**Core event handler pattern** — [Handling events](https://warcraft.wiki.gg/wiki/Handling_events):
```lua
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self, event, ...)
  -- handle
end)
-- UnregisterEvent / UnregisterAllEvents when done
```

**Login / load order** — [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process):

| Event | When | Use for |
|-------|------|---------|
| `ADDON_LOADED` (addOnName) | Each addon finished files + SavedVariables | Init SVs; match `addOnName`; then UnregisterEvent |
| `PLAYER_LOGIN` | Login/reload, before first PEW; world info available | One-time init, frame placement |
| `PLAYER_ENTERING_WORLD` (isInitialLogin, isReloadingUi) | Every load screen (login, reload, instance) | Recurring/instance-dependent init |
| `PLAYER_REGEN_DISABLED` | Entering combat lockdown | Finish secure-frame edits ASAP |
| `PLAYER_REGEN_ENABLED` | Leaving combat lockdown (paired) | Apply deferred secure Show/Hide/attrs |
| `SPELLS_CHANGED` | Spellbook populated/changed | Non-secure spell UI updates |
| `PLAYER_LOGOUT` | Last chance before SVs write | Persist last-minute SV changes |
| `VARIABLES_LOADED` | CVars/keybinds; may fire after PEW | Override layout-cache positioning only; not primary SV init |

**Common gameplay events (when-to-use):**

| Event | When | Notes |
|-------|------|-------|
| `UNIT_HEALTH` / `UNIT_MAXHEALTH` | Unit health/max changes | Prefer `RegisterUnitEvent`; arg1 = unit |
| `UNIT_POWER_UPDATE` / `UNIT_POWER_FREQUENT` / `UNIT_MAXPOWER` | Power changes | Client-dependent frequent variant |
| `GROUP_ROSTER_UPDATE` | Party/raid form/disband/join/leave | No payload; replaced `PARTY_MEMBERS_CHANGED` / `RAID_ROSTER_UPDATE` in 5.0.4 — [GROUP_ROSTER_UPDATE](https://warcraft.wiki.gg/wiki/GROUP_ROSTER_UPDATE) |
| `COMBAT_LOG_EVENT_UNFILTERED` | Unfiltered combat log | Payload via `CombatLogGetCurrentEventInfo()` (8.0+); **not accessible to addons in Retail 12.0 Midnight** — [COMBAT_LOG_EVENT](https://warcraft.wiki.gg/wiki/COMBAT_LOG_EVENT); [CombatLogGetCurrentEventInfo](https://warcraft.wiki.gg/wiki/API_CombatLogGetCurrentEventInfo); [Patch 12.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes) |
| `PLAYER_TARGET_CHANGED` | Target changed | Refresh target frames |
| `PLAYER_ENTERING_WORLD` | Zoning | Re-acquire unit tokens, reset state |

**Unit filtering** — [RegisterUnitEvent](https://warcraft.wiki.gg/wiki/API:Frame_RegisterUnitEvent):
- `Frame:RegisterUnitEvent(eventName, ...units)` — up to four units; only those units fire the handler.
- Re-registering the same event overwrites; `RegisterEvent` also overwrites a prior unit registration.
- No units ⇒ same as `RegisterEvent` (all units).

**CLEU recipe (Classic / pre-12.0 Retail only):**
```lua
f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
f:SetScript("OnEvent", function()
  local _, subevent, _, sourceGUID = CombatLogGetCurrentEventInfo()
  -- filter by GUID/subevent; never assume payload on the event itself (8.0+)
end)
```
— [CombatLogGetCurrentEventInfo](https://warcraft.wiki.gg/wiki/API_CombatLogGetCurrentEventInfo)

**Dispatch table pattern** (many events) — [Handling events](https://warcraft.wiki.gg/wiki/Handling_events); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes):
```lua
function f:OnEvent(event, ...) self[event](self, ...) end
function f:ADDON_LOADED(addOnName) end
f:SetScript("OnEvent", f.OnEvent)
```

### Inferences
- Always gate `ADDON_LOADED` on your addon name — the event fires for every addon.
- For Forever targeting Classic-capable CLEU + Retail Midnight, feature-detect: if RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED") errors or CombatLogGetCurrentEventInfo is deprecated/secret, fall back to UNIT_* events.

### Gaps
- Exact Forever/Camelot CLEU availability needs client-specific confirmation; wiki marks CLEU for forever/vanilla historically but Retail 12.0 removes addon CLEU.
- Full Events API catalog is huge; only high-traffic events are tabulated here. See [Events listing](https://warcraft.wiki.gg/wiki/Events) for the rest.

---

## How do you create slash commands (SLASH_*)?

### Takeaway
Pick a unique uppercase key, assign `SLASH_KEY1` / `SLASH_KEY2` globals to `/command` strings, and set `SlashCmdList["KEY"]` to a function `(msg, editBox)`.

### Cited Findings
- Strategy: unique identifier (e.g. `MYFANCYADDON`); globals `SLASH_MYFANCYADDON1`, `SLASH_MYFANCYADDON2`, …; handler in `SlashCmdList["MYFANCYADDON"]`. Key must match exactly. — [Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command); [Wowpedia](https://wowpedia.fandom.com/wiki/Creating_a_slash_command)
- Handler receives argument string `msg` and originating `editBox`. Parse with `strsplit` / comparisons. — [Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- Default UI commands often take precedence; addon-vs-addon conflicts are non-deterministic. Last writer of a conflicting SlashCmdList key wins. — [Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command)
- Alternative FrameXML helper: `RegisterNewSlashCommand()` mentioned for Blizzard-style registration. — [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)

**Recipe:**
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
— [Creating a slash command](https://warcraft.wiki.gg/wiki/Creating_a_slash_command)

### Inferences
- Localize the `SLASH_*` string values for translations; keep the SlashCmdList key stable.
- Prefer distinctive commands (`/myaddon`) over short ones that collide with emotes (`/hi`, `/hello`).

### Gaps
- `RegisterNewSlashCommand` signature/details are only briefly referenced on the wiki tutorial; not fully documented in sources fetched for this note.

---

## How do you add Interface Options / Settings panels (new Settings API vs older InterfaceOptions)?

### Takeaway
Retail (10.0+) and many modern Classic builds use the **Settings API** (`Settings.RegisterCanvasLayoutCategory` / `RegisterVerticalLayoutCategory` + `Settings.RegisterAddOnCategory`). Legacy `InterfaceOptions_AddCategory` / `InterfaceOptionsFrame_OpenToCategory` are deprecated wrappers or removed (`nil` on some Classic 1.15.x clients). Detect `Settings` and branch.

### Cited Findings
- Settings API redone in 10.0.0; further breaking changes in 11.0.2. Two layouts: **Canvas** (full control of a frame — like old InterfaceOptions panels) and **Vertical** (auto-stacked checkbox/slider/dropdown bound to saved vars). — [Settings API](https://warcraft.wiki.gg/wiki/Settings_API); [Patch 10.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_10.0.0/API_changes)
- Canvas minimal:
```lua
local frame = CreateFrame("Frame")
local category = Settings.RegisterCanvasLayoutCategory(frame, "My AddOn")
Settings.RegisterAddOnCategory(category)
```
— [Patch 10.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_10.0.0/API_changes); [Settings API](https://warcraft.wiki.gg/wiki/Settings_API)
- Vertical layout uses `Settings.RegisterVerticalLayoutCategory`, `Settings.RegisterAddOnSetting` / `RegisterProxySetting`, then `Settings.CreateCheckbox` / `CreateSlider` / `CreateDropdown`, finally `Settings.RegisterAddOnCategory`. — [Settings API](https://warcraft.wiki.gg/wiki/Settings_API)
- Open panel: `Settings.OpenToCategory(categoryOrID)`. Deprecated `InterfaceOptionsFrame_OpenToCategory` forwards to Settings when present; set `category.ID = panel.name` when jumping by name. — [InterfaceOptionsFrame_OpenToCategory](https://warcraft.wiki.gg/wiki/InterfaceOptionsFrame_OpenToCategory)
- Deprecated shim maps `okay`/`default`/`refresh` → `OnCommit`/`OnDefault`/`OnRefresh` and calls RegisterCanvasLayoutCategory/Subcategory. — [InterfaceOptionsFrame_OpenToCategory](https://warcraft.wiki.gg/wiki/InterfaceOptionsFrame_OpenToCategory)
- Classic Era 1.15.5 reports: `InterfaceOptions_AddCategory` can be **nil** (not merely deprecated), breaking addons that still call it. Community guidance: migrate to Settings API. — [TacoTip issue #57](https://github.com/anzz1/TacoTip/issues/57); [Blizzard forums](https://us.forums.blizzard.com/en/wow/t/interfaceoptionsaddcategory-a-nil-value/1971627); [r/wowaddons](https://www.reddit.com/r/wowaddons/comments/1ld5e63/interfaceoptions_addcategory_not_working/)

**Cross-client recipe:**
```lua
local panel = CreateFrame("Frame")
panel.name = "My AddOn"
-- build child widgets on panel ...

if Settings and Settings.RegisterCanvasLayoutCategory then
  local cat = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  cat.ID = panel.name
  Settings.RegisterAddOnCategory(cat)
elseif InterfaceOptions_AddCategory then
  InterfaceOptions_AddCategory(panel)
else
  -- last resort: slash-command toggle of a standalone frame
end
```
— Synthesis of [Settings API](https://warcraft.wiki.gg/wiki/Settings_API); [InterfaceOptionsFrame_OpenToCategory](https://warcraft.wiki.gg/wiki/InterfaceOptionsFrame_OpenToCategory); Classic nil reports above.

### Inferences
- For Forever multi-flavor: feature-detect `Settings.*` first; keep a canvas panel so one UI definition works on both Vertical-capable and Canvas-only registration.
- AceConfig/AceGUI libraries often abstract this; raw Settings API is enough for simple panels.

### Gaps
- Exact Settings API surface on every Classic flavor (Era vs MoP Classic vs Forever) was not exhaustively version-matrixed; sources confirm Retail 10.0+ and breakage of old API on Classic 1.15.5, but Forever-specific Settings parity is unverified here.
- 11.0.2 breaking changes to Settings are noted on the wiki without a full delta in the fetched page.

---

## Best practices for OnUpdate performance?

### Takeaway
Avoid perpetual OnUpdate. Prefer events and `C_Timer.After` / `C_Timer.NewTicker`. If you need per-frame work (animation, high-frequency bars), throttle with elapsed accumulation, or enable OnUpdate only while “dirty” then clear the script.

### Cited Findings
- OnUpdate fires every drawn frame (can be hundreds of FPS); blocked when frame/parent hidden. Prefer `C_Timer.After` / `C_Timer.NewTicker` or Animations; otherwise throttle by elapsed. — [OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate)
- Throttle (fire at most every 0.05s) vs catch-up while-loop (maintain 20 Hz even at low FPS) patterns are documented on the wiki. — [OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate)
- Blizzard LayoutFrame dirty-tracking: `MarkDirty` sets OnUpdate only while dirty, then `SetScript("OnUpdate", nil)` after layout — avoids permanent per-frame cost. — [WoWAddonDevGuide patterns](https://github.com/tjlo3/WoWAddonDevGuide-fork/blob/master/05_Patterns_And_Best_Practices.md)
- Community CPU guidance: prefer event-driven work; for bursty events (e.g. bag updates), debounce with a short OnUpdate/timer that resets on each event and runs once after quiet period; continuous OnUpdate at 60–144 FPS adds up across addons. — [Blizzard forums: Optimizing CPU usage](https://us.forums.blizzard.com/en/wow/t/optimizing-cpu-usage/1366572)
- `C_Timer.After` is generally more efficient than Animation or OnUpdate for infrequent callbacks; for very short periods (~every couple frames / 0.05s), OnUpdate can be cheaper than constantly creating ticker callbacks. — [C_Timer.After (Wowpedia)](https://wowpedia.fandom.com/wiki/API_C_Timer.After)
- Older “Using OnUpdate correctly” guide: only shown frames get OnUpdate; accumulate elapsed; subtract interval in a while-loop for accuracy. — [AddOn Studio: Using OnUpdate correctly](https://addonstudio.org/wiki/WoW:Using_OnUpdate_correctly)

**Recipes:**
```lua
-- 1) Prefer timer
C_Timer.NewTicker(1, function() frame:Update() end)

-- 2) Throttled OnUpdate
local t = 0
f:SetScript("OnUpdate", function(_, elapsed)
  t = t + elapsed
  if t >= 0.2 then
    t = 0
    DoWork()
  end
end)

-- 3) Dirty / one-shot OnUpdate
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
— [OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate); [WoWAddonDevGuide](https://github.com/tjlo3/WoWAddonDevGuide-fork/blob/master/05_Patterns_And_Best_Practices.md)

### Inferences
- Hide unused frames (or clear OnUpdate) when windows close — free CPU automatically.
- Pair combat-sensitive secure updates with events (`PLAYER_REGEN_*`) rather than polling `InCombatLockdown` every frame.

### Gaps
- Quantitative CPU budgets per addon are not published by Blizzard in these sources; profiling (`/console scriptProfile`, newer `C_AddOnProfiler` on some clients) is environment-specific.
- Forever-specific timer/OnUpdate scheduling quirks were not documented in fetched sources.
