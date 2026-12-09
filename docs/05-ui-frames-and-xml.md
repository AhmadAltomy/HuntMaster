# Build Forever UI with Frames

**WoW Forever** (game type `forever` / `camelot`, Interface **16001**, folder `_forever_`) is a **Mainline** UI client: treat CreateFrame, BackdropTemplate, SecureTemplates, and the Settings API as you would on Midnight/Retail, not Classic Era. ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)) Define static layout with XML or Lua; drive behavior with `SetScript` / `HookScript`. Prefer **Lua `CreateFrame`** for dynamic unit grids and option UIs; keep **XML virtual templates** for reusable inheritance. Frames are never garbage-collected—**reuse or pool** instead of recreating. ([XML user interface](https://warcraft.wiki.gg/wiki/XML_user_interface); [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame))

## XML vs Lua for layout

XML predefines layout; Lua creates and mutates widgets at runtime. Virtual templates (`virtual="true"`) are not instantiated until inherited via XML `inherits="..."` or `CreateFrame(..., "MyTemplate")`, and they do not live in `_G` until used. Non-virtual XML frames are created when their file loads; `CreateFrame` creates on demand. Frame names (including virtuals) are global and must be unique. ([XML user interface](https://warcraft.wiki.gg/wiki/XML_user_interface); [Virtual XML template](https://warcraft.wiki.gg/wiki/Virtual_XML_template); [Blizzard forums](https://us.forums.blizzard.com/en/wow/t/documentation-for-addons/415658))

| Approach | Best for | Notes |
|----------|----------|-------|
| Pure Lua `CreateFrame` | Dynamic/conditional UI, factories, Forever unit grids | Preferred default for modern addons |
| XML + Lua scripts | Static Blizzard-style panels, shared virtual templates | OnLoad fires when CreateFrame inherits templates |
| Hybrid | Lua panel + Blizzard templates | Pass comma-delimited templates as CreateFrame’s 4th arg |

Anonymous frames (`name = nil`) avoid `_G` pollution. Named frames are required for `UISpecialFrames` (Escape-to-close) and for other addons to find them by name.

Event handling is the same in both worlds: register on a Frame, set `OnEvent` via XML `<Scripts>` or `SetScript`. Binding a named Lua function from XML (`function="FooHandler_OnEvent"`) avoids duplicating function bodies. ([Handling events](https://warcraft.wiki.gg/wiki/Handling_events))

### Recipe — panel + Blizzard button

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

([CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame); [BackdropTemplate](https://warcraft.wiki.gg/wiki/BackdropTemplate))

## CreateFrame, parent/child, and SetPoint

`CreateFrame(frameType [, name [, parent [, template [, id]]]])` creates widgets. `parent` must be a Frame object (not a string), or `nil`; change later with `Region:SetParent()`. Parentage controls visibility, scale, and alpha inheritance; **`OnUpdate` does not run when the frame or its parent is hidden**. ([CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame); [OnUpdate](https://warcraft.wiki.gg/wiki/UIHANDLER_OnUpdate))

Parent to **`UIParent`** for UI scale and Alt-Z hide-with-UI. Parent to a custom root when one Show/Hide should control the whole addon tree.

### Widget types

| Type | Role | Typical creation |
|------|------|------------------|
| Frame | Container, event sink | `CreateFrame("Frame", ...)` |
| Button | Clicks / secure actions | `CreateFrame("Button", ..., "UIPanelButtonTemplate")` |
| CheckButton | Toggle | `CreateFrame("CheckButton", ...)` |
| StatusBar | Health / power / progress | `CreateFrame("StatusBar", ...)` |
| EditBox | Text input | `CreateFrame("EditBox", ...)` |
| ScrollFrame | Scrollable content | `CreateFrame("ScrollFrame", ...)` + child |
| FontString | Text | `parent:CreateFontString()` |
| Texture | Image / color | `parent:CreateTexture()` |

FontString and Texture are child regions, not top-level CreateFrame types in typical addon usage. ([CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame); [Widget API](https://warcraft.wiki.gg/wiki/Widget_API))

### Anchoring

`SetPoint(point [, relativeTo [, relativePoint]] [, offsetX, offsetY])` positions a region. Points: `TOPLEFT`, `TOPRIGHT`, `BOTTOMLEFT`, `BOTTOMRIGHT`, `TOP`, `BOTTOM`, `LEFT`, `RIGHT`, `CENTER`. Omit `relativeTo` to anchor to the parent (or screen). Explicit `nil` for `relativeTo` anchors to screen dimensions. ([SetPoint](https://warcraft.wiki.gg/wiki/API:ScriptRegionResizing_SetPoint); [Anchors](https://warcraft.wiki.gg/wiki/Anchors))

Equivalent forms for a child of UIParent:

```lua
f:SetPoint("BOTTOMLEFT")
f:SetPoint("BOTTOMLEFT", 0, 0)
f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
```

**Always `ClearAllPoints()` before re-anchoring** to avoid distorted layout. As of 11.2.0, ClearAllPoints immediately invalidates rects—`GetWidth` / `GetRect` may be wrong until re-anchored. ([ClearAllPoints](https://warcraft.wiki.gg/wiki/API_ScriptRegionResizing_ClearAllPoints))

Size with `SetSize` / `SetWidth` / `SetHeight`, or stretch with two opposite points (e.g. TOPLEFT + BOTTOMRIGHT to parent). Draw order: `SetFrameStrata` / `SetFrameLevel`.

**Anchor-family rule (8.2+):** frames anchored to restricted regions (nameplates, chat bubbles) cannot also connect into a different family (e.g. UIParent + screen). Mixing those points can error with “SetPoint would result in anchor family connection”. ([SetPoint](https://warcraft.wiki.gg/wiki/API:ScriptRegionResizing_SetPoint); [Object security](https://warcraft.wiki.gg/wiki/Object_security))

Edit Mode can override addon anchors for Blizzard-managed frames; permanent PlayerFrame repositioning is discouraged. ([SetPoint](https://warcraft.wiki.gg/wiki/API:ScriptRegionResizing_SetPoint))

### Scripts

| API | Behavior |
|-----|----------|
| `SetScript(handler, func)` | Replaces the handler |
| `HookScript(handler, func)` | Runs after existing handlers; safer on secure Blizzard frames |

([Handling events](https://warcraft.wiki.gg/wiki/Handling_events); [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting))

## Common templates

Pass one or more virtual templates as CreateFrame’s 4th argument (comma-delimited):

| Template | Purpose |
|----------|---------|
| `BackdropTemplate` | Background/border (9.0+ / Classic 1.14+) — required for `SetBackdrop` |
| `UIPanelButtonTemplate` | Styled button + text |
| `SecureActionButtonTemplate` | Protected click→cast/use/macro |
| `InsecureActionButtonTemplate` | Protected actions only out of combat; frame not protected the same way (7.2+) |

Example: `"BackdropTemplate,SecureActionButtonTemplate"`. ([BackdropTemplate](https://warcraft.wiki.gg/wiki/BackdropTemplate); [CreateFrame](https://warcraft.wiki.gg/wiki/API:CreateFrame); [SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate))

## StatusBar health and power recipe

Create a StatusBar, set texture/color/size, call **`SetMinMaxValues` before `SetValue`**, then refresh on unit events. Prefer **`RegisterUnitEvent`** so only the units you care about fire. Values outside the min/max range are clamped. Retail 12.0 added an optional interpolation argument to SetMinMaxValues. ([StatusBar:SetMinMaxValues](https://warcraft.wiki.gg/wiki/API_StatusBar_SetMinMaxValues); [wowlua StatusBar](https://wowlua.dev/api/widgets/StatusBar))

| Data | Events | APIs |
|------|--------|------|
| Health | `UNIT_HEALTH`, `UNIT_MAXHEALTH` | `UnitHealth`, `UnitHealthMax` |
| Power | `UNIT_POWER_UPDATE` / `UNIT_POWER_FREQUENT`, `UNIT_MAXPOWER` | `UnitPower`, `UnitPowerMax` |

`UNIT_HEALTH_FREQUENT` is legacy on many clients; verify per TOC/interface. Overlay numeric text with a FontString child. Reverse-fill / deficit bars are cosmetic math (`SetValue(max - cur)`), not a separate API.

### Recipe — player health bar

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

([wowlua StatusBar](https://wowlua.dev/api/widgets/StatusBar); [Blizzard forums](https://us.forums.blizzard.com/en/wow/t/custom-health-resource-bar/236455); [RegisterUnitEvent](https://warcraft.wiki.gg/wiki/API:Frame_RegisterUnitEvent))

For multi-unit frames: one shared event frame with `RegisterUnitEvent` (≤4 units per registration), or one StatusBar per unit. Raid-scale UIs need multiple registrations or `RegisterEvent` + manual unit filter.

**Forever / Midnight caveat:** secret-value interactions with `UnitHealth` / StatusBar `GetValue` are evolving on Mainline—treat `GetValue` after secret UnitHealth carefully on affected clients. ([wowlua StatusBar](https://wowlua.dev/api/widgets/StatusBar); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes))

Pure display StatusBars need not be secure; only frames that cast, target, or drive protected headers do.

## Secure templates, combat lockdown, and taint

SecureTemplates (FrameXML) include `SecureActionButtonTemplate`, `SecureUnitButtonTemplate`, `SecureAuraHeaderTemplate`, and `SecureGroupHeaderTemplate` / Party / Raid / Pet variants. Configure via attributes out of combat; user clicks drive protected actions during lockdown. ([SecureTemplates](https://warcraft.wiki.gg/wiki/SecureTemplates))

`SecureActionButtonTemplate` makes the button (and parents) **Protected**. Attribute keys include `type` (`spell` | `macro` | `action` | `item` | …) plus type-specific keys (`spell`, `macrotext`, `action`, `unit`). Register clicks with `RegisterForClicks("AnyUp", "AnyDown")`. Modified attributes support modifiers/buttons (`shift-type2`, `*type1`, `alt-ctrl-shift-type*`); `helpbutton` / `harmbutton` remap by assist/attackability. Macrotext max length is **255**; you cannot `/click` buttons that would run other macros. ([SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate))

### Recipe — secure spell button

```lua
local btn = CreateFrame("Button", "MySecureBtn", UIParent, "SecureActionButtonTemplate")
btn:SetSize(64, 64)
btn:SetPoint("CENTER")
btn:RegisterForClicks("AnyUp", "AnyDown")
btn:SetAttribute("type", "spell")
btn:SetAttribute("spell", "Mark of the Wild") -- or spell ID number
btn:SetAttribute("unit", "player")
btn:SetAttribute("useOnKeyDown", false)
-- NEVER call SetAttribute / Show / Hide / ClearAllPoints while InCombatLockdown()
```

([SecureActionButtonTemplate](https://warcraft.wiki.gg/wiki/SecureActionButtonTemplate); [InCombatLockdown](https://warcraft.wiki.gg/wiki/API:InCombatLockdown))

### Combat lockdown

`InCombatLockdown()` is true after `PLAYER_REGEN_DISABLED` and clears before `PLAYER_REGEN_ENABLED`. During lockdown, insecure code cannot Show/Hide/SetAttribute/re-anchor protected frames (or their parents / frames they are anchored to); macro/binding edits are also blocked. User-driven moves still work. ([InCombatLockdown](https://warcraft.wiki.gg/wiki/API:InCombatLockdown); [Object security](https://warcraft.wiki.gg/wiki/Object_security))

Defer Show/Hide/reposition of secure headers/buttons until `PLAYER_REGEN_ENABLED` if the change was requested in combat (queue a flag, apply on regen).

### Taint basics

| Concept | Rule |
|---------|------|
| Secure path | UI starts secure; third-party addon code/data taints execution |
| Protected APIs | Refuse tainted execution (especially in combat) |
| Clear | Relog or `/reload` |
| Observe safely | Prefer `hooksecurefunc` and `frame:HookScript` over `SetScript` on Blizzard secure handlers |

([Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting))

## Settings panel (Retail / Forever Settings API)

Forever and Retail (10.0+) use the **Settings API**. Legacy `InterfaceOptions_AddCategory` / `InterfaceOptionsFrame_OpenToCategory` are deprecated wrappers or **`nil`** on some Classic 1.15.x clients—**feature-detect `Settings`**. Further breaking changes landed in 11.0.2. ([Settings API](https://warcraft.wiki.gg/wiki/Settings_API); [Patch 10.0.0/API changes](https://warcraft.wiki.gg/wiki/Patch_10.0.0/API_changes); [TacoTip #57](https://github.com/anzz1/TacoTip/issues/57))

| Layout | Use when | Entry points |
|--------|----------|--------------|
| **Canvas** | Full control of a custom frame (old InterfaceOptions style) | `Settings.RegisterCanvasLayoutCategory` → `Settings.RegisterAddOnCategory` |
| **Vertical** | Auto-stacked checkbox / slider / dropdown bound to saved vars | `Settings.RegisterVerticalLayoutCategory` + `RegisterAddOnSetting` / `RegisterProxySetting` + `CreateCheckbox` / `CreateSlider` / `CreateDropdown` |

Open a panel with `Settings.OpenToCategory(categoryOrID)`. Deprecated `InterfaceOptionsFrame_OpenToCategory` forwards to Settings when present; set `category.ID = panel.name` when jumping by name. The shim maps `okay` / `default` / `refresh` → `OnCommit` / `OnDefault` / `OnRefresh`. ([InterfaceOptionsFrame_OpenToCategory](https://warcraft.wiki.gg/wiki/InterfaceOptionsFrame_OpenToCategory))

### Recipe — canvas category with cross-client fallback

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

([Settings API](https://warcraft.wiki.gg/wiki/Settings_API); [InterfaceOptionsFrame_OpenToCategory](https://warcraft.wiki.gg/wiki/InterfaceOptionsFrame_OpenToCategory))

For Forever multi-flavor shipping: feature-detect `Settings.*` first; keep a **canvas** panel so one UI definition works whether Vertical helpers are present or not. AceConfig/AceGUI can abstract this; the raw Settings API is enough for simple panels.

## Quick do / don’t

| Do | Don’t |
|----|-------|
| Inherit `BackdropTemplate` before `SetBackdrop` | Call `SetBackdrop` on a bare Frame (post-9.0) |
| `ClearAllPoints()` then re-anchor | Stack SetPoints without clearing |
| Configure secure attributes out of combat | `SetAttribute` / Show / Hide protected frames in combat |
| `HookScript` / `hooksecurefunc` on Blizzard secure UI | `SetScript` on secure OnClick / OnAttributeChanged paths |
| Pool/reuse frames | CreateFrame in hot loops |
| Parent display bars to your root; secure buttons only where casting is needed | Make every StatusBar a SecureActionButton |
