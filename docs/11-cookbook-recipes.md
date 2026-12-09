# Cookbook recipes for WoW Forever addons

Practical copy-paste recipes targeting **World of Warcraft: Forever** (`_forever_`, Interface **16001**). Install under:

`World of Warcraft/_forever_/Interface/AddOns/<AddonName>/`

Enable the addon at character select, turn on `/console scriptErrors 1`, and use `/reload` after edits (full client restart for brand-new folders).

Verify live Interface with:

```lua
/run print(select(4, GetBuildInfo()), WOW_PROJECT_ID)
```

---

## 1. Minimal HelloWorld

**Goal:** Smallest loadable Forever addon that prints on load.

**Files needed:**
- `HelloWorld/HelloWorld.toc` (or `HelloWorld_Forever.toc`)
- `HelloWorld/HelloWorld.lua`

**HelloWorld.toc**

```toc
## Interface: 16001
## Title: Hello World
## Notes: Minimal Forever addon
## Author: YourName
## Version: 1.0.0

HelloWorld.lua
```

**HelloWorld.lua**

```lua
print("Hello Forever!", select(4, GetBuildInfo()), WOW_PROJECT_ID)
```

**How to test:**
1. Create `Interface/AddOns/HelloWorld/` with both files (folder name must match TOC basename).
2. Restart the client if the folder is new; enable **Hello World** at character select.
3. Log in and confirm chat shows `Hello Forever!`, TOC `16001`, and project id (Forever/Camelot uses `WOW_PROJECT_CAMELOT` / `18`).

---

## 2. Slash command

**Goal:** Register `/hello` (and `/hw`) to print a greeting or usage text.

**Files needed:**
- `SlashHello/SlashHello.toc`
- `SlashHello/SlashHello.lua`

**SlashHello.toc**

```toc
## Interface: 16001
## Title: Slash Hello
## Notes: Slash command demo
## Author: YourName
## Version: 1.0.0

SlashHello.lua
```

**SlashHello.lua**

```lua
local ADDON_NAME = ...

SLASH_SLASHHELLO1 = "/hello"
SLASH_SLASHHELLO2 = "/hw"

SlashCmdList["SLASHHELLO"] = function(msg)
  msg = msg and msg:match("^%s*(.-)%s*$") or ""
  if msg == "" or msg == "hi" then
    print(ADDON_NAME .. ": Hello Forever!")
  else
    print("Usage: /hello [hi]")
  end
end
```

**How to test:**
1. Install, enable, `/reload`.
2. Type `/hello` and `/hw` — both should greet.
3. Type `/hello stuff` — usage line should print.
4. Prefer distinctive commands; short names can collide with emotes or other addons.

---

## 3. Event-driven unit health bar

**Goal:** Show a StatusBar for player health, refreshed only on unit health events (no perpetual OnUpdate).

**Files needed:**
- `PlayerHealthBar/PlayerHealthBar.toc`
- `PlayerHealthBar/PlayerHealthBar.lua`

**PlayerHealthBar.toc**

```toc
## Interface: 16001
## Title: Player Health Bar
## Notes: Event-driven StatusBar demo
## Author: YourName
## Version: 1.0.0

PlayerHealthBar.lua
```

**PlayerHealthBar.lua**

```lua
local bar = CreateFrame("StatusBar", nil, UIParent)
bar:SetSize(200, 16)
bar:SetPoint("CENTER", 0, -120)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetStatusBarColor(0.1, 0.8, 0.2)

bar.bg = bar:CreateTexture(nil, "BACKGROUND")
bar.bg:SetAllPoints()
bar.bg:SetColorTexture(0, 0, 0, 0.5)

bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bar.text:SetPoint("CENTER")

local function Update(unit)
  if unit ~= "player" then
    return
  end
  local max = UnitHealthMax(unit)
  bar:SetMinMaxValues(0, max)
  local cur = UnitHealth(unit)
  bar:SetValue(cur)
  bar.text:SetText(cur .. " / " .. max)
end

bar:RegisterUnitEvent("UNIT_HEALTH", "player")
bar:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
bar:RegisterEvent("PLAYER_ENTERING_WORLD")
bar:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_ENTERING_WORLD" then
    Update("player")
  else
    Update(unit)
  end
end)

Update("player")
```

**How to test:**
1. Enable and log in — bar appears near screen center.
2. Take damage / heal and confirm the fill and text update.
3. `/reload` and confirm the bar returns without errors.
4. On Midnight/Forever, treat secret-value interactions carefully if you later read bar values for logic; display-only bars are the safe first step.

---

## 4. SavedVariables with defaults

**Goal:** Persist a session counter and a toggle with safe default merging on `ADDON_LOADED`.

**Files needed:**
- `SessionCounter/SessionCounter.toc`
- `SessionCounter/SessionCounter.lua`

**SessionCounter.toc**

```toc
## Interface: 16001
## Title: Session Counter
## Notes: SavedVariables + defaults demo
## Author: YourName
## Version: 1.0.0
## SavedVariables: SessionCounterDB

SessionCounter.lua
```

**SessionCounter.lua**

```lua
local ADDON_NAME = ...

local defaults = {
  sessions = 0,
  announce = true,
}

local function CopyDefaults(src, dst)
  if type(src) ~= "table" then
    return {}
  end
  dst = dst or {}
  for k, v in pairs(src) do
    if type(v) == "table" then
      dst[k] = CopyDefaults(v, dst[k])
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
  return dst
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, name)
  if event ~= "ADDON_LOADED" or name ~= ADDON_NAME then
    return
  end
  SessionCounterDB = CopyDefaults(defaults, SessionCounterDB)
  SessionCounterDB.sessions = SessionCounterDB.sessions + 1
  if SessionCounterDB.announce then
    print(ADDON_NAME, "loaded", SessionCounterDB.sessions, "times")
  end
  self:UnregisterEvent("ADDON_LOADED")
end)

SLASH_SESSIONCOUNTER1 = "/sc"
SlashCmdList["SESSIONCOUNTER"] = function(msg)
  msg = msg and msg:match("^%s*(.-)%s*$") or ""
  if msg == "quiet" then
    SessionCounterDB.announce = false
    print("Announce off")
  elseif msg == "loud" then
    SessionCounterDB.announce = true
    print("Announce on")
  else
    print("sessions=", SessionCounterDB.sessions, "announce=", SessionCounterDB.announce)
    print("Usage: /sc | /sc quiet | /sc loud")
  end
end
```

**How to test:**
1. First login: counter prints `1`; `/reload` → `2`.
2. `/sc quiet`, `/reload` — no announce print; `/sc` still shows the count.
3. Delete `WTF/Account/<ACCOUNT>/SavedVariables/SessionCounter.lua`, `/reload` — defaults return.
4. Never assign defaults at file top-level before `ADDON_LOADED` (SavedVariables load after TOC scripts, then `ADDON_LOADED` fires).

---

## 5. AceAddon skeleton with AceDB + options

**Goal:** Ace3 lifecycle with AceDB profiles and an AceConfig options table registered into Blizzard Settings.

**Files needed** (minimal embed layout):
- `AceDemo/AceDemo.toc`
- `AceDemo/embeds.xml`
- `AceDemo/Core.lua`
- `AceDemo/Libs/...` (LibStub, CallbackHandler-1.0, AceAddon-3.0, AceConsole-3.0, AceEvent-3.0, AceDB-3.0, AceGUI-3.0, AceConfig-3.0, AceConfigDialog-3.0, AceDBOptions-3.0)

For local work, install standalone **Ace3** and keep `## OptionalDeps: Ace3`. For release, soft-embed via BigWigs packager `.pkgmeta` `externals`.

**AceDemo.toc**

```toc
## Interface: 16001
## Title: Ace Demo
## Notes: AceAddon + AceDB + options
## Author: YourName
## Version: 1.0.0
## OptionalDeps: Ace3
## SavedVariables: AceDemoDB

embeds.xml
Core.lua
```

**embeds.xml**

```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.blizzard.com/wow/ui/ ..\FrameXML\UI.xsd">
  <Script file="Libs\LibStub\LibStub.lua"/>
  <Include file="Libs\CallbackHandler-1.0\CallbackHandler-1.0.xml"/>
  <Include file="Libs\AceAddon-3.0\AceAddon-3.0.xml"/>
  <Include file="Libs\AceConsole-3.0\AceConsole-3.0.xml"/>
  <Include file="Libs\AceEvent-3.0\AceEvent-3.0.xml"/>
  <Include file="Libs\AceDB-3.0\AceDB-3.0.xml"/>
  <Include file="Libs\AceGUI-3.0\AceGUI-3.0.xml"/>
  <Include file="Libs\AceConfig-3.0\AceConfig-3.0.xml"/>
  <Include file="Libs\AceDBOptions-3.0\AceDBOptions-3.0.xml"/>
</Ui>
```

**Core.lua**

```lua
local Addon = LibStub("AceAddon-3.0"):NewAddon("AceDemo", "AceConsole-3.0", "AceEvent-3.0")

local defaults = {
  profile = {
    message = "Hello Forever",
    enabled = true,
  },
}

local options = {
  type = "group",
  name = "Ace Demo",
  args = {
    enabled = {
      type = "toggle",
      name = "Enabled",
      get = function() return Addon.db.profile.enabled end,
      set = function(_, v) Addon.db.profile.enabled = v end,
      order = 1,
    },
    message = {
      type = "input",
      name = "Message",
      get = function() return Addon.db.profile.message end,
      set = function(_, v) Addon.db.profile.message = v end,
      order = 2,
    },
  },
}

function Addon:OnInitialize()
  self.db = LibStub("AceDB-3.0"):New("AceDemoDB", defaults, true)

  options.args.profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)
  LibStub("AceConfig-3.0"):RegisterOptionsTable("AceDemo", options, {"acedemo"})

  self.optionsFrame, self.optionsCategory =
    LibStub("AceConfigDialog-3.0"):AddToBlizOptions("AceDemo", "Ace Demo")
end

function Addon:OnEnable()
  if self.db.profile.enabled then
    self:Print(self.db.profile.message)
  end
end

function Addon:OpenConfig()
  if Settings and self.optionsCategory then
    Settings.OpenToCategory(self.optionsCategory)
  else
    LibStub("AceConfigDialog-3.0"):Open("AceDemo")
  end
end

SLASH_ACEDEMO1 = "/acedemo"
SlashCmdList["ACEDEMO"] = function(msg)
  msg = msg and msg:match("^%s*(.-)%s*$") or ""
  if msg == "config" or msg == "" then
    Addon:OpenConfig()
  else
    print("Usage: /acedemo [config]")
  end
end
```

**How to test:**
1. Ensure Ace libs load (standalone Ace3 and/or `Libs/`).
2. Login — chat prints the profile message.
3. Esc → Options → AddOns → **Ace Demo**; change message; `/reload` and confirm persistence.
4. `/acedemo config` opens the panel; profile create/copy/reset should refresh without nil errors.
5. Use unique AceConfig appNames (e.g. `AceDemo`, not bare `"Profiles"`).

---

## 6. Localization stub

**Goal:** AceLocale-style stub (or DIY table) so UI strings fall back to English.

**Files needed:**
- `LocaleDemo/LocaleDemo.toc`
- `LocaleDemo/Locales/enUS.lua`
- `LocaleDemo/Locales/deDE.lua`
- `LocaleDemo/LocaleDemo.lua`
- AceLocale-3.0 (+ LibStub) embedded or via OptionalDeps Ace3

**LocaleDemo.toc**

```toc
## Interface: 16001
## Title: Locale Demo
## Notes: Localization stub
## Author: YourName
## Version: 1.0.0
## OptionalDeps: Ace3

embeds.xml
Locales\enUS.lua
Locales\deDE.lua
LocaleDemo.lua
```

**embeds.xml** (LibStub + AceLocale only)

```xml
<Ui xmlns="http://www.blizzard.com/wow/ui/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.blizzard.com/wow/ui/ ..\FrameXML\UI.xsd">
  <Script file="Libs\LibStub\LibStub.lua"/>
  <Include file="Libs\AceLocale-3.0\AceLocale-3.0.xml"/>
</Ui>
```

**Locales/enUS.lua**

```lua
local L = LibStub("AceLocale-3.0"):NewLocale("LocaleDemo", "enUS", true)
if not L then return end

L["HELLO"] = true          -- key == value for default locale
L["USAGE"] = "Usage: /ld"
```

**Locales/deDE.lua**

```lua
local L = LibStub("AceLocale-3.0"):NewLocale("LocaleDemo", "deDE")
if not L then return end

L["HELLO"] = "Hallo Forever!"
L["USAGE"] = "Verwendung: /ld"
```

**LocaleDemo.lua**

```lua
local L = LibStub("AceLocale-3.0"):GetLocale("LocaleDemo")

SLASH_LOCALEDEMO1 = "/ld"
SlashCmdList["LOCALEDEMO"] = function()
  print(L["HELLO"])
  print(L["USAGE"])
end
```

**DIY alternative** (no AceLocale): one `L` table with metatable `__index` returning the key, mutate in locale files when `GetLocale()` matches, list locale files in the TOC before consumers.

**How to test:**
1. English client: `/ld` prints English strings.
2. German client (or temporarily force locale files): German strings appear; missing keys fall back to enUS.
3. Confirm locale files load **before** `LocaleDemo.lua` in the TOC.
4. Never hard-code localized spell/item/NPC names for logic — use IDs.

---

## 7. Safe combat-lockdown check pattern

**Goal:** Defer Show/Hide/SetAttribute/reposition of protected (or parent-protected) frames until combat ends.

**Files needed:**
- `CombatSafe/CombatSafe.toc`
- `CombatSafe/CombatSafe.lua`

**CombatSafe.toc**

```toc
## Interface: 16001
## Title: Combat Safe
## Notes: InCombatLockdown deferral demo
## Author: YourName
## Version: 1.0.0

CombatSafe.lua
```

**CombatSafe.lua**

```lua
local ADDON_NAME = ...

-- Display-only frame (not secure). The same queue pattern applies when you
-- later attach SecureActionButtonTemplate widgets that must not be mutated in combat.
local panel = CreateFrame("Frame", "CombatSafePanel", UIParent, "BackdropTemplate")
panel:SetSize(220, 80)
panel:SetPoint("CENTER", 0, 80)
panel:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 8, edgeSize = 8,
  insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
panel:SetBackdropColor(0, 0, 0, 0.8)
panel:Hide()

panel.text = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
panel.text:SetPoint("CENTER")
panel.text:SetText("CombatSafe panel")

local pendingShow

local function ApplyShow(show)
  if InCombatLockdown() then
    pendingShow = show and true or false
    print(ADDON_NAME .. ": deferred until combat ends")
    return
  end
  pendingShow = nil
  if show then
    panel:Show()
  else
    panel:Hide()
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function()
  if pendingShow ~= nil then
    local show = pendingShow
    pendingShow = nil
    ApplyShow(show)
  end
end)

-- Example secure button: configure attributes ONLY out of combat.
local btn = CreateFrame("Button", "CombatSafeSecureBtn", UIParent, "SecureActionButtonTemplate")
btn:SetSize(36, 36)
btn:SetPoint("CENTER", 0, 140)
btn:RegisterForClicks("AnyUp", "AnyDown")
btn:SetNormalTexture("Interface\\Icons\\INV_Misc_QuestionMark")

local function ConfigureSecureButton()
  if InCombatLockdown() then
    print(ADDON_NAME .. ": cannot SetAttribute in combat")
    return
  end
  btn:SetAttribute("type", "spell")
  btn:SetAttribute("spell", "Auto Attack") -- replace with a known spell name/ID for your build
  btn:SetAttribute("unit", "player")
end

ConfigureSecureButton()

SLASH_COMBATSAFE1 = "/cs"
SlashCmdList["COMBATSAFE"] = function(msg)
  msg = msg and msg:match("^%s*(.-)%s*$") or ""
  if msg == "show" then
    ApplyShow(true)
  elseif msg == "hide" then
    ApplyShow(false)
  elseif msg == "secure" then
    ConfigureSecureButton()
  else
    print("Usage: /cs show|hide|secure")
  end
end
```

**How to test:**
1. Out of combat: `/cs show` / `/cs hide` toggles immediately; `/cs secure` configures attributes.
2. Enter combat: `/cs show` prints deferred; leave combat — panel appears.
3. In combat: `/cs secure` must refuse `SetAttribute`.
4. Prefer `HookScript` / `hooksecurefunc` when observing Blizzard secure frames; do not `SetScript` over secure handlers.

---

## Quick tips

- Matching folder + TOC basename; Forever path is `_forever_`, not `_classic_era_`.
- `/reload` for code edits; full restart for newly created addon folders.
- Prefer events + `C_Timer` over perpetual `OnUpdate`.
- Forever is Mainline-family: start from Midnight/Mainline APIs, Interface `16001`, optional `_Forever.toc`.
