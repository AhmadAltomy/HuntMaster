# HuntMaster 3.1–3.3: implementation plan

**Chosen features:**
1. Drop-rate ETA for item goals (top priority)
2. Mob tooltips
3. Bag and durability alerts with a forecast (they must not be annoying)
4. Gathering (shown only when used, small, can be turned off; gathering targets in New Hunt)
5. Auto-start
6. A more powerful Settings window

The research is in [research-farming-addons.md](research-farming-addons.md). All ideas are in [feature-ideas.md](feature-ideas.md).

**Design rules for every feature:**
- The compact tracker keeps the 2.2-style lines. New numbers go into hovers, Details and the Journal, or appear only when they apply.
- Every alert fires once per threshold crossing, waits until combat ends, and can be turned off.
- Every feature has a switch in Settings.

## Releases

| Release | Contents | Why this order |
|---|---|---|
| **3.1.0 "Drops"** | Shared mob database, drop-rate ETA, mob tooltips, new Settings window | The most important feature. The new Settings window is the home for everything that follows. |
| **3.2.0 "Alerts"** | Bag and durability alerts with forecast, auto-start | Small and independent; quick to test in game. |
| **3.3.0 "Gathering"** | Gathering detection, gathering line, Journal view, gathering goals, node tooltips, auto-start on first gather | Reuses the 3.1 drop engine for "items per node" ETAs. |

Each release:
- gets new test sections and passes all tests
- updates the README
- is packaged as a ZIP, checked against the source, and tested from the extracted copy
- backs up the installed version and installs the new one

3.1 and 3.3 change the TOC, so they need a full client restart.

---

## 3.1.0 "Drops" (shipped 2026-12-09)

**As built:**
- "Learn outside hunts" was left out: kills are only detected during a hunt.
- The database learns when a hunt is saved, not live. The running hunt is added on top until then, so the history prior never counts the current hunt twice.
- Per-mob zones were left out of the tooltip.
- The Gathering page arrives with 3.3.

### A. Shared database (foundation)

**Storage:**
- New account-wide saved variable `HuntMasterShared`, declared as `## SavedVariables: HuntMasterShared` in the TOC. Every character can then use the same mob knowledge.
- `Shared.mobs[npcID] = {name, kills, looted, xp, coins, items={[itemID]={n=qty, drops=corpses}}, zones={[zone]=kills}, last=time}`

**Learning:**
- It learns live during hunts, at the same points that already feed the session ledger:
  - `H.credit`: kills
  - `H.lootReady`: corpses and drops
  - `H.attributeItem`, `H.attributeCoins`: quantities and coins
  - `H.xpMessage`: XP
- On first load it is seeded once from this character's saved hunts. Hunts from 3.0 onward store their ledger.
- Settings → Data:
  - "Learn outside hunts" (off by default)
  - Rebuild from history
  - Clear mob database
  - a count of known mobs
- DB version 5. The migration adds new settings defaults.

### B. Drop-rate ETA engine (new file `Drops.lua`, after `Ledger.lua`)

**Rate for an item goal:**
- **Per mob, items per kill:** this hunt's `items[itemID] / kills`. It is blended with the shared database as a prior:
  - `rate = (huntQty + priorRate*W) / (huntKills + W)`
  - `W = min(30, priorKills)`
- **Items per kill for this hunt:** the per-mob rates weighted by what you are actually killing (each mob's share of kills).
- **Items per hour:**
  - items per kill × kills per hour
  - plus items from sources other than mobs (chests, and gathering in 3.3) per active hour

**Outputs:**
- Items left: the goal minus what you have (Loot or Bags, as today)
- Kills left: `left / perKill`
- Time left: `left / perHour`
- Confidence from the number of drops seen (this hunt plus history):
  - under 3 drops: "rough" (dim, "~")
  - 3–10: "fair"
  - over 10: "good"
- Sources: the mobs that drop the item, with drop chance per corpse and items per kill
- Best mob to farm it

**Fallbacks:**
- **Dropping mobs not killed this hunt:** "Drops from Defias Rogue Wizard (22%); not killed this hunt".
- **No data anywhere:** "ETA after the first drop". A pure time-based rate is used once any of the item has arrived.

**Hunt ETA:**
- `H.stats().eta` now includes item goals, following the finish rule:
  - All and Loot: the latest goal
  - Any: the earliest goal
  - Kills: kill goals only
- The compact "ETA" next to kills/h therefore covers the whole hunt, Free hunts with item goals included.

### C. Drop-rate ETA: user interface

- **Compact item row** (single line, unchanged layout): `Linen Cloth        ~41m  34 / 100`. The time is dim, and "~" marks a rough estimate. Settings → Tracker → "ETA on item rows".
- **Details item row:** `34 / 100 • 34% • ~210 kills • ~41m`.
- **Row hover** (the main view):
  ```
  Linen Cloth                       34 / 100
  Drop rate        1 per 3.2 kills (31% of corpses)
  Kills left       ~210
  Time left        ~41m at 300 kills/h
  Drops from       Defias Bandit 34% • Rogue Wizard 22%
  Best to farm     Defias Rogue Wizard (0.45 per kill)
  Based on         38 drops (this hunt and 4 earlier hunts)
  ```
- **New Hunt:**
  - Each item goal's hover lists its known sources.
  - A small **"+ mob"** button on the item row adds the best source mob as a target.
  - The ready line notes items with no known source.
- **Journal Items view:** the item hover also shows the sources and the drop rate.

### D. Mob tooltips

**Hook:** `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, …)`, as NaowhForever and CheapUpgrades do. It reads `data.guid`, skips secret values, gets the NPC ID and looks it up in `Shared.mobs`.

**Lines** (default "Compact", at most 2 lines):
```
HuntMaster  312 kills • 28s/kill • 145 XP
Linen Cloth 31% • Copper Ore 4%
```
- **This mob is a goal:** `Target  34 / 100` (accent).
- **This mob drops one of your item goals:** that item is listed first and in green: `Goal: Linen Cloth 31%`.
- **Hold Shift:** up to 6 drops, plus "looted 290 of 312", average coins and zones.

**Settings (Tooltips page):**
- Mob tooltips: Off / Compact / Full
- Only while hunting
- Drops shown: 0–5

### E. Settings overhaul

**Layout:**
- The Journal's Settings tab gets a **category list on the left** and a page on the right.
- Each page has a **Defaults** button for its own controls, and every control has a hover explanation.

**Access:**
- Options → AddOns → HuntMaster lists the addon, using `Settings.RegisterCanvasLayoutCategory` as CheapUpgrades does. That panel has the basics and an "Open HuntMaster settings" button.
- `/hm settings` and `/hm config` open the window.

| Page | Contents |
|---|---|
| General | Minimap button, Lock, scale, opacity, row spacing, key bindings note, reset window sizes |
| Tracker | Kill, XP and earnings lines; item goals in the tracker; ETA on item rows; top mobs; top loot; row flashes; gathering line (3.3) |
| Hunting | Auto-pause (town, flight, dead, idle minutes); ignore critters; ignored mobs **managed one by one** (list with remove); auto-start (3.2) |
| Alerts | Goal reached message, completion sound, bags, durability, alert style, quiet in combat (3.2) |
| Tooltips | Mob tooltips (mode, only while hunting, drops shown); node tooltips (3.3) |
| Gathering | Track gathering, tracker line (Auto/Always/Off), count skinning, count fishing (3.3) |
| Prices | Item value (Best/Auction/Vendor); maximum quote age (1/3/7 days); price sources on/off (HuntMaster scans, NaowhForever, Auctionator) |
| Data | Mob database (count, learn outside hunts, rebuild, clear); history size; reset all settings |

Pages planned for 3.2 and 3.3 are built in 3.1 and filled in when their features ship.

### 3.1 tests

**Engine:**
- per-mob rate
- blending with the prior
- weighting by kill share
- items left, kills left and time left
- confidence levels
- fallbacks
- hunt ETA under each finish rule

**User interface:**
- compact and Details item rows
- the item hover's lines
- the New Hunt "+ mob" button

**Tooltips:**
- the Unit hook with a GUID
- secret GUIDs skipped
- the goal highlight
- Shift for more
- modes

**Shared database:**
- live learning
- seeding from history
- rebuild and clear
- migration to version 5

**Settings:**
- every page renders
- Defaults per page
- the Options panel registration
- `/hm settings`

---

## 3.2.0 "Alerts" (shipped 2026-12-09)

**As built:** the critical durability level is fixed at 10%. The bag marker also shows low durability (for example `28%`). Auto-start counts only your own kills, not shared kills.

### F. Bags and durability

**Data:**
- **Free bag slots:** normal bags only (bag type 0), via `C_Container.GetContainerNumFreeSlots`, read on `BAG_UPDATE_DELAYED` with a throttle.
- **Bag forecast:**
  - free slots sampled against active time
  - the slope over the last 15 active minutes, counted only while slots are falling
  - shown as "full in ~25m"
- **Durability:** the lowest equipped item, via `GetInventoryItemDurability`, read on `UPDATE_INVENTORY_DURABILITY`.

**Display** (no new tracker line):
- **Compact:** a small `Bags 4` marker appears on the second header line, left of the clock, **only** when free slots are at or below the warning level or the bags are forecast to fill within 30 minutes. Orange at the warning level, red at 2 or fewer. Hover: free slots, forecast, durability.
- **Details:** one dim line, shown only when it matters: `Bags 4 free • full in ~25m • durability 34%`.

**Alerts:**

| | Warning (default) | Critical (default) |
|---|---|---|
| Bags | 5 free slots | full |
| Durability | 30% | 10% |

- Each alert fires **once per crossing**.
- It re-arms only after recovering: bags 3 slots above the threshold, durability 10% above (for example after repairing).
- During combat the alert waits for `PLAYER_REGEN_ENABLED`.
- **Alert style:**
  - Chat only
  - Chat + sound (default)
  - Center text + sound, using `RaidNotice_AddMessage`
- **Only during hunts** is on by default.

### G. Auto-start

**Settings** (Hunting page):

| Setting | Options |
|---|---|
| Auto-start | Off (default) / On first kill / On first gather (3.3) / Both |
| Start as | Free hunt / My New Hunt setup (Free if the setup is not ready) |
| Conditions | Not in town or an inn; not dead; "also in dungeons" (off by default) |
| After a manual Stop | No auto-start for 2 minutes |
| Optional auto-finish | Save and stop a hunt that stays auto-paused for N minutes (0 = off, the default) |

**Behaviour:**
- The first qualifying kill starts the hunt **and counts that kill**.
- A chat line confirms it: "Hunt started on your first kill. /hm stop to end it."

### 3.2 tests

**Bags:**
- free-slot counting by bag type
- the forecast slope
- marker visibility
- thresholds, hysteresis and re-arming
- combat queueing
- each alert style
- the "only during hunts" setting

**Durability:**
- lowest item
- alert, then re-arm after repair

**Auto-start:**
- each mode and condition
- the start counts the first kill
- the cooldown after Stop
- auto-finish

---

## 3.3.0 "Gathering" (shipped 2026-12-09)

**As built:**
- Node types are keyed `o<objectID>` (herbs, veins, pools), `m<npcID>` (skinned corpses) and `fishing`.
- "Skin" counts corpses skinned.
- Node goals are Herb nodes, Mining nodes and Nodes (any).
- Type goals use a time-based ETA.
- No spellcast confirmation is used.

### H. Detection (extends `H.lootReady`)

**Source of the loot:**

| Source | Counted as |
|---|---|
| **GameObject** source GUID | A node. Each GUID is counted once. |
| A **creature corpse opened again** after it was looted | Skinning, or herbalism/mining on a corpse |
| `IsFishingLoot()` | Fishing (optional) |

**Type from item class** (`C_Item.GetItemInfoInstant`, Trade Goods):

| Subclass | Type |
|---|---|
| Herb | Herb |
| Metal & Stone (and gems from veins) | Ore |
| Leather | Skin |
| Anything else from an object | A chest. Counted as loot, not gathering. |

**Data:**
- Session: `s.gather[kind] = {nodes, items={[key]=qty}}`
- Shared: `Shared.nodes[objectID] = {kind, name, n, items}`
- Item quantities use the existing pending-attribution queue, so totals still come from chat lines.
- Node names are learned from the Object tooltip (`TooltipDataProcessor` Object). Fallback: "Copper Ore node".

### I. Display: only after the first gather, and can be turned off

- **Compact:** one more line in the 2.2 style, under the kills line: `18 nodes/h` on the left, `Herb 8 • Ore 4 • Skin 6` on the right.
  - The line appears with the hunt's first gather and only for the kinds you gathered.
  - Settings → Gathering → tracker line: Auto (default) / Always / Off.
  - Hover: per kind, nodes, items per node, value, value per node, best node type.
- **Details:** `12 nodes • 18/h • 3.1g (Herb 8 • Ore 4)`.
- **Earned hover:** `From mobs X • gathering Y • other Z`.
- **Journal → Current hunt:** a third view, **Gathering**, shown only when there is data. It lists node types with counts, items per node, value per node and best yield.
- **Node tooltips:** hovering a herb or vein shows `HuntMaster  gathered 24 • 1.8 Copper Ore per node • 2s per node`.

### J. Gathering targets in New Hunt

- **Item goals already accept any herb, ore or leather.**
  - Their ETA uses the 3.1 engine with **items per node × nodes per hour** (plus items per kill for skins).
  - Example: "Copper Ore 34 / 100 • ~37 nodes • ~45m".
- **New gathering picker** in the item goal box: a "Gathering…" button lists gatherable items you know (from `Shared.nodes`) and the herbs, ore and leather in your bags. You pick one and set the quantity.
- **New type goals:**
  - Any herb / Any ore / Any leather (items)
  - Nodes (count), for example "Gather 50 herb nodes"
  - Rows read like `Herbs (any) 23 / 50` and count toward the Loot and All finish rules.
- Presets and History store the new goals. Old saves load unchanged.

### 3.3 tests

**Detection:**
- herb node
- ore vein
- skinning on a looted corpse
- chest that is not gathering
- fishing on and off
- area loot mixing mobs and nodes
- nodes counted once

**Display:**
- the line's Auto, Always and Off settings
- the hover
- Details
- the Journal Gathering view
- the Earned split

**Goals:**
- type goals and node goals with the finish rules
- the picker
- ETA from node yield
- presets and History round trips

**Tooltips:**
- the Object hook
- names learned from the tooltip

**Auto-start:**
- starting on the first gather

---

## Risks and checks in game

- **Skinning detection** relies on reopening a corpse that was already looted. To verify in game: skin a mob you looted, and skin one you never looted.
- **Tooltip `data.guid`** can be secret in some situations. Those cases are skipped. To verify in game: mobs in the open world and in dungeons.
- **Bag type values** for profession bags differ between clients. To verify in game: with a herb bag equipped.
- **Shared saved variable:** needs a full client restart for 3.1. Character data is not touched.
