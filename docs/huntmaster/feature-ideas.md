# HuntMaster: feature ideas

The backlog of features that could be added to HuntMaster after 3.0.5. Background and sources are in [research-farming-addons.md](research-farming-addons.md).

**Effort:** S = small, M = medium, L = large.

**Status:**
- **Planned**: chosen for the next phase (see [plan-3.1-3.3.md](plan-3.1-3.3.md))
- **Idea**: not scheduled
- **Done**: already shipped

**Design rule** (from in-game feedback):
- The compact tracker keeps the 2.2-style lines: "N kills/h | ETA", "N XP/h | Level in", "Xs est. | Y/h".
- New information goes into hovers, Details and the Journal, or appears only when it applies.
- New tracker designs are proposed as options first; the user chooses.

## Tier 1: high value, builds on what HuntMaster already has

| # | Feature | Effort | Status | Description |
|---|---|---|---|---|
| 1 | **Drop-rate ETA for item goals** | M | Done (3.1.0) | Estimates kills or nodes left and time left for each item goal from the observed drop rate. Shows which mobs drop the item and how often, with a confidence level. In New Hunt, suggests the best mob for an item. |
| 2 | **Spending and net profit** | M | Done (3.4.0) | Tracks repairs and vendor purchases during a hunt. Details and the Journal show "spent • net/h". A setting subtracts spending from the per-hour value. |
| 3 | **Quest income line** | S | Done (3.4.0, gold only) | Quest gold and reward items as their own line in Details, the Journal and History, so questing and grinding are told apart. |
| 4 | **Mob tooltips** | S | Done (3.1.0) | The mob's tooltip shows kills, gold per kill, XP per kill and top drops with rates, from all saved hunts. Also highlights an item goal that this mob drops. |
| 5 | **Big-drop alert** | S | Done (3.4.0) | A sound and a chat line when one item is worth more than a set amount. A ★ marks such hunts in History. |
| 6 | **Bag and durability alerts with forecast** | S | Done (3.2.0) | Free slots and "bags full in ~25 min"; low-durability warning. One alert per threshold crossing, never during combat. |

## Tier 2: insights

| # | Feature | Effort | Status | Description |
|---|---|---|---|---|
| 7 | Bestiary tab | M | Partial (4.0.0: Plan → Find item and Best farms) | Every mob ever killed: kills, gold per kill, XP per kill, drop table, zones. Search and sort. |
| 8 | Best spots | M | Done (4.0.0: Plan → My spots, map pins) | Hunts ranked by zone and main mob: gold/h, XP/h, gold per kill, solo vs group. Clicking a spot loads its preset. |
| 9 | Session timeline | M | Done (4.3.0) | 5-minute bars for kills, XP and gold in the Journal, showing when a spot dried up. |
| 10 | **Gathering** | M | Done (3.3.0) | Herb, ore, skinning (and fishing) nodes counted per hour with value per node. Shown only after the first gather and can be turned off. Gathering targets in New Hunt. |
| 11 | Reputation and currencies per hour | S | Idea | "Rep 1,240 (620/h) • honored in 2h 10m", tracked like XP. |

## Tier 3: bigger features

| # | Feature | Effort | Status | Description |
|---|---|---|---|---|
| 12 | Map heatmap | L | Partial (4.0.0: spot pins sized by value/h, no heatmap) | Kill and loot positions shade the world map by gold per hour. Uses `C_Map.GetPlayerMapPosition`. |
| 13 | Rare-drop tracker | M | Done (4.2.0: chases) | Attempts for a chosen item, the luck curve ("71% likely by now") and the kill on which it dropped. |
| 14 | Realized income | M | Covered by NaowhForever_Market (its Ledger, Sales and Resale) | Vendor sales, Auction House sales and mail gold, compared with the estimate. |
| 15 | Group hunts | L | Idea | Party members running HuntMaster share kill goals; leaderboard or race mode. Depends on Forever allowing addon messages. |
| 16 | Respawn timers | L | Idea | Countdowns for mobs killed nearby, for camping spawns. |
| 17 | Characters page | S | Idea | Gold/h and XP/h compared across characters. Needs the account-wide database. |
| 18 | Report and export | S | Idea | `/hm report party|guild|say` and a copyable summary of a hunt. |
| 19 | **Auto-start** | S | Done (3.2.0 kill, 3.3.0 gather) | Optionally starts a hunt (Free or the current setup) on the first kill or gather outside town. |

## Smaller ideas from the research

| Idea | Effort | Status | Description |
|---|---|---|---|
| **Settings overhaul** | M | Done (3.1.0) | A settings window with categories: General, Tracker, Hunting, Alerts, Gathering, Tooltips, Prices, Data. Listed in Options → AddOns. Reset per page. |
| **Loot quality filter and junk total** | S | Done (3.4.0) | Hide gray items from the top loot. Show a junk (vendor trash) total in the Journal. |
| Price-source controls | S | Done (3.1.0) | Turn HuntMaster scans, NaowhForever and Auctionator on or off; choose the maximum quote age (1, 3 or 7 days). |
| Kills-to-level | S | Done (5.4.0) | "~140 kills to level" in the XP hover, from the average XP per kill. |
| **Gold-target goal** | S | Done (3.4.0) | A goal of "earn 50g" alongside kill and item goals. |
| Account-wide mob and node database | S | Done (3.1.0 mobs, 3.3.0 nodes) | Shared by all characters through a new `SavedVariables` entry. |

## Done (5.0.0)

- Pace per mob: every kill timed, per character, recent hunts weighing more; used by the planner, chases and the Coach
- Coach: the best three hunts for the time you have, by gold, XP or an item, with the trip counted; a page in Plan and a line in New Hunt
- Stay or move: a tracker line and one message while another spot of yours pays clearly more (replaces the spot dried-up alert)
- Self-Found at vendor prices, Hardcore lockouts, the hunt saved at a Hardcore death, and where you died fighting

## Done (4.2.0)

- Chases: tries across hunts and characters, with or without a hunt; chance by now, tries for 50% and 90%, best source; a celebration with the try on the drop
- Savings goal on this character, with hours of hunting at your net per hour over the last 10 hunts
- Journal → Goals; the chase line; item and mob tooltip lines; Chase in Plan → Find item

## Done (4.1.0)

- Dungeon farming: runs inside a hunt (new copy, reset or 30 minutes out), bosses from encounter events, group kills with the ones the game hides
- Value per run and value per hour with resets; Journal Runs view; History named after the dungeon
- Coins and items counted when the loot line is secret, from money changes and emptied loot slots
- Item goals in runs for dungeon drops, blending your runs with the database's chance × spawns
- Dungeons in Plan: one Find item row per dungeon, Best farms, My spots with Load and Map

## Done (4.0.0)

- Journal → Plan: Find item (every mob that drops it, time at your usual pace), Best farms near your level, My spots
- Optional LibForeverData: drop chances as a weak ETA prior, tooltips for mobs never killed, spawns for camps and pins
- Positions per hunt, spots merged account-wide with their best preset; waypoints to spawn camps and spots
- World map pins: your spots, target spawns while hunting, the planner preview
- Spot dried-up alert (off by default); New Hunt suggestion for an item goal no target drops

## Done (3.4.0)

- Spending from money changes: repairs, vendor purchases and flights, also while paused in town; quest gold
- Net value: Details line only after spending, value hover, Journal Spent card, History hover; "Show net value" setting
- Big-drop alert with a set worth, queued in combat; starred hunts in History
- Gray items out of the compact top loot, junk total in the hover and the Vendor card
- Value goal ("earn 50g") in New Hunt, with a goal row, ETA and goal-reached message

## Done (3.3.0)

- Herb, vein, skinning and fishing nodes from the loot window and item classes; chests stay loot
- Gathering line (Auto/Always/Off) with hover, Details line, earnings split, Journal Gathering view
- Node tooltips with names learned from the tooltip; nodes in the shared database
- Node-based drop-rate ETA; New Hunt picker; any herb/ore/leather and node-count goals
- Auto-start on the first gather

## Done (3.2.0)

- Bag space (normal bags) with a 15-minute forecast, lowest durability
- A tracker marker and a Details line, shown only while something needs attention
- One alert per crossing with re-arm, queued in combat; chat, sound or center-screen styles; only during hunts by default
- Auto-start on the first kill (Free or the New Hunt setup) and auto-finish after a long auto-pause

## Done (3.1.0)

- Account-wide mob database (`HuntMasterShared`), seeded once per character from saved hunts
- Drop-rate ETA on item goal rows, hovers, the hunt ETA by finish rule, and **+ mob** in New Hunt
- Mob tooltips: Off, Compact or Full, with Shift for more
- Settings window with 7 categories and Defaults per page; listed in Options → AddOns

## Done (3.0.x, for reference)

- Free mode and the kill ledger; quick Free Hunt and `/hm go`
- Loot per mob, including area loot
- Auto-pause: town, flight, dead, idle with time taken back
- Valuation: Best, Auction or Vendor, with the 5% Auction House cut; quotes up to 7 days old
- Top mobs and top loot in the compact tracker
- 2.2-style stat lines with hover details: totals, last 15 minutes, XP sources, coins vs items
- Journal: Items and Mobs views

## Considered for 5.1

| # | Feature | Effort | Status | Description |
|---|---|---|---|---|
| 20 | Hunt recap | M | Done (5.1.0) | A summary after each saved hunt, against your usual there. |
| 21 | Spot trial | M | Done (5.1.0) | 15 active minutes, then stay or move. |
| 22 | Herbs and ore in the planner | M | Done (5.1.0) | Gathered nodes in Find item and the Coach. |
| 23 | Steady or lucky | M | Idea | Tell a spot's steady income from one lucky drop. |
| 24 | Solo and group apart | M | Idea | Keep pace and spot values from group hunts separate. |
| 25 | Compare two hunts | S | Idea | Two saved hunts side by side in the Journal. |
| 27 | Farm loops | L | Done (5.2.0) | A round through a mob's camps or the best of the zone, timed to the respawn, that learns from your laps. See [plan-5.2.md](plan-5.2.md). |
| 28 | Share a loop | S | Idea | A code to paste in chat or on a website. |
| 29 | Gathering loops | M | Idea | Herbs and ore from your own nodes. GatherPath Forever, GatherRoutes and NaowhForever already do this well. |
| 30 | Loop bar | M | Idea | A separate bar with the next stops, next to the tracker. The owner chose the strip in 5.2. |
| 31 | Minute chart on the tracker | M | Done (5.3.0) | A bar per active minute for value, XP or kills. Off by default. |
| 32 | XP: level %, bar, panel, level goal, level log, best XP mobs | M | Done (5.4.0) | See [plan-5.4.md](plan-5.4.md). |
| 33 | Quests ready to hand in | S | Idea | XP waiting in finished quests, and when it would level you up. Not chosen for 5.4. |
| 26 | Party hunt | L | Idea | See 15. Needs a test in game of addon messages on Forever. |
